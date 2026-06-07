-- src/move_card.lua
-- Draws a small move-reminder card during gameplay showing the player's
-- 3 character-specific moves (quick, range, special).
-- Positioned bottom-left, above the input box area.

local config = require 'src.config'
local lg     = love.graphics
local mc     = {}

local labelFont, phraseFont
local activeChar = nil   -- set by mc.setCharacter(char)

function mc.load()
  labelFont  = lg.newFont(10)
  phraseFont = lg.newFont(12)
end

function mc.setCharacter(char)
  activeChar = char
end

local TIER_ICONS  = { quick = '⚡', range = '➤', special = '★' }
local TIER_ORDER  = { 'quick', 'range', 'special' }
local TIER_COLORS = {
  quick   = { 0.85, 0.15, 0.15 },   -- red
  range   = { 0.15, 0.50, 0.85 },   -- blue
  special = { 0.70, 0.40, 0.00 },   -- amber
}

function mc.draw()
  if not activeChar then return end

  local W, H   = config.WIN_W, config.WIN_H
  local ih     = 40
  local iy     = H - ih - 8       -- top of input box
  local padX   = 8
  local padY   = 6
  local rowH   = 20
  local cardW  = 200
  local cardH  = padY * 2 + #TIER_ORDER * rowH + 14
  local cx     = 8                 -- left edge
  local cy     = iy - cardH - 6   -- just above input box

  -- card background
  lg.setColor(1, 1, 1, 0.88)
  lg.rectangle('fill', cx, cy, cardW, cardH, 4, 4)
  lg.setColor(0.70, 0.70, 0.70)
  lg.setLineWidth(1)
  lg.rectangle('line', cx, cy, cardW, cardH, 4, 4)

  -- character name header
  lg.setFont(labelFont)
  lg.setColor(0.30, 0.30, 0.30)
  lg.print(activeChar.name, cx + padX, cy + padY)

  -- move rows
  for i, tier in ipairs(TIER_ORDER) do
    local m   = activeChar.moves[tier]
    local ry  = cy + padY + 14 + (i - 1) * rowH
    local col = TIER_COLORS[tier]

    -- icon + label
    lg.setFont(labelFont)
    lg.setColor(col[1], col[2], col[3])
    lg.print(TIER_ICONS[tier] .. ' ' .. m.label, cx + padX, ry)

    -- phrase
    lg.setFont(phraseFont)
    lg.setColor(0.10, 0.10, 0.10)
    lg.print('"' .. m.phrase .. '"', cx + padX + 2, ry + 10)
  end
end

return mc
