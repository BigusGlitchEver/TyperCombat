-- All constants for TyperCombat live here: window, colors, layout, HP.
-- No magic numbers anywhere else.
return {
  -- window
  WIN_W = 960,
  WIN_H = 540,

  -- health
  HP_MAX = 100,

  -- stage layout
  GROUND_Y  = 380,    -- horizontal ground line (sits in the bottom third)
  PLAYER_X  = 240,    -- player stands here (left)
  AI_X      = 720,    -- AI stands here (right)
  FIGHTER_H = 120,    -- stick figure height in px

  -- player movement
  MOVE_SPEED   = 260,   -- px/sec walk (left/right arrows)
  JUMP_IMPULSE = 520,   -- initial upward velocity (up arrow)
  GRAVITY      = 1500,  -- downward acceleration
  DUCK_SCALE   = 0.6,   -- figure height multiplier while ducking (down arrow)
  PLAYER_MIN_X = 60,    -- left walk bound
  PLAYER_MAX_X = 650,   -- right walk bound (stops short of the AI at 720)

  -- combat phase timing (seconds)
  FLASH_TIME  = 0.30,   -- invalid-input red flash duration
  RESULT_TIME = 1.00,   -- how long the RESULT outcome stays on screen

  -- slow-mo: real-time windup = move.speed * SLOW_MO_FACTOR. Keeps the landing
  -- ORDER realistic while stretching the windows enough to actually TYPE a
  -- reaction -- even a longer one like "low kick" to interrupt a "roundhouse
  -- kick". Bump this if reactions still feel rushed.
  SLOW_MO_FACTOR = 3.0,

  -- post-exchange cooldowns (seconds, player only)
  COOLDOWN_MISS = 0.25,   -- attacker's move was blocked / dodged (missed)
  COOLDOWN_HIT  = 0.40,   -- player took damage

  -- hit feedback
  KNOCKBACK = 20,       -- px the hit figure snaps away from the opponent
  KB_TIME   = 0.30,     -- how long the knockback offset holds before snapping back
  FB_TIME   = 0.80,     -- damage-number / label lifetime (fades over this)

  -- coaches
  COACH_X_PLAYER = 56,    -- player's coach (far left, facing right)
  COACH_X_AI     = 904,   -- AI's coach (far right, facing left)
  COACH_H        = 90,    -- coach figure height

  -- bomb move
  BOMB_TAPS_AVG  = 21,   -- 7/sec × 3s window  (average)
  BOMB_TAPS_FAST = 36,   -- 12/sec × 3s         (fast)
  BOMB_TAPS_MAX  = 45,   -- 15/sec × 3s         (cap)
  BOMB_DMG_MIN   = 15,   -- damage at 0 taps
  BOMB_DMG_MAX   = 55,   -- damage at max taps

  -- AI brain
  AI_ATTACK_MIN = 3.0,  -- AI attacks every 3-6s (random each cycle)
  AI_ATTACK_MAX = 6.0,
  AI_BLOCK_MIN  = 0.3,  -- reaction delay when the AI chooses to block
  AI_BLOCK_MAX  = 0.9,
  AI_CTR_MIN    = 0.5,  -- reaction delay when the AI chooses to counter/strike
  AI_CTR_MAX    = 1.1,

  -- two-bar timer display
  BAR_MAX_SECONDS = 5.0,   -- full bar height represents this many seconds
  BAR_W           = 18,    -- width of each bar in px
  BAR_H           = 100,   -- full height (= BAR_MAX_SECONDS worth)
  BAR_GAP         = 6,     -- px gap between bar 1 and bar 2

  -- colors (r, g, b[, a], 0..1)
  colors = {
    bg        = { 1, 1, 1 },              -- white background
    ink       = { 0, 0, 0 },              -- black: figures, ground, borders, text
    hpPlayer  = { 0.298, 0.686, 0.314 },  -- #4CAF50 player HP fill (green)
    hpAI      = { 0.957, 0.263, 0.212 },  -- #F44336 AI HP fill (red)
    hpBack    = { 0.88, 0.88, 0.88 },     -- empty HP track
    inputFill = { 1, 1, 1 },              -- typing box fill (white)
    danger    = { 0.85, 0.15, 0.15 },     -- invalid-input border
    flash     = { 1.00, 0.85, 0.85 },     -- invalid-input fill
    bubble    = { 1.00, 1.00, 1.00 },     -- action bubble fill (black outline)
    debug     = { 0.50, 0.50, 0.50 },     -- debug label text
    grey      = { 0.50, 0.50, 0.50 },     -- BLOCKED label
    orange    = { 1.00, 0.596, 0.00 },    -- #FF9800 COUNTER! label
    windup    = { 0.95, 0.55, 0.10 },     -- attack windup countdown bar (amber)
    dodge     = { 0.20, 0.80, 1.00 },     -- DODGED! label (cyan)
    cooldown  = { 0.85, 0.60, 0.10 },     -- input box border during cooldown
    bombLow   = { 0.90, 0.30, 0.20 },     -- bomb bar low charge  (red)
    bombMid   = { 0.95, 0.70, 0.10 },     -- bomb bar mid charge  (amber)
    bombHigh  = { 0.25, 0.80, 0.30 },     -- bomb bar full charge (green)
    -- timer bars
    barSetup    = { 0.85, 0.15, 0.15 },   -- bar 1: red (setup/windup)
    barCooldown = { 0.55, 0.55, 0.55 },   -- bar 2 cooldown mode: grey
    barBlock    = { 0.20, 0.50, 1.00 },   -- bar 2 block mode: blue
    barEmpty    = { 0.88, 0.88, 0.88 },   -- empty bar background
    ready       = { 0.20, 0.72, 0.30 },   -- READY tag: green
  },
}
