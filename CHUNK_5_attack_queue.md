# CHUNK 5 — Attack Queue (game.lua)
# Player can queue attacks while one is resolving. Sequential, no overlap.

## CONTEXT

TyperCombat is a Love2D/Lua game. Chunks 1–4 are complete:
- Two bars visible above player
- Block has duration, attack delay, and attack-during-block behavior
- canSubmit gates on stateBar.mode ~= 'cooldown'

Only touch `src/game.lua`. Do not touch any other file.

The game already uses free-type → Enter. There is NO served-word system.
`findMove` matches the typed string against the full moves table.

---

## TASK 1 — Queue state in Game:initialize

Add:
```lua
self.attackQueue = {}   -- list of move tables waiting to fire, in order
```

Add to Game:restart():
```lua
self.attackQueue = {}
```

---

## TASK 2 — Modify canSubmit

Currently:
```lua
local function canSubmit(self)
  return canType(self)
    and self.clock >= self.pCooldownUntil
    and self.stateBar.mode ~= 'cooldown'
end
```

Change to allow queuing even during cooldown:
```lua
local function canSubmit(self)
  -- Player can always submit if they can type and aren't in a post-hit lock
  -- (pCooldownUntil is the hard lock from taking damage / missing)
  -- stateBar cooldown does NOT block submission — it just means the next
  -- attack will be queued rather than fired immediately
  return canType(self) and self.clock >= self.pCooldownUntil
end
```

---

## TASK 3 — Rework playerSubmit for queueing

Replace the current `Game:playerSubmit` with:

```lua
function Game:playerSubmit()
  local move = findMove(self.pState.currentInput)
  self.pState.currentInput = ''   -- always clear on Enter

  if not move then
    self.flashTimer = config.FLASH_TIME
    return
  end

  -- Block is always immediate, never queued
  if move.type == 'block' then
    self:activateBlock(move)
    return
  end

  -- Reaction to AI's in-flight attack (defender role)
  if self.phase == 'COMMITTED' and self.attacker == 'ai' then
    self:submitReaction('player', move)
    return
  end

  -- Attack during active block
  if self.blockActive then
    self:beginCommitDuringBlock('player', move)
    return
  end

  -- Normal: fire immediately if nothing is resolving
  local busy = (self.stateBar.mode == 'cooldown')
             or (self.phase == 'COMMITTED' and self.attacker == 'player')
  if not busy then
    self:beginCommit('player', move)
  else
    -- Something is resolving — queue the attack
    table.insert(self.attackQueue, move)
    print(('[QUEUE] "%s" queued (position %d)'):format(move.phrase, #self.attackQueue))
  end
end
```

---

## TASK 4 — Auto-dequeue after cooldown

In the bar tick logic inside `Game:update`, find where stateBar cooldown
hits 0:

```lua
if self.stateBar.mode == 'cooldown' then
  self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt)
  if self.stateBar.remaining <= 0 then
    self.stateBar.mode = 'none'
  end
```

After `self.stateBar.mode = 'none'`, add the dequeue:

```lua
    -- dequeue next attack if one is waiting
    if #self.attackQueue > 0 then
      local nextMove = table.remove(self.attackQueue, 1)
      print(('[DEQUEUE] firing "%s"'):format(nextMove.phrase))
      self:beginCommit('player', nextMove)
    end
```

Also add the same dequeue after block expires naturally (stateBar block → none):

```lua
  elseif self.stateBar.mode == 'block' then
    ...
    if self.stateBar.remaining <= 0 then
      self.blockActive    = false
      self.blockDrainFast = false
      self.stateBar.mode  = 'none'
      -- dequeue
      if #self.attackQueue > 0 then
        local nextMove = table.remove(self.attackQueue, 1)
        self:beginCommit('player', nextMove)
      end
    end
```

---

## TASK 5 — Clear queue on restart and KO

In `Game:restart()` (already has `self.attackQueue = {}`):
Make sure it also runs `self:toIdle()` or equivalent so all bars clear.

In `Game:toIdle()`, add:
```lua
  self.attackQueue = {}
```
(This ensures if a KO happens mid-queue, the queue clears cleanly.)

---

## EXPLICIT DO-NOTS

- Do not allow queued attacks to start setup before the cooldown bar is empty
- Do not queue block moves
- Do not queue reactions (submitReaction path)
- Do not change the AI flow
- Do not change resolution.lua

---

## DEFINITION OF DONE

- Player can submit a valid attack while stateBar is cooling down; it joins
  the queue
- Queue fires in order; each attack's full setup → hit → cooldown completes
  before the next begins
- Queue clears on KO and restart
- Block never gets queued
- Existing single-attack flow (no queue) is unchanged
- print statements confirm queue activity in the console
