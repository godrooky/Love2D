local Game = require("game")
local UI = require("ui")
local Save = require("save")

local game
local ui

local autosaveTimerSeconds = 0
local AUTOSAVE_INTERVAL_SECONDS = 10

local function saveGame()
  if not game then return end
  local data = game:toSaveData()
  Save.save(data)
  -- Update last timestamp to now so offline delta is correct next time
  game:onFocusLostOrSave()
end

function love.load()
  love.window.setTitle("Idle Guy")
  love.graphics.setDefaultFilter("nearest", "nearest", 1)

  game = Game.new()
  local saved = Save.load()
  game:initFromSave(saved)

  ui = UI.new()
  ui:resize(love.graphics.getWidth(), love.graphics.getHeight())
end

function love.update(dt)
  game:update(dt)

  autosaveTimerSeconds = autosaveTimerSeconds + dt
  if autosaveTimerSeconds >= AUTOSAVE_INTERVAL_SECONDS then
    autosaveTimerSeconds = autosaveTimerSeconds - AUTOSAVE_INTERVAL_SECONDS
    saveGame()
  end
end

function love.draw()
  -- Background
  love.graphics.clear(0.08, 0.09, 0.12, 1)

  local stats = game:getStats()
  ui:draw(stats)
end

-- Pointer helpers (mouse + touch) so it works on desktop and Android
local activeTouches = {}

local function touchToPixels(x, y)
  -- LOVE touch coordinates are normalized [0,1] on most platforms.
  -- Convert to pixel coordinates if they look normalized; otherwise pass through.
  local w, h = love.graphics.getWidth(), love.graphics.getHeight()
  if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
    return x * w, y * h
  end
  return x, y
end

local function onPointerPressed(x, y, id)
  ui:pointerPressed(x, y, id)
end

local function onPointerReleased(x, y, id)
  if ui:pointerReleased(x, y, id) then
    -- Upgrade button clicked/tapped
    local upgraded = game:tryPurchaseUpgrade()
    if upgraded then
      -- Optionally save immediately after an upgrade for safety
      saveGame()
    end
  end
end

function love.mousepressed(x, y, button)
  if button == 1 then
    onPointerPressed(x, y, "mouse")
  end
end

function love.mousereleased(x, y, button)
  if button == 1 then
    onPointerReleased(x, y, "mouse")
  end
end

function love.touchpressed(id, x, y, dx, dy, pressure)
  local px, py = touchToPixels(x, y)
  activeTouches[id] = true
  onPointerPressed(px, py, id)
end

function love.touchreleased(id, x, y, dx, dy, pressure)
  local px, py = touchToPixels(x, y)
  if activeTouches[id] then
    activeTouches[id] = nil
    onPointerReleased(px, py, id)
  end
end

function love.resize(w, h)
  if ui then ui:resize(w, h) end
end

function love.focus(focused)
  if not focused then
    saveGame()
  end
end

function love.keypressed(key)
  if key == "escape" or key == "back" then
    saveGame()
    love.event.quit()
  end
end

function love.quit()
  saveGame()
end
