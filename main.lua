local GameManager = require("game_manager")

local gm = GameManager
local accumulator = 0.0
local fixed = gm.CONFIG.FIXED_TIMESTEP

function love.load()
    love.window.setTitle("Idle Guy - MVP")
    love.graphics.setBackgroundColor(0.09, 0.1, 0.12)

    if love.window.setMode then
        local w, h = 480, 800 -- mobile-friendly portrait default
        local success = love.window.setMode(w, h, {resizable=true, minwidth=360, minheight=640, highdpi=true})
    end

    gm:init()
end

function love.update(dt)
    -- Clamp dt to avoid spiral of death if app is suspended
    if dt > 0.25 then dt = 0.25 end

    accumulator = accumulator + dt
    while accumulator >= fixed do
        gm:updateFixed(fixed)
        accumulator = accumulator - fixed
    end

    gm:updateUnscaled(dt)
end

function love.draw()
    gm.ui:draw()
end

-- Touch-friendly input routing
function love.touchpressed(id, x, y, pressure)
    gm.ui:touchPressed(id, x, y)
end
function love.touchmoved(id, x, y, dx, dy, pressure)
    gm.ui:touchMoved(id, x, y)
end
function love.touchreleased(id, x, y, pressure)
    gm.ui:touchReleased(id, x, y)
end

-- Mouse fallback for desktop testing
function love.mousepressed(x, y, button, istouch, presses)
    if istouch then return end
    gm.ui:mousePressed(x, y, button)
end
function love.mousereleased(x, y, button, istouch, presses)
    if istouch then return end
    gm.ui:mouseReleased(x, y, button)
end

-- Keyboard shortcuts for quick testing
function love.keypressed(key)
    if key == "escape" then love.event.quit() end
    if key == "r" then gm:toggleRelaxMode() end
    if key == "p" then gm:tryPrestige() end
end
