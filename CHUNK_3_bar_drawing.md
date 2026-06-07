# CHUNK 3 — Bar Drawing (new src/bars.lua + ui.lua hookup)
# Creates the two vertical bars as a self-contained module.

## CONTEXT

TyperCombat is a Love2D/Lua game. Chunks 1 and 2 are complete:
- moves.lua has setupTime/cooldownTime/blockDuration/attackDelay fields
- config.lua has BAR_W, BAR_H, BAR_GAP, BAR_MAX_SECONDS, bar colors
- game.lua has setupBar / stateBar / blockActive state, updated each frame

Create ONE new file: `src/bars.lua`
Then make ONE small edit to `src/ui.lua` to call it.
Do not touch game.lua, moves.lua, config.lua, or any other file.

Lua style: modular. The bars module owns all bar drawing. ui.lua just calls it.

---

## TASK 1 — Create src/bars.lua

```lua
-- src/bars.lua
-- Draws the two vertical timer bars above the player.
-- Bar 1 (left):  setup bar — red, drains during attack windup
-- Bar 2 (right): state bar — grey cooldown OR blue block, never both
-- Also draws the READY tag when both bars are empty.

local config = require 'src.config'
local lg     = love.graphics
local bars   = {}

local function setColor(c, a)
  lg.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

-- Draw one vertical bar. frac = filled fraction (0..1). color = fill color.
local function drawBar(x, y, w, h, frac, fillColor)
  frac = math.max(0, math.min(1, frac))

  -- background
  setColor(config.colors.barEmpty)
  lg.rectangle('fill', x, y, w, h)

  -- fill (grows upward from bottom)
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
    setColor(config.colors.ink, 0.35)
    lg.line(x, tickY, x + w, tickY)
  end
end

-- Small starburst icon (BAM shape) with clock inside, centered at (cx, cy).
local function drawBamIcon(cx, cy, color)
  setColor(color)
  -- starburst: alternating outer/inner radius
  local pts, n = {}, 14  -- 7 spikes = 14 points
  local ro, ri = 9, 5
  for i = 0, n - 1 do
    local ang = (i / n) * math.pi * 2 - math.pi / 2
    local r   = (i % 2 == 0) and ro or ri
    pts[#pts + 1] = cx + math.cos(ang) * r
    pts[#pts + 1] = cy + math.sin(ang) * r
  end
  lg.polygon('fill', pts)
  -- clock face (circle outline)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.circle('line', cx, cy, 4)
  -- clock hands
  lg.line(cx, cy, cx, cy - 3)       -- hour hand (up)
  lg.line(cx, cy, cx + 2, cy + 1)   -- minute hand (right-ish)
end

-- Shield icon with clock inside, centered at (cx, cy).
local function drawShieldIcon(cx, cy, color)
  setColor(color)
  -- shield: simple rounded pentagon approximation via polygon
  local pts = {
    cx - 7, cy - 8,
    cx + 7, cy - 8,
    cx + 7, cy + 1,
    cx,     cy + 9,
    cx - 7, cy + 1,
  }
  lg.polygon('fill', pts)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.polygon('line', pts)
  -- clock
  lg.circle('line', cx, cy - 1, 4)
  lg.line(cx, cy - 1, cx, cy - 4)
  lg.line(cx, cy - 1, cx + 2, cy)
end

-- Plain clock icon, centered at (cx, cy).
local function drawClockIcon(cx, cy, color)
  setColor(color)
  lg.circle('fill', cx, cy, 7)
  setColor(config.colors.ink)
  lg.setLineWidth(1)
  lg.circle('line', cx, cy, 7)
  lg.line(cx, cy, cx, cy - 4)
  lg.line(cx, cy, cx + 3, cy + 1)
end

function bars.draw(game)
  local bw   = config.BAR_W
  local bh   = config.BAR_H
  local gap  = config.BAR_GAP
  local maxS = config.BAR_MAX_SECONDS

  -- position: centered above the player, sitting just above their head
  local fig    = game.player
  local figTop = config.GROUND_Y - config.FIGHTER_H - (fig.yOffset or 0)
  local totalW = bw * 2 + gap
  local barX1  = fig.x - totalW / 2          -- bar 1 left edge
  local barX2  = barX1 + bw + gap            -- bar 2 left edge
  local barY   = figTop - bh - 28            -- top of both bars
  local iconY  = barY + bh + 14             -- icon center below bars

  -- BAR 1: setup bar (red)
  local s1frac = (game.setupBar.total > 0)
    and (game.setupBar.remaining / math.max(game.setupBar.total, maxS))
    or 0
  -- clamp frac to remaining/maxS for proper 5s scale
  s1frac = math.max(0, math.min(1, game.setupBar.remaining / maxS))
  drawBar(barX1, barY, bw, bh, s1frac, config.colors.barSetup)

  -- BAR 1 icon: BAM starburst (always shown)
  drawBamIcon(barX1 + bw / 2, iconY, config.colors.barSetup)

  -- BAR 2: state bar (cooldown = grey, block = blue, none = empty)
  local s2frac  = math.max(0, math.min(1, game.stateBar.remaining / maxS))
  local s2color = game.stateBar.mode == 'block'
    and config.colors.barBlock
    or  config.colors.barCooldown

  drawBar(barX2, barY, bw, bh, s2frac, s2color)

  -- BAR 2 icon: depends on mode
  if game.stateBar.mode == 'block' then
    drawShieldIcon(barX2 + bw / 2, iconY, config.colors.barBlock)
  elseif game.stateBar.mode == 'cooldown' then
    drawClockIcon(barX2 + bw / 2, iconY, config.colors.barCooldown)
  end

  -- READY TAG: shown when both bars are empty and player is idle
  local setupEmpty   = game.setupBar.remaining <= 0
  local stateEmpty   = game.stateBar.mode == 'none'
  local noLock       = game.clock >= game.pCooldownUntil
  local idlePhase    = game.phase == 'IDLE'
  if setupEmpty and stateEmpty and noLock and idlePhase then
    setColor(config.colors.ready)
    lg.setFont(love.graphics.newFont(11))  -- small font for READY tag
    lg.printf('READY', barX1, barY - 18, totalW, 'center')
  end
end

return bars
```

