-- ECHOES OF THE ENGINE — game state, save data and the relay hand-off
local util = require "src.util"

local State = {}

State.SAVE = "save.json"

-- The relay state is what every engine in the pipeline wrote (see the repo README).
-- Defaults mirror dist/manifest.json / world/relay.json from the pipeline run.
State.relay = {
  hero = { hp = 103, gold = 25, level = 1, seasons = 1 },
  power = 108,
  fate = 4,
  engines = { "Ren'Py", ".NET", "Godot", "Redot", "LÖVE", "Defold", "MonoGame" },
  map = nil, -- injected from assets/worldmap.txt
  boss = { name = "The Fracture", hp = 140 },
  version = 1,
}

State.progress = {
  best_score = 0,
  best_distance = 0,
  highest_season = 1,
  shards_total = 0,
  defeats = 0,
  victories = 0,
  runs = 0,
  seen_tutorial = false,
  muted = false,
  unlocked_seasons = { true },
}

State.current = nil -- active run
State.audio = nil
State.flags = {}

local function encodeMap()
  local raw = util.readFile("assets/worldmap.txt")
  if not raw then return nil end
  local rows = {}
  for line in raw:gmatch("[^\r\n]+") do
    if #line > 0 then rows[#rows + 1] = line end
  end
  return rows
end

function State.load()
  State.relay.map = encodeMap()
  local raw = util.readFile(State.SAVE)
  if not raw then return end
  local ok, data = pcall(json and json.decode or nil, raw)
  if not ok or type(data) ~= "table" then
    -- tiny self-contained JSON reader for when the json module is unavailable
    local dec = State.decodeJson(raw)
    data = dec or nil
  end
  if type(data) ~= "table" then return end
  if data.progress then
    for k, v in pairs(data.progress) do
      if k ~= "unlocked_seasons" or type(v) == "table" then
        State.progress[k] = v
      end
    end
  end
  if type(data.relay) == "table" and data.relay.hero then
    State.relay.hero = data.relay.hero
    State.relay.power = data.relay.power or State.relay.power
    State.relay.fate = data.relay.fate or State.relay.fate
  end
end

function State.save()
  local payload = {
    version = 1,
    progress = State.progress,
    relay = { hero = State.relay.hero, power = State.relay.power, fate = State.relay.fate },
  }
  util.writeFile(State.SAVE, State.encodeJson(payload))
end

-- Minimal JSON encoder / decoder (LÖVE has no stdlib json; keep saves portable)
function State.encodeJson(value)
  local t = type(value)
  if t == "nil" then return "null" end
  if t == "number" then
    if value ~= value then return "0" end
    return tostring(value)
  end
  if t == "boolean" then return value and "true" or "false" end
  if t == "string" then
    local out = value:gsub('[%z\1-\31\\"]', function(c)
      local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
      return map[c] or string.format("\\u%04x", c:byte())
    end)
    return '"' .. out .. '"'
  end
  if t == "table" then
    if value[1] ~= nil or (next(value) == nil and getmetatable(value) ~= nil) then
      local parts = {}
      for i = 1, #value do parts[#parts + 1] = State.encodeJson(value[i]) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for k in pairs(value) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
      parts[#parts + 1] = State.encodeJson(k) .. ":" .. State.encodeJson(value[k])
    end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "null"
end

function State.decodeJson(str)
  local pos = 1
  local function skip()
    while pos <= #str and str:sub(pos, pos):match("%s") do pos = pos + 1 end
  end
  local parseValue
  local function parseString()
    pos = pos + 1
    local out = {}
    while pos <= #str do
      local c = str:sub(pos, pos)
      if c == '"' then pos = pos + 1; return table.concat(out) end
      if c == "\\" then
        local n = str:sub(pos + 1, pos + 1)
        local map = { n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\" }
        out[#out + 1] = map[n] or n
        pos = pos + 2
      else
        out[#out + 1] = c
        pos = pos + 1
      end
    end
    return table.concat(out)
  end
  parseValue = function()
    skip()
    local c = str:sub(pos, pos)
    if c == "{" then
      pos = pos + 1
      local obj = {}
      skip()
      if str:sub(pos, pos) == "}" then pos = pos + 1; return obj end
      while pos <= #str do
        skip()
        local key = parseString()
        skip()
        if str:sub(pos, pos) == ":" then pos = pos + 1 end
        obj[key] = parseValue()
        skip()
        local d = str:sub(pos, pos)
        if d == "," then pos = pos + 1
        elseif d == "}" then pos = pos + 1; break end
      end
      return obj
    elseif c == "[" then
      pos = pos + 1
      local arr = {}
      skip()
      if str:sub(pos, pos) == "]" then pos = pos + 1; return arr end
      while pos <= #str do
        arr[#arr + 1] = parseValue()
        skip()
        local d = str:sub(pos, pos)
        if d == "," then pos = pos + 1
        elseif d == "]" then pos = pos + 1; break end
      end
      return arr
    elseif c == '"' then
      return parseString()
    elseif str:sub(pos, pos + 3) == "true" then pos = pos + 4; return true
    elseif str:sub(pos, pos + 4) == "false" then pos = pos + 5; return false
    elseif str:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil
    else
      local num = str:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
      if num and #num > 0 then pos = pos + #num; return tonumber(num) or 0 end
      pos = pos + 1
      return nil
    end
  end
  local ok, v = pcall(parseValue)
  if ok then return v end
  return nil
end

-- ---------------------------------------------------------------- runs
function State.newRun(seed)
  local rng = util.newRng(seed or (os.time and os.time() or 1))
  State.current = {
    score = 0,
    distance = 0,
    shards = 0,
    streak = 0,
    speed = 340,
    obstacles = {},
    shards_list = {},
    spawn_timer = 1.0,
    shard_timer = 0.8,
    time = 0,
    over = false,
    hero = {
      x = 170, y = 0, vy = 0, grounded = true,
      hearts = 3, hp = State.relay.hero.hp, gold = State.relay.hero.gold,
      power = State.relay.power, fate = State.relay.fate,
      invuln = 0, squash = 1,
    },
    rng = { state = seed or 12345 },
  }
  State.progress.runs = (State.progress.runs or 0) + 1
  return State.current
end

-- deterministic PRNG that also works for scripted tests (no love.math needed)
function State.rand(run, lo, hi)
  run.rng.state = (run.rng.state * 1103515245 + 12345) % 2147483648
  local r = run.rng.state / 2147483648
  if hi then return lo + (hi - lo) * r end
  return r
end

function State.commitRun(run)
  local p = State.progress
  p.best_score = math.max(p.best_score or 0, run.score)
  p.best_distance = math.max(p.best_distance or 0, math.floor(run.distance))
  p.shards_total = (p.shards_total or 0) + run.shards
  p.season = math.max(p.season or 1, 1 + math.floor(run.score / 900))
  p.highest_season = math.max(p.highest_season or 1, p.season)
  State.relay.hero.gold = State.relay.hero.gold + math.floor(run.shards / 2)
  State.save()
end

return State
