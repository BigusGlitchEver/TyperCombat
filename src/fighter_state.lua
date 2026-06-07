-- Runtime COMBAT state for one fighter (distinct from fighter.lua, which is the
-- visual stick figure). Holds what the fighter is currently typing/committing and
-- which phase of the turn it's in. No logic yet -- the phase machine (next prompt)
-- will drive these fields.
local class  = require 'lib.middleclass'
local config = require 'src.config'

local FighterState = class('FighterState')

function FighterState:initialize(name, hp)
  self.name          = name
  self.hp            = hp or config.HP_MAX
  self.currentInput  = ''        -- phrase being typed
  self.committedMove = nil       -- move entry once Enter is pressed
  self.landAt        = nil       -- clock time this fighter's committed move lands
  self.phase         = 'IDLE'    -- mirrors Game phase: IDLE|COMMITTED|RESOLVING|RESULT
end

return FighterState
