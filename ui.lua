local UI = {}

local function formatNumberShort(n)
  local absn = math.abs(n)
  if absn >= 1e12 then
    return string.format("%.2fT", n / 1e12)
  elseif absn >= 1e9 then
    return string.format("%.2fB", n / 1e9)
  elseif absn >= 1e6 then
    return string.format("%.2fM", n / 1e6)
  elseif absn >= 1e3 then
    return string.format("%.2fk", n / 1e3)
  else
    return string.format("%.0f", n)
  end
end

function UI.new()
  local self = {}

  local screenWidth = love.graphics.getWidth()
  local screenHeight = love.graphics.getHeight()

  local headerFont = love.graphics.newFont(36)
  local textFont = love.graphics.newFont(24)
  local buttonFont = love.graphics.newFont(28)

  local buttonRect = { x = 0, y = 0, w = 0, h = 0 }
  local buttonPressedIds = {}

  local function computeLayout()
    screenWidth = love.graphics.getWidth()
    screenHeight = love.graphics.getHeight()

    local buttonWidth = math.floor(screenWidth * 0.8)
    local buttonHeight = math.floor(math.max(64, screenHeight * 0.12))
    local buttonX = math.floor((screenWidth - buttonWidth) / 2)
    local buttonY = math.floor(screenHeight - buttonHeight - math.max(24, screenHeight * 0.08))

    buttonRect.x = buttonX
    buttonRect.y = buttonY
    buttonRect.w = buttonWidth
    buttonRect.h = buttonHeight
  end

  computeLayout()

  local function pointInRect(px, py, r)
    return px >= r.x and px <= (r.x + r.w) and py >= r.y and py <= (r.y + r.h)
  end

  function self:resize(w, h)
    computeLayout()
  end

  function self:pointerPressed(x, y, id)
    if pointInRect(x, y, buttonRect) then
      buttonPressedIds[id] = true
    end
  end

  function self:pointerReleased(x, y, id)
    local wasPressed = buttonPressedIds[id]
    buttonPressedIds[id] = nil
    if wasPressed and pointInRect(x, y, buttonRect) then
      return true -- click/tap recognized on the button
    end
    return false
  end

  function self:draw(stats)
    -- Header text: money and mps
    love.graphics.setColor(1, 1, 1, 1)

    love.graphics.setFont(headerFont)
    local moneyText = "Money: $" .. formatNumberShort(stats.money)
    love.graphics.printf(moneyText, 0, 24, screenWidth, "center")

    love.graphics.setFont(textFont)
    local mpsText = string.format("Income: $%.2f / sec", stats.moneyPerSecond)
    love.graphics.printf(mpsText, 0, 24 + 44, screenWidth, "center")

    local upgradesText = string.format("Upgrades: %d", stats.upgrades or 0)
    love.graphics.printf(upgradesText, 0, 24 + 44 + 30, screenWidth, "center")

    -- Upgrade button
    local canAfford = (stats.money or 0) >= (stats.nextUpgradeCost or math.huge)

    local isAnyPressed = false
    for _ in pairs(buttonPressedIds) do isAnyPressed = true break end

    if canAfford then
      if isAnyPressed then
        love.graphics.setColor(0.20, 0.75, 0.40, 1)
      else
        love.graphics.setColor(0.22, 0.80, 0.42, 1)
      end
    else
      if isAnyPressed then
        love.graphics.setColor(0.35, 0.35, 0.35, 1)
      else
        love.graphics.setColor(0.30, 0.30, 0.30, 1)
      end
    end

    love.graphics.rectangle("fill", buttonRect.x, buttonRect.y, buttonRect.w, buttonRect.h, 12, 12)

    -- Button border
    love.graphics.setColor(0, 0, 0, 0.25)
    love.graphics.setLineWidth(3)
    love.graphics.rectangle("line", buttonRect.x, buttonRect.y, buttonRect.w, buttonRect.h, 12, 12)

    -- Button label
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setFont(buttonFont)
    local label = string.format("Upgrade (+1/s) - $%s", formatNumberShort(stats.nextUpgradeCost or 0))
    love.graphics.printf(label, buttonRect.x + 12, buttonRect.y + buttonRect.h/2 - buttonFont:getHeight()/2, buttonRect.w - 24, "center")
  end

  return self
end

return UI
