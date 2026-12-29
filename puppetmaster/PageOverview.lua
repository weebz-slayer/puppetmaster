-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Overview page: one table of every bot's state, and a search through their bags.
local PM = Puppetmaster
local UI = PM.UI

local LOW_DURABILITY, LOW_SLOTS = 30, 2
local ROW = 18

-- key, title, share of the width
local COLUMNS = {
    { "name", "Name", 0.21 }, { "level", "Lvl", 0.08 }, { "spec", "Spec", 0.19 }, { "gs", "GS", 0.09 },
    { "dur", "Dur", 0.10 }, { "free", "Bags", 0.12 }, { "money", "Gold", 0.12 }, { "xp", "XP", 0.09 },
}

local view = "status"
local sortKey, sortDown = "name", false

local function Copper(money)
    if not money then return end
    return (tonumber(money:match("(%d+)g")) or 0) * 10000 + (tonumber(money:match("(%d+)s")) or 0) * 100
        + (tonumber(money:match("(%d+)c")) or 0)
end

local function Coins(c)
    if not c then return "?" end
    if c >= 10000 then return math.floor(c / 10000) .. "g" end
    if c >= 100 then return math.floor(c / 100) .. "s" end
    return c .. "c"
end

local function Bad(text) return "|cffff4040" .. text .. "|r" end

local function Row(b)
    local s = b.stats or {}
    local free, total = (s.bags or ""):match("(%d+)/(%d+)")
    local unit = PM.UnitOf(b.name)
    return {
        bot = b, name = b.name, level = b.level, spec = b.spec, gs = tonumber(b.gs), dur = s.dur,
        free = tonumber(free), total = tonumber(total), money = Copper(s.money), xp = s.xp,
        dead = unit and UnitIsDeadOrGhost(unit), off = unit and not UnitIsConnected(unit),
    }
end

local function Before(a, c)
    local x, y = a[sortKey], c[sortKey]
    if x ~= y then
        if x == nil then return false end -- unknown values always go last
        if y == nil then return true end
        if sortDown then return x > y end
        return x < y
    end
    return a.name < c.name
end

