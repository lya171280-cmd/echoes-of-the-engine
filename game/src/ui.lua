-- ECHOES OF THE ENGINE — immediate-mode UI + text helpers
local util = require "src.util"

local UI = {}
local hovered = nil
local pressed = nil
local click_id = nil
local touch = {}

local fonts = {}

function UI.load()
  local sizes = { 14, 16, 18, 22, 28, 40, 64 }
  for _, s in ipairs(sizes) do
    fonts[s] = love.graphics.newFont(s)
    fonts[s]:setFilter("linear", "linear")
  end
  UI.f = fonts
end

function UI.font(size)
  local best, bestd = 16, math.huge
  for s in pairs(fonts) do
    local d = math.abs(s - size)
    if d < bestd then best, bestd = s, d end
  end
  return fonts[best]
end

function UI.screenScale()
  local s = util.viewport()
  return s
end

-- hit testing written in *world* coordinates (960x540)
function UI.pointIn(px, py, x, y, w, h)
  local wx, wy = util.toWorld(px, py)
  return util.inRect(wx, wy, x, y, w, h)
end

function UI.begin(pointer)
  hovered = nil
  if pointer then
    for _, b in ipairs(UI.buttons or {}) do
      if UI.pointIn(pointer.x, pointer.y, b.x, b.y, b.w, b.h) then
        hovered = b.id
      end
    end
  end
end

function UI.press(pointer)
  if not pointer then return end
  for _, b in ipairs(UI.buttons or {}) do
    if UI.pointIn(pointer.x, pointer.y, b.x, b.y, b.w, b.h) then
      pressed = b.id
      return b.id
    end
  end
  pressed = nil
  return nil
end

function UI.release(pointer)
  if not pointer or not pressed then pressed = nil; return nil end
  local hit = nil
  for _, b in ipairs(UI.buttons or {}) do
    if b.id == pressed and UI.pointIn(pointer.x, pointer.y, b.x, b.y, b.w, b.h) then
      hit = b.id
    end
  end
  pressed = nil
  return hit
end

