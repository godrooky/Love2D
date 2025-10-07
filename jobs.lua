local Jobs = {}

local jobList = {
    { id = "intern",      name = "Intern",       incomePerSec = 1,    description = "Learn the ropes.",     req = function(player) return true end },
    { id = "courier",     name = "Courier",      incomePerSec = 3,    description = "Deliver packages.",  req = function(player) return player.money >= 100 end },
    { id = "agent",       name = "Agent",        incomePerSec = 8,    description = "Sales agent.",      req = function(player) return player.money >= 500 and player.happiness >= 60 end },
    { id = "jr_manager",  name = "Jr Manager",   incomePerSec = 20,   description = "Lead small teams.",  req = function(player) return player.money >= 2500 and player.happiness >= 65 end },
    { id = "manager",     name = "Manager",      incomePerSec = 60,   description = "Run operations.",    req = function(player) return player.money >= 12000 and player.happiness >= 70 end },
    { id = "ceo",         name = "CEO",          incomePerSec = 200,  description = "Head the company.",  req = function(player) return player.money >= 50000 and player.happiness >= 75 end },
}

local idToJob = {}
for _, j in ipairs(jobList) do idToJob[j.id] = j end

local unlocked = {}

function Jobs.init(unlockedSave)
    unlocked = {}
    for _, j in ipairs(jobList) do unlocked[j.id] = false end
    if unlockedSave then
        for k, v in pairs(unlockedSave) do
            unlocked[k] = v and true or false
        end
    end
    unlocked["intern"] = true
end

function Jobs.reset()
    Jobs.init({ intern = true })
end

function Jobs.getIncomePerSec(jobId)
    local job = idToJob[jobId or "intern"] or idToJob["intern"]
    return job.incomePerSec
end

function Jobs.tryUnlockOrSwitch(player, targetJobId)
    local target = idToJob[targetJobId]
    if not target then return false, "invalid" end
    if unlocked[targetJobId] then
        player.currentJobId = targetJobId
        return true, "switched"
    end
    if target.req and target.req(player) then
        unlocked[targetJobId] = true
        player.currentJobId = targetJobId
        return true, "unlocked"
    else
        return false, "requirements_not_met"
    end
end

function Jobs.toSave()
    return unlocked
end

function Jobs.getAll()
    return jobList
end

return Jobs
