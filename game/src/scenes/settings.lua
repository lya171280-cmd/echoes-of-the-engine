-- ECHOES OF THE ENGINE — settings (sound, reset, credits)
local util = require "src.util"
local ui = require "src.ui"
local State = require "src.state"
local Audio = require "src.audio"

local Settings = {}
local confirm_reset = false

function Settings.enter(app)
  Settings.app = app
  confirm_reset = false
end

function Settings.update(app, dt) end

function Settings.draw(app)
  love.graphics.clear(0.016, 0.023, 0.047, 1)
  local c = util.colors
  ui.text("SETTINGS", 0, 60, { size = 40, align = "center" })
  ui.panel(util.W * 0.5 - 230, 140, 460, 320)

  ui.resetButtons()
  ui.begin(app.pointer)

  local muted = State.progress.muted
  ui.text("AUDIO", util.W * 0.5 - 200, 168, { size = 15, color = c.ember })
  if ui.button("audio", muted and "SOUND: OFF" or "SOUND: ON", util.W * 0.5 - 200, 196, 400, 44) then
    State.progress.muted = not muted
    Audio.setMuted(State.progress.muted)
    State.save()
    Audio.play("click")
  end

  ui.text("PROGRESS", util.W * 0.5 - 200, 262, { size = 15, color = c.ember })
  local p = State.progress
  ui.text(string.format("best %d · shards %d · victories %d · runs %d",
    p.best_score or 0, p.shards_total or 0, p.victories or 0, p.runs or 0),
    util.W * 0.5 - 200, 288, { size = 15, color = c.ink })

  if confirm_reset then
    ui.text("Erase all progress?", util.W * 0.5 - 200, 322, { size = 15, color = c.ember })
    if ui.button("yes", "YES, ERASE", util.W * 0.5 - 200, 346, 190, 40) then
      State.progress = {
        best_score = 0, best_distance = 0, highest_season = 1, shards_total = 0,
        defeats = 0, victories = 0, runs = 0, seen_tutorial = false,
        muted = State.progress.muted, unlocked_seasons = { true },
      }
      State.save()
      confirm_reset = false
      Audio.play("click")
    end
    if ui.button("no", "KEEP", util.W * 0.5 + 10, 346, 190, 40) then
      confirm_reset = false
      Audio.play("click")
    end
  else
    if ui.button("reset", "ERASE PROGRESS", util.W * 0.5 - 200, 330, 400, 40) then
      confirm_reset = true
      Audio.play("click")
    end
  end

  ui.text("made by one agent, seven engines, no artwork files",
    0, 400, { size = 13, align = "center", color = c.dim })

  if ui.button("back", "BACK", util.W * 0.5 - 100, 430, 200, 42, { primary = true }) then
    Audio.play("click")
    app.setScene("menu")
  end
end

function Settings.keypressed(app, key)
  if key == "escape" then app.setScene("menu") end
end

function Settings.mousepressed() end
function Settings.touchpressed() end

return Settings
