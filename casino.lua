local Casino = {}

local cooldown = 5.0
local nextTime = 0.0
local lastOutcome = nil
local lastBet = 0

function Casino.getMaxBet(player, gm)
    local base = math.floor(math.max(10, player.money * 0.25))
    local relaxMult = gm:getRelaxModifiers().casinoMaxBet
    return math.max(10, math.floor(base * relaxMult))
end

function Casino.canBet(now)
    return now >= nextTime
end

function Casino.bet(gm, amount)
    local player = gm.player
    local now = gm.now
    if not Casino.canBet(now) then return false, "cooldown" end
    amount = math.floor(math.max(1, math.min(amount, player.money)))
    local cap = Casino.getMaxBet(player, gm)
    if amount > cap then amount = cap end
    if amount <= 0 then return false, "no_money" end

    player.money = player.money - amount

    -- 50% chance double
    local r = gm.rng:random()
    if r < 0.5 then
        -- lose
        lastOutcome = "lose"
        lastBet = amount
    else
        -- win double
        local win = amount * 2
        player.money = player.money + win
        gm.playStatistics.totalEarnings = (gm.playStatistics.totalEarnings or 0) + win
        lastOutcome = "win"
        lastBet = amount
    end

    nextTime = now + cooldown

    -- notify quests
    if lastOutcome == "win" then
        require("quests").recordAction("casino_win")
    end

    return true, lastOutcome, lastBet
end

function Casino.timeRemaining(now)
    return math.max(0, nextTime - now)
end

return Casino
