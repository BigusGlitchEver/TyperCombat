-- UI: HP bars (driven by fighter_state), name labels, typing input box, jagged
-- comic action bubbles above committing fighters, floating hit-feedback labels,
-- a phase/timer debug label, the RESULT outcome, and the KO screen.
local config     = require 'src.config'
local bars       = require 'src.bars'
local qdisp      = require 'src.queue_display'
local charSelect = require 'src.character_select'
local moveCard   = require 'src.move_card'

local lg = love.graphics

local ui = {}

function ui.load()
  ui.font  = lg.newFont(18)
  ui.small = lg.newFont(13)
  ui.big   = lg.newFont(24)
  ui.huge  = lg.newFont(72)   -- KO!
  bars.load()
  qdisp.load()
  charSelect.load()
  moveCard.load()
end

local function setColor(c, a)
  lg.setColor(c[1], c[2], c[3], a or c[4] or 1)
end

local function hpBar(x, y, w, h, frac, fill)
  frac = math.max(0, math.min(1, frac))
  setColor(config.colors.hpBack)
  lg.rectangle('fill', x, y, w, h)
  setColor(fill)
  lg.rectangle('fill', x, y, w * frac, h)
  setColor(config.colors.ink)
  lg.setLineWidth(2)
  lg.rectangle('line', x, y, w, h)
  lg.setLineWidth(1)
end

