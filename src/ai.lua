-- AI brain. Two independent behaviours, both driven from Game:update:
--   ATTACK TIMER  (only while IDLE): every 3-6s commit a random strike.
--   REACTION      (while the PLAYER is the attacker): once per player commit,
--                 roll 1/3 block, 1/3 counter-or-strike, 1/3 nothing -- and
--                 submit after a randomized delay so it never feels scripted.
--
-- The AI reacts to the COMMIT EVENT (Game calls onPlayerCommit), never to the
-- letters the player is typing.
local class  = require 'lib.middleclass'
local config = require 'src.config'
local moves  = require 'src.moves'

local rnd = love.math.random
local function range(a, b) return a + rnd() * (b - a) end

-- pre-filter move pools by type (computed once)
local function poolOf(...)
  local want = {}
  for _, t in ipairs({ ... }) do want[t] = true end
  local out = {}
  for _, m in ipairs(moves) do if want[m.type] then out[#out + 1] = m end end
  return out
end
local function byPhrase(p)
  for _, m in ipairs(moves) do if m.phrase == p then return m end end
end

local STRIKES      = poolOf('strike')
local COUNTERSTRIKE = poolOf('counter', 'strike')
local BLOCK        = byPhrase('block')

local AIBrain = class('AIBrain')

function AIBrain:initialize()
  self.attackTimer  = range(config.AI_ATTACK_MIN, config.AI_ATTACK_MAX)
  self.pending      = nil     -- { move, delay } reaction waiting to fire
  self.pendingDone  = false
end

-- Game calls this the moment the PLAYER commits a move.
function AIBrain:onPlayerCommit()
  local roll = rnd()
  if roll < 1 / 3 then
    self.pending = { move = BLOCK, delay = range(config.AI_BLOCK_MIN, config.AI_BLOCK_MAX) }
  elseif roll < 2 / 3 then
    self.pending = { move = COUNTERSTRIKE[rnd(#COUNTERSTRIKE)], delay = range(config.AI_CTR_MIN, config.AI_CTR_MAX) }
  else
    self.pending = nil          -- slow / mistaken: do nothing
  end
  self.pendingDone = false
end

function AIBrain:update(dt, game)
  if game.phase == 'IDLE' then
    self.pending, self.pendingDone = nil, false
    self.attackTimer = self.attackTimer - dt
    if self.attackTimer <= 0 then
      self.attackTimer = range(config.AI_ATTACK_MIN, config.AI_ATTACK_MAX)
      game:beginCommit('ai', STRIKES[rnd(#STRIKES)])
    end

  elseif game.phase == 'COMMITTED' and game.attacker == 'player' then
    if self.pending and not self.pendingDone then
      self.pending.delay = self.pending.delay - dt
      if self.pending.delay <= 0 then
        game:submitReaction('ai', self.pending.move)
        self.pendingDone = true
      end
    end
  end
end

return AIBrain
