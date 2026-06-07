# PROMPT 1 — Timer Bar System + Block Rework

## CONTEXT

TyperCombat is a Love2D/Lua fighting game. Key files:
- `src/game.lua` — phase machine, input handling, all timer logic
- `src/ui.lua` — all drawing
- `src/config.lua` — all constants
- `src/moves.lua` — move data (phrase, damage, speed, type)
- `src/fighter_state.lua` — per-fighter state (hp, committedMove, landAt, etc.)

Current phase flow: IDLE → COMMITTED (windup) → RESOLVING → RESULT → IDLE

Current windup: `attackerLandAt = clock + move.speed * config.SLOW_MO_FACTOR`
Current cooldown: `pCooldownUntil` (a simple lock, no visual bar)
Current block: speed=0, instant resolution, no duration

Do NOT modify: `src/resolution.lua`, `src/ai.lua`, `src/fighter.lua`, `src/coach.lua`, `lib/middleclass.lua`

---

## GOAL

Replace the existing timer and block systems with two persistent vertical bars
drawn above the player. Rebalance all move timers. Do not touch the AI, the
resolution logic, or any drawing unrelated to the bars and input box.

---

## STEP 1 — Add timer fields to moves.lua

Add `setupTime` and `cooldownTime` (seconds, real-time, already accounting
for slow-mo — remove SLOW_MO_FACTOR multiplication from beginCommit) to
every move. Also remove the `speed` field from use in beginCommit (keep the
field in the table so resolution.lua isn't broken, but stopusing it for
timing — use `setupTime` instead).

For block: add `blockDuration` and `attackDelay` fields instead of
setupTime/cooldownTime. Block's `speed` stays 0.

New timing values — none may exceed 5.0:

```lua
{ phrase = "jab",             setupTime = 0.5,  cooldownTime = 0.7  }
{ phrase = "low kick",        setupTime = 0.7,  cooldownTime = 0.9  }
{ phrase = "kick",            setupTime = 0.9,  cooldownTime = 1.0  }
{ phrase = "straight punch",  setupTime = 1.2,  cooldownTime = 1.3  }
{ phrase = "head butt",       setupTime = 1.0,  cooldownTime = 1.1  }
{ phrase = "high kick",       setupTime = 1.4,  cooldownTime = 1.5  }
{ phrase = "roundhouse kick", setupTime = 2.0,  cooldownTime = 2.0  }
{ phrase = "grab",            setupTime = 1.3,  cooldownTime = 1.6  }
{ phrase = "throw",           setupTime = 1.5,  cooldownTime = 1.8  }
{ phrase = "bomb",            setupTime = 1.5,  cooldownTime = 2.0  }
{ phrase = "block",           blockDuration = 3.5, attackDelay = 0.4 }
{ phrase = "dodge",           setupTime = 0,    cooldownTime = 0.3  }
{ phrase = "duck",            setupTime = 0,    cooldownTime = 0.3  }
{ phrase = "jump",            setupTime = 0,    cooldownTime = 0.3  }
```

Also add these to config.lua:
```lua
BAR_MAX_SECONDS = 5.0     -- max bar height represents this many seconds
BAR_W           = 18      -- width of each bar in px
BAR_H           = 100     -- full height of each bar in px (= 5s)
BAR_GAP         = 6       -- px gap between the two bars
```

---

## STEP 2 — New state fields in game.lua (Game:initialize)

Add these fields (alongside existing ones — do not remove anything):

```lua
-- two-bar timer state
self.setupBar    = { total = 0, remaining = 0 }   -- bar 1: setup/windup
self.stateBar    = { total = 0, remaining = 0,    -- bar 2: cooldown OR block
                     mode  = 'none' }              -- mode: 'none'|'cooldown'|'block'
self.blockActive = false   -- true while block duration is ticking on stateBar
```

---

## STEP 3 — Rework beginCommit in game.lua

Replace the line:
```lua
self.attackerLandAt = self.clock + move.speed * config.SLOW_MO_FACTOR
```
with:
```lua
self.attackerLandAt = self.clock + (move.setupTime or 0)
```

Also set bar 1 when the player commits (side == 'player' only):
```lua
if side == 'player' then
  self.setupBar.total     = move.setupTime or 0
  self.setupBar.remaining = move.setupTime or 0
end
```

---

## STEP 4 — Rework block in game.lua

When playerSubmit detects `move.type == 'block'`:
- Do NOT call beginCommit. Instead:
  - Set blockActive = true
  - stateBar.mode      = 'block'
  - stateBar.total     = move.blockDuration
  - stateBar.remaining = move.blockDuration
  - setupBar.total     = move.attackDelay
  - setupBar.remaining = move.attackDelay
  - Phase stays IDLE (player is free to type and submit attacks)
- The existing reaction system (submitReaction with block type) still handles
  the combat resolution when the AI attacks into an active block.

If player submits a valid strike/grab/bomb while blockActive == true:
- Begin that attack's setupBar normally (setupBar.total/remaining = move.setupTime)
- stateBar drains at 2× speed (set a `blockDrainFast = true` flag)
- When setupBar hits zero (hit lands): if blockActive still true:
    - blockActive = false; blockDrainFast = false
    - stateBar.mode      = 'cooldown'
    - stateBar.total     = move.cooldownTime
    - stateBar.remaining = move.cooldownTime
  If blockActive is already false when hit lands: normal cooldown start.

---

## STEP 5 — Drive bars in Game:update (game.lua)

