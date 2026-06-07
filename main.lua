-- TyperCombat -- entry point. Thin glue: love callbacks delegate to the Game
-- controller (phase machine + movement) and the UI.
local config = require 'src.config'
local world  = require 'src.world'
local Game   = require 'src.game'
local ui     = require 'src.ui'

local game

function love.load()
  love.graphics.setBackgroundColor(config.colors.bg)
  ui.load()
  game = Game()
end

function love.update(dt)
  game:update(dt)
end

function love.textinput(t)
  game:textinput(t)
end

function love.keypressed(key)
  game:keypressed(key)
end

function love.mousepressed(x, y, button)
  game:mousepressed(x, y, button)
end

function love.draw()
  world.draw()
  game.player:draw()
  game.ai:draw()
  ui.draw(game)
end
