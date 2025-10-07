local Player = {}
Player.__index = Player

function Player.fromSave(p)
    local self = setmetatable({}, Player)
    self.money = p.money or 0
    self.energy = p.energy or 100
    self.happiness = p.happiness or 100
    self.age = p.age or 25
    self.currentJobId = p.currentJobId or "intern"
    self.prestigePoints = p.prestigePoints or 0
    self.relaxMode = p.relaxMode or false

    self.manualWorkCooldown = 1.0
    self.nextWorkTime = 0.0

    self.isSleeping = false

    return self
end

function Player:toSave()
    return {
        money = self.money,
        energy = self.energy,
        happiness = self.happiness,
        age = self.age,
        currentJobId = self.currentJobId,
        prestigePoints = self.prestigePoints,
        relaxMode = self.relaxMode,
    }
end

function Player:canWork(now, cooldownScale)
    cooldownScale = cooldownScale or 1.0
    if self.energy <= 0 then return false end
    return now >= (self.nextWorkTime or 0)
end

function Player:applyManualWork(now, energyCost, reward)
    self.nextWorkTime = now + self.manualWorkCooldown
    self.energy = math.max(0, self.energy - energyCost)
    self.money = self.money + reward
end

function Player:startSleep()
    self.isSleeping = true
end

function Player:stopSleep()
    self.isSleeping = false
end

function Player:updateFixed(dt, energyRegenPerSec)
    if self.isSleeping then
        self.energy = math.min(100, self.energy + energyRegenPerSec * dt)
        if self.energy >= 100 then
            self.isSleeping = false
        end
    end
end

return Player
