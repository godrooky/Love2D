local UIManager = {}
UIManager.__index = UIManager

local function newButton(x,y,w,h,label, onTap)
    return {x=x,y=y,w=w,h=h,label=label,onTap=onTap,down=false,scale=1.0}
end

local function ptInRect(px,py,b)
    return px>=b.x and px<=b.x+b.w and py>=b.y and py<=b.y+b.h
end

function UIManager.new(gm)
    local self = setmetatable({}, UIManager)
    self.gm = gm
    self.toasts = {}
    self.toastTimer = 0
    self.offlinePopup = nil

    self.safe = 16
    self.buttons = {}
    self.panels = { current = "home" } -- home, shop, jobs, casino, managers

    self:rebuildLayout()
    return self
end

function UIManager:rebuildLayout()
    local w,h = love.graphics.getWidth(), love.graphics.getHeight()
    local safe = self.gm.CONFIG.SAFE_AREA_PX or 16
    self.safe = safe

    local btnH = math.max(48, h * 0.08)
    local btnW = (w - safe*2 - safe*2) / 3
    local y1 = h - safe - btnH*2 - safe
    local y2 = h - safe - btnH

    local function add(btn)
        table.insert(self.buttons, btn)
    end

    self.buttons = {}

    -- Bottom action row 1
    add(newButton(safe, y1, btnW, btnH, "WORK", function()
        local ok = self.gm:performManualWork()
        if not ok then self:toast("Tired or cooldown") end
    end))
    add(newButton(safe+btnW+safe, y1, btnW, btnH, "SLEEP", function()
        if self.gm.player.isSleeping then
            self.gm.player:stopSleep()
        else
            self.gm.player:startSleep()
        end
    end))
    add(newButton(safe+ (btnW+safe)*2, y1, btnW, btnH, "UPGRADE", function()
        self.panels.current = "shop"
    end))

    -- Bottom action row 2
    add(newButton(safe, y2, btnW, btnH, "CASINO", function() self.panels.current = "casino" end))
    add(newButton(safe+btnW+safe, y2, btnW, btnH, "JOBS", function() self.panels.current = "jobs" end))
    add(newButton(safe+ (btnW+safe)*2, y2, btnW, btnH, "MANAGERS", function() self.panels.current = "managers" end))

    -- HUD areas
    self.hud = { x = safe, y = safe, w = w - safe*2, h = 100 }
end

function UIManager:toast(msg)
    table.insert(self.toasts, {msg=msg, time=2.5})
end

function UIManager:spawnCoinPopup(amount)
    self:toast("+$" .. tostring(amount))
end

function UIManager:showOfflinePopup(data)
    self.offlinePopup = data
end

function UIManager:update(dt)
    for i=#self.toasts,1,-1 do
        local t = self.toasts[i]
        t.time = t.time - dt
        if t.time <= 0 then table.remove(self.toasts, i) end
    end
end

local function drawBar(x,y,w,h, pct, colBg, colFg)
    love.graphics.setColor(colBg)
    love.graphics.rectangle("fill", x,y,w,h, 6,6)
    love.graphics.setColor(colFg)
    love.graphics.rectangle("fill", x,y,w*pct,h, 6,6)
    love.graphics.setColor(1,1,1)
end

function UIManager:drawHUD()
    local gm = self.gm
    local h = self.hud
    local x,y,w = h.x, h.y, h.w

    love.graphics.setColor(1,1,1)
    love.graphics.print(string.format("$%d", math.floor(gm.player.money)), x, y)

    -- Energy bar
    local ePct = (gm.player.energy or 0) / 100
    drawBar(x, y+20, w*0.5, 16, ePct, {0.2,0.2,0.25}, {0.2,0.8,0.3})
    love.graphics.print(string.format("Energy %d%%", math.floor(ePct*100)), x, y+40)

    local happy = math.floor(gm.player.happiness or 0)
    love.graphics.print("Happy "..happy.."/100", x + w*0.55, y+20)

    local job = require("jobs")
    local inc = gm:computePassiveIncomePerSecond()
    love.graphics.print("Job: "..(gm.player.currentJobId or "intern").."  $/s:"..math.floor(inc), x + w*0.55, y)

    if gm.player.relaxMode then
        love.graphics.setColor(0.8,0.9,1)
        love.graphics.print("RELAX", x + w - 60, y)
        love.graphics.setColor(1,1,1)
    end
end

function UIManager:drawCharacter()
    local w,h = love.graphics.getWidth(), love.graphics.getHeight()
    love.graphics.setColor(0.12,0.13,0.16)
    love.graphics.rectangle("fill", self.safe, self.hud.y + self.hud.h + 8, w - self.safe*2, h * 0.35, 8,8)
    love.graphics.setColor(0.9,0.9,0.95)
    love.graphics.circle("fill", w*0.5, self.hud.y + self.hud.h + 8 + (h*0.35)/2, 32)
    love.graphics.setColor(1,1,1)
end

