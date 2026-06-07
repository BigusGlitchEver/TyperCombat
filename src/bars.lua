-- src/bars.lua
-- Draws the two vertical timer bars above the player.
--
--   Bar 1 (left):  setup bar — red, drains during attack windup
--   Bar 2 (right): state bar — grey cooldown OR blue block, never both
--
-- Also draws the READY tag when both bars are completely empty.
-- All drawing is self-contained here; ui.lua just calls bars.draw(game).

local config = require 'src.config'
local lg     = love.graphics
local bars   = {}

-- font created in bars.load()
local readyFont

function bars.load()
  readyFont = lg.newFont(11)
end

-- ===== helpers =====================================================

local function setColor(c, a)
  lg.setColor(c[1], c[2], c[3], a or (c[4] or 1))
end

-- Draw one vertical bar at (x, y), w wide, h tall.
-- frac = filled fraction (0..1), fill grows upward from bottom.
local function drawBar(x, y, w, h, frac, fillColor)
  frac = math.max(0, math.min(1, frac))

  -- background track
  setColor(config.colors.barEmpty)
  lg.rectangle('fill', x, y, w, h)

  -- fill (bottom-up)
  if frac > 0 then
    local fillH = h * frac
    setColor(fillColor)
    lg.rectangle('fill', x, y + h - fillH, w, fillH)
  end

  -- border
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.rectangle('line', x, y, w, h)

  -- tick marks at every 1-second interval
  local maxS = config.BAR_MAX_SECONDS
  for s = 1, maxS - 1 do
    local tickY = y + h - (s / maxS) * h
    setColor(config.colors.ink, 0.25)
    lg.line(x + 1, tickY, x + w - 1, tickY)
  end
end

-- ===== icons =======================================================

-- Red spiky BAM starburst with a clock inside, centered at (cx, cy).
local function drawBamIcon(cx, cy)
  local color = config.colors.barSetup
  -- starburst: 7 spikes, alternating outer/inner radius
  local pts, n = {}, 14
  local ro, ri = 9, 5
  for i = 0, n - 1 do
    local ang = (i / n) * math.pi * 2 - math.pi / 2
    local r   = (i % 2 == 0) and ro or ri
    pts[#pts + 1] = cx + math.cos(ang) * r
    pts[#pts + 1] = cy + math.sin(ang) * r
  end
  setColor(color)
  lg.polygon('fill', pts)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.polygon('line', pts)
  -- clock face
  lg.circle('line', cx, cy, 4)
  lg.line(cx, cy, cx, cy - 3)      -- hour hand
  lg.line(cx, cy, cx + 2, cy + 1)  -- minute hand
end

-- Blue shield outline with clock inside, centered at (cx, cy).
local function drawShieldIcon(cx, cy)
  local color = config.colors.barBlock
  local pts = {
    cx - 7, cy - 8,
    cx + 7, cy - 8,
    cx + 7, cy + 1,
    cx,     cy + 9,
    cx - 7, cy + 1,
  }
  setColor(color)
  lg.polygon('fill', pts)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.polygon('line', pts)
  -- clock face inside shield
  setColor(config.colors.ink)
  lg.circle('line', cx, cy - 1, 3)
  lg.line(cx, cy - 1, cx, cy - 3)
  lg.line(cx, cy - 1, cx + 2, cy)
end

-- Grey plain clock icon, centered at (cx, cy).
local function drawClockIcon(cx, cy)
  local color = config.colors.barCooldown
  setColor(color)
  lg.circle('fill', cx, cy, 7)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.circle('line', cx, cy, 7)
  lg.line(cx, cy, cx, cy - 4)
  lg.line(cx, cy, cx + 3, cy + 1)
end

-- ===== main draw ===================================================

function bars.draw(game)
  local bw   = config.BAR_W
  local bh   = config.BAR_H
  local gap  = config.BAR_GAP
  local maxS = config.BAR_MAX_SECONDS

  -- position: above the player's head
  local fig    = game.player
  local figTop = config.GROUND_Y - config.FIGHTER_H - (fig.yOffset or 0)
  local totalW = bw * 2 + gap
  local barX1  = fig.x - totalW / 2        -- bar 1 left edge
  local barX2  = barX1 + bw + gap          -- bar 2 left edge
  local barY   = figTop - bh - 24          -- top of both bars
  local iconY  = barY + bh + 14            -- icon center below bars

  -- BAR 1: setup bar (red)
  local s1frac = math.max(0, math.min(1, game.setupBar.remaining / maxS))
  drawBar(barX1, barY, bw, bh, s1frac, config.colors.barSetup)
  drawBamIcon(barX1 + bw / 2, iconY)

  -- BAR 2: state bar
  local s2frac  = math.max(0, math.min(1, game.stateBar.remaining / maxS))
  local s2color = (game.stateBar.mode == 'block')
    and config.colors.barBlock
    or  config.colors.barCooldown
  drawBar(barX2, barY, bw, bh, s2frac, s2color)

  -- Bar 2 icon: depends on mode
  if game.stateBar.mode == 'block' then
    drawShieldIcon(barX2 + bw / 2, iconY)
  elseif game.stateBar.mode == 'cooldown' then
    drawClockIcon(barX2 + bw / 2, iconY)
  end

  -- READY TAG: both bars empty, no hard lock, player idle
  local setupEmpty = game.setupBar.remaining <= 0
  local stateEmpty = game.stateBar.mode == 'none'
  local noLock     = game.clock >= game.pCooldownUntil
  local idlePhase  = (game.phase == 'IDLE')
  if setupEmpty and stateEmpty and noLock and idlePhase then
    local font = readyFont or lg.newFont(11)
    lg.setFont(font)
    setColor(config.colors.ready)
    lg.printf('READY', barX1, barY - 16, totalW, 'center')
  end
end

return bars
