-- ECHOES OF THE ENGINE — shared utilities
local util = {}

util.W, util.H = 960, 540

function util.lerp(a, b, t) return a + (b - a) * t end
function util.clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
function util.sign(v) return v > 0 and 1 or (v < 0 and -1 or 0) end

function util.dist2(ax, ay, bx, by)
  local dx, dy = ax - bx, ay - by
  return dx * dx + dy * dy
end

function util.hsv(h, s, v, a)
  return love.math.colorFromBytes and select(1, love.math.colorFromBytes(255, 255, 255)) or { 1, 1, 1, 1 }
end

-- deterministic-ish random helpers seeded from the relay file
function util.newRng(seed)
  local rng = love.math.newRandomGenerator(math.floor(seed) % 2147483647)
  return rng
end

-- simple tween table
local tweens = {}
function util.tween(duration, from, to, fn, ease)
  tweens[#tweens + 1] = { t = 0, d = duration, a = from, b = to, fn = fn, ease = ease or "outQuad" }
end

local easings = {
  linear = function(x) return x end,
  outQuad = function(x) return 1 - (1 - x) * (1 - x) end,
  inQuad = function(x) return x * x end,
  outBack = function(x)
    local c1, c3 = 1.70158, 2.70158
    return 1 + c3 * math.pow(x - 1, 3) + c1 * math.pow(x - 1, 2)
  end,
}

function util.updateTweens(dt)
  for i = #tweens, 1, -1 do
    local tw = tweens[i]
    tw.t = tw.t + dt
    local k = math.min(1, tw.t / tw.d)
    local e = easings[tw.ease](k)
    tw.fn(util.lerp(tw.a, tw.b, e), k)
    if k >= 1 then table.remove(tweens, i) end
  end
end

-- palette
util.colors = {
  bg        = { 0.031, 0.043, 0.078 },
  bgDeep    = { 0.016, 0.023, 0.047 },
  line      = { 0.24, 0.34, 0.52 },
  ground    = { 0.078, 0.109, 0.176 },
  hero      = { 0.451, 0.902, 1.0 },
  heroGlow  = { 0.451, 0.902, 1.0, 0.18 },
  gold      = { 1.0, 0.847, 0.345 },
  ember     = { 0.98, 0.35, 0.45 },
  ink       = { 0.878, 0.929, 1.0 },
  dim       = { 0.56, 0.65, 0.82 },
  good      = { 0.361, 0.882, 0.627 },
  boss      = { 0.95, 0.30, 0.40 },
  shard     = { 1.0, 0.90, 0.45 },
  panel     = { 0.043, 0.070, 0.125 },
  panelEdge = { 0.13, 0.20, 0.33 },
}

function util.setColor(c, alpha)
  love.graphics.setColor(c[1], c[2], c[3], alpha or c[4] or 1)
end

-- resolution-independent helpers: everything is authored at 960x540 and scaled
function util.viewport()
  local w, h = love.graphics.getDimensions()
  local s = math.min(w / util.W, h / util.H)
  local ox = (w - util.W * s) * 0.5
  local oy = (h - util.H * s) * 0.5
  return s, ox, oy
end

function util.toWorld(x, y)
  local s, ox, oy = util.viewport()
  return (x - ox) / s, (y - oy) / s
end

function util.inRect(px, py, x, y, w, h)
  return px >= x and px <= x + w and py >= y and py <= y + h
end

function util.time() return love.timer.getTime() end

function util.readFile(path)
  local ok, data = pcall(love.filesystem.read, path)
  if ok and data then return data end
  return nil
end

function util.writeFile(path, data)
  pcall(love.filesystem.write, path, data)
end

return util
