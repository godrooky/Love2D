local Managers = {}

local managerDefs = {
    { id = "barista", name = "Barista", description = "Auto-work every few seconds.", baseCost = 500, baseCooldown = 3.0, effectType = "work", efficiency = 1.0 },
    { id = "nanny", name = "Nanny", description = "Auto-sleep below energy threshold.", baseCost = 400, baseCooldown = 5.0, effectType = "sleep", efficiency = 1.0 },
    { id = "bookkeeper", name = "Bookkeeper", description = "Auto-buy cheap shop items.", baseCost = 800, baseCooldown = 7.0, effectType = "shop", efficiency = 1.0 },
    { id = "agent", name = "Agent", description = "Auto-apply for job promotions.", baseCost = 1200, baseCooldown = 10.0, effectType = "job", efficiency = 1.0 },
}

local idToDef = {}
for _, d in ipairs(managerDefs) do idToDef[d.id] = d end

local state = {}
local batchedToasts = {}
local batchTimer = 0

local function currentCooldown(mgr, gm)
    local base = idToDef[mgr.id].baseCooldown
    local level = mgr.level or 0
    local scale = gm.CONFIG.MANAGER_COOLDOWN_SCALING or 0.1
    local cd = base * (1 - (level * scale))
    if gm.player.relaxMode then
        -- Relax mode reduces efficiency a bit; keep cd unchanged but reduce effect elsewhere
    end
    return math.max(0.5, cd)
end

function Managers.init(saved, gm)
    state = {}
    for _, d in ipairs(managerDefs) do
        state[d.id] = {
            id = d.id,
            unlocked = saved and saved[d.id] and saved[d.id].unlocked or false,
            level = saved and saved[d.id] and saved[d.id].level or 0,
            timer = saved and saved[d.id] and saved[d.id].timer or 0,
            lastActionTime = saved and saved[d.id] and saved[d.id].lastActionTime or 0,
        }
    end
    batchedToasts = {}
    batchTimer = 0
end

function Managers.reset()
    Managers.init(nil)
end

function Managers.getIncomeModifier()
    -- MVP: income modifier set to 1.0; future manager effects could boost
    return 1.0
end

local function addToast(msg)
    table.insert(batchedToasts, msg)
end

local function applyEfficiency(baseEffect, gm)
    local bonus = 1 + gm:getPrestigeBonus()
    local relaxMult = gm:getRelaxModifiers().managerEfficiency
    return baseEffect * bonus * relaxMult
end

local function tryWork(gm)
    local ok, reward = gm:performManualWork()
    if ok then addToast("Barista auto-worked +$" .. tostring(reward)) end
end

local function trySleep(gm)
    if gm.player.energy <= 30 and not gm.player.isSleeping then
        gm.player:startSleep()
        addToast("Nanny started sleep")
    end
end

local function tryShop(gm)
    local Shop = require("shop")
    local list = Shop.getCatalog()
    table.sort(list, function(a,b) return a.cost < b.cost end)
    for _, it in ipairs(list) do
        if it.cost <= 50 and gm.player.money >= it.cost then
            local ok = Shop.tryBuy(gm.player, it.id)
            if ok then addToast("Bookkeeper bought " .. it.name) end
            break
        end
    end
end

local function tryJob(gm)
    local Jobs = require("jobs")
    local all = Jobs.getAll()
    local currentIncome = Jobs.getIncomePerSec(gm.player.currentJobId)
    for _, j in ipairs(all) do
        if j.incomePerSec > currentIncome then
            local ok, res = Jobs.tryUnlockOrSwitch(gm.player, j.id)
            if ok then
                addToast("Agent promoted to " .. j.name)
                break
            end
        end
    end
end

function Managers.update(dt, gm)
    batchTimer = batchTimer + dt

    for _, mgr in pairs(state) do
        if mgr.unlocked and (mgr.level or 0) > 0 then
            mgr.timer = mgr.timer + dt
            local cd = currentCooldown(mgr, gm)
            if mgr.timer >= cd then
                mgr.timer = mgr.timer - cd
                local eff = applyEfficiency(1.0, gm)
                local def = idToDef[mgr.id]
                if def.effectType == "work" then
                    tryWork(gm)
                elseif def.effectType == "sleep" then
                    trySleep(gm)
                elseif def.effectType == "shop" then
                    tryShop(gm)
                elseif def.effectType == "job" then
                    tryJob(gm)
                end
                mgr.lastActionTime = gm.now
            end
        end
    end

    if batchTimer >= (gm.CONFIG.BATCH_TOAST_INTERVAL or 5.0) then
        batchTimer = 0
        if #batchedToasts > 0 then
            gm.ui:toast(table.concat(batchedToasts, "\n"))
            batchedToasts = {}
        end
    end
end

function Managers.toSave()
    local out = {}
    for id, m in pairs(state) do
        out[id] = { unlocked = m.unlocked, level = m.level, timer = m.timer, lastActionTime = m.lastActionTime }
    end
    return out
end

function Managers.getDefs()
    return managerDefs
end

function Managers.tryHire(gm, id)
    local def = idToDef[id]
    local m = state[id]
    if not def or not m then return false, "invalid" end
    if m.unlocked then return false, "already" end
    local cost = def.baseCost
    if gm.player.money < cost then return false, "no_money" end
    gm.player.money = gm.player.money - cost
    m.unlocked = true
    m.level = 1
    addToast("Hired " .. def.name)
    return true, "hired"
end

function Managers.tryLevelUp(gm, id)
    local def = idToDef[id]
    local m = state[id]
    if not def or not m then return false, "invalid" end
    if not m.unlocked then return false, "locked" end
    if m.level >= 5 then return false, "max" end
    local cost = math.floor(def.baseCost * (m.level + 1) * 1.2)
    if gm.player.money < cost then return false, "no_money" end
    gm.player.money = gm.player.money - cost
    m.level = m.level + 1
    addToast(def.name .. " level " .. tostring(m.level))
    return true, "leveled"
end

return Managers
