-- World: the stage backdrop. For now just the ground line; the white
-- background is set once in love.load (Love clears to it every frame).
local config = require 'src.config'

local lg = love.graphics

local world = {}

function world.draw()
  lg.setColor(config.colors.ink)
  lg.setLineWidth(2)
  lg.line(0, config.GROUND_Y, config.WIN_W, config.GROUND_Y)
  lg.setLineWidth(1)
end

return world
