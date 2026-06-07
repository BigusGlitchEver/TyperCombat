-- src/queue_display.lua
-- Draws the attack queue as a stack of text above the input box.
--
-- Layout (bottom = closest to input box, top = furthest):
--   [active attack phrase]   100% size, black  — currently in setup or cooldown
--   [queue[1] phrase]         85% size, dark grey — next to fire
--   [queue[2] phrase]         75% size, dark grey
--   [queue[3+] phrases]       65% size, dark grey (capped)
--
-- Only ui.lua calls this module; all drawing is self-contained here.

local config = require 'src.config'
local lg     = love.graphics
local qdisp  = {}

local fFull, f85, f75, f65

function qdisp.load()
  fFull = lg.newFont(18)
  f85   = lg.newFont(15)
  f75   = lg.newFont(14)
  f65   = lg.newFont(12)
end

local function fontForIndex(i)
  -- i = position from front of queue (1 = next to fire)
  if i == 1 then return f85
  elseif i == 2 then return f75
  else return f65 end
end

function qdisp.draw(game)
  local W = config.WIN_W
  local H = config.WIN_H
  local ih = 40
  local iy = H - ih - 8   -- top edge of input box (matches ui.lua)
  local lineGap = 3

  -- build ordered entry list: active at bottom, queue above
  -- entries = { { phrase, font, alpha } }, index 1 = bottom (closest to input)
  local entries = {}

  -- active: move currently in setup (COMMITTED, player attacking)
  -- or in cooldown (just landed, bar 2 draining)
  local activePhrase = nil
  if game.phase == 'COMMITTED' and game.attacker == 'player'
     and game.pState.committedMove then
    activePhrase = game.pState.committedMove.phrase
  elseif game.stateBar.mode == 'cooldown' and game.lastResolvedPlayerPhrase then
    activePhrase = game.lastResolvedPlayerPhrase
  end

  if activePhrase then
    entries[#entries + 1] = { phrase = activePhrase, font = fFull, color = config.colors.ink }
  end

  -- queued entries: queue[1] is next to fire → sits just above active
  for i = 1, #game.attackQueue do
    entries[#entries + 1] = {
      phrase = game.attackQueue[i].phrase,
      font   = fontForIndex(i),
      color  = { 0.35, 0.35, 0.35 },
    }
  end

  -- draw from bottom up (entries[1] closest to input box)
  local curY = iy
  for i = 1, #entries do
    local e  = entries[i]
    local fh = e.font:getHeight()
    curY = curY - fh - lineGap
    if curY < 0 then break end   -- stop at screen top
    lg.setFont(e.font)
    local c = e.color
    lg.setColor(c[1], c[2], c[3])
    lg.print(e.phrase, 18, curY)
  end
end

return qdisp
