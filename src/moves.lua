-- Universal move list. Pure data, no logic. Each move:
--   phrase        the string the player types
--   damage        HP removed on a clean hit
--   speed         WINDUP: seconds from pressing Enter until the attack lands.
--                 Lower = faster (and gives the opponent a shorter slow-mo
--                 window to react). Tuned to real-fight ratios: a jab is much
--                 faster than a straight punch; a roundhouse kick is slowest.
--                 Longer phrases already cost typing time, so their windup is
--                 trimmed a little so the total "time to land" stays fair.
--   type          "strike" | "block" | "counter" | "grab"
--   interruptedBy list of move TYPES that beat this move
return {
  -- strikes (fast -> slow). Windups are spread out so a faster move gets a real
  -- head start -- enough to type and land before a slower one.
  -- setupTime  = real-time seconds until hit lands (used by new bar system)
  -- cooldownTime = seconds bar 2 drains after a clean hit
  -- strikes (fast -> slow).
  -- KEY RULE: typing the phrase IS the windup. setupTime is only the post-type
  -- animation beat. Longer phrases get shorter setupTimes. Cooldown is recovery.
  { phrase = "jab",             damage = 8,  speed = 0.5, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.50, cooldownTime = 0.50 },
  { phrase = "kick",            damage = 10, speed = 0.8, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.45, cooldownTime = 0.55 },
  { phrase = "low kick",        damage = 10, speed = 0.7, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.40, cooldownTime = 0.60 },
  { phrase = "head butt",       damage = 13, speed = 1.0, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.35, cooldownTime = 0.70 },
  { phrase = "high kick",       damage = 14, speed = 1.2, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.30, cooldownTime = 0.80 },
  { phrase = "straight punch",  damage = 16, speed = 0.9, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.25, cooldownTime = 0.90 },
  { phrase = "roundhouse kick", damage = 18, speed = 1.5, type = "strike",  interruptedBy = { "block", "counter" }, setupTime = 0.20, cooldownTime = 1.10 },

  -- grabs (short words but grab type — slightly slower)
  { phrase = "grab",            damage = 12, speed = 1.1, type = "grab",    interruptedBy = { "counter" },          setupTime = 0.45, cooldownTime = 0.80 },
  { phrase = "throw",           damage = 15, speed = 1.3, type = "grab",    interruptedBy = { "counter" },          setupTime = 0.35, cooldownTime = 1.00 },

  -- bomb: commit it, then tap/click as fast as possible during the window.
  -- Damage scales with clicks: min 15 (0 taps) to max 55 (45 taps / 15-per-sec).
  -- Short word so setup gives it drama; cooldown is the real cost.
  {
    phrase = "bomb", damage = 15, speed = 1.0, type = "bomb",
    interruptedBy = { "block", "counter" },
    setupTime = 0.70, cooldownTime = 1.50,
  },

  -- instant defensive moves (no windup; RPS or evade logic)
  -- block: blockDuration = how long bar 2 stays blue; attackDelay = bar 1 delay after block
  { phrase = "block", damage = 0, speed = 0, type = "block",   interruptedBy = { "grab" }, blockDuration = 3.5, attackDelay = 0.4 },
  { phrase = "dodge", damage = 0, speed = 0, type = "counter", interruptedBy = {},          setupTime = 0,       cooldownTime = 0.3 },

  -- timed evasions: commit instantly, but only works if the ATTACK lands within
  -- `duration` seconds of when you typed it. Too early = expires before impact.
  -- Time it in the last 0.5s of the opponent's countdown bar.
  {
    phrase = "duck",  damage = 0, speed = 0, type = "evade",
    duration = 0.5,
    dodges = { "jab", "straight punch", "high kick", "roundhouse kick" },
    interruptedBy = {},
    setupTime = 0, cooldownTime = 0.3,
  },
  {
    phrase = "jump",  damage = 0, speed = 0, type = "evade",
    duration = 0.5,
    dodges = { "low kick" },
    interruptedBy = {},
    setupTime = 0, cooldownTime = 0.3,
  },
}
