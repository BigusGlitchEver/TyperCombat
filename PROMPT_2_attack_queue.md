# PROMPT 2 — Attack Queue + Stack Display

## CONTEXT

TyperCombat is a Love2D/Lua fighting game. Key files:
- `src/game.lua` — phase machine, input handling, all timer logic
- `src/ui.lua` — all drawing
- `src/config.lua` — all constants
- `src/moves.lua` — move data

IMPORTANT: This prompt builds on Prompt 1 (timer bar rework). Assume that
work is already done: moves.lua has setupTime/cooldownTime fields, the two
vertical bars exist in ui.lua, and the stateBar/setupBar state exists in
game.lua.

The game already uses free-type → Enter validation. There is NO "served
word" system — do not try to remove one. The `findMove` function in
game.lua already matches the typed string against the moves table.

Do NOT modify: `src/resolution.lua`, `src/ai.lua`, `src/fighter.lua`,
`src/coach.lua`, `src/fighter_state.lua`, `lib/middleclass.lua`

---

## GOAL

Add an attack queue so the player can type and submit attacks while a
previous one is still resolving. Submitted attacks that can't fire
immediately join the queue and fire sequentially. Visualize the queue
as a stack of text above the input box.

---

## STEP 1 — Queue state (game.lua, Game:initialize)

Add:
```lua
self.attackQueue = {}   -- ordered list of move tables waiting to fire
```

Reset `self.attackQueue = {}` in Game:restart() as well.

---

## STEP 2 — Modify playerSubmit (game.lua)

Current behavior: if IDLE/RESULT → beginCommit. If COMMITTED and AI is
attacker → submitReaction.

New behavior:

```
playerSubmit():
  move = findMove(input)
  clear input field
  if no move:
    flash red; return
  
  if move.type == 'block':
    -- block is always immediate, never queued
    -- (block handling from Prompt 1 goes here)
    return
  
  if phase == 'COMMITTED' and attacker == 'ai':
    -- player is reacting to AI's in-flight move
    submitReaction('player', move)
    return
  
  -- otherwise: try to fire or queue
  if phase == 'IDLE' or (phase == 'RESULT' and stateBar.mode == 'none'):
    beginCommit('player', move)
  elseif stateBar.mode == 'none' and setupBar.remaining == 0:
    -- truly idle, just in a weird phase — fire anyway
    beginCommit('player', move)
  else:
    -- something is resolving; queue it
    table.insert(self.attackQueue, move)
```

---

## STEP 3 — Auto-dequeue after cooldown (game.lua)

In the stateBar cooldown drain logic (from Prompt 1), when
`stateBar.remaining` hits 0 and mode was 'cooldown':

```lua
self.stateBar.mode = 'none'
-- check queue
if #self.attackQueue > 0 then
  local nextMove = table.remove(self.attackQueue, 1)
  self:beginCommit('player', nextMove)
end
```

Same dequeue check after block expires (when stateBar block drains to 0).

---

## STEP 4 — Queue stack display (ui.lua)

Draw the attack queue as stacked text lines above the input box.

Layout:
- The input box is at its existing position.
- Queue entries stack upward above the input box, with the front of queue
  (next to fire) at the bottom of the stack, closest to the input box.
- The attack currently in progress (if player is attacker and COMMITTED)
  is shown at the bottom of the stack at 100% font size — this is the
  "active" entry.
- First waiting entry in `attackQueue`: 85% font size, one line above active.
- Second waiting entry: 75% font size.
- Third and beyond: 65% font size (cap — all further entries at 65%).
- Each entry displays the move's phrase (the text the player typed).
- Text color: dark grey `{0.3, 0.3, 0.3}` for queued entries,
  black for the active (in-progress) entry.
- If queue is empty and no attack in progress: show nothing above input box
  (the READY tag from Prompt 1 handles the idle state).

Use `love.graphics.push/pop` and scale transforms to draw at reduced sizes,
or compute font size manually — whichever is cleaner.

Do not add a hard cap on queue entries rendered; just stop drawing if you'd
go above the top of the screen.

---

## STEP 5 — Keep input field behavior correct

The input field (`pState.currentInput`) already clears on every Enter press
(both valid and invalid) in playerSubmit. That is correct — do not change it.

The only new behavior: a valid submit while something is resolving adds to
the queue instead of being ignored/flashing. The input still clears normally.

---

## EXPLICIT DO-NOTS

- Do not add a "served word" system or change how findMove works
- Do not allow queue entries to overlap or share timers — strictly sequential
- Do not start the next queued attack's setup until the current cooldown bar
  (stateBar) is fully empty
- Do not queue block moves — block always fires immediately or is ignored
- Do not queue reaction moves (submitReaction path) — those are immediate
- Do not change the AI attack flow at all
- Do not add sound

---

## DEFINITION OF DONE

- Player can submit a valid move while another is mid-resolution; it joins
  the queue rather than being ignored
- Queued moves fire in order, each after the previous cooldown bar empties
- Queue stack is visible above the input box, entries shrinking upward
- Active (in-progress) attack shown at full size at bottom of stack
- Queued entries shown smaller above it
- When queue empties and bars are clear, READY tag appears
- Game still works correctly for single attacks with no queue
- Block never gets queued; it always fires immediately
