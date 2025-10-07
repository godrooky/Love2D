local SaveSystem = {}

local SAVE_FILENAME = "save.json"
local SAVE_TMP = "save.tmp"
local SAVE_BAK = "save.bak"

local lastLoadWallClock = 0
local autosaveCooldown = 0

local function deepMerge(a, b)
    for k, v in pairs(b) do
        if type(v) == "table" then
            if type(a[k]) ~= "table" then a[k] = {} end
            deepMerge(a[k], v)
        elseif a[k] == nil then
            a[k] = v
        end
    end
end

function SaveSystem.defaultSchema()
    return {
        version = "1.0",
        player = {
            money = 0,
            energy = 100,
            happiness = 100,
            age = 25,
            currentJobId = "intern",
            prestigePoints = 0,
            relaxMode = false,
        },
        jobsUnlocked = { intern = true },
        shopBought = { coffee = 1 },
        managers = {
            barista = { unlocked = false, level = 0, timer = 0, lastActionTime = 0 },
            nanny = { unlocked = false, level = 0, timer = 0, lastActionTime = 0 },
            bookkeeper = { unlocked = false, level = 0, timer = 0, lastActionTime = 0 },
            agent = { unlocked = false, level = 0, timer = 0, lastActionTime = 0 },
        },
        quests = {
            active = {},
            completed = {},
            daily = { lastClaim = 0, streak = 0 },
        },
        lastSaveTime = 0,
        playStatistics = { totalWorkActions = 0, totalEarnings = 0 },
    }
end

local function readJson(path)
    if not love.filesystem.getInfo(path) then return nil end
    local str, size = love.filesystem.read(path)
    if not str then return nil end
    local ok, decoded = pcall(function()
        return love.data.decode("string", "json", str)
    end)
    if ok and type(decoded) == "table" then
        return decoded
    end
    return nil
end

local function writeJsonAtomic(path, tbl)
    local jsonStr = love.data.encode("string", "json", tbl)
    -- Write to tmp first
    love.filesystem.write(SAVE_TMP, jsonStr)
    -- Backup current file if exists
    local existing = love.filesystem.read(path)
    if existing then
        love.filesystem.write(SAVE_BAK, existing)
    end
    -- Write final
    love.filesystem.write(path, jsonStr)
end

function SaveSystem.load(expectedVersion)
    local data = readJson(SAVE_FILENAME)
    local usedBackup = false
    if not data then
        -- Try backup
        data = readJson(SAVE_BAK)
        usedBackup = data ~= nil
    end
    if not data then
        data = SaveSystem.defaultSchema()
    end

    -- Validate version and merge defaults for missing fields
    if data.version ~= expectedVersion then
        local defaults = SaveSystem.defaultSchema()
        deepMerge(data, defaults)
        data.version = expectedVersion
    else
        deepMerge(data, SaveSystem.defaultSchema())
    end

    local now = love.timer.getTime()
    local lastSave = data.lastSaveTime or now
    local offlineSeconds = math.max(0, now - lastSave)

    lastLoadWallClock = now

    return data, offlineSeconds, usedBackup
end

function SaveSystem.noteLoadComplete()
    -- Placeholder for future anti-corruption hooks
end

function SaveSystem.save(data)
    if not data then return end
    data.lastSaveTime = love.timer.getTime()
    writeJsonAtomic(SAVE_FILENAME, data)
end

function SaveSystem.update(dt, dataProvider)
    autosaveCooldown = autosaveCooldown + dt
    if autosaveCooldown >= 10.0 then
        autosaveCooldown = 0
        local data = type(dataProvider) == "function" and dataProvider() or dataProvider
        if data then SaveSystem.save(data) end
    end
end

return SaveSystem
