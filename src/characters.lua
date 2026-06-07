-- src/characters.lua
-- Character roster for TyperCombat.
-- Each character has 3 signature moves that replace the generic strikes:
--   quick   → fast, short phrase
--   range   → medium, two-word phrase with reach/projectile flavour
--   special → slow, longer phrase, high damage
--
-- All other moves (block, dodge, duck, jump, grab, throw, bomb) stay as-is.
-- The character's moves are injected into the active moves table by characters.apply().

local M = {}

-- ===== roster =====================================================

M.list = {

  -- Timing rule: typing the phrase IS the windup.
  -- setupTime  = post-type animation beat only (shorter for longer phrases)
  -- cooldownTime = recovery after hit (scales with damage / phrase length)

  {
    id      = "cookie_monster",
    name    = "Cookie Monster Jr.",
    tagline = "Emotionally complex. Mostly about cookies.",
    face    = "(^o^)",
    moves = {
      -- "nom"             = 3 chars  → typing ~0.6s,  setup gives it snap
      -- "cookie toss"     = 11 chars → typing ~2.2s,  small post-type beat
      -- "all the cookies" = 15 chars → typing ~3.0s,  almost instant after type
      quick   = { label = "Snack Attack",     phrase = "nom",              damage = 8,  setupTime = 0.50, cooldownTime = 0.55 },
      range   = { label = "Cookie Toss",      phrase = "cookie toss",      damage = 15, setupTime = 0.30, cooldownTime = 0.80 },
      special = { label = "The Great Hunger", phrase = "all the cookies",  damage = 22, setupTime = 0.20, cooldownTime = 1.20 },
    },
  },

  {
    id      = "gerald",
    name    = "Gerald",
    tagline = "Just a guy. Really sorry about all this.",
    face    = "(o_o)",
    moves = {
      -- "sorry"                       = 5 chars  → typing ~1.0s
      -- "excuse me please"            = 16 chars → typing ~3.2s
      -- "i genuinely did not mean it" = 27 chars → typing ~5.4s
      quick   = { label = "Apology",         phrase = "sorry",                        damage = 7,  setupTime = 0.50, cooldownTime = 0.55 },
      range   = { label = "Polite Request",  phrase = "excuse me please",             damage = 14, setupTime = 0.25, cooldownTime = 0.85 },
      special = { label = "The Full Gerald", phrase = "i genuinely did not mean it",  damage = 21, setupTime = 0.15, cooldownTime = 1.30 },
    },
  },

  {
    id      = "karen",
    name    = "Karen of Doom",
    tagline = "She needs to speak to your manager. Now.",
    face    = ">:((",
    moves = {
      -- "refund"                          = 6 chars  → typing ~1.2s
      -- "speak to manager"                = 16 chars → typing ~3.2s
      -- "this is completely unacceptable" = 31 chars → typing ~6.2s
      quick   = { label = "Initial Complaint", phrase = "refund",                          damage = 9,  setupTime = 0.50, cooldownTime = 0.55 },
      range   = { label = "Formal Grievance",  phrase = "speak to manager",                damage = 15, setupTime = 0.25, cooldownTime = 0.90 },
      special = { label = "The Summoning",     phrase = "this is completely unacceptable", damage = 23, setupTime = 0.15, cooldownTime = 1.40 },
    },
  },

  {
    id      = "professor_snooze",
    name    = "Professor Snooze",
    tagline = "Tenured. Tired. Technically dangerous.",
    face    = "(-_-)",
    moves = {
      -- "wrong"                  = 5 chars  → typing ~1.0s
      -- "sit down please"        = 15 chars → typing ~3.0s
      -- "per my previous lecture"= 23 chars → typing ~4.6s
      quick   = { label = "Dismissal",           phrase = "wrong",                   damage = 7,  setupTime = 0.50, cooldownTime = 0.55 },
      range   = { label = "Citation",            phrase = "sit down please",         damage = 14, setupTime = 0.25, cooldownTime = 0.85 },
      special = { label = "Unsolicited Lecture", phrase = "per my previous lecture", damage = 21, setupTime = 0.15, cooldownTime = 1.30 },
    },
  },

}

-- ===== application ================================================

-- Build move entries compatible with the moves table format.
local function toMoveEntry(m, charId)
  return {
    phrase       = m.phrase,
    damage       = m.damage,
    speed        = m.setupTime,   -- kept for resolution.lua compatibility
    type         = "strike",
    interruptedBy = { "block", "counter" },
    setupTime    = m.setupTime,
    cooldownTime = m.cooldownTime,
    charId       = charId,        -- tag so we can remove them later
    label        = m.label,       -- used by move card UI
  }
end

-- Inject a character's 3 signature moves into the live moves table,
-- removing any previously injected character moves first.
function M.apply(char, movesTable)
  -- remove old character moves
  for i = #movesTable, 1, -1 do
    if movesTable[i].charId then
      table.remove(movesTable, i)
    end
  end
  -- add new ones
  for _, tier in ipairs({ 'quick', 'range', 'special' }) do
    table.insert(movesTable, toMoveEntry(char.moves[tier], char.id))
  end
end

-- Return the character entry by id, or nil.
function M.find(id)
  for _, c in ipairs(M.list) do
    if c.id == id then return c end
  end
end

return M
