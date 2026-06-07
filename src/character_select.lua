-- src/character_select.lua
-- Character selection screen shown before the match.
-- Default character is pre-highlighted; player can cycle with left/right and
-- confirm with Enter. Pressing Enter on the default works immediately.

local config     = require 'src.config'
local characters = require 'src.characters'

local lg = love.graphics
local cs = {}

local font, bigFont, smallFont
local selectedIndex = 1   -- default: first character in roster

function cs.load()
  font      = lg.newFont(18)
  bigFont   = lg.newFont(28)
  smallFont = lg.newFont(13)
end

function cs.keypressed(key, onConfirm)
  if key == 'left' or key == 'a' then
    selectedIndex = ((selectedIndex - 2) % #characters.list) + 1
  elseif key == 'right' or key == 'd' then
    selectedIndex = (selectedIndex % #characters.list) + 1
  elseif key == 'return' or key == 'kpenter' then
    onConfirm(characters.list[selectedIndex])
  end
end

function cs.draw()
  local W, H = config.WIN_W, config.WIN_H
  local list  = characters.list
  local n     = #list
  local cardW = 180
  local cardH = 220
  local gap   = 24
  local totalW = n * cardW + (n - 1) * gap
  local startX = (W - totalW) / 2
  local cardY  = (H - cardH) / 2 - 20

  -- title
  lg.setFont(bigFont)
  lg.setColor(0, 0, 0)
  lg.printf('Choose Your Fighter', 0, cardY - 60, W, 'center')

  -- character cards
  for i, char in ipairs(list) do
    local x    = startX + (i - 1) * (cardW + gap)
    local sel  = (i == selectedIndex)

    -- card background
    if sel then
      lg.setColor(0.95, 0.95, 0.80)
    else
      lg.setColor(0.90, 0.90, 0.90)
    end
    lg.rectangle('fill', x, cardY, cardW, cardH, 8, 8)

    -- card border
    if sel then
      lg.setColor(0.85, 0.15, 0.15)
      lg.setLineWidth(3)
    else
      lg.setColor(0.60, 0.60, 0.60)
      lg.setLineWidth(1)
    end
    lg.rectangle('line', x, cardY, cardW, cardH, 8, 8)
    lg.setLineWidth(1)

    -- face / emoji
    lg.setFont(bigFont)
    lg.setColor(0, 0, 0)
    lg.printf(char.face or '(?)', x, cardY + 20, cardW, 'center')

    -- name
    lg.setFont(font)
    lg.printf(char.name, x + 8, cardY + 72, cardW - 16, 'center')

    -- tagline
    lg.setFont(smallFont)
    lg.setColor(0.35, 0.35, 0.35)
    lg.printf(char.tagline, x + 10, cardY + 106, cardW - 20, 'center')

    -- move list
    local my = cardY + 148
    local tiers = { 'quick', 'range', 'special' }
    local labels = { '⚡', '➤', '★' }
    for j, tier in ipairs(tiers) do
      local m = char.moves[tier]
      lg.setFont(smallFont)
      lg.setColor(0.20, 0.20, 0.20)
      lg.print(labels[j] .. ' ' .. m.phrase, x + 10, my + (j - 1) * 18)
    end

    -- selected indicator
    if sel then
      lg.setFont(smallFont)
      lg.setColor(0.85, 0.15, 0.15)
      lg.printf('▼ ENTER to fight ▼', x, cardY + cardH + 8, cardW, 'center')
    end
  end

  -- arrow hint
  lg.setFont(smallFont)
  lg.setColor(0.50, 0.50, 0.50)
  lg.printf('← → to choose', 0, cardY + cardH + 36, W, 'center')
end

function cs.selected()
  return characters.list[selectedIndex]
end

return cs
