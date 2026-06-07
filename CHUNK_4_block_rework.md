# CHUNK 4 — Block Rework (game.lua)
# Gives block a duration on bar 2, an attack delay on bar 1, and
# handles attacking during an active block.

## CONTEXT

TyperCombat is a Love2D/Lua game. Chunks 1–3 are complete:
- moves.lua: block has blockDuration = 3.5, attackDelay = 0.4
- game.lua: setupBar, stateBar, blockActive, blockDrainFast fields exist
- bars.lua: bar 2 shows blue when stateBar.mode == 'block'
- game.lua: canSubmit already allows submission while blockActive

Only touch `src/game.lua`. Do not touch any other file.

Current block behavior: `block` has speed = 0, resolves instantly.
When player types "block" and presses Enter → `beginCommit('player', block_move)`
→ `attackerLandAt = clock + 0` → resolves immediately in the same frame.

---

## TASK 1 — Intercept block in playerSubmit

In `Game:playerSubmit`, find the block where a valid move is found:

```lua
function Game:playerSubmit()
  local move = findMove(self.pState.currentInput)
  if not move then ...
  end
  self.pState.currentInput = ''
  if self.phase == 'IDLE' or self.phase == 'RESULT' then
    self:beginCommit('player', move)
  elseif self.phase == 'COMMITTED' and self.attacker == 'ai' then
    self:submitReaction('player', move)
  end
end
```

Add a block intercept BEFORE the beginCommit call:

```lua
function Game:playerSubmit()
  local move = findMove(self.pState.currentInput)
  if not move then
    self.pState.currentInput = ''
    self.flashTimer = config.FLASH_TIME
    return
  end
  self.pState.currentInput = ''

  -- BLOCK: special handling — never goes through beginCommit
  if move.type == 'block' then
    self:activateBlock(move)
    return
  end

  -- ATTACK DURING ACTIVE BLOCK: queue handled in Chunk 5;
  -- for now, if blockActive, begin the attack and set fast drain
  if self.blockActive and (self.phase == 'IDLE' or self.phase == 'RESULT') then
    self:beginCommitDuringBlock('player', move)
    return
  end

  if self.phase == 'IDLE' or self.phase == 'RESULT' then
    self:beginCommit('player', move)
  elseif self.phase == 'COMMITTED' and self.attacker == 'ai' then
    self:submitReaction('player', move)
  end
end
```

---

## TASK 2 — Add Game:activateBlock

Add this new function to game.lua:

```lua
function Game:activateBlock(move)
  -- Only activate if not already blocking and not mid-attack
  if self.blockActive then return end
  if self.phase == 'COMMITTED' and self.attacker == 'player' then return end

  self.blockActive = true
  self.blockDrainFast = false

  -- Bar 2: block duration
  self.stateBar.mode      = 'block'
  self.stateBar.total     = move.blockDuration
  self.stateBar.remaining = move.blockDuration

  -- Bar 1: how fast player can attack after block (counts down immediately)
  self.setupBar.total     = move.attackDelay
  self.setupBar.remaining = move.attackDelay

  -- Also register block with the existing reaction system so the combat
  -- resolver still sees it (the AI might attack while block is up)
  -- Keep pState.committedMove set so resolution.lua can resolve incoming attacks
  self.pState.committedMove = move
  self.pState.landAt        = nil  -- block is instant / passive

  print('[BLOCK] activated: duration=' .. move.blockDuration ..
        's  delay=' .. move.attackDelay .. 's')
end
```

---

## TASK 3 — Add Game:beginCommitDuringBlock

Add this new function:

```lua
function Game:beginCommitDuringBlock(side, move)
  -- Begin the attack normally
  self:beginCommit(side, move)
  -- Additionally: accelerate block drain on bar 2
  self.blockDrainFast = true
  print('[ATTACK DURING BLOCK] block bar draining 2x')
end
```

---

## TASK 4 — Handle hit-during-block in resolve()

When the player's attack resolves while blockActive is still true:
- Deplete bar 2 block instantly
- Switch bar 2 to cooldown immediately

In `Game:resolve()`, at the very end (after all the outcome/feedback logic,
after the player cooldown block), add:

```lua
  -- If player was attacking while block was still active and hit lands:
  -- collapse the block and start cooldown bar
  if self.blockActive and atkSide == 'player' then
    self.blockActive    = false
    self.blockDrainFast = false
    self.stateBar.mode      = 'cooldown'
    self.stateBar.total     = (self.attackerMove and self.attackerMove.cooldownTime)
                               or config.COOLDOWN_MISS
    self.stateBar.remaining = self.stateBar.total
    print('[BLOCK COLLAPSED] switched bar 2 to cooldown')
  end
```

---

## TASK 5 — Clear block on toIdle

In `Game:toIdle()`, add:
```lua
  self.blockActive    = false
  self.blockDrainFast = false
  if self.stateBar.mode == 'block' then
    self.stateBar.mode      = 'none'
    self.stateBar.remaining = 0
  end
  self.setupBar.remaining = 0
```

---

## EXPLICIT DO-NOTS

- Do not change resolution.lua — block resolution still uses the existing
  pState.committedMove mechanism
- Do not let stateBar be 'block' and 'cooldown' simultaneously
- Do not change the AI block logic
- Do not add sound

---

## DEFINITION OF DONE

- Typing "block" + Enter activates a block: bar 2 goes blue and drains
  over 3.5 seconds; bar 1 drains over 0.4 seconds (attack delay)
- Player can type and submit attacks while block is active
- Attacking during active block: bar 2 drains 2× faster; bar 1 shows
  the new attack's setup time running simultaneously
- When the attack hits while block is still up: bar 2 instantly switches
  to grey cooldown for the attack's cooldownTime
- Block and cooldown never appear on bar 2 at the same time
- If block expires naturally (no attack): bars clear, READY appears
- Incoming AI attacks still resolve correctly against an active player block
