-- ECHOES OF THE ENGINE — the arena renderer (lanes, obstacles, shards, boss)
local util = require "src.util"

local Render = {}
local R = {}

local stars = {}
local time = 0

function Render.load()
  for i = 1, 90 do
    stars[i] = {
      x = (i * 137.508) % util.W,
      y = (i * 71.3) % 380,
      r = 0.7 + (i % 3) * 0.55,
      p = (i % 17) * 0.37,
    }
  end
  R.shake = 0
  R.flash = 0
end

function Render.shake(amount)
  R.shake = math.max(R.shake, amount)
end

function Render.flash(amount, kind)
  R.flash = math.max(R.flash, amount)
  R.flashKind = kind or "hit"
end

function Render.update(dt)
  time = time + dt
  R.shake = math.max(0, R.shake - dt * 26)
  R.flash = math.max(0, R.flash - dt * 3.2)
end

local function drawStars(offset)
  for _, s in ipairs(stars) do
    local tw = 0.45 + 0.35 * math.sin(time * 1.7 + s.p)
    love.graphics.setColor(0.72, 0.82, 1.0, tw * 0.8)
    love.graphics.circle("fill", (s.x + offset * 0.05) % util.W, s.y, s.r)
  end
end

local function drawParallax(t, speed)
  -- distant mountains
  local c = util.colors
  local baseY = 400
  love.graphics.setColor(0.055, 0.075, 0.13, 1)
  local pts = {}
  for i = 0, 24 do
    local x = i * 44
    local h = 42 + math.sin(i * 0.7) * 26 + math.cos(i * 0.31) * 18
    pts[#pts + 1] = (x - (t * speed * 0.08) % 44)
    pts[#pts + 1] = baseY - h
  end
  for i = 0, #pts / 2 - 2 do
    local x1, y1 = pts[i * 2 + 1], pts[i * 2 + 2]
    local x2, y2 = pts[i * 2 + 3], pts[i * 2 + 4]
    love.graphics.polygon("fill", x1, y1, x2, y2, x2, baseY, x1, baseY)
  end
  love.graphics.setColor(0.08, 0.11, 0.18, 1)
  love.graphics.rectangle("fill", 0, baseY, util.W, util.H - baseY)
end

local function drawGround(t, speed)
  local gy = 470
  local c = util.colors
  love.graphics.setColor(c.ground)
  love.graphics.rectangle("fill", 0, gy, util.W, util.H - gy)
  -- neon horizon
  love.graphics.setColor(0.30, 0.72, 1.0, 0.25)
  love.graphics.rectangle("fill", 0, gy - 14, util.W, 14)
  love.graphics.setColor(0.45, 0.85, 1.0, 1)
  love.graphics.rectangle("fill", 0, gy - 2, util.W, 3)
  -- dashes
  local off = (t * speed) % 56
  love.graphics.setColor(0.28, 0.42, 0.62, 0.55)
  local x = -off
  while x < util.W do
    love.graphics.rectangle("fill", x, gy + 12, 26, 3)
    x = x + 56
  end
end

function Render.drawWorld(run)
  local c = util.colors
  local t = run.time
  love.graphics.clear(c.bgDeep[1], c.bgDeep[2], c.bgDeep[3], 1)
  -- sky gradient
  love.graphics.setColor(0.045, 0.058, 0.10, 1)
  love.graphics.rectangle("fill", 0, 0, util.W, 420)
  drawStars(t * run.speed)
  drawParallax(t, run.speed)
  drawGround(t, run.speed)

  -- obstacles: spiked walls with a glow
  for _, o in ipairs(run.obstacles) do
    local top = 470 - o.h
    local danger = o.kind == "big"
    love.graphics.setColor(1, 0.28, 0.36, 0.14)
    love.graphics.rectangle("fill", o.x - 8, top - 8, o.w + 16, o.h + 8, 6, 6)
    love.graphics.setColor(0.92, 0.24, 0.34, 1)
    love.graphics.rectangle("fill", o.x, top, o.w, o.h, 4, 4)
    love.graphics.setColor(1, 0.62, 0.66, 0.9)
    for i = 0, math.floor(o.h / 14) do
      local yy = top + i * 14
      love.graphics.rectangle("fill", o.x + 3, yy + 3, o.w - 6, 2)
    end
    if danger then
      love.graphics.setColor(1, 0.85, 0.4, 0.9)
      love.graphics.circle("fill", o.x + o.w * 0.5, top - 7, 3.5)
    end
  end

  -- shards
  for _, s in ipairs(run.shards_list) do
    local p = math.sin(time * 4 + s.phase) * 0.35 + 1
    love.graphics.setColor(1, 0.86, 0.35, 0.20)
    love.graphics.circle("fill", s.x, s.y, 13 * p)
    love.graphics.setColor(1, 0.88, 0.42, 1)
    love.graphics.push()
    love.graphics.translate(s.x, s.y)
    love.graphics.rotate(time * 2 + s.phase)
    love.graphics.polygon("fill", 0, -9, 7, 0, 0, 9, -7, 0)
    love.graphics.pop()
  end

  -- hero
  local h = run.hero
  local hx, hy = h.x, 470 - 24 + (h.y or 0)
  if h.invuln and h.invuln > 0 then
    local a = 0.35 + 0.65 * math.abs(math.sin(time * 16))
    love.graphics.setColor(1, 1, 1, a * 0.5)
  end
  love.graphics.setColor(c.heroGlow)
  love.graphics.circle("fill", hx, hy, 44)
  love.graphics.setColor(c.heroGlow)
  love.graphics.circle("fill", hx, hy, 34)
  local sq = h.squash or 1
  love.graphics.setColor(0.45, 0.90, 1.0, 1)
  love.graphics.ellipse("fill", hx, hy, 22 * sq, 22 / sq)
  love.graphics.setColor(1, 1, 1, 0.85)
  love.graphics.circle("fill", hx - 7, hy - 8, 6)
  -- trail
  for i = 1, 4 do
    love.graphics.setColor(0.45, 0.90, 1.0, 0.10 / i)
    love.graphics.circle("fill", hx - i * 12 - (run.speed * 0.01), hy + i * 1.5, 20 - i * 3)
  end
end

function Render.drawBoss(boss, t)
  local bx, by = 760, 470 - 90
  local ratio = math.max(0, boss.hp / boss.max)
  local wobble = math.sin(t * 1.6) * 6
  love.graphics.setColor(0.95, 0.30, 0.40, 0.16)
  love.graphics.rectangle("fill", bx - 84, by - 110, 168, 230, 20, 20)
  love.graphics.setColor(0.62, 0.10, 0.20, 1)
  love.graphics.rectangle("fill", bx - 62, by - 92 + wobble, 124, 196, 14, 14)
  love.graphics.setColor(0.06, 0.02, 0.06, 1)
  love.graphics.rectangle("fill", bx - 62, by - 92 + wobble + 196 * (1 - ratio), 124, 196 * ratio, 14, 14)
  -- eye
  love.graphics.setColor(1, 0.72, 0.30, 0.85 + 0.15 * math.sin(t * 4))
  love.graphics.circle("fill", bx, by - 20 + wobble, 16)
  love.graphics.setColor(0.2, 0.02, 0.05, 1)
  love.graphics.circle("fill", bx, by - 20 + wobble, 6)
end

function Render.flashOverlay()
  if R.flash <= 0 then return end
  local c = R.flashKind == "victory" and { 0.36, 0.88, 0.63 } or { 0.98, 0.30, 0.42 }
  love.graphics.setColor(c[1], c[2], c[3], R.flash * 0.35)
  love.graphics.rectangle("fill", 0, 0, util.W, util.H)
end

function Render.offset()
  if R.shake <= 0 then return 0, 0 end
  return (love.math.random() - 0.5) * R.shake, (love.math.random() - 0.5) * R.shake
end

return Render
