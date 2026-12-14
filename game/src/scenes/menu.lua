-- ECHOES OF THE ENGINE — main menu
local util = require "src.util"
local ui = require "src.ui"
local Audio = require "src.audio"
local State = require "src.state"

local Menu = {}
local t = 0
local motes = {}

function Menu.enter(app)
  Menu.app = app
  t = 0
  motes = {}
  for i = 1, 40 do
    motes[i] = {
      x = love.math.random() * util.W,
      y = love.math.random() * util.H,
      r = 1 + love.math.random() * 2.5,
      s = 6 + love.math.random() * 22,
      p = love.math.random() * 6.28,
    }
  end
  Audio.setTrack("menu")
end

function Menu.update(app, dt)
  t = t + dt
  for _, m in ipairs(motes) do
    m.y = m.y - m.s * dt
    if m.y < -10 then
      m.y = util.H + 10
      m.x = love.math.random() * util.W
    end
  end
end

local function drawBackground()
  local c = util.colors
  love.graphics.clear(c.bgDeep[1], c.bgDeep[2], c.bgDeep[3], 1)
  for i = 1, 3 do
    local r = 220 + i * 90 + math.sin(t * 0.6 + i) * 18
    love.graphics.setColor(0.10 + i * 0.03, 0.18 + i * 0.04, 0.32, 0.10)
    love.graphics.circle("fill", util.W * 0.5, util.H * 0.45, r)
  end
  for _, m in ipairs(motes) do
    love.graphics.setColor(0.55, 0.75, 1.0, 0.15 + 0.2 * math.sin(t * 2 + m.p))
    love.graphics.circle("fill", m.x, m.y, m.r)
  end
end

function Menu.draw(app)
  drawBackground()
  local c = util.colors
  -- title
  local bob = math.sin(t * 1.4) * 3
  ui.text("ECHOES", 0, 96 + bob, { size = 64, align = "center", color = { 0.62, 0.90, 1.0 } })
  ui.text("OF THE ENGINE", 0, 168 + bob, { size = 28, align = "center", color = { 0.72, 0.62, 1.0 } })
  ui.text("one hero · seven engines · one relay", 0, 208, { size = 14, align = "center", color = c.dim })

  ui.resetButtons()
  ui.begin(app.pointer)
  local bx = util.W * 0.5 - 130
  if ui.button("play", "PLAY  (ENDLESS)", bx, 268, 260, 48, { primary = true }) then
    Audio.play("click")
    app.setScene("arena", { seed = os.time() })
  end
  if ui.button("boss", "FACE THE FRACTURE", bx, 326, 260, 44) then
    Audio.play("click")
    app.setScene("arena", { seed = os.time(), boss = { hp = State.relay.boss.hp } })
  end
  if ui.button("settings", "SETTINGS", bx, 378, 124, 40) then
    Audio.play("click")
    app.setScene("settings")
  end
  if ui.button("about", "THE RELAY", bx + 136, 378, 124, 40) then
    Audio.play("click")
    app.setScene("relay")
  end

  -- footer stats
  local p = State.progress
  ui.text(string.format("BEST %d   ·   SHARDS %d   ·   VICTORIES %d   ·   RUNS %d",
    p.best_score or 0, p.shards_total or 0, p.victories or 0, p.runs or 0),
    0, 470, { size = 14, align = "center", color = c.dim })
  ui.text("tap / click / space     ·     v1.0     ·     F11 fullscreen", 0, 500, { size = 12, align = "center", color = { 0.35, 0.45, 0.62 } })
end

function Menu.keypressed(app, key)
  if key == "space" or key == "return" then
    Audio.play("click")
    app.setScene("arena", { seed = os.time() })
  end
end

function Menu.mousepressed() end
function Menu.touchpressed() end

return Menu
