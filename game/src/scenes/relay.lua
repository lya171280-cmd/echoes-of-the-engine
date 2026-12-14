-- ECHOES OF THE ENGINE — "THE RELAY" screen: shows what each engine contributed
local util = require "src.util"
local ui = require "src.ui"
local State = require "src.state"
local Audio = require "src.audio"

local Relay = {}
local t = 0
local index = 0
local reveal = 0

local CARDS = {
  {
    engine = "Ren'Py", role = "الافتتاحية", roleEn = "THE OPENING",
    body = "Scene 1 opened the story and set the hero's health before anything moved.",
  },
  {
    engine = ".NET", role = "الإحصاءات", roleEn = "THE NUMBERS",
    body = "C# computed the hero's power (108) and fate (4) from the raw stats.",
  },
  {
    engine = "Godot 4.8", role = "الساحة", roleEn = "THE ARENA",
    body = "The arena scene, physics and camera came from GDScript — this is the stage you play on.",
  },
  {
    engine = "Redot", role = "الزعيم", roleEn = "THE BOSS",
    body = "A Godot fork built the same arena as the boss room, then handed over its ID.",
  },
  {
    engine = "LÖVE / Lua", role = "المعركة", roleEn = "THE FIGHT",
    body = "Lua ran the duel maths: 12 rounds of damage, then a winner. This game is that engine.",
  },
  {
    engine = "Defold", role = "الحزمة", roleEn = "THE BUNDLE",
    body = "bob.jar packaged and verified the Linux archive from the command line.",
  },
  {
    engine = "MonoGame", role = "الخريطة", roleEn = "THE MAP",
    body = "C# generated the 16x7 world grid you can see behind this panel.",
  },
}

function Relay.enter(app)
  Relay.app = app
  Relay.map = State.relay.map
  t = 0
  index = 0
  reveal = 0
end

function Relay.update(app, dt)
  t = t + dt
  reveal = reveal + dt * 46
end

local function drawMap(map)
  if not map then return end
  local cols = #map[1]
  local rows = #map
  local cell = math.min(24, 520 / cols, 240 / rows)
  local x0 = util.W - cols * cell - 40
  local y0 = util.H - rows * cell - 40
  for y = 1, rows do
    for x = 1, cols do
      local ch = map[y]:sub(x, x)
      local px, py = x0 + (x - 1) * cell, y0 + (y - 1) * cell
      if ch == "#" then
        love.graphics.setColor(0.16, 0.34, 0.30, 0.95)
        love.graphics.rectangle("fill", px + 1, py + 1, cell - 2, cell - 2, 3, 3)
      elseif ch == "." then
        love.graphics.setColor(0.07, 0.14, 0.24, 0.95)
        love.graphics.rectangle("fill", px + 1, py + 1, cell - 2, cell - 2, 3, 3)
      elseif ch == "@" then
        local s = 1.5 + 0.5 * math.sin(t * 5)
        love.graphics.setColor(1, 0.85, 0.4, 1)
        love.graphics.circle("fill", px + cell * 0.5, py + cell * 0.5, cell * 0.38 * s)
      end
    end
  end
end

function Relay.draw(app)
  love.graphics.clear(0.016, 0.023, 0.047, 1)
  local c = util.colors
  ui.text("THE RELAY", 40, 40, { size = 40 })
  ui.text("seven engines, one hero", 42, 90, { size = 15, color = c.dim })

  ui.panel(40, 130, 470, 300)
  local card = CARDS[index + 1]
  if card then
    ui.text(string.format("%d / %d", index + 1, #CARDS), 60, 148, { size = 13, color = c.dim })
    ui.text(card.engine, 60, 172, { size = 28, color = { 0.55, 0.90, 1.0 } })
    ui.text(card.roleEn, 60, 210, { size = 13, color = c.ember })
    local body = card.body:sub(1, math.floor(reveal))
    love.graphics.setFont(ui.font(16))
    local y = 240
    local line = ""
    for word in body:gmatch("%S+") do
      local attempt = (line == "" and word) or (line .. " " .. word)
      if love.graphics.getFont():getWidth(attempt) > 420 then
        ui.text(line, 60, y, { size = 16, color = c.ink })
        y = y + 24
        line = word
      else
        line = attempt
      end
    end
    if line ~= "" then ui.text(line, 60, y, { size = 16, color = c.ink }) end
  end

  drawMap(Relay.map)

  ui.resetButtons()
  ui.begin(app.pointer)
  if index > 0 then
    if ui.button("prev", "‹ PREV", 40, 448, 120, 40) then
      index = index - 1
      reveal = 0
      Audio.play("click")
    end
  end
  if index < #CARDS - 1 then
    if ui.button("next", "NEXT ›", 172, 448, 120, 40, { primary = true }) then
      index = index + 1
      reveal = 0
      Audio.play("click")
    end
  end
  if ui.button("back", "BACK", 304, 448, 120, 40) then
    Audio.play("click")
    app.setScene("menu")
  end
  ui.text("the hero you carry:  HP " .. State.relay.hero.hp .. "   ·   GOLD " .. State.relay.hero.gold
    .. "   ·   POWER " .. State.relay.power .. "   ·   FATE " .. State.relay.fate,
    40, 498, { size = 13, color = c.dim })
end

function Relay.keypressed(app, key)
  if key == "escape" then app.setScene("menu") end
  if key == "right" or key == "d" then index = math.min(#CARDS - 1, index + 1); reveal = 0 end
  if key == "left" or key == "a" then index = math.max(0, index - 1); reveal = 0 end
end

function Relay.mousepressed() end
function Relay.touchpressed() end

return Relay
