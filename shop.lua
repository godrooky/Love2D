local Shop = {}

-- Simple stackable upgrades. Effects aggregate additively or multiplicatively as noted
local catalog = {
    { id = "coffee", name = "Coffee", desc = "+20% sleep regen", baseCost = 25,  costScale = 1.35, effect = { energyRegenMult = 0.2 } },
    { id = "clothes", name = "Clothes", desc = "+5 happiness", baseCost = 50,  costScale = 1.4, effect = { happinessFlat = 5 } },
    { id = "laptop", name = "Laptop", desc = "+10% income", baseCost = 150, costScale = 1.6, effect = { incomeMult = 0.10 } },
    { id = "car", name = "Car", desc = "Cosmetic", baseCost = 1000, costScale = 2.0, effect = { cosmetic = true } },
}

local idToItem = {}
for _, it in ipairs(catalog) do idToItem[it.id] = it end

local bought = {}

function Shop.init(boughtSave)
    bought = {}
    for _, it in ipairs(catalog) do bought[it.id] = 0 end
    if boughtSave then
        for k, v in pairs(boughtSave) do bought[k] = v or 0 end
    end
    if bought["coffee"] == 0 then bought["coffee"] = 1 end -- default from schema
end

function Shop.reset()
    Shop.init({ coffee = 1 })
end

local function getCost(id)
    local it = idToItem[id]
    if not it then return 0 end
    local level = bought[id] or 0
    return math.floor(it.baseCost * (it.costScale ^ level))
end

function Shop.tryBuy(player, id)
    local it = idToItem[id]
    if not it then return false, "invalid" end
    local cost = getCost(id)
    if player.money < cost then return false, "no_money" end
    player.money = player.money - cost
    bought[id] = (bought[id] or 0) + 1

    if it.effect.happinessFlat then
        player.happiness = math.min(100, player.happiness + it.effect.happinessFlat)
    end

    return true, "bought"
end

function Shop.getIncomeMultiplier()
    local mult = 0.0
    local lvl = bought["laptop"] or 0
    local it = idToItem["laptop"]
    if lvl > 0 and it then mult = mult + (it.effect.incomeMult * lvl) end
    return mult
end

function Shop.getEnergyRegenMultiplier()
    local mult = 1.0
    local lvl = bought["coffee"] or 0
    local it = idToItem["coffee"]
    if lvl > 0 and it then mult = mult * (1.0 + it.effect.energyRegenMult * lvl) end
    return mult
end

function Shop.toSave()
    return bought
end

function Shop.getCatalog()
    -- Return shallow copy enriched with dynamic cost/level
    local list = {}
    for _, it in ipairs(catalog) do
        table.insert(list, {
            id = it.id, name = it.name, desc = it.desc,
            cost = getCost(it.id), level = bought[it.id] or 0
        })
    end
    return list
end

return Shop
