-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
-- Raid layout builder: click a name, then click a slot.
local PM = Puppetmaster
local UI = PM.UI

local layout = {} -- layout[group][slot] = name
for g = 1, 8 do layout[g] = {} end
local held, slotIndex = nil, 1
local sorting = 0
local rebuilds = 0 -- a newer Rebuild cancels the one still pending

local function Find(name)
    for g = 1, 8 do
        for s = 1, 5 do
            if layout[g][s] == name then return g, s end
        end
    end
end

local function Names()
    local out = {}
    for g = 1, 8 do
        for s = 1, 5 do
            if layout[g][s] then out[#out + 1] = { name = layout[g][s], group = g } end
        end
    end
    return out
end

local function Clear() for g = 1, 8 do wipe(layout[g]) end; held = nil end

local function Anchor(g, s, name)
    local og, os = Find(name)
    local previous = layout[g][s]
    if og then layout[og][os] = previous end
    layout[g][s] = name
end

local TANK = { prot = true, blood = true, bear = true }
local HEAL = { holy = true, disc = true, resto = true, ["holy heal"] = true }
local function Role(name)
    local b = PM.bots[name]
    if b and b.co then
        for k in pairs(TANK) do if b.co[k] then return 1 end end
        for k in pairs(HEAL) do if b.co[k] then return 2 end end
    end
    return 3
end

-- tanks first in group 1, then healers and damage dealers spread across the groups by class
local function AutoFill()
    local names = { UnitName("player") }
    for _, m in ipairs(PM.GroupMembers()) do names[#names + 1] = m.name end
    if #names == 1 then return PM.Notify("Invite your bots first, or place them by hand", "err") end
    table.sort(names, function(a, b)
        local ra, rb = Role(a), Role(b)
        if ra ~= rb then return ra < rb end
        local ca = (PM.bots[a] and PM.bots[a].class) or ""
        local cb = (PM.bots[b] and PM.bots[b].class) or ""
        if ca ~= cb then return ca < cb end
        return a < b
    end)
    Clear()
    local groups = math.min(8, math.ceil(#names / 5))
    local g = 1
    for _, name in ipairs(names) do
        if Role(name) == 1 then g = 1 end
        local tries = 0
        while #layout[g] >= 5 and tries < groups do g = g % groups + 1; tries = tries + 1 end
        table.insert(layout[g], name)
        g = g % groups + 1
    end
    PM.Dirty()
end

local function FromRaid()
    Clear()
    if GetNumRaidMembers() > 0 then
        for i = 1, GetNumRaidMembers() do
            local name, _, group = GetRaidRosterInfo(i)
            if name then table.insert(layout[group], name) end
        end
    else
        table.insert(layout[1], UnitName("player"))
        for _, m in ipairs(PM.GroupMembers()) do table.insert(layout[1], m.name) end
    end
    PM.Dirty()
end

-- one subgroup move per tick until the raid matches the layout
local function SortStep(run)
    if run ~= sorting then return end
    sorting = sorting - 1
    if sorting <= 0 then return PM.Notify("Sorting stopped: some bots never joined", "err") end
    local wanted = Names()
    local run2 = sorting
    local function Again() PM.After(1, function() SortStep(run2) end) end

    if GetNumRaidMembers() == 0 then
        if GetNumPartyMembers() > 0 and #wanted > 5 and IsPartyLeader() then ConvertToRaid() end
        if #wanted > 5 then return Again() end
        for _, w in ipairs(wanted) do
            if not PM.UnitOf(w.name) then return Again() end
        end
        sorting = 0
        return PM.Notify("The group is ready", "ok")
    end
    if not (IsRaidLeader() or IsRaidOfficer()) then
        sorting = 0
        return PM.Notify("You need raid lead or assist to move players", "err")
    end

    local members, sizes = {}, {}
    for g = 1, 8 do sizes[g] = 0 end
    for i = 1, GetNumRaidMembers() do
        local name, _, group = GetRaidRosterInfo(i)
        if name then members[name] = { index = i, group = group }; sizes[group] = sizes[group] + 1 end
    end
    local target = {}
    for _, w in ipairs(wanted) do target[w.name] = w.group end

    local missing = false
    for _, w in ipairs(wanted) do
        local m = members[w.name]
        if not m then
            missing = true
        elseif m.group ~= w.group then
            if sizes[w.group] < 5 then
                SetRaidSubgroup(m.index, w.group)
            else
                for name, other in pairs(members) do
                    if other.group == w.group and target[name] ~= w.group then
                        SwapRaidSubgroup(m.index, other.index)
                        break
                    end
                end
            end
            return Again()
        end
    end
    if missing then return Again() end
    sorting = 0
    PM.Notify("Raid groups are sorted", "ok")
end

local function InviteAndSort()
    local wanted = Names()
    if #wanted == 0 then return PM.Notify("The layout is empty", "err") end
    local joined, invite = 0, {}
    for _, w in ipairs(wanted) do
        if w.name ~= UnitName("player") and not PM.UnitOf(w.name) then
            local b = PM.bots[w.name]
            if b and b.online then invite[#invite + 1] = w.name else PM.Bot("add " .. w.name, 1) end
            joined = joined + 1
        end
    end
    PM.InviteAll(invite)
    sorting = 30 + joined * 2
    PM.Notify("Building the raid...")
    local run = sorting
    PM.After(joined > 0 and 3 or 0, function() SortStep(run) end)
    return true
end

-- Presets: a layout plus a name, each bot's strategies and a formation
local function ReadSetups(preset, old, slot)
    local want, before = {}, {}
    for _, w in ipairs(Names()) do
        local name, b = w.name, PM.bots[w.name]
        -- kept from the last save if the bot is offline now
        preset.setups[name] = old and old.setups and old.setups[name]
        if PM.IsBot(b) and (b.online or b.src.group) then
            want[#want + 1] = b
            -- the server drops a reply identical to one just sent, so use very fresh ticks as they are
            if not (b.co and b.nc and b.asked and GetTime() - b.asked < 3) then
                before[name] = { b.co, b.nc }
                PM.Query(name, "co", "co ?")
                PM.Query(name, "nc", "nc ?")
            end
        end
    end
    if #want == 0 then
        return PM.Notify("Preset " .. slot .. " saved. No bot is online, so no strategies were read.", "ok")
    end
    local function Fresh(b)
        local was = before[b.name]
        return not was or (b.co ~= nil and b.nc ~= nil and b.co ~= was[1] and b.nc ~= was[2])
    end
    local function Count()
        local n = 0
        for _, b in ipairs(want) do
            if Fresh(b) then n = n + 1 end
        end
        return n
    end
    PM.Notify("Preset saved. Reading strategies from " .. #want .. " bot(s)...")
    PM.Await("preset" .. slot, PM.ReplyTime(), function() return Count() == #want end, function()
        for _, b in ipairs(want) do
            if Fresh(b) then
                local setup = PM.GetSetup(b)
                setup.class = b.class
                preset.setups[b.name] = setup
            end
        end
        local n = Count()
        PM.Notify("Preset " .. slot .. ": strategies of " .. n .. " of " .. #want .. " bot(s) saved",
            n == #want and "ok" or "err")
    end)
end

local function PresetNames(preset)
    local out = {}
    for g = 1, 8 do
        for s = 1, 5 do
            local name = preset[g] and preset[g][s]
            if name and name ~= UnitName("player") then out[#out + 1] = name end
        end
    end
    return out
end

local function ApplyPreset(preset)
    local names, there, applied = PresetNames(preset), 0, 0
    for _, name in ipairs(names) do
        if PM.UnitOf(name) then
            there = there + 1
            local setup = preset.setups and preset.setups[name]
            if setup then
                local b = PM.Get(name)
                b.class = b.class or setup.class
                b.co, b.nc = nil, nil -- the bot has just joined: send every tick, not only differences
                PM.ApplySetup(name, b.class, setup)
                applied = applied + 1
            end
        end
    end
    if preset.formation and there > 0 then PM.Group("formation " .. preset.formation) end
    PM.Notify("Preset built: " .. there .. " of " .. #names .. " bot(s) here, strategies sent to " .. applied,
        there == #names and "ok" or "err")
end

local function Rebuild(preset)
    if not InviteAndSort() then return end
    rebuilds = rebuilds + 1
    local this, names = rebuilds, PresetNames(preset)
    local function Ready()
        for _, name in ipairs(names) do
            if not PM.UnitOf(name) then return false end
        end
        return sorting == 0
    end
    PM.Await("rebuild", 40 + #names * 2, Ready, function()
        PM.Notify("Waiting a few seconds for the bots to settle...")
        -- the module is still setting up a bot that has only just joined
        PM.After(5, function()
            if this == rebuilds then ApplyPreset(preset) end
        end)
    end)
end

-- The preset part of the side panel. Returns a refresh function that takes the panel width.
local function PresetControls(side)
    local formation -- saved with the preset; nil leaves formations alone

    local heading = UI.Divider(side, "Saved presets")
    heading:SetPoint("TOPLEFT", 2, -54)
    local nameBox = UI.Input(side, 100, 22, nil, "Preset name")
    nameBox:SetMaxLetters(24)

    -- name and formation of the selected slot, so that Save does not wipe them
    local function ShowSlot()
        local saved = PM.db.layouts[slotIndex]
        nameBox:SetText(saved and saved.name or "")
        formation = saved and saved.formation
    end

    local chips = {}
    for i = 1, 10 do
        chips[i] = UI.Toggle(side, tostring(i), 26, 22, function()
            slotIndex = i
            ShowSlot()
            PM.Dirty()
        end)
        chips[i]:SetPoint("TOPLEFT", (i - 1) * 27, -74)
        UI.Hover(chips[i], function()
            local saved = PM.db.layouts[i]
            return "Preset " .. i, saved and (saved.name or "No name") or "Empty"
        end)
    end

    local function Save()
        local old = PM.db.layouts[slotIndex]
        local name = strtrim(nameBox:GetText())
        local copy = { setups = {}, formation = formation, name = name ~= "" and name or nil }
        for g = 1, 8 do
            copy[g] = {}
            for s = 1, 5 do copy[g][s] = layout[g][s] end
        end
        PM.db.layouts[slotIndex] = copy
        ReadSetups(copy, old, slotIndex)
        PM.Dirty()
    end

    local function Load()
        local saved = PM.db.layouts[slotIndex]
        if not saved then return end
        Clear()
        for g = 1, 8 do
            for s = 1, 5 do layout[g][s] = saved[g][s] end
        end
        ShowSlot()
        PM.Dirty()
        return saved
    end

    local save = UI.Push(side, "Save", 64, 22, nil, Save)
    save:SetPoint("TOPLEFT", 0, -102)
    local load = UI.Push(side, "Load", 64, 22, nil, Load)
    load:SetPoint("LEFT", save, "RIGHT", 4, 0)
    local rebuild = UI.Push(side, "Rebuild", 74, 22, "accent", function()
        local saved = Load()
        if saved then Rebuild(saved) end
    end)
    rebuild:SetPoint("LEFT", load, "RIGHT", 4, 0)
    UI.Hover(rebuild, "Rebuild", "Log in, invite and sort this preset, then apply its strategies and formation.")
    nameBox:SetPoint("LEFT", rebuild, "RIGHT", 4, 0)

    local form = UI.Push(side, "", 140, 22, nil, function(_, button)
        -- cycles through the formations, right-click goes back
        local list, at = PM.FORMATIONS, 0
        for i, f in ipairs(list) do
            if f == formation then at = i end
        end
        formation = list[(at + (button == "RightButton" and -1 or 1)) % (#list + 1)]
        PM.Dirty()
    end)
    form:SetPoint("TOPLEFT", 0, -128)
    UI.Hover(form, "Formation", "Saved with the preset and applied by Rebuild. Click to cycle.")
    local formHint = UI.Caption(side, "dim")
    formHint:SetPoint("LEFT", form, "RIGHT", 8, 0)
    formHint:SetText("Save stores it with strategies.")

    ShowSlot()

    return function(width)
        for i, chip in ipairs(chips) do
            chip.tint = PM.db.layouts[i] and UI.C.gold or UI.C.dim
            chip:SetSelected(slotIndex == i)
        end
        load:SetUsable(PM.db.layouts[slotIndex] ~= nil)
        rebuild:SetUsable(PM.db.layouts[slotIndex] ~= nil)
        nameBox:SetWidth(math.max(60, math.min(140, width - 214)))
        form:SetCaption("Formation: " .. (formation or "unchanged"))
    end
end

PM.AddPage("raid", "Raid", "Interface\\Icons\\Achievement_Dungeon_GloryoftheRaider", function(page)
    local pool = UI.List(page, 128, 17, 18, { { 20, 0 } },
        function(row, name)
            local b = PM.bots[name]
            UI.SetClassIcon(row.icon, b and b.class or (name == UnitName("player") and select(2, UnitClass("player"))))
            row.cols[1]:SetText(Find(name) and ("|cff6f7280" .. name .. "|r")
                or UI.ClassColor(b and b.class, name))
            UI.Display(row.bg, held == name)
        end,
        function(name) held = held ~= name and name or nil; PM.Dirty() end)
    pool:SetPoint("TOPLEFT", 0, 0)

    local slots, titles = {}, {}
    for g = 1, 8 do
        titles[g] = UI.Caption(page, "goldsmall")
        titles[g]:SetText("Group " .. g)
        for s = 1, 5 do
            local b = UI.Toggle(page, "", 70, 22, function(_, button)
                if button == "RightButton" then
                    layout[g][s] = nil
                elseif held then
                    Anchor(g, s, held); held = nil
                else
                    held = layout[g][s]
                end
                PM.Dirty()
            end)
            slots[#slots + 1] = { b = b, g = g, s = s }
        end
    end

    local side = CreateFrame("Frame", nil, page)
    side:SetSize(320, 152)
    local help = UI.Caption(side, "dim")
    help:SetPoint("TOPLEFT", 2, 0)
    help:SetText("Click a name, then a slot. Right-click empties it.")

    local flow = UI.Flow(side, 0, 18, 320, 2)
    for _, d in ipairs({
        { "From group", FromRaid },
        { "Balance", AutoFill },
        { "Clear", function() Clear(); PM.Dirty() end },
    }) do
        flow:Add(UI.Push(side, d[1], 40, 22, nil, d[2]):Fit(18))
    end
    flow:Add(UI.Push(side, "Invite and sort", 40, 22, "accent", InviteAndSort):Fit(18))

    local refreshPresets = PresetControls(side)

    return function()
        local names, seen = { UnitName("player") }, { [UnitName("player")] = true }
        for name, b in pairs(PM.bots) do
            if not seen[name] and (b.src.group or b.src.alt or b.src.guild or b.src.friend) then
                names[#names + 1] = name
            end
        end
        local w, h = PM.PAGE_W, PM.PAGE_H
        pool:Resize(128, math.floor((h - 8) / 18))
        local colW = math.floor((w - 134) / 4)
        local slotH = math.max(21, math.min(30, math.floor((h - 208) / 10)))
        for g = 1, 8 do
            local x = 134 + ((g - 1) % 4) * colW
            local y = math.floor((g - 1) / 4) * (20 + 5 * slotH)
            titles[g]:ClearAllPoints()
            titles[g]:SetPoint("TOPLEFT", x + 3, -(y + 2))
            for s = 1, 5 do
                local sl = slots[(g - 1) * 5 + s]
                sl.b:SetSize(colW - 2, slotH - 1)
                sl.b:ClearAllPoints()
                sl.b:SetPoint("TOPLEFT", x, -(y + 16 + (s - 1) * slotH))
            end
        end
        side:ClearAllPoints()
        side:SetPoint("TOPLEFT", 134, -(40 + 10 * slotH + 10))
        side:SetWidth(w - 134)
        flow:Relayout(18, w - 134)
        table.sort(names, function(a, b)
            local ba, bb = PM.bots[a], PM.bots[b]
            local oa = (ba and (ba.src.group or ba.online)) and 1 or 0
            local ob = (bb and (bb.src.group or bb.online)) and 1 or 0
            if oa ~= ob then return oa > ob end
            return a < b
        end)
        pool:Assign(names)
        for _, sl in ipairs(slots) do
            local name = layout[sl.g][sl.s]
            local b = name and PM.bots[name]
            sl.b:SetCaption(name and UI.ClassColor(b and b.class, name) or "|cff808080empty|r")
            sl.b:SetSelected(name ~= nil and held == name)
        end
        refreshPresets(w - 134)
    end
end)
