-- EFFECTIVENESS: chevrons on the FIGHT list.
--
-- Not Polished's: the cart's row, from gpicart's earlier port (batch of
-- ideas, PR C), off by default here.  At column 18 of each row of the move
-- list, how the move's type fares against the foe on the field:
--
--   ▲▲  x4      ▲  x2      (green)
--   ▼   x1/2    ▼▼ x1/4    (red)
--   ×   no effect          (grey)
--
-- Nothing on a neutral move or a status move.  Types only, so nothing about
-- the foe is given away: no abilities (Levitate, Wonder Guard) and no items
-- (the Air Balloon).  What counts:
--   * the move's type as the battle sees it (Hidden Power by the DVs)
--     against the foe's current types (Conversion and the like count);
--   * Ground against a Flying type: ×, as CheckAirborne answers;
--   * a Ghost identified by Foresight or Odor Sleuth takes Normal and
--     Fighting (the battle's own identified matchups);
--   * fixed damage (Sonic Boom, Dragon Rage, Seismic Toss, Night Shade,
--     Super Fang), Counter, Mirror Coat and the OHKO moves: only the
--     immunity (× or nothing).
--
-- The same marks follow the player to the SWITCH screens (docs/dev/
-- switch-effectiveness-plan.md): in battle, the moves of any party member
-- against the foe on the field, on the summary's Moves tab (the name in the
-- mark's colour and the arrows after it) and on the party menu's side card
-- (the colour alone).  `Chevrons.forParty` answers both.
--
-- Only against a species already seen (docs/dev/info-unlocks-plan.md,
-- decision 13): a foe whose species the Pokedex had not seen when it came
-- out gets no mark in that battle, and every later meeting does.  INFO All
-- marks everything.  The engine stamps the seen flag as the foe comes out
-- (BattleState:markSeen); the wrap notes the species that were new first,
-- on the engine's battle (`battle.cartFirstMeet`).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Chevrons = {}
local function InfoUnlocks()
  return require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
    :gsub("^%./", ""):gsub("[/\\]", ".") .. ".InfoUnlocks")
end
local Cards = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".ui.BattleCards")

Chevrons.COLUMN = 18
-- One table for every screen that paints a mark.
Chevrons.COLORS = Cards.MARK_COL
Chevrons.ONLY_IMMUNITY = {
  EFFECT_STATIC_DAMAGE = true, EFFECT_LEVEL_DAMAGE = true, EFFECT_SUPER_FANG = true,
  EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true, EFFECT_OHKO = true, EFFECT_PSYWAVE = true,
}

-- The mark for a x10 multiplier: text and colour key, or nil.
function Chevrons.mark(multiplier, onlyImmunity)
  if multiplier == nil then return nil end
  if multiplier <= 0 then return "×", "none" end
  if onlyImmunity or multiplier == 10 then return nil end
  if multiplier >= 40 then return "▲▲", "up" end
  if multiplier > 10 then return "▲", "up" end
  if multiplier <= 2 then return "▼▼", "down" end
  return "▼", "down"
end

local function isStatus(def)
  local cat = def.category and tostring(def.category):upper()
  if cat == "STATUS" then return true end
  return cat == nil and (def.power or 0) == 0
end

-- The x10 multiplier of `moveId` from `attacker` against `defender`, or nil
-- for a status move.  `battle` is the engine's Gen 2 battle.
function Chevrons.multiplier(battle, attacker, defender, moveId)
  if not (battle and defender and moveId) then return nil end
  local def = battle.moveDef and battle:moveDef(moveId)
  if not def or isStatus(def) then return nil end
  local moveType = def.type
  if def.effect == "EFFECT_HIDDEN_POWER" and battle.hiddenPower then
    -- No mark for a type the player cannot read yet (the Type Prism).
    if not InfoUnlocks().current("TYPE_PRISM") then return nil end
    local ok, _, t = pcall(battle.hiddenPower, battle, attacker, def)
    if ok and t then moveType = t end
  end
  local types = battle.battlerTypes and battle:battlerTypes(defender) or defender.types or {}
  for _, t in ipairs(types) do
    if moveType == "GROUND" and t == "FLYING" then return 0, def end
  end
  local Damage = require("src.battle.gen2.Damage")
  local matchups = battle.matchupsAgainst and battle:matchupsAgainst(defender)
  return Damage.typeMultiplier(moveType, types, matchups), def