---

## TASK 2 — Hook bars into src/ui.lua

At the top of ui.lua, add the require:
```lua
local bars = require 'src.bars'
```

In `ui.draw(game)`, find the existing windup bar drawing block:
```lua
  -- windup countdown bars (or bomb charger when player has bomb in flight)
  if game.phase == 'COMMITTED' and game.attacker == 'player'
     and game.attackerMove and game.attackerMove.type == 'bomb' then
    drawBombBar(game)
  else
    drawWindupBar(game.player, game.pState, game)
  end
  drawWindupBar(game.ai, game.aState, game)
```

Replace it with:
```lua
  -- draw the two player timer bars (new system)
  bars.draw(game)

  -- AI windup bar still uses old system (unchanged)
  drawWindupBar(game.ai, game.aState, game)

  -- bomb charger when player has bomb in flight
  if game.phase == 'COMMITTED' and game.attacker == 'player'
     and game.attackerMove and game.attackerMove.type == 'bomb' then
    drawBombBar(game)
  end
```

The old `drawWindupBar` for the PLAYER is now replaced by `bars.draw`.
The AI `drawWindupBar` stays.
`drawWindupBar` and its helper remain in ui.lua — just don't call it for the player anymore.

---

## NOTES ON MODULARITY

bars.lua is intentionally self-contained:
- It requires only config (no game logic)
- All icon drawing is local functions inside bars.lua
- ui.lua stays clean — one call to bars.draw(game)
- If bar style changes later, only bars.lua needs editing

The READY tag font should ideally come from ui.font (shared font) rather than
creating a new font each frame. If ui.font is accessible, pass it in or
store bars.font = lg.newFont(11) in a bars.load() function called from ui.load().

---

## DEFINITION OF DONE

- Game launches; two vertical bars visible above player at all times
- Bar 1 fills red and drains during attack windup
- Bar 2 fills grey during cooldown, blue during block (block not reworked yet — grey only for now)
- Both bars show tick marks at 1-second intervals
- BAM icon visible below bar 1; clock icon visible below bar 2 during cooldown
- READY text appears above bars when both are empty and phase is IDLE
- AI still has its existing amber windup bar below it (unchanged)
- No other files changed beyond src/bars.lua (new) and src/ui.lua (small edits)
