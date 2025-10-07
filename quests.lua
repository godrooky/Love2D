local Quests = {}

local active = {}
local completed = {}
local daily = { lastClaim = 0, streak = 0 }

local counters = {
    work = 0,
    sleep = 0,
    casino_win = 0,
}

local questDefs = {
    { id = "q_work", desc = "Work 10 times", key = "work", target = 10, reward = 50 },
    { id = "q_sleep", desc = "Sleep 3 times", key = "sleep", target = 3, reward = 30 },
    { id = "q_casino", desc = "Win 2 casino bets", key = "casino_win", target = 2, reward = 100 },
}

local function refreshActive()
    active = {}
    for _, q in ipairs(questDefs) do
        if not completed[q.id] then table.insert(active, q) end
        if #active >= 3 then break end
    end
end

function Quests.init(save)
    completed = {}
    active = {}
    if save then
        if save.completed then for _, id in ipairs(save.completed) do completed[id] = true end end
        daily = save.daily or { lastClaim = 0, streak = 0 }
    else
        daily = { lastClaim = 0, streak = 0 }
    end
    refreshActive()
end

function Quests.reset()
    completed = {}
    counters = { work = 0, sleep = 0, casino_win = 0 }
    daily = { lastClaim = 0, streak = 0 }
    refreshActive()
end

function Quests.update(dt)
    -- Daily rewards countdown handled by UI; keep data here
end

function Quests.recordAction(key)
    counters[key] = (counters[key] or 0) + 1
end

function Quests.tryCompleteAvailable(gm)
    local changed = false
    for _, q in ipairs(active) do
        if not completed[q.id] and (counters[q.key] or 0) >= q.target then
            completed[q.id] = true
            gm.player.money = gm.player.money + q.reward
            gm.ui:toast("Quest complete: " .. q.desc .. " +$" .. q.reward)
            changed = true
        end
    end
    if changed then refreshActive() end
end

function Quests.tryClaimDaily(gm)
    local now = os.time()
    local oneDay = 60*60*24
    if now - (daily.lastClaim or 0) >= oneDay then
        daily.streak = (daily.streak or 0) + 1
        if daily.streak > 7 then daily.streak = 1 end
        local reward = 20 * daily.streak
        gm.player.money = gm.player.money + reward
        daily.lastClaim = now
        gm.ui:toast("Daily reward: +$" .. reward)
        return true, reward
    else
        return false, 0
    end
end

function Quests.toSave()
    local completedList = {}
    for id, v in pairs(completed) do if v then table.insert(completedList, id) end end
    return {
        active = {}, -- re-derived
        completed = completedList,
        daily = daily,
    }
end

function Quests.getActive()
    return active
end

return Quests
