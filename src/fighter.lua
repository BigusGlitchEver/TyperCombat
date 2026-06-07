-- A single stick figure built from love.graphics primitives. Handles movement
-- (walk/jump/duck) and hit reactions: a knockback snap-offset and a transient
-- floating feedback label (damage number / BLOCKED / COUNTER!). Drawing of the
-- label itself lives in ui.lua; the Fighter just holds the state + timers.
local class  = require 'lib.middleclass'
local config = require 'src.config'

local lg = love.graphics

local Fighter = class('Fighter')

-- facing: +1 = looking right, -1 = looking left
function Fighter:initialize(x, facing, name)
  self.x       = x
  self.baseX   = x        -- home position (restored on reset)
  self.facing  = facing
  self.name    = name
  self.hpMax   = config.HP_MAX
  self.hp      = config.HP_MAX

  -- movement state
  self.yOffset  = 0
  self.vy       = 0
  self.grounded = true
  self.ducking  = false

  -- forced evasion (from submitting duck/jump as a move, not keyboard)
  self.forceDuckTimer = 0  -- if > 0: stay ducked regardless of keyboard

  -- hit-reaction state
  self.kbX     = 0        -- knockback x offset (snaps to KNOCKBACK, then back)
  self.kbTimer = 0
  self.fbText  = nil      -- floating feedback label
  self.fbColor = nil
  self.fbTimer = 0
end

function Fighter:moveBy(dx)
  self.x = math.max(config.PLAYER_MIN_X, math.min(config.PLAYER_MAX_X, self.x + dx))
end

function Fighter:jump()
  if self.grounded and not self.ducking then
    self.vy = config.JUMP_IMPULSE
    self.grounded = false
  end
end

function Fighter:setDuck(on)
  if self.forceDuckTimer > 0 then return end   -- forced duck overrides keyboard
  self.ducking = on and self.grounded
end

-- Trigger a duck from a move submission (independent of keyboard).
function Fighter:duckFor(duration)
  self.forceDuckTimer = duration
  self.ducking = true
end

-- Trigger a jump from a move submission.
function Fighter:jumpNow()
  self:jump()
end

-- Trigger a hit reaction. `knock` slides the figure away from its opponent.
function Fighter:feedback(label, color, knock)
  self.fbText  = label
  self.fbColor = color
  self.fbTimer = config.FB_TIME
  if knock then
    self.kbX     = -self.facing * config.KNOCKBACK   -- away from the opponent
    self.kbTimer = config.KB_TIME
  end
end

function Fighter:reset()
  self.x = self.baseX
  self.yOffset, self.vy, self.grounded, self.ducking = 0, 0, true, false
  self.forceDuckTimer = 0
  self.kbX, self.kbTimer = 0, 0
  self.fbText, self.fbTimer = nil, 0
end

function Fighter:update(dt)
  if self.forceDuckTimer > 0 then
    self.forceDuckTimer = self.forceDuckTimer - dt
    self.ducking = true
    if self.forceDuckTimer <= 0 then self.ducking = false end
  end
  if not self.grounded then
    self.yOffset = self.yOffset + self.vy * dt
    self.vy = self.vy - config.GRAVITY * dt
    if self.yOffset <= 0 then
      self.yOffset, self.vy, self.grounded = 0, 0, true
    end
  end
  if self.kbTimer > 0 then
    self.kbTimer = self.kbTimer - dt
    if self.kbTimer <= 0 then self.kbX = 0 end   -- snap back
  end
  if self.fbTimer > 0 then self.fbTimer = self.fbTimer - dt end
end

function Fighter:draw()
  local f     = self.facing
  local x     = self.x + self.kbX
  local feetY = config.GROUND_Y - self.yOffset
  local h     = self.ducking and (config.FIGHTER_H * config.DUCK_SCALE) or config.FIGHTER_H
  local headR = config.FIGHTER_H * 0.10

  local headCY    = feetY - h + headR
  local shoulderY = headCY + headR + 6
  local armY      = shoulderY + 10
  local hipY      = feetY - h * 0.375

  lg.setColor(config.colors.ink)
  lg.setLineWidth(3)
  lg.circle('line', x, headCY, headR)
  lg.line(x, headCY + headR, x, hipY)
  lg.line(x, armY, x + f * 24, armY - 6)
  lg.line(x, armY, x - f * 18, armY + 12)
  lg.line(x, hipY, x + f * 16, feetY)
  lg.line(x, hipY, x - f * 14, feetY)
  lg.setLineWidth(1)
end

return Fighter