local function RefreshStats()
    local bots = PM.ActiveBots()
    if #bots == 0 then return PM.Notify("No bot is in your group or online", "err") end
    for _, b in ipairs(bots) do
        b.statsAt, b.whoAt = nil, nil
        PM.Query(b.name, "who", "who")
        PM.Query(b.name, "stats", "stats")
    end
    PM.Notify("Asking " .. #bots .. " bot(s)...")
    local function Answered()
        local n = 0
        for _, b in ipairs(bots) do
            if b.statsAt and b.whoAt then n = n + 1 end
        end
        return n
    end
    PM.Await("overview", PM.ReplyTime(), function() return Answered() == #bots end, function(ok)
        if ok then return PM.Notify("Overview updated", "ok") end
        PM.Notify(Answered() .. " of " .. #bots .. " bot(s) answered", "err")
    end)
end

local searched -- bots asked by the latest search

local function Answered(bots)
    local n = 0
    for _, b in ipairs(bots) do
        if b.find and b.find.answered then n = n + 1 end
    end
    return n
end

local function Search(text)
    text = strtrim(text or "")
    if #text < 3 then return PM.Notify("Type at least 3 letters, or shift-click an item", "err") end
    if #text > 200 then return PM.Notify("Search for one item at a time", "err") end
    local bots = PM.ActiveBots()
    if #bots == 0 then return PM.Notify("No bot is in your group or online", "err") end
    searched = bots
    for _, b in ipairs(bots) do PM.QueryFind(b.name, text) end
    PM.Dirty()
    PM.Notify("Searching " .. #bots .. " bot(s)...")
    PM.Await("find", PM.ReplyTime() + 3, function() return Answered(bots) == #bots end, function()
        -- the item lines follow each header, so give the last ones a moment
        PM.After(1, function()
            if searched ~= bots then return end
            local stacks, holders = 0, 0
            for _, b in ipairs(bots) do
                local n = b.find and #b.find.items or 0
                stacks = stacks + n
                if n > 0 then holders = holders + 1 end
            end
            local result = holders == 0 and "No bot has it in its bags"
                or (stacks .. " stack(s) on " .. holders .. " bot(s)")
            local silent = #bots - Answered(bots)
            if silent > 0 then PM.Notify(result .. ". " .. silent .. " did not answer.", "err")
            else PM.Notify(result, "ok") end
        end)
    end)
end

-- Status table
local function StatusPane(p)
    local refresh = UI.Push(p, "Refresh", 90, 22, "accent", RefreshStats)
    refresh:SetPoint("TOPLEFT", 0, 0)
    UI.Hover(refresh, "Refresh", "Ask every bot in your group or online for its state.")
    local summary = UI.Caption(p, "dim")
    summary:SetPoint("LEFT", refresh, "RIGHT", 10, 0)

    local heads, cols = {}, {}
    for i, c in ipairs(COLUMNS) do
        local key = c[1]
        heads[i] = UI.Toggle(p, c[2], 40, 20, function()
            if sortKey == key then sortDown = not sortDown else sortKey, sortDown = key, false end
            PM.Dirty()
        end)
        UI.Hover(heads[i], c[2], "Sort by this column. Click again to reverse.")
        cols[i] = { 20, 40 }
    end

    local list = UI.List(p, 400, 5, ROW, cols,
        function(row, r)
            local b = r.bot
            UI.SetClassIcon(row.icon, b.class)
            local name = UI.ClassColor(b.class, b.name)
            if r.off then name = "|cff808080" .. b.name .. "|r"
            elseif r.dead then name = Bad(b.name) end
            row.cols[1]:SetText(name)
            row.cols[2]:SetText(r.level or "?")
            row.cols[3]:SetText(r.spec or "?")
            row.cols[4]:SetText(r.gs or "?")
            local dur = r.dur and (r.dur .. "%") or "?"
            row.cols[5]:SetText(r.dur and r.dur < LOW_DURABILITY and Bad(dur) or dur)
            local bags = r.free and (r.free .. "/" .. r.total) or "?"
            row.cols[6]:SetText(r.free and r.free <= LOW_SLOTS and Bad(bags) or bags)
            row.cols[7]:SetText(Coins(r.money))
            row.cols[8]:SetText(r.xp and (r.xp .. "%") or "-")
            if PM.selected == b.name then row.bg:Show() else row.bg:Hide() end
        end,
        function(r)
            if PM.selected == r.name then PM.OpenPage("bot") else PM.Select(r.name) end
        end)
    list:SetPoint("TOPLEFT", 0, -50)

    local function Layout(w, count)
        local usable = w - UI.SCROLL_W - 34
        local x = 20
        for i, c in ipairs(COLUMNS) do
            local width = math.floor(usable * c[3])
            cols[i][1], cols[i][2] = x, width - 3
            heads[i]:ClearAllPoints()
            heads[i]:SetPoint("TOPLEFT", i == 1 and 4 or (4 + x), -28)
            heads[i]:SetWidth(i == 1 and (x + width - 1) or (width - 1))
            heads[i]:SetSelected(sortKey == c[1])
            x = x + width
        end
        for _, row in ipairs(list.rows) do
            for n, col in ipairs(cols) do
                row.cols[n]:ClearAllPoints()
                row.cols[n]:SetPoint("LEFT", col[1], 0)
            end
        end
        list:Resize(w, count)
    end

    return function(w, h)
        Layout(w, math.max(1, math.floor((h - 60) / ROW)))
        local rows = {}
        local low, full, dead, known = 0, 0, 0, 0
        for _, b in ipairs(PM.ActiveBots()) do
            local r = Row(b)
            rows[#rows + 1] = r
            if r.dur and r.dur < LOW_DURABILITY then low = low + 1 end
            if r.free and r.free <= LOW_SLOTS then full = full + 1 end
            if r.dead then dead = dead + 1 end
            if r.dur then known = known + 1 end
        end
        table.sort(rows, Before)
        list:Assign(rows, "No bots here. Invite or log in some on the Roster page.")
        local parts = { #rows .. " bot(s)" }
        if low > 0 then parts[#parts + 1] = Bad(low .. " need repair") end
        if full > 0 then parts[#parts + 1] = Bad(full .. " with full bags") end
        if dead > 0 then parts[#parts + 1] = Bad(dead .. " dead") end
        if #rows > 0 and known == 0 then parts[#parts + 1] = "press Refresh" end
        summary:SetText(table.concat(parts, ", "))
    end
end

-- Item search
local function FindPane(p)
    local box = UI.LinkBox(UI.Input(p, 300, 22, Search, "Item name, or shift-click an item"))
    box:SetPoint("TOPLEFT", 0, 0)
    local go = UI.Push(p, "Search", 70, 22, "accent", function() Search(box:GetText()) end)
    go:SetPoint("LEFT", box, "RIGHT", 4, 0)
    local hint = UI.Caption(p, "dim")
    hint:SetPoint("TOPLEFT", 2, -28)
    hint:SetText("Bags only, not worn gear or the bank. Click a result to open that bot's bags.")

    local list = UI.List(p, 400, 5, 20, { { 24, 96 }, { 124, 224 }, { 352, 0 } },
        function(row, r)
            row.icon:SetTexture(GetItemIcon(r.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.cols[1]:SetText(UI.ClassColor(r.bot.class, r.bot.name))
            row.cols[2]:SetText(r.link)
            row.cols[3]:SetText(r.count > 1 and ("x" .. r.count) or "")
        end,
        function(r)
            if IsModifiedClick() then return HandleModifiedItemClick(r.link) end
            PM.Select(r.bot.name)
            PM.ShowBotTab("bags")
        end)
    list:SetPoint("TOPLEFT", 0, -46)

    return function(w, h)
        box:SetWidth(w - 74)
        hint:SetWidth(w - 4)
        list:Resize(w, math.max(1, math.floor((h - 56) / 20)))
        local rows = {}
        for _, b in ipairs(searched or {}) do
            for _, item in ipairs(b.find and b.find.items or {}) do
                rows[#rows + 1] = { bot = b, id = item.id, link = item.link, count = item.count }
            end
        end
        list:Assign(rows, searched and "Nothing found." or "Search to see who holds an item.")
    end
end

PM.AddPage("overview", "Overview", "Interface\\Icons\\INV_Misc_Spyglass_03", function(page)
    local panes, updaters, tabs = {}, {}, {}
    for i, t in ipairs({ { "status", "Status", StatusPane }, { "find", "Find item", FindPane } }) do
        local key = t[1]
        tabs[key] = UI.Toggle(page, t[2], 100, 24, function() view = key; PM.Dirty() end)
        tabs[key]:SetPoint("TOPLEFT", (i - 1) * 102, 0)
        local pane = CreateFrame("Frame", nil, page)
        pane:SetPoint("TOPLEFT", 0, -30)
        pane:Hide()
        panes[key] = pane
        updaters[key] = t[3](pane)
    end
    return function()
        local w, h = PM.PAGE_W, PM.PAGE_H - 30
        for key, pane in pairs(panes) do
            tabs[key]:SetSelected(view == key)
            pane:SetSize(w, h)
            UI.Display(pane, view == key)
        end
        updaters[view](w, h)
    end, function() PM.ScanGroup() end
end)
