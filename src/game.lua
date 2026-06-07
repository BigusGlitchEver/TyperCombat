-- Game controller + phase machine. Owns both fighters (visual + combat state),
-- the AI brain, the coaches, the phase, and timers.
--
--   SELECT    character selection screen (shown first; default pre-highlighted)
--   IDLE      free; AI attack timer ticking; a commit -> COMMITTED
--   COMMITTED attacker's move in flight; defender may react within the window
--   RESOLVING window closed; outcome computed -> RESULT or KO
--   RESULT    brief visual pause (player CAN TYPE during this); then -> IDLE
--   KO        a fighter hit 0 HP; everything frozen until Enter restarts
--
-- Cooldowns: after a bad exchange the player's input box locks briefly.
--   Took damage  → COOLDOWN_HIT  (0.40s)
--   Attack missed (blocked / dodged) → COOLDOWN_MISS (0.25s)
--   Succeeded (LANDS, BLOCKED opponent, DODGED, COUNTERED opponent) → no cooldown
local class        = require 'lib.middleclass'
local config       = require 'src.config'
local Fighter      = require 'src.fighter'
local FighterState = require 'src.fighter_state'
local moves        = require 'src.moves'
local resolution   = require 'src.resolution'
local AIBrain      = require 'src.ai'
local Coach        = require 'src.coach'
local characters   = require 'src.characters'
local charSelect   = require 'src.character_select'

local Game = class('Game')

local function findMove(input)
  local q = input:lower():gsub('^%s+', ''):gsub('%s+$', '')
  for _, m in ipairs(moves) do
    if m.phrase == q then return m end
  end
  return nil
end

-- Can the player build up input (type characters / backspace)?
local function canType(self)
  return self.phase == 'IDLE' or self.phase == 'COMMITTED' or self.phase == 'RESULT'
  -- SELECT and KO intentionally excluded
end

-- Can the player submit (hit Enter)? Requires canType AND hard lock expired.
-- stateBar cooldown does not block submission — queuing handles that (Chunk 5).
local function canSubmit(self)
  return canType(self) and self.clock >= self.pCooldownUntil
end

function Game:initialize()
  self.player = Fighter(config.PLAYER_X, 1, 'YOU')
  self.ai     = Fighter(config.AI_X, -1, 'THEM')
  self.pState = FighterState('YOU', config.HP_MAX)
  self.aState = FighterState('THEM', config.HP_MAX)
  self.brain  = AIBrain()
  self.clock  = 0
  self.pCooldownUntil  = 0   -- player input locked until this clock time
  self.pCooldownTotal  = 0   -- duration of the current cooldown (for bar frac)
  self.bombClicks      = 0   -- mouse/trackpad taps while bomb is in flight

  -- two-bar timer state (read by src/bars.lua for drawing)
  self.setupBar = { total = 0, remaining = 0 }          -- bar 1: setup/windup
  self.stateBar = { total = 0, remaining = 0, mode = 'none' } -- bar 2: cooldown|block|none
  self.blockActive    = false
  self.blockDrainFast = false
  self.activeBlockMove = nil
  self.attackQueue    = {}
  self.lastResolvedPlayerPhrase = nil

  -- coaches: purely visual, never need resetting
  self.playerCoach = Coach(config.COACH_X_PLAYER, 1)   -- left, faces right
  self.aiCoach     = Coach(config.COACH_X_AI, -1)       -- right, faces left

  self.activeChar  = nil   -- set when player confirms selection

  self:_clearExchange()
  self.phase       = 'SELECT'
  self.timer       = 0
  self.outcomeText = nil
  self.lastOutcome = nil
  self.flashTimer  = 0
end

function Game:_clearExchange()
  self.attacker       = nil
  self.attackerMove   = nil
  self.defenderMove   = nil
  self.attackerLandAt = nil
  self.defenderLandAt = nil
  self.pState.committedMove = nil
  self.aState.committedMove = nil
  self.pState.landAt = nil
  self.aState.landAt = nil
end

function Game:figFor(side)   return side == 'player' and self.player or self.ai end
function Game:stateFor(side) return side == 'player' and self.pState or self.aState end
function Game:other(side)    return side == 'player' and 'ai' or 'player' end

function Game:setPhase(p)
  print(('[PHASE] %s -> %s'):format(self.phase, p))
  self.phase = p
  self.pState.phase = p
  self.aState.phase = p
end

-- ===== input =====================================================

function Game:textinput(t)
  if canType(self) then
    self.pState.currentInput = self.pState.currentInput .. t
  end
