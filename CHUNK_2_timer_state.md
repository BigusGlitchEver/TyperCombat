# CHUNK 2 — Timer State (game.lua)
# Adds bar state to game logic. Bars won't be visible yet — that's Chunk 3.

## CONTEXT

TyperCombat is a Love2D/Lua game. Chunk 1 is complete:
- moves.lua has `setupTime`, `cooldownTime` on strikes/grabs/bomb/evades
- moves.lua has `blockDuration`, `attackDelay` on block
- config.lua has BAR_W, BAR_H, BAR_GAP, BAR_MAX_SECONDS, and bar colors

Only touch `src/game.lua`. Do not touch ui.lua, moves.lua, config.lua, or any other file.

Current phase flow: IDLE → COMMITTED → RESOLVING → RESULT → IDLE
Current timing: `attackerLandAt = clock + move.speed * config.SLOW_MO_FACTOR`
Current cooldown: `pCooldownUntil` — a simple clock lock, no visual state

---

## TASK 1 — New state fields in Game:initialize

Add these fields alongside the existing ones (do not remove anything):

```lua
-- two-bar timer state (read by ui/bars module to draw bars)
self.setupBar = { total = 0, remaining = 0 }
self.stateBar = { total = 0, remaining = 0, mode = 'none' }
-- mode: 'none' | 'cooldown' | 'block'

self.blockActive    = false
self.blockDrainFast = false
```

Also add to Game:restart() to reset them:
```lua
self.setupBar       = { total = 0, remaining = 0 }
self.stateBar       = { total = 0, remaining = 0, mode = 'none' }
self.blockActive    = false
self.blockDrainFast = false
```

---

## TASK 2 — Rework beginCommit for player attacks

In `Game:beginCommit`, the line:
```lua
self.attackerLandAt = self.clock + move.speed * config.SLOW_MO_FACTOR
```
stays unchanged (the AI and resolution system still depend on it).

Add this block directly after that line, for the player side only:
```lua
if side == 'player' then
  local t = move.setupTime or (move.speed * config.SLOW_MO_FACTOR)
  self.setupBar.total     = t
  self.setupBar.remaining = t
end
```

This keeps AI timing unchanged while giving the player bars correct values.

---

## TASK 3 — Drive bars in Game:update

In `Game:update`, after `self.clock = self.clock + dt`, add a new section:

```lua
-- === BAR TICK ===

-- Bar 1 (setup): mirrors remaining time until hit lands (player attacks only)
if self.phase == 'COMMITTED' and self.attacker == 'player' and self.attackerLandAt then
  self.setupBar.remaining = math.max(0, self.attackerLandAt - self.clock)
elseif not self.blockActive then
  -- outside of a committed player attack and not in post-block delay
  self.setupBar.remaining = 0
end

-- Post-block attack delay: bar 1 ticks down independently during block
if self.blockActive and self.setupBar.remaining > 0
   and not (self.phase == 'COMMITTED' and self.attacker == 'player') then
  self.setupBar.remaining = math.max(0, self.setupBar.remaining - dt)
end

-- Bar 2 (state bar)
if self.stateBar.mode == 'cooldown' then
  self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt)
  if self.stateBar.remaining <= 0 then
    self.stateBar.mode = 'none'
  end
elseif self.stateBar.mode == 'block' then
  local speed = self.blockDrainFast and 2 or 1
  self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt * speed)
  if self.stateBar.remaining <= 0 then
    self.blockActive    = false
    self.blockDrainFast = false
    self.stateBar.mode  = 'none'
  end
end
```

---

## TASK 4 — Start cooldown bar after resolution

In `Game:resolve()`, find the existing cooldown block:
```lua
if playerDmg > 0 then
  self.pCooldownUntil = ...
elseif playerMissed then
  self.pCooldownUntil = ...
end
```

After those lines (keep them, don't remove), add:
```lua
-- Also drive bar 2 cooldown for visual bar
-- (attack-specific cooldown is started in update when RESULT ends;
--  damage/miss cooldowns use the existing short durations)
if playerDmg > 0 then
  self.stateBar.mode      = 'cooldown'
  self.stateBar.total     = config.COOLDOWN_HIT
  self.stateBar.remaining = config.COOLDOWN_HIT
elseif playerMissed then
  self.stateBar.mode      = 'cooldown'
  self.stateBar.total     = config.COOLDOWN_MISS
  self.stateBar.remaining = config.COOLDOWN_MISS
end
```

Also: when a player attack LANDS cleanly (no damage to player, not missed),
start bar 2 cooldown from the move's cooldownTime. Add this in resolve()
after computing `out`:

```lua
-- clean hit cooldown for player as attacker
local playerCleanHit = (atkSide == 'player')
  and (out.kind == 'LANDS' or out.kind == 'TRADE' or out.kind == 'COUNTERED')
  and playerDmg == 0
if playerCleanHit and self.attackerMove and self.attackerMove.cooldownTime then
  self.stateBar.mode      = 'cooldown'
  self.stateBar.total     = self.attackerMove.cooldownTime
  self.stateBar.remaining = self.attackerMove.cooldownTime
end
```

---

## TASK 5 — canSubmit uses bar state

The existing `canSubmit` checks `self.clock >= self.pCooldownUntil`.
Keep that check. Add an additional gate so the player cannot submit while
the cooldown bar is draining:

```lua
local function canSubmit(self)
  return canType(self)
    and self.clock >= self.pCooldownUntil
    and self.stateBar.mode ~= 'cooldown'
end
```

(Block mode on bar 2 does NOT block submission — player can attack during block.)

---

## DEFINITION OF DONE

- Game launches and plays correctly — attacks, blocks, KO all work as before
- After the player commits an attack, `setupBar.remaining` counts down from
  the move's setupTime to 0 (verify with a print statement if needed)
- After resolution, `stateBar.mode` becomes 'cooldown' and `stateBar.remaining`
  counts down to 0
- Player cannot submit a new attack while stateBar.mode == 'cooldown'
- setupBar and stateBar fields are accessible from ui.lua (they live on the
  game object passed to ui.draw)
- No other files changed
