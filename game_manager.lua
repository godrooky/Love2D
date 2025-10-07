local GameManager = {}

-- Central configuration and constants for easy tuning
GameManager.CONFIG = {
    SCHEMA_VERSION = "1.0",

    -- Timing
    FIXED_TIMESTEP = 1/60, -- seconds
    AUTO_SAVE_INTERVAL = 10.0, -- seconds
    BATCH_TOAST_INTERVAL = 5.0, -- seconds
    PASSIVE_INCOME_TICK = 0.25, -- seconds granularity for passive accrual

    -- Balancing & constants
    OFFLINE_CAP_HOURS = 12,
    MANAGER_COOLDOWN_SCALING = 0.1,
    RELAX_ENERGY_MULTIPLIER = 0.5,
    PRESTIGE_INCOME_PER_POINT = 0.05,
    RELAX_CASINO_MAX_BET_MULTIPLIER = 0.25,
    RELAX_MANAGER_EFFICIENCY_MULTIPLIER = 0.9,
    RELAX_OFFLINE_BOOST = 1.1,

    -- Player base rates
    BASE_ENERGY_REGEN_PER_SEC = 6.0, -- energy per second while sleeping (before items)
    BASE_WORK_ENERGY_COST = 12.0, -- energy cost per manual work
    BASE_MANUAL_WORK_REWARD_MULT = 0.8, -- fraction of job income/sec paid instantly on work

    -- Visual/UI
    SAFE_AREA_PX = 16,
}

-- Forward requires (lazy to avoid require cycles)
local SaveSystem
local Player
local Jobs
local Shop
local Casino
local Managers
local Quests
local UIManager

function GameManager:init()
    SaveSystem = require("save_system")
    Player     = require("player")
    Jobs       = require("jobs")
    Shop       = require("shop")
    Casino     = require("casino")
    Managers   = require("managers")
    Quests     = require("quests")
    UIManager  = require("ui_manager")

    self.rng = love.math.newRandomGenerator(os.time())

    -- Load save or defaults
    local data, offlineSeconds, usedBackup = SaveSystem.load(self.CONFIG.SCHEMA_VERSION)

    -- Initialize subsystems from save
    self.player = Player.fromSave(data.player)
    Jobs.init(data.jobsUnlocked)
    Shop.init(data.shopBought)
    Managers.init(data.managers, self)
    Quests.init(data.quests)

    -- Track statistics separately
    self.playStatistics = data.playStatistics or { totalWorkActions = 0, totalEarnings = 0 }

    -- Game time trackers
    self.now = 0.0
    self.accumPassive = 0.0
    self.timeSinceAutosave = 0.0

    -- UI
    self.ui = UIManager.new(self)

    -- Offline earnings calculation (capped and boosted by relax mode)
    local cappedSeconds = math.min(offlineSeconds or 0, (self.CONFIG.OFFLINE_CAP_HOURS or 12) * 3600)
    local offlineEarnings = 0
    if cappedSeconds > 0 then
        local incomePerSec = self:computePassiveIncomePerSecond()
        local relaxBoost = self.player.relaxMode and (self.CONFIG.RELAX_OFFLINE_BOOST or 1.0) or 1.0
        offlineEarnings = math.floor(incomePerSec * cappedSeconds * relaxBoost)
        self.player.money = self.player.money + offlineEarnings
    end

    -- Save restore time is now
    SaveSystem.noteLoadComplete()

    -- Show popup about offline earnings
    if (offlineSeconds or 0) > 0 then
        self.ui:showOfflinePopup({
            seconds = offlineSeconds,
            cappedSeconds = cappedSeconds,
            earnings = offlineEarnings,
            usedBackup = usedBackup,
        })
    end
end

function GameManager:getPrestigeBonus()
    return (self.player.prestigePoints or 0) * (self.CONFIG.PRESTIGE_INCOME_PER_POINT or 0.05)
end

function GameManager:getShopIncomeMultiplier()
    return Shop.getIncomeMultiplier()
end

function GameManager:getManagerIncomeModifier()
    -- Managers may provide multiplicative income modifiers; default 1.0 if none
    return Managers.getIncomeModifier()
end

function GameManager:getRelaxModifiers()
    return {
        energyDrain = self.player.relaxMode and (self.CONFIG.RELAX_ENERGY_MULTIPLIER or 1.0) or 1.0,
        casinoMaxBet = self.player.relaxMode and (self.CONFIG.RELAX_CASINO_MAX_BET_MULTIPLIER or 1.0) or 1.0,
        managerEfficiency = self.player.relaxMode and (self.CONFIG.RELAX_MANAGER_EFFICIENCY_MULTIPLIER or 1.0) or 1.0,
        offlineBoost = self.player.relaxMode and (self.CONFIG.RELAX_OFFLINE_BOOST or 1.0) or 1.0,
    }
end

function GameManager:computePassiveIncomePerSecond()
    local jobIncome = Jobs.getIncomePerSec(self.player.currentJobId)
    local shopMult = self:getShopIncomeMultiplier() -- additive inside 1 + x
    local prestigeBonus = self:getPrestigeBonus()   -- additive inside 1 + x
    local managerMod = self:getManagerIncomeModifier() -- multiplicative

    local total = jobIncome * (1 + shopMult + prestigeBonus) * managerMod
    return total
end

