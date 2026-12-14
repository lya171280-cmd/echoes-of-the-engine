-- ECHOES OF THE ENGINE
-- one hero · seven engines · one relay
-- Entry point: scene switching, input routing, scaling (desktop + Android).

local util = require "src.util"
local ui = require "src.ui"
local State = require "src.state"
local Audio = require "src.audio"
local render = require "src.render"

local Menu = require "src.scenes.menu"
local Arena = require "src.scenes.arena"
local Relay = require "src.scenes.relay"
local Settings = require "src.scenes.settings"

local app = {
  pointer = nil,
  scene = nil,
  scenes = {},
  time = 0,
  test = os.getenv("ECHOES_SELFTEST") ~= nil,
}

local scenes = { menu = Menu, arena = Arena, relay = Relay, settings = Settings }

function app.setScene(name, opts)
  local prev = app.scene
  if prev and prev.exit then prev.exit(app) end
  app.scene = scenes[name]
  app.sceneName = name
  if app.scene.enter then app.scene.enter(app, opts) end
end

local function pointerFrom(x, y)
  return { x = x, y = y }
end

-- ------------------------------------------------------------- selftest drive
local plan = {
  { at = 0.4,  shot = "01_menu" },
  { at = 0.7,  scene = "relay" },
  { at = 1.1,  shot = "02_relay" },
  { at = 1.3,  scene = "settings" },
  { at = 1.6,  shot = "03_settings" },
  { at = 1.8,  scene = "arena", opts = { seed = 4242 } },
  { at = 3.0,  shot = "04_arena" },
  { at = 3.4,  jump = true },
  { at = 3.55, shot = "05_arena_jump" },
  { at = 4.0,  jump = true },
  { at = 4.5,  jump = true },
  { at = 5.0,  shot = "06_arena_late" },
  { at = 5.3,  scene = "arena", opts = { seed = 99, boss = { hp = 90 } } },
  { at = 6.6,  shot = "07_boss" },
  { at = 7.6,  shot = "08_boss_late" },
  { at = 8.0,  quit = true },
}
local planIndex = 1

local function runSelftest(dt)
  if not app.test then return end
  local elapsed = app.time
  while planIndex <= #plan and elapsed >= plan[planIndex].at do
    local step = plan[planIndex]
    if step.scene then app.setScene(step.scene, step.opts) end
    if step.jump then Arena.keypressed(app, "space") end
    if step.shot then
      app.pendingShot = step.shot
    end
    if step.quit then
      State.save()
      print("SELFTEST_DONE")
      love.event.quit(0)
    end
    planIndex = planIndex + 1
  end
end

function love.load()
  love.graphics.setDefaultFilter("linear", "linear")
  love.math.setRandomSeed(os.time and os.time() or 7)
  love.keyboard.setKeyRepeat(false)
  ui.load()
  render.load()
  State.load()
  local ok, err = pcall(Audio.load)
  if not ok then print("audio disabled: " .. tostring(err)) end
  Audio.setMuted(State.progress.muted == true)
  app.setScene("menu")
  print("ECHOES boot ok · relay hero hp=" .. tostring(State.relay.hero.hp)
    .. " power=" .. tostring(State.relay.power) .. " map=" .. tostring(State.relay.map ~= nil))
end

function love.update(dt)
  dt = math.min(dt, 1 / 30)
  app.time = app.time + dt
  if app.scene and app.scene.update then app.scene.update(app, dt) end
  runSelftest(dt)
end

function love.draw()
  local s, ox, oy = util.viewport()
  app.canvas = app.canvas or love.graphics.newCanvas(util.W, util.H)
  love.graphics.setCanvas(app.canvas)
  love.graphics.clear(0, 0, 0, 1)
  love.graphics.push()
  love.graphics.scale(1, 1)
  if app.scene and app.scene.draw then app.scene.draw(app) end
  love.graphics.pop()
  love.graphics.setCanvas()

  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(app.canvas, ox / s, oy / s, 0, 1, 1)

  if app.pendingShot then
    local name = app.pendingShot
    app.pendingShot = nil
    local dir = os.getenv("ECHOES_SHOTS") or "/tmp"
    local ok, img = pcall(app.canvas.newImageData, app.canvas)
    local ok2, png = false, nil
    if ok and img then
      ok2, png = pcall(img.encode, img, "png")
      if ok2 and type(png) ~= "string" then
        ok2, png = pcall(png.getString, png)
      end
    end
    if ok2 and png then
      local f = io.open(dir .. "/" .. name .. ".png", "wb")
      if f then f:write(png) f:close() print("SHOT " .. name) end
    else
      print("SHOT_FAIL " .. name .. " " .. tostring(png))
    end
  end
end

function love.resize(w, h) end

-- ---------------------------------------------------------------- input
local function handleUIButton(id)
  if not id then return false end
  Audio.play("click")
  if app.sceneName == "arena" then
    if id == "resume" then
      Arena.paused = false
    elseif id == "quit" or id == "menu" then
      app.setScene("menu")
    elseif id == "again" then
      Arena.keypressed(app, "space")
    end
    return true
  end
  return false
end

function love.keypressed(key)
  if key == "f11" then
    love.window.setFullscreen(not love.window.getFullscreen())
    return
  end
  if app.scene and app.scene.keypressed then app.scene.keypressed(app, key) end
end

function love.mousepressed(x, y, button)
  if button ~= 1 then return end
  app.pointer = pointerFrom(x, y)
  local id = ui.press(app.pointer)
  if handleUIButton(id) then return end
  if app.scene and app.scene.mousepressed then app.scene.mousepressed(app, x, y, button) end
end

function love.mousereleased(x, y, button)
  if button ~= 1 then return end
  app.pointer = pointerFrom(x, y)
  local id = ui.release(app.pointer)
  handleUIButton(id)
  app.pointer = nil
end

function love.mousemoved(x, y)
  app.pointer = pointerFrom(x, y)
end

function love.touchpressed(id, x, y)
  local px, py = love.touch.getPosition(id)
  app.pointer = pointerFrom(px, py)
  local hit = ui.press(app.pointer)
  if handleUIButton(hit) then return end
  if app.scene and app.scene.touchpressed then app.scene.touchpressed(app, px, py) end
end

function love.touchreleased(id, x, y)
  local px, py = love.touch.getPosition(id)
  app.pointer = pointerFrom(px, py)
  local hit = ui.release(app.pointer)
  handleUIButton(hit)
  app.pointer = nil
end

function love.focus(focused)
  if not focused and app.sceneName == "arena" and Arena.run and not Arena.run.over then
    Arena.paused = true
  end
end

return app
