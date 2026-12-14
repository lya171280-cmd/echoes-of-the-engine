-- ECHOES OF THE ENGINE — LÖVE configuration (desktop + Android)
function love.conf(t)
  t.identity = "echoes-of-the-engine"
  t.version = "11.4"
  t.console = false
  t.window.title = "Echoes of the Engine"
  t.window.width = 960
  t.window.height = 540
  t.window.resizable = true
  t.window.minwidth = 480
  t.window.minheight = 270
  t.window.vsync = 1
  t.window.msaa = 2
  t.modules.physics = false
  t.modules.joystick = false
  t.modules.video = false
end
