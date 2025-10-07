-- Minimal JSON encode/decode (no external deps)
-- Supports: nil (as null), boolean, number, string, arrays, objects
-- Arrays are tables with consecutive integer keys starting at 1

local json = {}

local function isArray(t)
  local i = 0
  for k, _ in pairs(t) do
    if type(k) ~= "number" then return false end
  end
  for _ in ipairs(t) do i = i + 1 end
  for k, _ in pairs(t) do
    if type(k) == "number" and (k < 1 or k > i or k % 1 ~= 0) then return false end
  end
  return true
end

local function escapeStr(s)
  s = s:gsub('\\', '\\\\')
  s = s:gsub('"', '\\"')
  s = s:gsub('\b', '\\b')
  s = s:gsub('\f', '\\f')
  s = s:gsub('\n', '\\n')
  s = s:gsub('\r', '\\r')
  s = s:gsub('\t', '\\t')
  -- Escape all control characters using Lua's %c class
  s = s:gsub('%c', function(c)
    return string.format('\\u%04x', string.byte(c))
  end)
  return s
end

local function encodeValue(v)
  local tv = type(v)
  if tv == "nil" then
    return "null"
  elseif tv == "boolean" then
    return v and "true" or "false"
  elseif tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then
      return "null"
    end
    return tostring(v)
  elseif tv == "string" then
    return '"' .. escapeStr(v) .. '"'
  elseif tv == "table" then
    if isArray(v) then
      local items = {}
      for i = 1, #v do
        table.insert(items, encodeValue(v[i]))
      end
      return "[" .. table.concat(items, ",") .. "]"
    else
      local items = {}
      for k, val in pairs(v) do
        if type(k) == "string" then
          table.insert(items, '"' .. escapeStr(k) .. '":' .. encodeValue(val))
        end
      end
      return "{" .. table.concat(items, ",") .. "}"
    end
  else
    return "null"
  end
end

function json.encode(tbl)
  return encodeValue(tbl)
end

-- Decoder
local function createLexer(str)
  local i, len = 1, #str
  local function peek() return str:sub(i,i) end
  local function nextc() local c = str:sub(i,i); i=i+1; return c end
  local function skipWhitespace()
    while true do
      local c = peek()
      if not c then return end
      if c == ' ' or c == '\n' or c == '\r' or c == '\t' then
        i = i + 1
      else
        return
      end
    end
  end
  local function match(s)
    if str:sub(i, i+ #s -1) == s then i = i + #s; return true end
    return false
  end
  local function errorAt(msg)
    error("JSON decode error at position "..tostring(i)..": "..msg)
  end
  local function parseValue()
    skipWhitespace()
    local c = peek()
    if not c then return nil end
    if c == '"' then
      return parseString()
    elseif c == '{' then
      return parseObject()
    elseif c == '[' then
      return parseArray()
    elseif c == 't' then
      if match("true") then return true else errorAt("invalid true") end
    elseif c == 'f' then
      if match("false") then return false else errorAt("invalid false") end
    elseif c == 'n' then
      if match("null") then return nil else errorAt("invalid null") end
    else
      return parseNumber()
    end
  end
  function parseString()
    if nextc() ~= '"' then errorAt("expected \"") end
    local res = {}
    while true do
      local c = nextc()
      if c == '' then errorAt("unterminated string") end
      if c == '"' then break end
      if c == '\\' then
        local e = nextc()
        if e == '"' then table.insert(res, '"')
        elseif e == '\\' then table.insert(res, '\\')
        elseif e == '/' then table.insert(res, '/')
        elseif e == 'b' then table.insert(res, '\b')
        elseif e == 'f' then table.insert(res, '\f')
        elseif e == 'n' then table.insert(res, '\n')
        elseif e == 'r' then table.insert(res, '\r')
        elseif e == 't' then table.insert(res, '\t')
        elseif e == 'u' then
          local h = str:sub(i, i+3)
          i = i + 4
          local code = tonumber(h, 16)
          if code then
            if code <= 0x7F then
              table.insert(res, string.char(code))
            elseif code <= 0x7FF then
              local b1 = 0xC0 + math.floor(code/0x40)
              local b2 = 0x80 + (code % 0x40)
              table.insert(res, string.char(b1,b2))
            else
              local b1 = 0xE0 + math.floor(code/0x1000)
              local b2 = 0x80 + (math.floor(code/0x40) % 0x40)
              local b3 = 0x80 + (code % 0x40)
              table.insert(res, string.char(b1,b2,b3))
            end
          end
        else
          errorAt("invalid escape \\"..tostring(e))
        end
      else
        table.insert(res, c)
      end
    end
    return table.concat(res)
  end
  function parseNumber()
    local start = i
    local c = peek()
    if c == '-' then nextc(); c = peek() end
    while c and c:match('%d') do nextc(); c = peek() end
    if c == '.' then nextc(); c = peek(); while c and c:match('%d') do nextc(); c = peek() end end
    if c == 'e' or c == 'E' then nextc(); c = peek(); if c == '+' or c == '-' then nextc(); c = peek() end; while c and c:match('%d') do nextc(); c = peek() end end
    local s = str:sub(start, i-1)
    local n = tonumber(s)
    if n == nil then errorAt("invalid number") end
    return n
  end
  function parseArray()
    if nextc() ~= '[' then errorAt("expected [") end
    local arr = {}
    skipWhitespace()
    if peek() == ']' then nextc(); return arr end
    while true do
      local v = parseValue()
      table.insert(arr, v)
      skipWhitespace()
      local c = nextc()
      if c == ']' then break end
      if c ~= ',' then errorAt("expected , or ] in array") end
    end
    return arr
  end
  function parseObject()
    if nextc() ~= '{' then errorAt("expected {") end
    local obj = {}
    skipWhitespace()
    if peek() == '}' then nextc(); return obj end
    while true do
      skipWhitespace()
      if peek() ~= '"' then errorAt("expected string key") end
      local key = parseString()
      skipWhitespace()
      if nextc() ~= ':' then errorAt("expected : after key") end
      local val = parseValue()
      obj[key] = val
      skipWhitespace()
      local c = nextc()
      if c == '}' then break end
      if c ~= ',' then errorAt("expected , or } in object") end
    end
    return obj
  end
  return {
    parseValue = parseValue,
    skipWhitespace = skipWhitespace,
  }
end

function json.decode(str)
  local lexer = createLexer(str)
  local ok, res = pcall(function()
    local v = lexer.parseValue()
    lexer.skipWhitespace()
    return v
  end)
  if ok then return res else return nil, res end
end

return json
