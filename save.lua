local Save = {}

local SAVE_FILE = "save.txt"

local function serializeTableToKeyValueLines(tbl)
  local lines = {}
  for k, v in pairs(tbl) do
    local key = tostring(k)
    local value
    if type(v) == "number" then
      value = string.format("%.6f", v)
    elseif type(v) == "boolean" then
      value = v and "true" or "false"
    else
      value = tostring(v)
    end
    table.insert(lines, key .. "=" .. value)
  end
  table.sort(lines) -- ensure stable order
  return table.concat(lines, "\n")
end

local function parseKeyValueString(contents)
  local result = {}
  for line in string.gmatch(contents, "([^\n]+)") do
    local key, value = line:match("^([^=]+)=(.+)$")
    if key and value then
      -- We only expect numbers in our save
      local numeric = tonumber(value)
      if numeric ~= nil then
        result[key] = numeric
      else
        result[key] = value
      end
    end
  end
  return result
end

function Save.save(tbl)
  local ok, err = love.filesystem.write(SAVE_FILE, serializeTableToKeyValueLines(tbl))
  if not ok then
    print("[Save] Write failed: " .. tostring(err))
  end
end

function Save.load()
  if not love.filesystem.getInfo(SAVE_FILE) then
    return nil
  end
  local contents, err = love.filesystem.read(SAVE_FILE)
  if not contents then
    print("[Save] Read failed: " .. tostring(err))
    return nil
  end
  local ok, data = pcall(parseKeyValueString, contents)
  if ok then
    return data
  else
    print("[Save] Parse failed; starting fresh")
    return nil
  end
end

return Save
