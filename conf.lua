-- Love2D window/module configuration (runs before love.load).
local config = require 'src.config'

function love.conf(t)
  t.identity = 'typercombat'
  t.window.title  = 'TyperCombat'
  t.window.width  = config.WIN_W
  t.window.height = config.WIN_H
  t.window.resizable = false

  t.modules.physics  = false
  t.modules.joystick = false
end
