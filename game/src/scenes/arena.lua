-- ECHOES OF THE ENGINE — ARENA: the relay run (playable core)
local util = require "src.util"
local ui = require "src.ui"
local render = require "src.render"
local State = require "src.state"
local Audio = require "src.audio"

local Arena = {}
local GROUND = 470
local BASE_SPEED = 340

function Arena.enter(app, opts)
  opts = opts or {}
  Arena.app = app
  local run = State.newRun(opts.seed or (os.time and os.time() or 1))
  run.onFinish = opts.onFinish
  Arena.run = run
  Arena.paused = false
  Arena.particles = {}
  Arena.combo_text = nil
  Arena.boss = opts.boss and { hp = opts.boss.hp or 140, max = opts.boss.hp or 140, timer = 0, attack = 0 } or nil
  Arena.tutorial = not State.progress.seen_tutorial
  Arena.tut = 0
  Audio.setTrack("arena")
end

local function burst(x, y, n, color, spread)
  for i = 1, n do
    local a = love.math.random() * math.pi * 2
    local sp = (love.math.random() * (spread or 220) + 40)
    Arena.particles[#Arena.particles + 1] = {
      x = x, y = y, vx = math.cos(a) * sp, vy = math.sin(a) * sp - 60,
      life = 0.5 + love.math.random() * 0.5, max = 1, c = color, r = 2 + love.math.random() * 3,
    }
  end
end

local function jump()
  local run = Arena.run
  if run.over or Arena.paused then return end
  local h = run.hero
  if h.grounded then
    h.vy = -780
    h.grounded = false
    h.squash = 1.16
    util.tween(0.22, 1.16, 1, function(v) h.squash = v end, "outQuad")
    Audio.play("jump")
    if Arena.tutorial then
      Arena.tutorial = false
      State.progress.seen_tutorial = true
      State.save()
    end
  end
end

local function hit(amount)
  local run = Arena.run
  local h = run.hero
  if h.invuln > 0 or run.over then return end
  h.hearts = h.hearts - (amount or 1)
  h.invuln = 1.35
  run.streak = 0
  render.shake(16)
  render.flash(1)
  Audio.play("hit")
  burst(h.x, GROUND - 24, 14, { 1, 0.35, 0.42 }, 260)
  if h.hearts <= 0 then
    run.over = true
    run.over_kind = "defeat"
    State.progress.defeats = (State.progress.defeats or 0) + 1
    Audio.play("defeat")
    State.commitRun(run)
  end
end

local function finish(run, victory)
  run.over = true
  run.over_kind = victory and "victory" or "defeat"
  if victory then
    State.progress.victories = (State.progress.victories or 0) + 1
    Audio.play("victory")
    render.flash(1, "victory")
  end
  State.commitRun(run)
  if run.onFinish then run.onFinish(run) end
end