In the update loop (after clock increment), add bar tick logic:

```lua
-- bar 1: setup bar drains while COMMITTED (already handled by phase timer)
-- just mirror remaining from attackerLandAt for the player:
if self.phase == 'COMMITTED' and self.attacker == 'player' then
  self.setupBar.remaining = math.max(0, self.attackerLandAt - self.clock)
else
  self.setupBar.remaining = 0
end

-- bar 2: state bar
if self.stateBar.mode == 'cooldown' then
  self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt)
  if self.stateBar.remaining <= 0 then
    self.stateBar.mode = 'none'
    -- pCooldownUntil should also be cleared here if still set
  end
elseif self.stateBar.mode == 'block' then
  local speed = (self.blockDrainFast) and 2 or 1
  self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt * speed)
  if self.stateBar.remaining <= 0 then
    self.blockActive    = false
    self.blockDrainFast = false
    self.stateBar.mode  = 'none'
  end
end

-- bar 1 attack-delay drain (post-block delay, not COMMITTED)
if self.blockActive and self.setupBar.remaining > 0 then
  self.setupBar.remaining = math.max(0, self.setupBar.remaining - dt)
end
```

When resolve() fires and applies a cooldown to the player, ALSO start the
cooldown bar instead of (or alongside) pCooldownUntil:

In the `if playerDmg > 0` and `elseif playerMissed` branches, add:
```lua
self.stateBar.mode      = 'cooldown'
self.stateBar.total     = config.COOLDOWN_HIT   -- or COOLDOWN_MISS
self.stateBar.remaining = config.COOLDOWN_HIT
```

After resolution, when stateBar enters cooldown mode from a completed
attack, use the move's cooldownTime not COOLDOWN_HIT/MISS. Add a new field
`self.pendingCooldown` set in resolve() that's used to initialize bar 2.

Specifically: at the moment RESOLVING transitions to RESULT, check if the
player was the attacker and the outcome was LANDS/COUNTERED/TRADE:
set stateBar to cooldown with `attackerMove.cooldownTime`. Suppress the
pCooldownUntil for that case (player can type freely; the bar is the gate).

---

## STEP 6 — Draw bars in ui.lua

Add a function `drawPlayerBars(game)`. Call it from the main draw function
near where the windup countdown bars are currently drawn (around line 144).
Remove or comment out the old windup countdown bar drawing.

Bar layout: two vertical bars, side by side, just above the player.
- Position: centered on `game.player.x`, sitting just above the fighter's head
- Bar 1 (left): setup bar
- Bar 2 (right): state bar
- Each bar: BAR_W wide, BAR_H tall (full = BAR_MAX_SECONDS)
- Gap between bars: BAR_GAP px
- Draw both bar backgrounds (dark grey outline, light grey fill) always.
- Fill height = (remaining / BAR_MAX_SECONDS) * BAR_H, drawn from bottom up.

Bar 1 fill color: red `{0.85, 0.15, 0.15}` when remaining > 0, else empty.

Bar 2 fill color:
- mode 'cooldown' → grey `{0.55, 0.55, 0.55}`
- mode 'block'    → blue `{0.20, 0.50, 1.00}`
- mode 'none'     → no fill

Tick marks: draw a 1px horizontal line across the bar at every 1-second
interval (at heights corresponding to 1s, 2s, 3s, 4s from bottom).
Color: dark grey, drawn on top of the fill.

Icons at the bottom of each bar (small, ~14px region below the bar):
- Bar 1 icon: a red spiky starburst shape (5-7 points) with a tiny clock
  symbol drawn inside it. Draw using love.graphics primitives (polygon for
  the starburst, two lines for clock hands).
- Bar 2 icon depends on stateBar.mode:
  - 'cooldown' → plain clock outline (circle + two hands), grey
  - 'block'    → shield outline (rounded pentagon shape) with a clock
    inside, blue
  - 'none'     → no icon

READY tag:
- Condition: setupBar.remaining == 0 AND stateBar.mode == 'none'
  AND phase == 'IDLE' AND pCooldownUntil <= clock
- Draw small "READY" text (font size ~11) directly above the two bars,
  centered on the player's x position, in green `{0.25, 0.75, 0.30}`.

---

## EXPLICIT DO-NOTS

- Do not change resolution.lua — the outcome logic stays identical
- Do not change how the AI commits attacks
- Do not change the HP bars, coach figures, or action bubbles
- Do not add easing to bar drain — plain linear only
- Do not add sound
- Do not let stateBar be in 'block' and 'cooldown' simultaneously
- Do not exceed 5.0s on any timer value
- The SLOW_MO_FACTOR constant can stay in config but should no longer be
  multiplied into the player's attackerLandAt (it may still be used for
  the AI's timing if the AI brain uses it)

---

## DEFINITION OF DONE

- Two vertical bars always visible above player; both grey/empty when idle
- Bar 1 drains red during attack setup (COMMITTED phase)
- Bar 2 drains grey during post-attack cooldown
- Bar 2 drains blue during block; never grey and blue simultaneously
- If player attacks during active block, bar 2 drains 2× and bar 1 runs
  setup simultaneously; on hit, bar 2 switches to grey cooldown
- Tick marks at 1s intervals on both bars
- Icons at bottom of each bar match mode
- "READY" text appears above bars only when both are empty and phase is IDLE
- All timer values in moves.lua; none exceed 5.0s
- Game plays correctly: attacks still land, blocks still resolve, HP still
  depletes, KO still triggers