function UIManager:drawButtons()
    for _, b in ipairs(self.buttons) do
        local sx = b.down and 0.97 or 1.0
        local sy = sx
        love.graphics.push()
        love.graphics.translate(b.x + b.w/2, b.y + b.h/2)
        love.graphics.scale(sx, sy)
        love.graphics.translate(-(b.x + b.w/2), -(b.y + b.h/2))
        love.graphics.setColor(0.2,0.25,0.32)
        love.graphics.rectangle("fill", b.x, b.y, b.w, b.h, 10,10)
        love.graphics.setColor(1,1,1)
        love.graphics.printf(b.label, b.x, b.y + b.h/2-6, b.w, "center")
        love.graphics.pop()
    end
end

local function drawPanelBox(title)
    local w,h = love.graphics.getWidth(), love.graphics.getHeight()
    local x = 16
    local y = h*0.45
    local pw = w-32
    local ph = h*0.45-16-16
    love.graphics.setColor(0.16,0.18,0.22)
    love.graphics.rectangle("fill", x,y,pw,ph, 8,8)
    love.graphics.setColor(1,1,1)
    love.graphics.print(title, x+8, y+8)
    return x,y,pw,ph
end

function UIManager:drawShop()
    local Shop = require("shop")
    local x,y,pw,ph = drawPanelBox("Shop")
    local list = Shop.getCatalog()
    local colW = (pw-16)/2
    local rowH = 44
    local sx, sy = x+8, y+32
    for i, it in ipairs(list) do
        local cx = sx + ((i-1)%2)*colW
        local cy = sy + math.floor((i-1)/2)*rowH
        love.graphics.print(it.name .. " ($"..it.cost..") Lv"..it.level, cx, cy)
    end
end

function UIManager:drawJobs()
    local Jobs = require("jobs")
    local x,y,pw,ph = drawPanelBox("Jobs")
    local list = Jobs.getAll()
    local sy = y+32
    for i, j in ipairs(list) do
        love.graphics.print(j.name .. "  $/s:"..j.incomePerSec, x+8, sy + (i-1)*20)
    end
end

function UIManager:drawCasino()
    local Casino = require("casino")
    local gm = self.gm
    local x,y,pw,ph = drawPanelBox("Casino")
    local cap = Casino.getMaxBet(gm.player, gm)
    local tr = Casino.timeRemaining(gm.now)
    love.graphics.print("Max Bet: $"..cap, x+8, y+32)
    love.graphics.print("Cooldown: "..string.format("%.1fs", tr), x+8, y+52)
end

function UIManager:drawManagers()
    local Managers = require("managers")
    local x,y,pw,ph = drawPanelBox("Managers")
    local defs = Managers.getDefs()
    local sy = y+32
    for i, d in ipairs(defs) do
        love.graphics.print(d.name .. " ($"..d.baseCost..")", x+8, sy + (i-1)*20)
    end
end

function UIManager:drawToasts()
    local y = love.graphics.getHeight()*0.45 - 24
    for i,t in ipairs(self.toasts) do
        love.graphics.setColor(0,0,0,0.5)
        love.graphics.rectangle("fill", 16, y - i*26, 300, 22, 6,6)
        love.graphics.setColor(1,1,1)
        love.graphics.print(t.msg, 24, y - i*26 + 4)
    end
    love.graphics.setColor(1,1,1)
end

function UIManager:drawOfflinePopup()
    if not self.offlinePopup then return end
    local p = self.offlinePopup
    local w,h = love.graphics.getWidth(), love.graphics.getHeight()
    love.graphics.setColor(0,0,0,0.65)
    love.graphics.rectangle("fill", 0,0,w,h)
    love.graphics.setColor(1,1,1)
    love.graphics.printf("Welcome back! Earned $"..tostring(p.earnings).." while away.", 0, h*0.4, w, "center")
end

function UIManager:draw()
    self:drawHUD()
    self:drawCharacter()

    local p = self.panels.current
    if p == "shop" then self:drawShop()
    elseif p == "jobs" then self:drawJobs()
    elseif p == "casino" then self:drawCasino()
    elseif p == "managers" then self:drawManagers() end

    self:drawButtons()
    self:drawToasts()
    self:drawOfflinePopup()
end

-- Input
function UIManager:_onPointerDown(x,y)
    for _, b in ipairs(self.buttons) do
        if ptInRect(x,y,b) then b.down = true end
    end
end

function UIManager:_onPointerUp(x,y)
    for _, b in ipairs(self.buttons) do
        local wasDown = b.down
        b.down = false
        if wasDown and ptInRect(x,y,b) and b.onTap then b.onTap() end
    end
end

function UIManager:touchPressed(id,x,y)
    self:_onPointerDown(x,y)
end
function UIManager:touchMoved(id,x,y)
end
function UIManager:touchReleased(id,x,y)
    self:_onPointerUp(x,y)
end

function UIManager:mousePressed(x,y,button)
    if button ~= 1 then return end
    self:_onPointerDown(x,y)
end
function UIManager:mouseReleased(x,y,button)
    if button ~= 1 then return end
    self:_onPointerUp(x,y)
end

return UIManager
