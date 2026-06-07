# CHUNK 1 — Data Layer (moves.lua + config.lua)
# No logic changes. Game must still run identically after this.

## CONTEXT

TyperCombat is a Love2D/Lua game.
- `src/moves.lua` — pure data table, no logic
- `src/config.lua` — all constants

Only touch these two files. Do not touch game.lua, ui.lua, or anything else.

---

## TASK A — src/moves.lua

Add two new fields to every strike/grab/bomb/evade/counter move:
  `setupTime`    — seconds from Enter pressed until hit lands (real-time, no multiplier)
  `cooldownTime` — seconds the player must wait after hit before acting again

Add two different fields to the block move:
  `blockDuration` — how long the block stays active
  `attackDelay`   — how quickly player can attack after block ends

Keep the existing `speed` field on every move unchanged (resolution.lua uses it).

New values:

```lua
{ phrase = "jab",             damage = 8,  speed = 0.5, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 0.5,  cooldownTime = 0.7  },
{ phrase = "low kick",        damage = 9,  speed = 0.7, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 0.7,  cooldownTime = 0.9  },
{ phrase = "kick",            damage = 10, speed = 0.8, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 0.9,  cooldownTime = 1.0  },
{ phrase = "straight punch",  damage = 15, speed = 0.9, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 1.2,  cooldownTime = 1.3  },
{ phrase = "head butt",       damage = 11, speed = 1.0, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 1.0,  cooldownTime = 1.1  },
{ phrase = "high kick",       damage = 14, speed = 1.2, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 1.4,  cooldownTime = 1.5  },
{ phrase = "roundhouse kick", damage = 16, speed = 1.5, type = "strike",  interruptedBy = {"block","counter"}, setupTime = 2.0,  cooldownTime = 2.0  },
{ phrase = "grab",            damage = 12, speed = 1.1, type = "grab",    interruptedBy = {"counter"},         setupTime = 1.3,  cooldownTime = 1.6  },
{ phrase = "throw",           damage = 13, speed = 1.3, type = "grab",    interruptedBy = {"counter"},         setupTime = 1.5,  cooldownTime = 1.8  },
{ phrase = "bomb",            damage = 15, speed = 1.0, type = "bomb",    interruptedBy = {"block","counter"}, setupTime = 1.5,  cooldownTime = 2.0  },
{ phrase = "block",           damage = 0,  speed = 0,   type = "block",   interruptedBy = {"grab"},            blockDuration = 3.5, attackDelay = 0.4 },
{ phrase = "dodge",           damage = 0,  speed = 0,   type = "counter", interruptedBy = {},                  setupTime = 0,    cooldownTime = 0.3  },
{ phrase = "duck",            damage = 0,  speed = 0,   type = "evade",   duration = 0.5,
  dodges = {"jab","straight punch","high kick","roundhouse kick"}, interruptedBy = {},
  setupTime = 0, cooldownTime = 0.3 },
{ phrase = "jump",            damage = 0,  speed = 0,   type = "evade",   duration = 0.5,
  dodges = {"low kick"}, interruptedBy = {},
  setupTime = 0, cooldownTime = 0.3 },
```

---

## TASK B — src/config.lua

Add a new section at the bottom of the config table (before the closing `}`):

```lua
  -- two-bar timer display
  BAR_MAX_SECONDS = 5.0,   -- full bar height represents this many seconds
  BAR_W           = 18,    -- width of each bar in px
  BAR_H           = 100,   -- full height (= BAR_MAX_SECONDS worth)
  BAR_GAP         = 6,     -- px gap between bar 1 and bar 2

  -- bar colors
  colors = ... -- (add these entries to the existing colors table, do not replace it)
```

Add these entries inside the existing `colors = { ... }` table:
```lua
    barSetup    = { 0.85, 0.15, 0.15 },   -- bar 1: red
    barCooldown = { 0.55, 0.55, 0.55 },   -- bar 2 cooldown: grey
    barBlock    = { 0.20, 0.50, 1.00 },   -- bar 2 block: blue
    barEmpty    = { 0.88, 0.88, 0.88 },   -- empty bar background
    ready       = { 0.20, 0.72, 0.30 },   -- READY tag: green
```

---

## DEFINITION OF DONE

- Game launches and plays exactly as before
- moves.lua has setupTime/cooldownTime on every non-block move
- moves.lua has blockDuration/attackDelay on the block move
- config.lua has BAR_W, BAR_H, BAR_GAP, BAR_MAX_SECONDS
- config.lua colors table has barSetup, barCooldown, barBlock, barEmpty, ready
- No other files changed