end

function Game:keypressed(key)
  if key == 'escape' then love.event.quit(); return end

  -- character selection screen
  if self.phase == 'SELECT' then
    charSelect.keypressed(key, function(char) self:confirmCharacter(char) end)
    return
  end

  if self.phase == 'KO' then
    if key == 'return' or key == 'kpenter' then self:restart() end
    return
  end

  if key == 'up' then self.player:jump() end

  if key == 'return' or key == 'kpenter' then
    if canSubmit(self) then self:playerSubmit() end
  elseif key == 'backspace' then
    if canType(self) then
      self.pState.currentInput = self.pState.currentInput:sub(1, -2)
    end
  end
end

function Game:confirmCharacter(char)
  self.activeChar = char
  characters.apply(char, moves)
  self:setPhase('IDLE')
  print(('[SELECT] chose %s'):format(char.name))
end

function Game:playerSubmit()
  local move = findMove(self.pState.currentInput)
  if not move then
    print('[INVALID] "' .. self.pState.currentInput .. '" is not a move')
    self.pState.currentInput = ''
    self.flashTimer = config.FLASH_TIME
    return
  end
  self.pState.currentInput = ''

  -- reaction to AI's in-flight attack (must be checked before block intercept)
  if self.phase == 'COMMITTED' and self.attacker == 'ai' then
    self:submitReaction('player', move)
    -- if player manually typed "block" as a reaction, also start the visual bars
    if move.type == 'block' then
      self:activateBlock(move)
    end
    return
  end

  -- block outside of AI attack: always immediate, never queued
  if move.type == 'block' then
    self:activateBlock(move)
    return
  end

  -- attack fired while block is still active
  if self.blockActive then
    self:beginCommitDuringBlock('player', move)
    return
  end

  -- fire immediately if nothing is resolving, otherwise queue
  local busy = (self.stateBar.mode == 'cooldown')
            or (self.phase == 'COMMITTED' and self.attacker == 'player')
  if not busy then
    self:beginCommit('player', move)
  else
    table.insert(self.attackQueue, move)
    print(('[QUEUE] "%s" queued (position %d)'):format(move.phrase, #self.attackQueue))
  end
end

-- Activate a block: starts bar 2 (block duration) and bar 1 (attack delay).
function Game:activateBlock(move)
  if self.blockActive then return end
  if self.phase == 'COMMITTED' and self.attacker == 'player' then return end

  self.blockActive    = true
  self.blockDrainFast = false
  self.activeBlockMove = move   -- stored so AI attacks can auto-react to it

  -- bar 2: block duration (blue)
  self.stateBar.mode      = 'block'
  self.stateBar.total     = move.blockDuration
  self.stateBar.remaining = move.blockDuration

  -- bar 1: how fast player can attack after block (counts down immediately)
  self.setupBar.total     = move.attackDelay
  self.setupBar.remaining = move.attackDelay

  -- register with combat state so resolution.lua still sees the block
  self.pState.committedMove = move
  self.pState.landAt        = nil

  print(('[BLOCK] activated: duration=%.1fs delay=%.1fs'):format(
    move.blockDuration, move.attackDelay))
end

-- Begin an attack while block is still up: runs setup and drains block 2x.
function Game:beginCommitDuringBlock(side, move)
  self:beginCommit(side, move)
  self.blockDrainFast = true
  print('[ATTACK DURING BLOCK] block draining 2x')
end

-- ===== commit / react ============================================

-- Returns bomb damage based on accumulated clicks.
function Game:bombDamage()
  local frac = math.min(1, self.bombClicks / config.BOMB_TAPS_MAX)
  return math.floor(config.BOMB_DMG_MIN + frac * (config.BOMB_DMG_MAX - config.BOMB_DMG_MIN) + 0.5)
end

-- Mouse/trackpad click: only charges the bomb while the player is the attacker
-- with a bomb in flight.
function Game:mousepressed(x, y, button)
  if button ~= 1 then return end
  if self.phase == 'COMMITTED'
     and self.attacker == 'player'
     and self.attackerMove
     and self.attackerMove.type == 'bomb' then
    self.bombClicks = math.min(self.bombClicks + 1, config.BOMB_TAPS_MAX)
  end
end

function Game:beginCommit(side, move)
  if self.phase == 'RESULT' then
    -- cancel the result display; jump straight to COMMITTED
    self.outcomeText = nil
    self.timer = 0
  end
  self.attacker       = side
  self.attackerMove   = move
  self.defenderMove   = nil
  self.bombClicks     = 0   -- reset each new attack
  self.attackerLandAt = self.clock + move.speed * config.SLOW_MO_FACTOR
  self.defenderLandAt = nil
  self:stateFor(side).committedMove = move
  self:stateFor(side).landAt        = self.attackerLandAt

  -- set up bar 1 for the player's attack
  if side == 'player' then
    local t = move.setupTime or (move.speed * config.SLOW_MO_FACTOR)
    self.setupBar.total     = t
    self.setupBar.remaining = t
  end
  self:stateFor(self:other(side)).committedMove = nil
  self:setPhase('COMMITTED')
  print(('[COMMIT] %s: %s (%s)  lands in %.2fs'):format(
    side, move.phrase, move.type, move.speed * config.SLOW_MO_FACTOR))
  if side == 'player' then self.brain:onPlayerCommit() end

  -- if AI just committed and player has an active block, auto-react with it
  if side == 'ai' and self.blockActive and self.activeBlockMove then
    print('[AUTO-BLOCK] active block reacts to AI attack')
    self:submitReaction('player', self.activeBlockMove)
  end
end

function Game:submitReaction(side, move)
  self.defenderMove   = move
  self.defenderLandAt = self.clock + move.speed * config.SLOW_MO_FACTOR
  self:stateFor(side).committedMove = move
  self:stateFor(side).landAt        = self.defenderLandAt
  -- set bar 1 immediately for player reactions (counter/interrupt moves)
  if side == 'player' and move.type ~= 'block' and move.type ~= 'evade' then
    local t = move.setupTime or (move.speed * config.SLOW_MO_FACTOR)
    self.setupBar.total     = t
    self.setupBar.remaining = t
  end
  print(('[REACT] %s: %s (%s)'):format(side, move.phrase, move.type))
  if move.type == 'evade' then
    local fig = self:figFor(side)
    if move.phrase == 'duck' then fig:duckFor(move.duration)
    elseif move.phrase == 'jump' then fig:jumpNow() end
  end
end

function Game:_resolveAt()
  local r = self.attackerLandAt or math.huge
  local D = self.defenderMove
  if D and D.type ~= 'block' and D.type ~= 'counter' and D.type ~= 'evade'
     and self.defenderLandAt and self.defenderLandAt < r then
    r = self.defenderLandAt
  end
  return r
end

function Game:windowRemaining()
  if self.phase ~= 'COMMITTED' then return 0 end
  return math.max(0, self:_resolveAt() - self.clock)
end

-- ===== resolution ================================================

function Game:resolve()
  -- For bomb: replace the fixed damage with the click-scaled value before resolving.
  local A = self.attackerMove
  if A.type == 'bomb' then
    local computed = {}
    for k, v in pairs(A) do computed[k] = v end
    computed.damage = self:bombDamage()
    A = computed
  end
  local D   = self.defenderMove
  local out = resolution.resolveTimed(A, D, self.attackerLandAt, self.defenderLandAt)
  self.lastOutcome = out

  local atkSide        = self.attacker
  local defSide        = self:other(atkSide)
  local atk, def       = self:stateFor(atkSide), self:stateFor(defSide)
  local atkFig, defFig = self:figFor(atkSide), self:figFor(defSide)

  atk.hp = math.max(0, atk.hp - out.dmgToAttacker)
  def.hp = math.max(0, def.hp - out.dmgToDefender)

  local line, label
  if out.kind == 'LANDS' then
    line  = A.phrase .. ' lands -> ' .. def.name .. ' -' .. out.dmgToDefender
    label = A.phrase:upper() .. ' LANDS'
    defFig:feedback('-' .. out.dmgToDefender, config.colors.ink, true)
  elseif out.kind == 'BLOCKED' then
    line  = A.phrase .. ' blocked -> 0 damage'
    label = 'BLOCKED'
    defFig:feedback('BLOCKED', config.colors.grey, false)
  elseif out.kind == 'COUNTERED' then
    line  = A.phrase .. ' countered by ' .. D.phrase .. ' -> ' .. atk.name .. ' -' .. out.dmgToAttacker
    label = 'COUNTERED!'
    atkFig:feedback('COUNTER!', config.colors.orange, true)
  elseif out.kind == 'GRABBED' then
    line  = A.phrase .. ' grabbed -> ' .. atk.name .. ' -' .. out.dmgToAttacker
    label = 'GRABBED!'
    atkFig:feedback('-' .. out.dmgToAttacker, config.colors.ink, true)
  elseif out.kind == 'INTERRUPTED' then
    line  = D.phrase .. ' interrupts ' .. A.phrase .. ' -> ' .. atk.name .. ' -' .. out.dmgToAttacker
    label = 'INTERRUPTED!'
    atkFig:feedback('-' .. out.dmgToAttacker, config.colors.ink, true)
  elseif out.kind == 'DODGED' then
    line  = def.name .. ' dodged ' .. A.phrase
    label = 'DODGED!'
    defFig:feedback('DODGED!', config.colors.dodge, false)   -- no knockback: they evaded
  else -- TRADE
    line  = A.phrase .. ' / ' .. D.phrase .. ' trade -> ' ..
            def.name .. ' -' .. out.dmgToDefender .. ', ' ..
            atk.name .. ' -' .. out.dmgToAttacker
    label = 'TRADE!'
    defFig:feedback('-' .. out.dmgToDefender, config.colors.ink, true)
    atkFig:feedback('-' .. out.dmgToAttacker, config.colors.ink, true)
  end

  print('[RESOLVE] ' .. line)
  print(('[HP] %s=%d  %s=%d'):format(self.pState.name, self.pState.hp,
                                      self.aState.name, self.aState.hp))
  self.outcomeText = label

  -- apply player cooldown
  local playerIsAtk  = (atkSide == 'player')
  local playerDmg    = playerIsAtk and out.dmgToAttacker or out.dmgToDefender
  local playerMissed = playerIsAtk
    and (out.kind == 'BLOCKED' or out.kind == 'DODGED')

  if playerDmg > 0 then
    self.pCooldownUntil  = self.clock + config.COOLDOWN_HIT
    self.pCooldownTotal  = config.COOLDOWN_HIT
    self.stateBar.mode      = 'cooldown'
    self.stateBar.total     = config.COOLDOWN_HIT
    self.stateBar.remaining = config.COOLDOWN_HIT
    print(('[COOLDOWN] hit -> %.2fs'):format(config.COOLDOWN_HIT))
  elseif playerMissed then
    self.pCooldownUntil  = self.clock + config.COOLDOWN_MISS
    self.pCooldownTotal  = config.COOLDOWN_MISS
    self.stateBar.mode      = 'cooldown'
    self.stateBar.total     = config.COOLDOWN_MISS
    self.stateBar.remaining = config.COOLDOWN_MISS
    print(('[COOLDOWN] miss -> %.2fs'):format(config.COOLDOWN_MISS))
  elseif playerIsAtk and self.attackerMove and self.attackerMove.cooldownTime
         and self.attackerMove.cooldownTime > 0 then
    -- clean hit: use the move's cooldownTime for bar 2
    self.stateBar.mode      = 'cooldown'
    self.stateBar.total     = self.attackerMove.cooldownTime
    self.stateBar.remaining = self.attackerMove.cooldownTime
    print(('[COOLDOWN] clean hit -> %.2fs'):format(self.attackerMove.cooldownTime))
  end

  -- store phrase for queue display during cooldown phase
  if atkSide == 'player' and self.attackerMove then
    self.lastResolvedPlayerPhrase = self.attackerMove.phrase
  end

  -- if player attacked while block was still active and the hit just landed:
  -- collapse the block bar and switch bar 2 to cooldown immediately
  if self.blockActive and atkSide == 'player' then
    self.blockActive    = false
    self.blockDrainFast = false
    local cd = (self.attackerMove and self.attackerMove.cooldownTime) or config.COOLDOWN_MISS
    self.stateBar.mode      = 'cooldown'
    self.stateBar.total     = cd
    self.stateBar.remaining = cd
    print(('[BLOCK COLLAPSED] bar 2 -> cooldown %.2fs'):format(cd))
  end

  -- clear action bubbles now that resolution is done
  self.pState.committedMove = nil
  self.aState.committedMove = nil
end

function Game:toIdle()
  self:_clearExchange()
  self.outcomeText = nil
  self.pState.currentInput = ''
  self.setupBar.remaining = 0
  self.blockActive     = false
  self.blockDrainFast  = false
  self.activeBlockMove = nil
  self.lastResolvedPlayerPhrase = nil
  if self.stateBar.mode == 'block' then
    self.stateBar.mode      = 'none'
    self.stateBar.remaining = 0
  end
  self.attackQueue = {}
  self:setPhase('IDLE')
end

function Game:restart()
  self.pState.hp, self.aState.hp = config.HP_MAX, config.HP_MAX
  self.pState.currentInput = ''
  self.pCooldownUntil  = 0
  self.pCooldownTotal  = 0
  self.bombClicks      = 0
  self.setupBar = { total = 0, remaining = 0 }
  self.stateBar = { total = 0, remaining = 0, mode = 'none' }
  self.blockActive     = false
  self.blockDrainFast  = false
  self.activeBlockMove = nil
  self.attackQueue     = {}
  self.lastResolvedPlayerPhrase = nil
  self:_clearExchange()
  self.outcomeText = nil
  self.lastOutcome = nil
  self.flashTimer  = 0
  self.player:reset()
  self.ai:reset()
  self.brain = AIBrain()
  self:setPhase('IDLE')
  print('[RESTART] match reset to full HP')
end

-- ===== bar ticking ===============================================

function Game:_tickBars(dt)
  -- Bar 1 (setup): mirrors time until hit lands
  -- covers both attacker role and reaction/counter role
  if self.phase == 'COMMITTED' and self.attacker == 'player' and self.attackerLandAt then
    self.setupBar.remaining = math.max(0, self.attackerLandAt - self.clock)
  elseif self.phase == 'COMMITTED' and self.attacker == 'ai'
         and self.pState.committedMove and self.defenderLandAt then
    -- player submitted a reaction (counter/interrupt); show its setup on bar 1
    self.setupBar.total     = self.pState.committedMove.setupTime
                           or (self.pState.committedMove.speed * config.SLOW_MO_FACTOR)
    self.setupBar.remaining = math.max(0, self.defenderLandAt - self.clock)
  elseif not self.blockActive then
    self.setupBar.remaining = 0
  end

  -- Post-block attack delay: bar 1 ticks down independently while block is up
  -- (only when player is NOT mid-attack)
  if self.blockActive and self.setupBar.remaining > 0
     and not (self.phase == 'COMMITTED' and self.attacker == 'player') then
    self.setupBar.remaining = math.max(0, self.setupBar.remaining - dt)
  end

  -- Bar 2 (state bar)
  if self.stateBar.mode == 'cooldown' then
    self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt)
    if self.stateBar.remaining <= 0 then
      self.stateBar.mode = 'none'
      -- dequeue next attack if one is waiting (populated in Chunk 5)
      if self.attackQueue and #self.attackQueue > 0 then
        local nextMove = table.remove(self.attackQueue, 1)
        print(('[DEQUEUE] firing "%s"'):format(nextMove.phrase))
        self:beginCommit('player', nextMove)
      end
    end
  elseif self.stateBar.mode == 'block' then
    local speed = self.blockDrainFast and 2 or 1
    self.stateBar.remaining = math.max(0, self.stateBar.remaining - dt * speed)
    if self.stateBar.remaining <= 0 then
      self.blockActive    = false
      self.blockDrainFast = false
      self.stateBar.mode  = 'none'
      if self.attackQueue and #self.attackQueue > 0 then
        local nextMove = table.remove(self.attackQueue, 1)
        self:beginCommit('player', nextMove)
      end
    end
  end
end

-- ===== update ====================================================

function Game:updateMovement(dt)
  local p = self.player
  p:setDuck(love.keyboard.isDown('down'))
  if not p.ducking then
    if love.keyboard.isDown('left')  then p:moveBy(-config.MOVE_SPEED * dt) end
    if love.keyboard.isDown('right') then p:moveBy( config.MOVE_SPEED * dt) end
  end
  p:update(dt)
  self.ai:update(dt)
end

function Game:update(dt)
  if self.phase == 'SELECT' then return end
  if self.phase == 'KO' then return end
  self.clock = self.clock + dt
  self:updateMovement(dt)
  self.brain:update(dt, self)
  self:_tickBars(dt)
  if self.flashTimer > 0 then self.flashTimer = self.flashTimer - dt end

  if self.phase == 'COMMITTED' then
    if self.clock >= self:_resolveAt() then
      self:setPhase('RESOLVING')
    end
  elseif self.phase == 'RESOLVING' then
    self:resolve()
    if self.pState.hp <= 0 or self.aState.hp <= 0 then
      self:setPhase('KO')
      print('[KO] ' .. (self.pState.hp <= 0 and self.pState.name or self.aState.name) .. ' is down')
    else
      self:setPhase('RESULT')
      self.timer = config.RESULT_TIME
    end
  elseif self.phase == 'RESULT' then
    self.timer = self.timer - dt
    if self.timer <= 0 then self:toIdle() end
  end
end

return Game
