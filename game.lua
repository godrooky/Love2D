local Game = {}

local function clamp(value, minValue, maxValue)
  if value < minValue then return minValue end
  if value > maxValue then return maxValue end
  return value
end

function Game.new()
  local self = {}

  -- Tunable parameters for the idle loop and upgrades
  local baseMoneyPerSecond = 1.0
  local moneyPerUpgrade = 1.0
  local baseUpgradeCost = 10.0
  local costMultiplierPerUpgrade = 1.15

  -- Dynamic state
  local currentMoney = 0.0
  local upgradesPurchased = 0
  local lastRealWorldTimestamp = os.time()

  local function calculateMoneyPerSecond()
    return baseMoneyPerSecond + (upgradesPurchased * moneyPerUpgrade)
  end

  local function calculateNextUpgradeCost()
    -- Floor to keep costs as clean integers
    return math.floor(baseUpgradeCost * (costMultiplierPerUpgrade ^ upgradesPurchased))
  end

  function self:initFromSave(saved)
    if saved then
      currentMoney = tonumber(saved.money) or 0.0
      upgradesPurchased = tonumber(saved.upgrades) or 0
      lastRealWorldTimestamp = tonumber(saved.lastTimestamp) or os.time()

      local now = os.time()
      local elapsedSeconds = math.max(now - lastRealWorldTimestamp, 0)
      if elapsedSeconds > 0 then
        local offlineEarnings = elapsedSeconds * calculateMoneyPerSecond()
        currentMoney = currentMoney + offlineEarnings
      end
      lastRealWorldTimestamp = now
    else
      currentMoney = 0.0
      upgradesPurchased = 0
      lastRealWorldTimestamp = os.time()
    end
  end

  function self:update(dt)
    if dt <= 0 then return end
    currentMoney = currentMoney + calculateMoneyPerSecond() * dt
  end

  function self:tryPurchaseUpgrade()
    local cost = calculateNextUpgradeCost()
    if currentMoney >= cost then
      currentMoney = currentMoney - cost
      upgradesPurchased = upgradesPurchased + 1
      return true
    end
    return false
  end

  function self:getStats()
    return {
      money = currentMoney,
      moneyPerSecond = calculateMoneyPerSecond(),
      upgrades = upgradesPurchased,
      nextUpgradeCost = calculateNextUpgradeCost(),
    }
  end

  function self:toSaveData()
    return {
      money = currentMoney,
      upgrades = upgradesPurchased,
      lastTimestamp = os.time(),
    }
  end

  function self:onFocusLostOrSave()
    lastRealWorldTimestamp = os.time()
  end

  return self
end

return Game