function GameManager:performManualWork()
    -- Manual work: instant money, drains energy, 1s cooldown, blocked at 0 energy
    if not self.player:canWork(self.now, 1.0) then
        return false, "cooldown_or_no_energy"
    end

    local energyMultiplier = self:getRelaxModifiers().energyDrain
    local energyCost = (self.CONFIG.BASE_WORK_ENERGY_COST or 10) * energyMultiplier

    if self.player.energy <= 0 then
        return false, "no_energy"
    end

    -- Reward proportional to job income/sec
    local baseIncomePerSec = Jobs.getIncomePerSec(self.player.currentJobId)
    local reward = baseIncomePerSec * (self.CONFIG.BASE_MANUAL_WORK_REWARD_MULT or 0.8)

    -- Apply shop & prestige & manager modifiers to reward as well
    local rewardFinal = reward * (1 + self:getShopIncomeMultiplier() + self:getPrestigeBonus()) * self:getManagerIncomeModifier()
    rewardFinal = math.floor(rewardFinal)

    self.player:applyManualWork(self.now, energyCost, rewardFinal)
    self.playStatistics.totalWorkActions = (self.playStatistics.totalWorkActions or 0) + 1
    self.playStatistics.totalEarnings = (self.playStatistics.totalEarnings or 0) + rewardFinal

    -- Hooks for haptics/audio (disabled to avoid external deps)
    -- if love.system and love.system.vibrate then love.system.vibrate(0.01) end
    -- love.audio.play(self.sfxClick)

    -- Notify quests
    Quests.recordAction("work")

    -- UI feedback
    self.ui:spawnCoinPopup(rewardFinal)

    return true, rewardFinal
end

function GameManager:toggleRelaxMode()
    self.player.relaxMode = not self.player.relaxMode
    self.ui:toast(self.player.relaxMode and "Relax Mode ON" or "Relax Mode OFF")
end

function GameManager:tryPrestige()
    local can, reason, pendingPoints = self:canPrestige()
    if not can then
        self.ui:toast(reason or "Cannot prestige yet")
        return false
    end

    self.ui:confirm("Retire & Rebirth? Gain " .. tostring(pendingPoints) .. " pts.", function(confirmed)
        if confirmed then
            -- Apply prestige: reset progression, keep prestige points
            self.player.prestigePoints = (self.player.prestigePoints or 0) + pendingPoints
            local keepRelax = self.player.relaxMode

            -- Reset state while preserving prestige & relax
            local defaults = SaveSystem.defaultSchema().player
            self.player.money = 0
            self.player.energy = defaults.energy
            self.player.happiness = defaults.happiness
            self.player.age = defaults.age
            self.player.currentJobId = "intern"
            self.player.relaxMode = keepRelax

            Jobs.reset()
            Shop.reset()
            Managers.reset()
            Quests.reset()

            self.ui:toast("Reborn! Prestige +" .. tostring(pendingPoints))
        end
    end)

    return true
end

function GameManager:canPrestige()
    local isCEO = (self.player.currentJobId == "ceo")
    local money = self.player.money or 0
    local enoughMoney = money >= 50000
    local pendingPoints = math.floor(money / 10000)
    if pendingPoints < 1 and not isCEO and not enoughMoney then
        return false, "Reach CEO or $50k to prestige", 0
    end
    if pendingPoints < 1 then pendingPoints = 1 end
    return true, nil, pendingPoints
end

function GameManager:updateFixed(dt)
    self.now = self.now + dt

    -- Passive income accrual with smaller tick to reduce FP rounding
    self.accumPassive = self.accumPassive + dt
    local tick = self.CONFIG.PASSIVE_INCOME_TICK
    while self.accumPassive >= tick do
        self.accumPassive = self.accumPassive - tick
        local incomePerSec = self:computePassiveIncomePerSecond()
        local gain = incomePerSec * tick
        self.player.money = self.player.money + gain
        self.playStatistics.totalEarnings = (self.playStatistics.totalEarnings or 0) + gain
    end

    -- Update sleep/energy
    local baseRegen = self.CONFIG.BASE_ENERGY_REGEN_PER_SEC
    local regenMult = Shop.getEnergyRegenMultiplier()
    self.player:updateFixed(dt, baseRegen * regenMult)

    -- Update managers (automation & batched toasts)
    Managers.update(dt, self)

    -- Update quests (daily rewards timer)
    Quests.update(dt)

    -- Age progression (very slow for MVP)
    self.player.age = self.player.age + (dt / (60 * 60 * 24 * 365)) -- seconds -> years
end

function GameManager:updateUnscaled(dt)
    -- Autosave timer runs in unscaled time
    self.timeSinceAutosave = self.timeSinceAutosave + dt
    if self.timeSinceAutosave >= self.CONFIG.AUTO_SAVE_INTERVAL then
        self.timeSinceAutosave = 0
        SaveSystem.save(self:serialize())
    end

    self.ui:update(dt)
end

function GameManager:serialize()
    return {
        version = self.CONFIG.SCHEMA_VERSION,
        player = self.player:toSave(),
        jobsUnlocked = Jobs.toSave(),
        shopBought = Shop.toSave(),
        managers = Managers.toSave(),
        quests = Quests.toSave(),
        lastSaveTime = love.timer.getTime(),
        playStatistics = self.playStatistics,
    }
end

return GameManager
