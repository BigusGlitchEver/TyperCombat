-- Pure combat resolution. No state, no love calls -- give it the attacker's
-- committed move and the defender's reactive move (or nil) and it returns the
-- damage each side takes plus an outcome kind. The caller applies the HP.
--
-- attacker = whoever committed first (their move is "in flight")
-- defender = whoever reacted during the slow-mo window (may be nil)
--
-- Rule order (first match wins) maps to the design's 5 rules:
--   nil reaction                         -> LANDS     (rule 4)
--   block vs strike                      -> BLOCKED   (rule 2, absorbed)
--   grab  vs block                       -> GRABBED   (rule 3, grab wins)
--   defender.type in attacker.interruptedBy -> COUNTERED (rule 1)
--   attacker.type in defender.interruptedBy -> LANDS   (attacker beats reaction)
--   otherwise                            -> TRADE     (rule 5, both land)
local M = {}

local TRADE_EPS = 0.12   -- |landing gap| <= this (scaled s) counts as a simultaneous trade

local function contains(list, t)
  for _, v in ipairs(list) do
    if v == t then return true end
  end
  return false
end

-- returns { kind, dmgToDefender, dmgToAttacker }
function M.resolve(attackerMove, defenderMove)
  local A, D = attackerMove, defenderMove

  if not D then
    return { kind = 'LANDS', dmgToDefender = A.damage, dmgToAttacker = 0 }

  elseif D.type == 'block' and (A.type == 'strike' or A.type == 'bomb') then
    return { kind = 'BLOCKED', dmgToDefender = 0, dmgToAttacker = 0 }

  elseif D.type == 'grab' and A.type == 'block' then
    return { kind = 'GRABBED', dmgToDefender = 0, dmgToAttacker = D.damage }

  elseif contains(A.interruptedBy, D.type) then
    return { kind = 'COUNTERED', dmgToDefender = 0, dmgToAttacker = D.damage }

  elseif contains(D.interruptedBy, A.type) then
    return { kind = 'LANDS', dmgToDefender = A.damage, dmgToAttacker = 0 }

  else
    return { kind = 'TRADE', dmgToDefender = A.damage, dmgToAttacker = D.damage }
  end
end

-- Timing-aware resolution. aLand / dLand are absolute (slow-mo-scaled) landing
-- times. Defensive defender moves (block/counter) fall back to the RPS rules
-- above (evaluated when the attack arrives). Offensive defender moves
-- (strike/grab) RACE: the earlier-landing move hits first and interrupts the
-- slower one; a near-tie trades.
function M.resolveTimed(A, D, aLand, dLand)
  if not D or D.type == 'block' or D.type == 'counter' then
    return M.resolve(A, D)
  end

  if D.type == 'evade' then
    -- Duck/jump: works only if the attack lands WITHIN the evade window
    -- (submitted at dLand; active until dLand + duration). Type too early
    -- and the window expires before the attack arrives.
    local dur = D.duration or 0
    if dLand <= aLand and aLand <= dLand + dur
       and contains(D.dodges or {}, A.phrase) then
      return { kind = 'DODGED', dmgToDefender = 0, dmgToAttacker = 0 }
    else
      -- wrong timing, wrong attack, or evade already expired
      return { kind = 'LANDS', dmgToDefender = A.damage, dmgToAttacker = 0 }
    end
  end

  -- offensive race (strike / grab)
  if dLand < aLand - TRADE_EPS then
    return { kind = 'INTERRUPTED', dmgToDefender = 0, dmgToAttacker = D.damage }
  elseif aLand < dLand - TRADE_EPS then
    return { kind = 'LANDS', dmgToDefender = A.damage, dmgToAttacker = 0 }
  else
    return { kind = 'TRADE', dmgToDefender = A.damage, dmgToAttacker = D.damage }
  end
end

return M