function UI.button(id, label, x, y, w, h, opts)
  opts = opts or {}
  UI.buttons = UI.buttons or {}
  UI.buttons[#UI.buttons + 1] = { id = id, x = x, y = y, w = w, h = h }
  local hover = hovered == id
  local down = pressed == id
  local c = util.colors
  local bg = opts.primary and { 0.10, 0.35, 0.55 } or { 0.055, 0.09, 0.16 }
  local edge = opts.primary and { 0.30, 0.75, 1.0 } or c.panelEdge
  if hover then
    bg = opts.primary and { 0.14, 0.46, 0.70 } or { 0.09, 0.15, 0.26 }
    edge = opts.primary and { 0.55, 0.90, 1.0 } or { 0.26, 0.40, 0.62 }
  end
  if down then bg = { bg[1] * 0.7, bg[2] * 0.7, bg[3] * 0.78 } end

  local oy = down and 2 or 0
  love.graphics.setColor(bg[1], bg[2], bg[3], 1)
  love.graphics.rectangle("fill", x, y + oy, w, h, 10, 10)
  love.graphics.setColor(edge[1], edge[2], edge[3], 1)
  love.graphics.setLineWidth(opts.primary and 2 or 1.5)
  love.graphics.rectangle("line", x, y + oy, w, h, 10, 10)

  love.graphics.setFont(UI.font(opts.size or 16))
  love.graphics.setColor(c.ink[1], c.ink[2], c.ink[3], 1)
  local tw = love.graphics.getFont():getWidth(label)
  love.graphics.printf(label, x, y + (h - love.graphics.getFont():getHeight()) * 0.5 - 1 + oy, w, "center")
  return hover, down
end

function UI.panel(x, y, w, h, alpha)
  local c = util.colors
  love.graphics.setColor(c.panel[1], c.panel[2], c.panel[3], alpha or 0.92)
  love.graphics.rectangle("fill", x, y, w, h, 14, 14)
  love.graphics.setColor(c.panelEdge[1], c.panelEdge[2], c.panelEdge[3], 1)
  love.graphics.setLineWidth(1.5)
  love.graphics.rectangle("line", x, y, w, h, 14, 14)
end

function UI.text(str, x, y, opts)
  opts = opts or {}
  love.graphics.setFont(UI.font(opts.size or 16))
  local col = opts.color or util.colors.ink
  love.graphics.setColor(col[1], col[2], col[3], opts.alpha or 1)
  local mode = opts.align or "left"
  if mode == "center" then
    love.graphics.printf(str, x, y, opts.width or util.W, "center")
  elseif mode == "right" then
    local w = opts.width or util.W
    local tw = love.graphics.getFont():getWidth(str)
    love.graphics.printf(str, x + w - tw, y, tw, "left")
  else
    love.graphics.print(str, x, y)
  end
end

function UI.label(str, x, y, size, color, alpha)
  UI.text(str, x, y, { size = size, color = color, alpha = alpha })
end

function UI.progressBar(x, y, w, h, ratio, color, bg)
  ratio = util.clamp(ratio, 0, 1)
  love.graphics.setColor(0.02, 0.03, 0.06, 1)
  love.graphics.rectangle("fill", x, y, w, h, h * 0.5, h * 0.5)
  love.graphics.setColor(0.10, 0.15, 0.25, 1)
  love.graphics.rectangle("fill", x, y, w, h, h * 0.5, h * 0.5)
  if ratio > 0 then
    local c = color or util.colors.gold
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.rectangle("fill", x, y, math.max(h, w * ratio), h, h * 0.5, h * 0.5)
  end
end

function UI.hearts(x, y, count, total, size)
  size = size or 13
  for i = 1, total do
    local cx = x + (i - 1) * (size * 2.1)
    local filled = i <= count
    love.graphics.setColor(filled and 0.98 or 0.18, filled and 0.33 or 0.22, filled and 0.42 or 0.30, 1)
    local s = size
    love.graphics.circle("fill", cx - s * 0.38, y, s * 0.42)
    love.graphics.circle("fill", cx + s * 0.38, y, s * 0.42)
    love.graphics.polygon("fill", cx - s * 0.78, y + s * 0.15, cx + s * 0.78, y + s * 0.15, cx, y + s * 1.05)
  end
end

function UI.coin(x, y, r)
  love.graphics.setColor(1, 0.72, 0.24, 0.22)
  love.graphics.circle("fill", x, y, r * 1.55)
  love.graphics.setColor(1, 0.84, 0.36, 1)
  love.graphics.circle("fill", x, y, r)
  love.graphics.setColor(1, 0.97, 0.82, 0.95)
  love.graphics.circle("fill", x - r * 0.25, y - r * 0.25, r * 0.32)
end

local function wrapText(str, font, width)
  local words, lines, line = {}, {}, ""
  for word in str:gmatch("%S+") do
    local attempt = (line == "" and word) or (line .. " " .. word)
    if font:getWidth(attempt) > width and line ~= "" then
      lines[#lines + 1] = line
      line = word
    else
      line = attempt
    end
  end
  if line ~= "" then lines[#lines + 1] = line end
  for i, l in ipairs(lines) do words[i] = l end
  return words
end

-- typewriter dialogue box with [space] to continue
function UI.dialogue(lines, index, revealed, x, y, w, h, speaker)
  UI.panel(x, y, w, h)
  local pad = 20
  local font = UI.font(18)
  love.graphics.setFont(font)
  if speaker then
    love.graphics.setColor(0.451, 0.902, 1.0, 1)
    love.graphics.print(speaker, x + pad, y + pad - 2)
  end
  local body = lines[index] or ""
  local shown = body:sub(1, math.floor(revealed))
  local wrapped = wrapText(shown, font, w - pad * 2)
  love.graphics.setColor(0.88, 0.94, 1.0, 1)
  for i, l in ipairs(wrapped) do
    love.graphics.print(l, x + pad, y + pad + 26 + (i - 1) * (font:getHeight() + 4))
  end
  if revealed >= #body then
    local blink = 0.5 + 0.5 * math.sin(util.time() * 5)
    love.graphics.setColor(0.45, 0.90, 1.0, blink)
    love.graphics.print("▸", x + w - pad - 12, y + h - pad - 18)
  end
end

function UI.resetButtons()
  UI.buttons = {}
  hovered, pressed = nil, nil
end

return UI