end

-- Whether `defender` is met for the first time in `battle` (its species
-- was new to the Pokedex when it came out), with INFO Story.
function Chevrons.firstMeet(battle, defender)
  local first = battle and battle.cartFirstMeet
  if not (first and defender and first[defender.species]) then return false end
  return not InfoUnlocks().allNow()
end

-- BattleState:markSeen's wrap: note a species the save had not seen.
function Chevrons.noteSeen(state, mon)
  local battle = state and state.battle
  if not (battle and mon and mon.species) then return end
  local dex = state.save and state.save.pokedex
  if dex and dex.seen and dex.seen[mon.species] then return end
  battle.cartFirstMeet = battle.cartFirstMeet or {}
  battle.cartFirstMeet[mon.species] = true
end

function Chevrons.forMove(battle, attacker, defender, moveId)
  if Chevrons.firstMeet(battle, defender) then return nil end
  local mult, def = Chevrons.multiplier(battle, attacker, defender, moveId)
  if mult == nil then return nil end
  return Chevrons.mark(mult, def and Chevrons.ONLY_IMMUNITY[def.effect])
end

-- The battle under the screens of `game`'s stack (the party menu and the
-- summary are pushed over the battle's state), or nil.
function Chevrons.battleOf(game)
  local states = game and game.stack and game.stack.states or {}
  for i = #states, 1, -1 do
    local state = states[i]
    if type(state) == "table" and type(state.battle) == "table" then return state.battle end
  end
  return nil
end

-- The mark of `moveId` used by the party member `mon` against the foe on
-- the field: text and colour key as `forMove`, or nil out of battle or with
-- EFFECTIVENESS off.  `on` overrides the option (the tests).
function Chevrons.forParty(game, mon, moveId, on)
  if on == nil then on = Chevrons.on and Chevrons.on() end
  if not on then return nil end
  local battle = Chevrons.battleOf(game)
  if not (battle and battle.enemy and mon and moveId) then return nil end
  local ok, text, colour = pcall(Chevrons.forMove, battle, mon, battle.enemy, moveId)
  if ok and text then return text, colour end
  return nil
end

-- Draws the marks over the FIGHT list (after the engine's drawBottom).
function Chevrons.draw(state)
  local battle = state.battle
  if not (battle and battle.player and battle.enemy) then return end
  local Chrome = require("src.ui.gen2.Chrome")
  local moves = state:playerMoves() or {}
  for i, move in ipairs(moves) do
    local text, color = Chevrons.forMove(battle, battle.player, battle.enemy, move.id)
    if text then
      local ink = Chevrons.COLORS[color]
      local pal = { { 255, 255, 255 }, { 255, 255, 255 }, { 255, 255, 255 }, ink }
      local col = Chevrons.COLUMN - (#text > 3 and 1 or 0) -- "▲▲" and "▼▼" are two tiles
      Chrome.printThrough(text, col, 13 + (i - 1), pal)
    end
  end
end

function Chevrons.apply(Options, Log)
  local BattleState = require("src.ui.gen2.BattleState")
  if BattleState.cartChevronsWrapped then return end
  BattleState.cartChevronsWrapped = true
  local markSeen = Patch.original(BattleState, "markSeen")
  if markSeen then
    Patch.wrap(BattleState, "markSeen", function(self, mon, ...)
      Chevrons.noteSeen(self, mon)
      return markSeen(self, mon, ...)
    end)
  end
  local drawBottom = Patch.original(BattleState, "drawBottom")
  Patch.wrap(BattleState, "drawBottom", function(self, ox, ...)
    local result = drawBottom(self, ox, ...)
    -- The battle cards' move list draws its own marks (ui/BattleCards.lua).
    if self.phase == "moves" and Options.current("effectiveness") == true and not Cards.on(self) then
      pcall(Chevrons.draw, self)
    end
    return result
  end)
  Chevrons.on = function() return Options.current("effectiveness") == true end
  Cards.state.marks = {
    on = Chevrons.on,
    forMove = Chevrons.forMove,
  }
  if Log then Log.say("chevrons: EFFECTIVENESS on the FIGHT list") end
end

return Chevrons
