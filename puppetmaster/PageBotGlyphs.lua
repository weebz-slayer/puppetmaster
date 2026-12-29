-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Glyphs tab of the Bot page. The module takes glyph item ids.
local PM = Puppetmaster
local UI = PM.UI

local MAX_PICKS = 6
local BATCH, BATCH_DELAY = 5, 0.25 -- item queries go out a few at a time

local all          -- { { id, name }, ... } every item that may be a glyph
local picks = {}   -- bot name -> list of ids
local byClass = {} -- class -> filtered list, built once the names are loaded
local asked, loading, done, total = false, false, 0, 0

local function Candidates()
    if all then return all end
    all = {}
    for _, v in ipairs(PM.itemData or {}) do
        -- glyphs are not equippable (slot 0) and are not test items
        if v[4] == 0 and not v[7] and v[5]:find("^Glyph of ") then all[#all + 1] = { id = v[1], name = v[5] } end
    end
    table.sort(all, function(a, c) return a.name < c.name end)
    return all
end

-- The client only knows a glyph's class once the item is cached, so ask for the rest.
local function Load()
    asked = true
    local missing = {}
    for _, g in ipairs(Candidates()) do
        if not GetItemInfo(g.id) then missing[#missing + 1] = g.id end
    end
    if #missing == 0 then return end
    local tip = CreateFrame("GameTooltip", "PuppetmasterScanTooltip", nil, "GameTooltipTemplate")
    loading, done, total = true, 0, #missing
    local function Step()
        for _ = 1, BATCH do
            if done >= total then break end
            done = done + 1
            tip:SetOwner(WorldFrame, "ANCHOR_NONE")
            tip:SetHyperlink("item:" .. missing[done])
        end
        PM.Dirty()
        if done < total then return PM.After(BATCH_DELAY, Step) end
        -- give the last answers time to arrive
        PM.After(3, function() loading = false; PM.Dirty() end)
    end
    Step()
end

local function ForClass(class)
    if byClass[class] then return byClass[class] end
    local male = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
    local female = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[class]
    local out = {}
    for _, g in ipairs(Candidates()) do
        local name, _, _, _, _, _, subType = GetItemInfo(g.id)
        if name and subType and (subType == male or subType == female) then out[#out + 1] = g end
    end
    if not loading and #out > 0 then byClass[class] = out end
    return out
end

function PM.GlyphPane(p)
    local function Picked(id)
        local ids = PM.selected and picks[PM.selected]
        for i, v in ipairs(ids or {}) do
            if v == id then return i end
        end
    end

    local show = UI.Push(p, "Show current", 96, 21, nil, function()
        if PM.selected then PM.QueryGlyphs(PM.selected) end
    end)
    show:SetPoint("TOPLEFT", 8, 0)
    local clear = UI.Push(p, "Clear picks", 88, 21, nil, function()
        if PM.selected then picks[PM.selected] = nil; PM.Dirty() end
    end)
    clear:SetPoint("LEFT", show, "RIGHT", 4, 0)
    local equip = UI.Push(p, "Equip picks", 112, 21, "accent", function()
        local b = PM.Selected()
        local ids = b and picks[b.name]
        if not ids or #ids == 0 then return end
        UI.Confirm("Replace " .. b.name .. "'s glyphs with the " .. #ids .. " picked?", function()
            b.glyphReply = nil
            if not PM.Whisper(b.name, "glyph equip " .. table.concat(ids, " ")) then return end
            PM.Notify("Changing " .. b.name .. "'s glyphs...")
            PM.Await("glyphequip", PM.ReplyTime(), function() return b.glyphReply end, function(ok)
                if not ok then PM.Notify(b.name .. " did not confirm the glyph change", "err") end
            end)
        end)
    end)
    equip:SetPoint("LEFT", clear, "RIGHT", 4, 0)

    local current = UI.Caption(p, "small")
    current:SetPoint("TOPLEFT", 10, -25)
    current:SetJustifyH("LEFT")
    current:SetJustifyV("TOP")
    current:SetHeight(40)

    local search = UI.Input(p, 200, 22, nil, "Search glyphs")
    search.onChange = function() PM.Dirty() end
    search:SetPoint("TOPLEFT", 8, -66)

    local list = UI.List(p, 400, 6, 20, { { 26, 250 }, { 280, 0 } },
        function(row, g)
            row.icon:SetTexture(GetItemIcon(g.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.cols[1]:SetText(GetItemInfo(g.id) or g.name)
            local chosen = Picked(g.id)
            row.cols[2]:SetText(chosen and "|cff40ff40picked|r" or "")
            if chosen then row.bg:Show() else row.bg:Hide() end
        end,
        function(g)
            if IsModifiedClick() then
                local _, link = GetItemInfo(g.id)
                if link then HandleModifiedItemClick(link) end
                return
            end
            local name = PM.selected
            if not name then return end
            picks[name] = picks[name] or {}
            local ids, at = picks[name], Picked(g.id)
            if at then table.remove(ids, at)
            elseif #ids >= MAX_PICKS then return PM.Notify("Six glyphs at most", "err")
            else ids[#ids + 1] = g.id end
            PM.Dirty()
        end)
    list:SetPoint("TOPLEFT", 8, -92)

    local hint = UI.Caption(p, "dim")
    hint:SetPoint("BOTTOMLEFT", 10, 4)
    local hooked = 0

    return function(b, w, h)
        if not asked and b.class then Load() end
        local n = picks[b.name] and #picks[b.name] or 0
        equip:SetCaption("Equip picks (" .. n .. "/" .. MAX_PICKS .. ")")
        equip:SetUsable(n > 0)
        current:SetWidth(w - 20)
        if not b.glyphs then current:SetText("Current: press Show current.")
        elseif #b.glyphs == 0 then current:SetText("Current: no glyphs.")
        else current:SetText("Current: " .. table.concat(b.glyphs, " ")) end
        search:SetWidth(w - 16)

        local rows, unfiltered = {}, false
        if b.class then
            local mine = ForClass(b.class)
            if #mine == 0 and not loading then mine, unfiltered = Candidates(), true end
            local text = strlower(strtrim(search:GetText()))
            for _, g in ipairs(mine) do
                local localized = GetItemInfo(g.id)
                if text == "" or strlower(g.name):find(text, 1, true)
                    or (localized and strlower(localized):find(text, 1, true)) then
                    rows[#rows + 1] = g
                end
            end
        end
        list:Resize(w - 16, math.max(1, math.floor((h - 122) / 20)))
        for i = hooked + 1, #list.rows do
            local row = list.rows[i]
            UI.Hover(row, function()
                if row.item then return "|Hitem:" .. row.item.id .. "|h", "Click to pick or unpick." end
            end)
        end
        hooked = #list.rows
        list:Assign(rows, not b.class and "Class unknown. Press Refresh on the Roster page."
            or (loading and "Loading glyph names..." or "No glyph matches."))
        if loading then hint:SetText("Loading glyph names... " .. done .. "/" .. total)
        elseif unfiltered then hint:SetText("Could not filter by class, so all glyphs are listed.")
        else hint:SetText("Pick up to 6 (3 major, 3 minor). Hover to see which is which.") end
    end
end