-- jagged "comic" starburst bubble centered at (cx, cy), sized to the text
local function actionBubble(text, cx, cy)
  lg.setFont(ui.font)
  local tw = ui.font:getWidth(text)
  local rx = tw / 2 + 24
  local ry = ui.font:getHeight() / 2 + 16
  local pts, n = {}, 22
  for i = 0, n - 1 do
    local ang = (i / n) * math.pi * 2 - math.pi / 2
    local r   = (i % 2 == 0) and 1.0 or 0.74          -- outer / inner spike
    pts[#pts + 1] = cx + math.cos(ang) * rx * r
    pts[#pts + 1] = cy + math.sin(ang) * ry * r
  end
  setColor(config.colors.bubble); lg.polygon('fill', pts)
  setColor(config.colors.ink); lg.setLineWidth(2); lg.polygon('line', pts); lg.setLineWidth(1)
  -- move name in faux-bold
  local tx, ty = cx - tw / 2, cy - ui.font:getHeight() / 2
  setColor(config.colors.ink)
  lg.print(text, tx, ty); lg.print(text, tx + 1, ty)
end

local function figureTopY(fig)
  return config.GROUND_Y - config.FIGHTER_H - fig.yOffset
end

-- floating feedback label (damage number / BLOCKED / COUNTER!) above a figure
local function drawFeedback(fig)
  if not (fig.fbTimer and fig.fbTimer > 0 and fig.fbText) then return end
  local alpha = math.min(1, fig.fbTimer / config.FB_TIME)   -- fade out
  lg.setFont(ui.big)
  setColor(fig.fbColor or config.colors.ink, alpha)
  lg.printf(fig.fbText, (fig.x + fig.kbX) - 90, figureTopY(fig) - 34, 180, 'center')
end

-- windup countdown under an attacking fighter: depletes from full to empty as
-- their committed move approaches landing. (Defensive moves have no windup.)
local function drawWindupBar(fig, state, game)
  local m = state.committedMove
  if not m or m.speed <= 0 or not state.landAt then return end
  local total     = m.speed * config.SLOW_MO_FACTOR
  local remaining = math.max(0, state.landAt - game.clock)
  local frac      = total > 0 and (remaining / total) or 0
  local w, h = 96, 9
  local x = (fig.x + fig.kbX) - w / 2
  local y = config.GROUND_Y + 34
  setColor(config.colors.hpBack); lg.rectangle('fill', x, y, w, h)
  setColor(config.colors.windup);  lg.rectangle('fill', x, y, w * frac, h)
  setColor(config.colors.ink); lg.setLineWidth(2); lg.rectangle('line', x, y, w, h); lg.setLineWidth(1)
end

-- Bomb charging bar: wide panel below the player, showing click power and fuse.
local function drawBombBar(game)
  local fig      = game.player
  local clicks   = game.bombClicks
  local frac     = math.min(1, clicks / config.BOMB_TAPS_MAX)
  local pct      = math.floor(frac * 100 + 0.5)
  local dmg      = game:bombDamage()
  local fuse     = game:windowRemaining()

  -- color shifts red -> amber -> green as power builds
  local barColor = frac < 0.34 and config.colors.bombLow
                or frac < 0.67 and config.colors.bombMid
                or config.colors.bombHigh

  local bw, bh = 220, 16
  local bx = (fig.x + fig.kbX) - bw / 2
  local by = config.GROUND_Y + 28

  -- background track
  setColor(config.colors.hpBack); lg.rectangle('fill', bx, by, bw, bh)
  -- fill
  setColor(barColor); lg.rectangle('fill', bx, by, bw * frac, bh)
  -- border
  setColor(config.colors.ink); lg.setLineWidth(2)
  lg.rectangle('line', bx, by, bw, bh); lg.setLineWidth(1)

  -- labels: "TAP!" prompt, percentage, tap count, estimated damage, fuse
  lg.setFont(ui.small); setColor(config.colors.ink)
  lg.printf(pct .. '%  ' .. clicks .. ' taps  ~' .. dmg .. ' dmg', bx, by + bh + 3, bw, 'center')
  lg.printf('TAP/CLICK!  fuse ' .. ('%.1f'):format(fuse) .. 's',   bx, by - 14, bw, 'center')
end

function ui.draw(game)
  local W, H, ink = config.WIN_W, config.WIN_H, config.colors.ink

  -- character selection screen (drawn instead of normal game UI)
  if game.phase == 'SELECT' then
    charSelect.draw()
    return
  end

  -- in-game: update move card if character changed
  if game.activeChar then
    moveCard.setCharacter(game.activeChar)
  end

  -- coaches on the far edges; mouths open while their fighter has a bubble
  game.playerCoach:draw(game.pState.committedMove ~= nil)
  game.aiCoach:draw(game.aState.committedMove ~= nil)

  -- HP bars driven by combat state
  local bw, bh = 380, 24
  hpBar(20, 20, bw, bh, game.pState.hp / config.HP_MAX, config.colors.hpPlayer)
  hpBar(W - 20 - bw, 20, bw, bh, game.aState.hp / config.HP_MAX, config.colors.hpAI)

  -- name labels
  lg.setFont(ui.font); setColor(ink)
  lg.printf(game.player.name, game.player.x - 60, config.GROUND_Y + 10, 120, 'center')
  lg.printf(game.ai.name,     game.ai.x - 60,     config.GROUND_Y + 10, 120, 'center')

  -- action bubbles: above any fighter with a committed move (cleared on resolve)
  if game.pState.committedMove then
    actionBubble(game.pState.committedMove.phrase, game.player.x + game.player.kbX, figureTopY(game.player) - 34)
  end
  if game.aState.committedMove then
    actionBubble(game.aState.committedMove.phrase, game.ai.x + game.ai.kbX, figureTopY(game.ai) - 34)
  end

  -- hit feedback labels
  drawFeedback(game.player)
  drawFeedback(game.ai)

  -- player timer bars (new two-bar system)
  bars.draw(game)

  -- bomb charger when player has bomb in flight
  if game.phase == 'COMMITTED' and game.attacker == 'player'
     and game.attackerMove and game.attackerMove.type == 'bomb' then
    drawBombBar(game)
  end

  -- AI windup bar (unchanged)
  drawWindupBar(game.ai, game.aState, game)

  -- RESULT outcome text
  if game.phase == 'RESULT' and game.outcomeText then
    lg.setFont(ui.big); setColor(ink)
    lg.printf(game.outcomeText, 0, config.GROUND_Y - config.FIGHTER_H - 86, W, 'center')
  end

  -- phase / timer debug label
  lg.setFont(ui.small); setColor(config.colors.debug)
  local dbg = 'PHASE: ' .. game.phase
  if game.phase == 'COMMITTED' then
    dbg = dbg .. (' (%s attacks)  t=%.2f'):format(game.attacker or '?', game:windowRemaining())
  elseif game.phase == 'RESULT' then
    dbg = dbg .. ('   t=%.2f'):format(game.timer)
  end
  lg.printf(dbg, 0, 54, W, 'center')

  -- move card reminder (bottom-left, above input box)
  moveCard.draw()

  -- attack queue stack (above input box)
  qdisp.draw(game)

  -- typing input box
  local ih = 40
  local iy = H - ih - 8
  local flashing  = game.flashTimer > 0
  local onCooldown = game.clock < game.pCooldownUntil
  local borderColor = flashing    and config.colors.danger
                   or onCooldown  and config.colors.cooldown
                   or              ink
  setColor(flashing and config.colors.flash or config.colors.inputFill)
  lg.rectangle('fill', 8, iy, W - 16, ih)
  setColor(borderColor)
  lg.setLineWidth(2); lg.rectangle('line', 8, iy, W - 16, ih); lg.setLineWidth(1)

  -- cooldown depletion bar: thin strip along the bottom of the input box
  if onCooldown and game.pCooldownTotal > 0 then
    local remaining = math.max(0, game.pCooldownUntil - game.clock)
    local frac      = remaining / game.pCooldownTotal
    local bh        = 4
    setColor(config.colors.cooldown)
    lg.rectangle('fill', 8, iy + ih - bh, (W - 16) * frac, bh)
  end

  lg.setFont(ui.font); setColor(ink)
  local txt = game.pState.currentInput
  -- show cursor only when input is live and cooldown is over
  local typing = (game.phase == 'IDLE' or game.phase == 'COMMITTED' or game.phase == 'RESULT')
                 and not onCooldown
  if typing and (math.floor(love.timer.getTime() * 2) % 2 == 0) then
    txt = txt .. '|'
  end
  if onCooldown and #txt == 0 then
    setColor(config.colors.cooldown, 0.6)
    txt = 'cooldown...'
  end
  lg.printf(txt, 18, iy + (ih - ui.font:getHeight()) / 2, W - 36, 'left')

  -- KO screen
  if game.phase == 'KO' then
    setColor({ 1, 1, 1 }, 0.72)
    lg.rectangle('fill', 0, 0, W, H)
    lg.setFont(ui.huge); setColor(ink)
    lg.printf('KO!', 0, H / 2 - 80, W, 'center')
    lg.setFont(ui.big)
    lg.printf('Press Enter to restart', 0, H / 2 + 24, W, 'center')
  end
end

return ui
