-- Copyright (C) 2026 weebz-slayer. GNU GPL v2, see LICENSE.
local PM = Puppetmaster
local UI = PM.UI

local selected

-- Returns the listed quests and how many zone headers are collapsed in the quest log
-- (the client hides the quests under a collapsed header from this list).
local function Quests()
    local out, collapsed = {}, 0
    local members = PM.GroupMembers()
    for i = 1, GetNumQuestLogEntries() do
        local title, level, _, _, isHeader, isCollapsed, isComplete = GetQuestLogTitle(i)
        if isHeader and isCollapsed then collapsed = collapsed + 1 end
        if title and not isHeader then
            local on = 0
            for _, m in ipairs(members) do
                if IsUnitOnQuest(i, m.unit) then on = on + 1 end
            end
            out[#out + 1] = {
                index = i, title = title, level = level, done = isComplete == 1,
                on = on, total = #members, link = GetQuestLink(i),
            }
        end
    end
    return out, collapsed
end

local function Find(title)
    for _, q in ipairs(Quests()) do
        if q.title == title then return q end
    end
end

PM.AddPage("quests", "Quests", "Interface\\Icons\\INV_Letter_15", function(page)
    local list = UI.List(page, 460, 16, 20, { { 6, 26 }, { 36, 270 }, { 312, 0 } },
        function(row, q)
            row.icon:SetTexture(nil)
            row.cols[1]:SetText("|cff9d9480" .. q.level .. "|r")
            row.cols[2]:SetText(q.done and ("|cff40ff40" .. q.title .. "|r") or q.title)
            row.cols[3]:SetText("|cff9d9480" .. q.on .. " of " .. q.total .. " bots|r")
            UI.Display(row.bg, selected == q.title)
        end,
        function(q)
            if IsModifiedClick() and q.link then return HandleModifiedItemClick(q.link) end
            selected = q.title
            PM.Dirty()
        end)
    list:SetPoint("TOPLEFT", 0, 0)

    local foot = CreateFrame("Frame", nil, page)
    foot:SetPoint("BOTTOMLEFT", 0, 0)
    foot:SetSize(460, 70)
    local flow = UI.Flow(foot, 0, 0, 460, 2)
    local function With(fn)
        return function()
            local q = selected and Find(selected)
            if q then fn(q) else PM.Notify("Select a quest first", "err") end
        end
    end
    local share = With(function(q)
        SelectQuestLogEntry(q.index)
        if not GetQuestLogPushable() then return PM.Notify("This quest cannot be shared", "err") end
        QuestLogPushQuest()
        PM.Notify("Shared " .. q.title, "ok")
    end)
    local abandon = With(function(q)
        UI.Confirm("Abandon \"" .. q.title .. "\" for you and your bots?", function()
            local now = Find(q.title)
            if not now then return end
            if now.link then PM.Group("drop " .. now.link) end
            SelectQuestLogEntry(now.index)
            SetAbandonQuest()
            AbandonQuest()
            selected = nil
        end)
    end)
    -- "rpg do quest" needs the new rpg strategy, and following would pull the bot back. A bot
    -- without the quest in its log would just roam, so only those that have it are sent.
    local dispatch = With(function(q)
        local id = q.link and q.link:match("|Hquest:(%d+)")
        if not id then return PM.Notify("That entry has no quest link", "err") end
        local names = {}
        for _, m in ipairs(PM.GroupMembers()) do
            if PM.IsBot(PM.bots[m.name]) and IsUnitOnQuest(q.index, m.unit) then names[#names + 1] = m.name end
        end
        if #names == 0 then return PM.Notify("No bot in your group has this quest. Share it first.", "err") end
        UI.Confirm("Send " .. table.concat(names, ", ") .. " to do \"" .. q.title
            .. "\"? They stop following you until you press Recall bots.", function()
            for _, name in ipairs(names) do
                PM.Whisper(name, "nc +new rpg,-follow")
                PM.Whisper(name, "rpg do quest " .. id)
            end
            PM.Notify("Sent " .. #names .. " bot(s) to do " .. q.title, "ok")
        end)
    end)
    flow:Add(UI.Push(foot, "Share with group", 40, 22, "accent", share):Fit())
    flow:Add(UI.Push(foot, "Abandon for all", 40, 22, "danger", abandon):Fit())
    flow:Add(UI.Push(foot, "Bots: accept all", 40, 22, nil, function() PM.Group("accept *") end):Fit())
    flow:Add(UI.Push(foot, "Bots: talk to target", 40, 22, nil, function() PM.Group("talk") end):Fit())
    local send = flow:Add(UI.Push(foot, "Bots: do quest", 40, 22, "accent", dispatch):Fit())
    UI.Hover(send, "Bots: do quest", "Bots that have the selected quest go and work on it by themselves.")
    local recall = flow:Add(UI.Push(foot, "Recall bots", 40, 22, nil, function()
        if PM.Group("nc -new rpg,+follow") then PM.Notify("Bots recalled", "ok") end
    end):Fit())
    UI.Hover(recall, "Recall bots", "End the errand and follow you again. Use Summon if they are far away.")
    local expand = flow:Add(UI.Push(foot, "Expand all", 40, 22, nil, function() ExpandQuestHeader(0) end):Fit())
    local hint = UI.Caption(foot, "dim")
    hint:SetPoint("BOTTOMLEFT", 2, 4)

    return function()
        local w, h = PM.PAGE_W, PM.PAGE_H
        local quests, collapsed = Quests()
        UI.Display(expand, collapsed > 0)
        hint:SetText(collapsed > 0 and "Some quest groups are collapsed in your quest log. Expand them to list every quest."
            or "Green quests are complete. Shift-click a quest to link it.")
        foot:SetWidth(w)
        local used = flow:Relayout(0, w)
        foot:SetHeight(used + 22)
        list:Resize(w, math.floor((h - used - 32) / 20))
        list:Assign(quests, "Your quest log is empty.")
    end
end)

PM.On("QUEST_LOG_UPDATE", function()
    if PM.db and PM.db.page == "quests" then PM.Dirty() end
end)
