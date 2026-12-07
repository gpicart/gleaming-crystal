-- CATCH RATE.
--
-- Not Polished's.  With the GLEAMING page's CATCH RATE row on Marks or
-- Percent, the bag's Balls pocket shows, in a wild battle, how likely a throw
-- of each ball is to catch the foe in front of the player right now.  The
-- number is not a guess: battle/Balls.lua's preview works out the same
-- modified rate the throw would use (the ball's own rule, the foe's HP and
-- status, the Heavy Ball's weight, the turn, the time of day, the species
-- caught before) and Balls.probability multiplies out the critical capture
-- and the four wobble checks from the same bytes Balls.roll compares.
--
-- Where: on the bag's cards and grid (ui/BagView.lua, bag plan), a dark tag
-- right of the card's description, on the grid's cell and in its footer.
--
--   Marks    ★ under 20%, ★★ from 20% to under 60%, ★★★ from 60%,
--            MAX when the catch is certain (the Master Ball, a rate at 255)
--   Percent  the whole number, 1% at least, 100% only when certain
--
-- Nothing is drawn outside a battle, in a trainer battle, in the catching
-- lesson (its pack is the DUDE's and is not opened through openPack), at a
-- foe in the middle of Fly or Dig (the ball is not thrown), or in any other
-- pocket.
--
-- The numbers open once Kurt is back home from the Slowpoke Well
-- (EVENT_CLEARED_SLOWPOKE_WELL, which the Azalea gym already asks for;
-- docs/dev/info-unlocks-plan.md, decision 12), or with INFO All.  The row
-- can be set before; its description says when it shows.
--
-- The marks and the percent sign are the cart's small font's (ui/SmallFont.lua).
--
-- Mechanism (patches, docs/dev/cart-seams.md): BattleState.openPack
-- (which battle the pack was opened over); ui/Pack.lua asks CatchRate.forMenu
-- while it draws the bag.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.ui.CatchRate"):gsub("ui%.CatchRate$", "")

local CatchRate = {}

CatchRate.KURT_EVENT = 49  -- EVENT_CLEARED_SLOWPOKE_WELL (Polished 3.2.3)

-- Whether the numbers show for `save`: INFO All, or Kurt's event
-- (`isSet(n)` reads an event flag).
function CatchRate.opened(save, isSet)
  if require(ROOT .. "InfoUnlocks").all(save) then return true end
  return type(isSet) == "function" and isSet(CatchRate.KURT_EVENT) == true
end

-- The same for the game being played.
function CatchRate.openNow()
  local game = CatchRate.game and CatchRate.game()
  local events = game and game.world and game.world.events
  local function isSet(n)
    if not events then return false end
    local ok, set = pcall(events.get, events, n)
    return ok and set == true
  end
  return CatchRate.opened(game and game.save, isSet)
end

-- The text for a preview, or nil.  `mode` is "marks" or "percent".
function CatchRate.text(mode, preview)
  if type(preview) ~= "table" then return nil end
  local chance, certain = preview.chance or 0, preview.certain
  if mode == "marks" then
    if certain then return "MAX" end
    if chance >= 0.6 then return "★★★" end
    if chance >= 0.2 then return "★★" end
    return "★"
  elseif mode == "percent" then
    if certain then return "100%" end
    local n = math.floor(chance * 100 + 0.5)
    if n < 1 then n = 1 end
    if n > 99 then n = 99 end
    return n .. "%"
  end
  return nil
end

-- UTF-8 aware length, for right-aligning "★★".
local function width(s)
  local n = 0
  for _ in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
  return n
end
CatchRate.width = width

-- The battle state the pack is over, while it is a wild battle that takes
-- a ball now; nil otherwise.
function CatchRate.target(state)
  if type(state) ~= "table" or state.tutorial or state.contest then return nil end
  local battle = state.battle
  if not (battle and battle.wild and battle.enemy) then return nil end
  local BattleState = require("src.ui.gen2.BattleState")
  if BattleState.isVanished and BattleState.isVanished(battle.enemy) then return nil end
  return state
end

-- The preview of `ball` for the foe of `state` (a gen 2 BattleState).
function CatchRate.preview(state, ball)
  local Balls = require(ROOT .. "battle.Balls")
  local o = state.catchOptions and state:catchOptions(ball)
  if not o then return nil end
  local ok, preview = pcall(Balls.preview, o.battle, ball, o.mon, o.def, o)
  return ok and preview or nil
end

-- For a bag being drawn: a function from a ball's id to its text, or nil
-- when the bag shows none (the option Off, no wild battle, the lesson,
-- another pocket, before Kurt).  `mode` is the CATCH RATE option's value;
-- `open` CatchRate.openNow()'s answer (true when absent).
function CatchRate.forMenu(menu, mode, open)
  if mode ~= "marks" and mode ~= "percent" then return nil end
  if open == false then return nil end
  if type(menu) ~= "table" or not menu.battle or menu.tutorial then return nil end
  local pocket = menu.pocket and menu:pocket()
  if not (pocket and pocket.id == "BALL") then return nil end
  local state = CatchRate.target(CatchRate.state)
  if not state then return nil end
  return function(id) return CatchRate.text(mode, CatchRate.preview(state, id)) end
end

function CatchRate.apply(mod, _cache, Log)
  CatchRate.game = function() return mod.game end
  local BattleState = require("src.ui.gen2.BattleState")
  local openPack = Patch.original(BattleState, "openPack")
  Patch.wrap(BattleState, "openPack", function(self, ...)
    CatchRate.state = self
    return openPack(self, ...)
  end)
  mod.events:on("battle.ended", function() CatchRate.state = nil end)
  if Log then Log.say("catch rate: the Balls pocket's chances in a wild battle (CATCH RATE, off by default)") end
  return true
end

return CatchRate