function Arena.update(app, dt)
  local run = Arena.run
  if not run or Arena.paused then return end
  render.update(dt)
  util.updateTweens(dt)

  for i = #Arena.particles, 1, -1 do
    local p = Arena.particles[i]
    p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
    p.vy = p.vy + 900 * dt
    p.life = p.life - dt
    if p.life <= 0 then table.remove(Arena.particles, i) end
  end

  if run.over then return end

  run.time = run.time + dt
  if Arena.tutorial then Arena.tut = Arena.tut + dt end
  run.speed = math.min(BASE_SPEED + run.score * 0.42, 820)
  run.distance = run.distance + run.speed * dt * 0.02

  -- hero physics
  local h = run.hero
  h.vy = (h.vy or 0) + 2350 * dt
  h.y = (h.y or 0) + h.vy * dt
  if h.y >= 0 then
    if not h.grounded then Audio.play("land", 1.1) end
    h.y = 0
    h.vy = 0
    if not h.grounded then
      h.grounded = true
      util.tween(0.18, 0.86, 1, function(v) h.squash = v end, "outBack")
    end
  end
  h.invuln = math.max(0, (h.invuln or 0) - dt)

  -- spawn logic
  run.spawn_timer = run.spawn_timer - dt
  if run.spawn_timer <= 0 then
    local gap = util.clamp(1.25 - run.score * 0.0016, 0.62, 1.3)
    local big = State.rand(run, 0, 1) < math.min(0.32, 0.08 + run.score * 0.0006)
    local hgt = big and State.rand(run, 96, 132) or State.rand(run, 54, 92)
    run.obstacles[#run.obstacles + 1] = {
      x = util.W + 60, w = big and 46 or 34, h = hgt,
      kind = big and "big" or "wall",
    }
    run.spawn_timer = gap * State.rand(run, 0.85, 1.2)
  end

  run.shard_timer = run.shard_timer - dt
  if run.shard_timer <= 0 then
    local cluster = State.rand(run, 0, 1) < 0.4 and 3 or 1
    local baseY = State.rand(run, GROUND - 190, GROUND - 70)
    for i = 1, cluster do
      run.shards_list[#run.shards_list + 1] = {
        x = util.W + 60 + (i - 1) * 34,
        y = baseY - math.sin((i - 1) * 0.6) * 26,
        phase = State.rand(run, 0, 6.28),
      }
    end
    run.shard_timer = State.rand(run, 0.9, 1.7)
  end

  -- move obstacles + collision
  local hx, hy = h.x, GROUND - 24 + h.y
  local hw, hh = 17, 17
  for i = #run.obstacles, 1, -1 do
    local o = run.obstacles[i]
    o.x = o.x - run.speed * dt
    if o.x + o.w < -80 then table.remove(run.obstacles, i) end
  end
  for _, o in ipairs(run.obstacles) do
    local top = GROUND - o.h
    if hx + hw > o.x and hx - hw < o.x + o.w and hy + hh > top and hy - hh < GROUND then
      hit(1)
      o.dead = true
    end
  end
  for i = #run.obstacles, 1, -1 do
    if run.obstacles[i].dead then table.remove(run.obstacles, i) end
  end

  -- shards
  for i = #run.shards_list, 1, -1 do
    local s = run.shards_list[i]
    s.x = s.x - run.speed * dt
    if s.x < -40 then table.remove(run.shards_list, i)
    elseif util.dist2(s.x, s.y, hx, hy) < 34 * 34 then
      run.shards = run.shards + 1
      run.score = run.score + 12
      run.streak = run.streak + 1
      Audio.play("shard", 1 + math.min(0.35, run.streak * 0.03))
      burst(s.x, s.y, 8, { 1, 0.88, 0.42 }, 180)
      if run.streak > 0 and run.streak % 5 == 0 then
        Arena.combo_text = { text = "COMBO x" .. math.floor(run.streak / 5), t = 1.2 }
        run.score = run.score + 30
      end
      table.remove(run.shards_list, i)
    end
  end

  run.score = run.score + dt * 40 * (run.speed / BASE_SPEED)

  if Arena.combo_text then
    Arena.combo_text.t = Arena.combo_text.t - dt
    if Arena.combo_text.t <= 0 then Arena.combo_text = nil end
  end

  -- boss mode (relay finale)
  if Arena.boss and not run.over then
    local b = Arena.boss
    b.timer = b.timer + dt
    if b.timer > 1.15 then
      b.timer = 0
      b.attack = 1
      local dmg = math.max(6, math.floor((run.hero.power + run.hero.fate * 2) / 6))
      b.hp = math.max(0, b.hp - dmg)
      run.score = run.score + dmg * 2
      render.shake(6)
      Audio.play("hit", 1.4)
      burst(760, 380, 10, { 1, 0.72, 0.30 }, 200)
      if b.hp <= 0 then finish(run, true) end
    end
    if b.attack then b.attack = math.max(0, b.attack - dt * 2) end
    if run.shards >= 0 and b.hp > 0 and b.timer < 0.02 then
      -- boss occasionally throws a wall
      if State.rand(run, 0, 1) < 0.45 then
        run.obstacles[#run.obstacles + 1] = { x = 660, w = 30, h = 96, kind = "big" }
      end
    end
    if b.hp <= 0 or run.over then return end
  end

  -- endless victory gate: after the boss, dying ends the run; if no boss, endless
  if not Arena.boss and run.score > 0 and run.score > (State.progress.best_score or 0) + 1 then
    -- nothing: endless mode
  end
end

function Arena.draw(app)
  local run = Arena.run
  if not run then return end
  local sx, sy = render.offset()
  love.graphics.push()
  love.graphics.translate(sx, sy)
  render.drawWorld(run)
  if Arena.boss then render.drawBoss(Arena.boss, run.time) end

  for _, p in ipairs(Arena.particles) do
    love.graphics.setColor(p.c[1], p.c[2], p.c[3], math.max(0, p.life))
    love.graphics.circle("fill", p.x, p.y, p.r * math.max(0.2, p.life))
  end
  love.graphics.pop()

  -- HUD
  local c = util.colors
  ui.text(string.format("%d", math.floor(run.score)), 28, 22, { size = 40 })
  ui.text("SCORE", 30, 68, { size = 14, color = c.dim })
  ui.hearts(30, 100, run.hero.hearts, 3, 12)
  ui.coin(200, 100, 9)
  ui.text(tostring(run.hero.gold + math.floor(run.shards / 2)), 216, 91, { size = 18, color = c.gold })
  ui.text(string.format("BEST %d", math.max(State.progress.best_score or 0, math.floor(run.score))), util.W - 30, 26,
    { size = 14, color = c.dim, align = "right", width = 0 })
  ui.text(string.format("%.0f m", run.distance), util.W - 30, 48,
    { size = 22, color = c.ink, align = "right", width = 0 })

  if Arena.boss then
    local b = Arena.boss
    ui.text("THE FRACTURE", 360, 22, { size = 14, color = c.ember })
    ui.progressBar(360, 42, 240, 10, b.hp / b.max, c.ember)
    ui.text(string.format("%d / %d", b.hp, b.max), 360, 58, { size = 12, color = c.dim })
  end

  if Arena.combo_text then
    local t = Arena.combo_text
    ui.text(t.text, 0, 180, { size = 40, align = "center", color = c.gold, alpha = math.min(1, t.t) })
  end

  if Arena.tutorial and Arena.tut < 6 then
    local a = math.min(1, math.max(0, (6 - Arena.tut) / 1.5))
    ui.panel(util.W * 0.5 - 200, 300, 400, 54, 0.78 * a)
    ui.text("TAP / SPACE = JUMP", 0, 316, { size = 18, align = "center", alpha = a })
    ui.text("collect shards · dodge the walls · P to pause", 0, 338, { size = 13, align = "center", alpha = a * 0.8 })
  end

  if Arena.paused then
    love.graphics.setColor(0.01, 0.02, 0.04, 0.72)
    love.graphics.rectangle("fill", 0, 0, util.W, util.H)
    ui.panel(util.W * 0.5 - 170, 180, 340, 190)
    ui.text("PAUSED", 0, 205, { size = 40, align = "center" })
    ui.resetButtons()
    ui.begin(app.pointer)
    if ui.button("resume", "RESUME", util.W * 0.5 - 130, 272, 260, 44, { primary = true }) then end
    if ui.button("quit", "QUIT RUN", util.W * 0.5 - 130, 326, 260, 40) then end
  end

  render.flashOverlay()

  if run.over then
    love.graphics.setColor(0.01, 0.02, 0.04, 0.68)
    love.graphics.rectangle("fill", 0, 0, util.W, util.H)
    local won = run.over_kind == "victory"
    ui.panel(util.W * 0.5 - 240, 110, 480, 320)
    ui.text(won and "THE FRACTURE FALLS" or "THE ECHO FADES", 0, 132,
      { size = 28, align = "center", color = won and c.good or c.ember })
    ui.text(string.format("score %d", math.floor(run.score)), 0, 186, { size = 34, align = "center" })
    ui.text(string.format("shards %d    distance %.0f m    best %d", run.shards, run.distance,
      State.progress.best_score or 0), 0, 232, { size = 15, align = "center", color = c.dim })
    ui.resetButtons()
    ui.begin(app.pointer)
    if ui.button("again", "RUN AGAIN", util.W * 0.5 - 130, 276, 260, 46, { primary = true }) then
      Arena.enter(Arena.app, { boss = Arena.boss ~= nil, onFinish = run.onFinish })
    end
    if ui.button("menu", "MAIN MENU", util.W * 0.5 - 130, 332, 260, 40) then
      app.setScene("menu")
    end
  end
end

function Arena.keypressed(app, key)
  local run = Arena.run
  if key == "space" or key == "up" or key == "w" then
    if run.over then
      Arena.enter(Arena.app, { boss = Arena.boss ~= nil, onFinish = run.onFinish })
    elseif Arena.paused then
      Arena.paused = false
    else
      jump()
    end
  elseif key == "p" or key == "escape" then
    if not run.over then Arena.paused = not Arena.paused end
  end
end

function Arena.mousepressed(app, x, y, button)
  local run = Arena.run
  if not run then return end
  if run.over or Arena.paused then return end
  jump()
end

function Arena.touchpressed(app, x, y)
  local run = Arena.run
  if not run then return end
  if run.over then return end
  if Arena.paused then Arena.paused = false return end
  jump()
end

Arena.exit = function() end

return Arena
