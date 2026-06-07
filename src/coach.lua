-- A coaching stick figure on the far edge of the stage. Purely visual: no HP,
-- no movement. Opens its mouth (arc) when its fighter has a committed move so
-- it looks like the action bubble came from the coach.
local class  = require 'lib.middleclass'
local config = require 'src.config'

local lg = love.graphics

local Coach = class('Coach')

-- facing: +1 = looking right (toward player), -1 = looking left (toward AI)
function Coach:initialize(x, facing)
  self.x      = x
  self.facing = facing
end

function Coach:draw(mouthOpen)
  local x     = self.x
  local feetY = config.GROUND_Y
  local h     = config.COACH_H
  local headR = math.floor(h * 0.11 + 0.5)   -- ≈10px at COACH_H=90

  local headCY = feetY - h + headR
  local hipY   = feetY - h * 0.38
  local armY   = headCY + headR + 10

  lg.setColor(config.colors.ink)
  lg.setLineWidth(2)

  -- head
  lg.circle('line', x, headCY, headR)

  -- mouth: open arc (U shape) or closed flat line
  if mouthOpen then
    -- 'open' arctype = just the curved line, no closing sides
    lg.arc('line', 'open', x, headCY + headR * 0.42, headR * 0.40, 0, math.pi)
  else
    lg.line(x - headR * 0.30, headCY + headR * 0.45,
            x + headR * 0.30, headCY + headR * 0.45)
  end

  -- body
  lg.line(x, headCY + headR, x, hipY)

  -- raised arm toward the fighter (coaching / directing gesture)
  lg.line(x, armY, x + self.facing * 22, armY - 10)
  -- back arm lower
  lg.line(x, armY, x - self.facing * 14, armY + 8)

  -- legs: slight stance toward the ring
  lg.line(x, hipY, x + self.facing * 12, feetY)
  lg.line(x, hipY, x - self.facing * 10, feetY)

  lg.setLineWidth(1)
end

return Coach
