# CHUNK 6 — Queue Stack Display (src/queue_display.lua + ui.lua hookup)
# Visualizes the attack queue as stacked text above the input box.

## CONTEXT

TyperCombat is a Love2D/Lua game. Chunks 1–5 are complete:
- Attack queue lives in game.attackQueue (list of move tables)
- The currently resolving player attack is visible via game.pState.committedMove
  when phase == 'COMMITTED' and game.attacker == 'player'
- The input box is drawn in ui.lua at the bottom of the screen

Create ONE new file: `src/queue_display.lua`
Then make ONE small edit to `src/ui.lua` to call it.
Do not touch game.lua or any other file.

Lua style: modular. queue_display.lua owns all queue stack drawing.

---

## TASK 1 — Create src/queue_display.lua

```lua
-- src/queue_display.lua
-- Draws the queued attack stack above the input box.
--
-- Layout (bottom to top):
--   [input box]                        ← ui.lua draws this
--   [active attack phrase]             ← 100% size, black, currently resolving
--   [queue[1] phrase]                  ← 85% size, dark grey
--   [queue[2] phrase]                  ← 75% size, dark grey
--   [queue[3+] phrases]                ← 65% size, dark grey (capped)

local config  = require 'src.config'
local lg      = love.graphics
local qdisp   = {}

-- Font cache — created once in qdisp.load()
local fFull, f85, f75, f65

function qdisp.load(baseFont)
  -- baseFont is ui.font (size 18); derive scaled sizes
  -- Love2D doesn't scale fonts by fraction, so create explicit sizes
  fFull = lg.newFont(18)
  f85   = lg.newFont(15)
  f75   = lg.newFont(14)
  f65   = lg.newFont(12)
end

local function setColor(c, a)
  lg.setColor(c[1], c[2], c[3], a or 1)
end

function qdisp.draw(game)
  local W = config.WIN_W
  local H = config.WIN_H

  -- Input box position (matches ui.lua)
  local ih = 40
  local iy = H - ih - 8   -- top of input box

  -- Build the display list: active (resolving) + queued
  -- Active: the move currently in setup/cooldown (player is attacker, COMMITTED)
  local activePhrase = nil
  if game.phase == 'COMMITTED' and game.attacker == 'player'
     and game.pState.committedMove then
    activePhrase = game.pState.committedMove.phrase
  elseif game.stateBar and game.stateBar.mode == 'cooldown'
     and game.attackerMove and game.lastResolvedPlayerPhrase then
    -- show the phrase that just landed during its cooldown
    activePhrase = game.lastResolvedPlayerPhrase
  end

  -- Stack entries: active at bottom (closest to input), queue above
  -- Draw upward from just above the input box
  local lineGap = 4   -- px between lines

  local curY = iy    -- will move upward as we add entries

  -- Queue entries (drawn first so active ends up closest to input)
  -- Collect all entries to draw so we can position them
  local entries = {}  -- { phrase, font, color }

  -- Add queued entries (in reverse order — last queued at top)
  for i = #game.attackQueue, 1, -1 do
    local phrase = game.attackQueue[i].phrase
    local font
    local idx = (#game.attackQueue - i + 1)   -- 1 = next to fire, higher = further back
    if idx == 1 then font = f85
    elseif idx == 2 then font = f75
    else font = f65 end
    table.insert(entries, 1, { phrase = phrase, font = font, color = {0.35, 0.35, 0.35} })
  end

  -- Active phrase at the very bottom of the stack
  if activePhrase then
    table.insert(entries, { phrase = activePhrase, font = fFull, color = config.colors.ink })
  end

  -- Draw entries from bottom up (last entry in list = closest to input box)
  -- Start from just above the input box
  curY = iy
  for i = #entries, 1, -1 do
    local e   = entries[i]
    local fh  = e.font:getHeight()
    curY = curY - fh - lineGap
    if curY < 0 then break end   -- don't draw above screen top
    lg.setFont(e.font)
    lg.setColor(e.color[1], e.color[2], e.color[3])
    lg.printf(e.phrase, 18, curY, W - 36, 'left')
  end
end

return qdisp
```

---

## TASK 2 — Track last resolved player phrase

For the cooldown phase display (showing the phrase that just landed while
cooldown bar drains), add one field to game.lua:

In `Game:initialize` and `Game:restart`, add:
```lua
self.lastResolvedPlayerPhrase = nil
```

In `Game:resolve()`, when the player was the attacker, store the phrase:
```lua
if atkSide == 'player' and self.attackerMove then
  self.lastResolvedPlayerPhrase = self.attackerMove.phrase
end
```

In `Game:toIdle()`, clear it:
```lua
self.lastResolvedPlayerPhrase = nil
```

---

## TASK 3 — Hook into src/ui.lua

At the top of ui.lua, add:
```lua
local qdisp = require 'src.queue_display'
```

In `ui.load()`, add:
```lua
  qdisp.load(ui.font)
```

In `ui.draw(game)`, just BEFORE the input box drawing block (find the line
`local ih = 40`), add:
```lua
  -- attack queue stack (drawn below bars, above input box)
  qdisp.draw(game)
```

---

## DEFINITION OF DONE

- When player commits an attack, the phrase appears above the input box
  at full size in black while setup/cooldown runs
- When player queues attacks, queued phrases appear above the active phrase,
  each slightly smaller (85% → 75% → 65% capped)
- The stack is ordered: active at bottom, next-to-fire above it, etc.
- Entries disappear from the stack as attacks resolve
- When no attack is in progress and queue is empty, nothing is drawn above
  the input box (READY tag from bars.lua still shows above the bars)
- No hard cap on queue entries shown (stops at screen top)
- No other files changed beyond src/queue_display.lua (new) and
  src/ui.lua (small edits) and the lastResolvedPlayerPhrase field in game.lua
