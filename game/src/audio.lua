-- ECHOES OF THE ENGINE — procedural audio (no asset files, works on Android)
local Audio = {}

local sr = 44100
local sounds = {}
local music = nil
local enabled = true
local music_enabled = true
local music_timer = 0
local music_step = 0
local current_track = "menu"

local function make(duration, fn)
  local n = math.floor(sr * duration)
  local data = love.sound.newSoundData(n, sr, 16, 1)
  for i = 0, n - 1 do
    local t = i / sr
    local v = fn(t, i / n)
    data:setSample(i, math.max(-1, math.min(1, v)))
  end
  return love.audio.newSource(data, "static")
end

local function env(t, attack, decay, sustain_time, release, total)
  if t < attack then return t / attack end
  if t < attack + decay then return 1 - (1 - sustain_time) * ((t - attack) / decay) end
  if t < total - release then return sustain_time end
  return math.max(0, (total - t) / release) * sustain_time
end

function Audio.load()
  local ok = pcall(function()
    sounds.jump = make(0.16, function(t, p)
      local f = 440 + 520 * math.pow(1 - p, 2.2)
      return math.sin(t * f * 6.283) * env(t, 0.004, 0.05, 0.5, 0.09, 0.16) * 0.22
    end)
    sounds.shard = make(0.34, function(t, p)
      local f1, f2 = 1180, 1760
      local e = env(t, 0.003, 0.08, 0.25, 0.2, 0.34)
      return (math.sin(t * f1 * 6.283) * 0.6 + math.sin(t * f2 * 6.283) * 0.4) * e * 0.2
    end)
    sounds.hit = make(0.42, function(t, p)
      local noise = (love.math.random() * 2 - 1) * math.pow(1 - p, 3.5)
      local thump = math.sin(t * (150 - 90 * p) * 6.283) * math.pow(1 - p, 2)
      return (noise * 0.35 + thump * 0.7) * 0.42
    end)
    sounds.land = make(0.1, function(t, p)
      return math.sin(t * (220 - 120 * p) * 6.283) * math.pow(1 - p, 2) * 0.14
    end)
    sounds.click = make(0.07, function(t, p)
      return math.sin(t * (900 + 300 * p) * 6.283) * math.pow(1 - p, 3) * 0.14
    end)
    sounds.victory = make(1.5, function(t, p)
      local notes = { 523.25, 659.25, 783.99, 1046.5 }
      local idx = math.min(#notes, 1 + math.floor(p * 4))
      local f = notes[idx]
      local e = math.pow(1 - p, 1.6)
      return (math.sin(t * f * 6.283) * 0.55 + math.sin(t * f * 2 * 6.283) * 0.2) * e * 0.3
    end)
    sounds.defeat = make(1.2, function(t, p)
      local f = 300 - 190 * p
      local e = math.pow(1 - p, 1.4)
      return (math.sin(t * f * 6.283) * 0.6 + math.sin(t * f * 1.5 * 6.283) * 0.25) * e * 0.3
    end)
    sounds.boss_intro = make(0.9, function(t, p)
      local f = 70 + 40 * p
      local e = math.sin(math.floor(p * 8) * math.pi) ^ 2
      return math.sin(t * f * 6.283) * e * math.pow(1 - p, 1.2) * 0.4
    end)

    -- looping pad: low, slow, mysterious. Built from two detuned sines + noise.
    local dur = 4.0
    local n = math.floor(sr * dur)
    local data = love.sound.newSoundData(n, sr, 16, 1)
    local notes = { 110, 164.81, 130.81, 98 }
    for i = 0, n - 1 do
      local t = i / sr
      local step = math.floor(t / (dur / #notes)) + 1
      local f = notes[math.min(#notes, step)]
      local fade = math.sin(t / dur * math.pi)
      local v = math.sin(t * f * 6.283) * 0.36
        + math.sin(t * f * 1.5 * 6.283) * 0.14
        + math.sin(t * f * 2.01 * 6.283) * 0.05
      data:setSample(i, v * fade * 0.5)
    end
    music = love.audio.newSource(data, "static")
    music:setLooping(true)
    music:setVolume(0.45)
  end)
  if not ok then enabled = false end
  Audio.setMuted(false)
end

function Audio.setMuted(muted)
  enabled = not muted
  if music then
    if enabled and music_enabled then music:play() else music:pause() end
  end
end

function Audio.play(name, pitch)
  if not enabled then return end
  local s = sounds[name]
  if not s then return end
  local inst = s:clone()
  inst:setVolume(0.9)
  if pitch then inst:setPitch(pitch) end
  inst:play()
end

function Audio.setTrack(name)
  current_track = name
end

return Audio
