-- EFFECTIVENESS (cart/runtime/battle/Chevrons.lua), without the ROM: the
-- mark for each multiplier, status moves, Ground against a Flying type,
-- Foresight through the battle's matchups, Hidden Power's type and the
-- moves that show only an immunity.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Chevrons = require("cart.runtime.battle.Chevrons")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

eq(Chevrons.mark(40), "▲▲", "x4")
eq(Chevrons.mark(20), "▲", "x2")
eq(Chevrons.mark(10), nil, "neutral: nothing")
eq(Chevrons.mark(5), "▼", "x1/2")
eq(Chevrons.mark(2), "▼▼", "x1/4 (5 then 2 with the floors)")
eq(Chevrons.mark(0), "×", "immune")
eq(select(2, Chevrons.mark(40)), "up", "green up")
eq(select(2, Chevrons.mark(5)), "down", "red down")
eq(select(2, Chevrons.mark(0)), "none", "grey cross")
eq(Chevrons.mark(20, true), nil, "fixed damage: no x2")
eq(Chevrons.mark(0, true), "×", "fixed damage: the immunity")

local MOVES = {
  EMBER = { type = "FIRE", power = 40, category = "SPECIAL", effect = "EFFECT_BURN_HIT" },
  GROWL = { type = "NORMAL", power = 0, category = "STATUS", effect = "EFFECT_ATTACK_DOWN" },
  EARTHQUAKE = { type = "GROUND", power = 100, category = "PHYSICAL", effect = "EFFECT_EARTHQUAKE" },
  TACKLE = { type = "NORMAL", power = 40, category = "PHYSICAL", effect = "EFFECT_NORMAL_HIT" },
  SEISMIC_TOSS = { type = "FIGHTING", power = 1, category = "PHYSICAL", effect = "EFFECT_LEVEL_DAMAGE" },
  NIGHT_SHADE = { type = "GHOST", power = 1, category = "SPECIAL", effect = "EFFECT_LEVEL_DAMAGE" },
  HIDDEN_POWER = { type = "UNKNOWN_T", power = 70, category = "SPECIAL", effect = "EFFECT_HIDDEN_POWER" },
}
local CHART = {
  { attacker = "FIRE", defender = "GRASS", multiplier = 20 },
  { attacker = "FIRE", defender = "BUG", multiplier = 20 },
  { attacker = "FIRE", defender = "WATER", multiplier = 5 },
  { attacker = "FIRE", defender = "ROCK", multiplier = 5 },
  { attacker = "NORMAL", defender = "GHOST", multiplier = 0 },
  { attacker = "FIGHTING", defender = "GHOST", multiplier = 0 },
  { attacker = "FIGHTING", defender = "NORMAL", multiplier = 20 },
  { attacker = "GHOST", defender = "NORMAL", multiplier = 0 },
  { attacker = "WATER", defender = "FIRE", multiplier = 20 },
}
local function battle(types, identified)
  local b = { types = types }
  function b:moveDef(id) return MOVES[id] end
  function b:battlerTypes() return self.types end
  function b:matchupsAgainst()
    if not identified then return CHART end
    local out = {}
    for _, r in ipairs(CHART) do
      if not (r.defender == "GHOST" and (r.attacker == "NORMAL" or r.attacker == "FIGHTING")) then out[#out + 1] = r end
    end
    return out
  end
  function b:hiddenPower() return 70, "WATER" end
  return b
end
local function mark(types, move, identified)
  return (Chevrons.forMove(battle(types, identified), {}, {}, move))
end
eq(mark({ "GRASS", "BUG" }, "EMBER"), "▲▲", "Ember on Grass/Bug: x4")
eq(mark({ "GRASS" }, "EMBER"), "▲", "Ember on Grass: x2")
eq(mark({ "WATER", "ROCK" }, "EMBER"), "▼▼", "Ember on Water/Rock: x1/4")
eq(mark({ "WATER" }, "EMBER"), "▼", "Ember on Water: x1/2")
eq(mark({ "NORMAL" }, "EMBER"), nil, "neutral")
eq(mark({ "GRASS" }, "GROWL"), nil, "a status move: nothing")
eq(mark({ "FLYING" }, "EARTHQUAKE"), "×", "Ground on a Flying type: ×")
eq(mark({ "GHOST" }, "TACKLE"), "×", "Normal on a Ghost: ×")
eq(mark({ "GHOST" }, "TACKLE", true), nil, "identified by Foresight: neutral")
eq(mark({ "NORMAL" }, "SEISMIC_TOSS"), nil, "Seismic Toss on Normal: no x2 shown")
eq(mark({ "NORMAL" }, "NIGHT_SHADE"), "×", "Night Shade on Normal: the immunity")
-- Hidden Power's mark needs the Type Prism (docs/dev/info-unlocks-plan.md).
local Options = require("cart.runtime.Options")
local prismSave = { inventory = {} }
Options.state.save = prismSave
eq(mark({ "FIRE" }, "HIDDEN_POWER"), nil, "Hidden Power: no mark before the Type Prism")
prismSave.inventory.TYPE_PRISM = 1
eq(mark({ "FIRE" }, "HIDDEN_POWER"), "▲", "Hidden Power by its DVs' type (Water on Fire)")
Options.state.save = nil
-- Only against a species seen before this battle (decision 13).
local metSave = { pokedex = { seen = { GEODUDE = true } } }
local state = { save = metSave, battle = battle({ "GRASS" }) }
Chevrons.noteSeen(state, { species = "ODDISH" })
Chevrons.noteSeen(state, { species = "GEODUDE" })
eq(Chevrons.forMove(state.battle, {}, { species = "ODDISH" }, "EMBER"), nil, "a first meeting: no mark")
eq(Chevrons.forMove(state.battle, {}, { species = "GEODUDE" }, "EMBER"), "▲", "a species seen before: the mark")
eq(Chevrons.forMove(battle({ "GRASS" }), {}, { species = "ODDISH" }, "EMBER"), "▲", "the next battle: the mark")
Options.state.save = { gleamingOptions = { info = "all" } }
eq(Chevrons.forMove(state.battle, {}, { species = "ODDISH" }, "EMBER"), "▲", "INFO All: marks everything")
Options.state.save = nil

-- A party member on the SWITCH screens (docs/dev/switch-effectiveness-plan.md).
local field = battle({ "GRASS", "BUG" })
field.enemy = { species = "PARAS" }
local game = { stack = { states = { { battle = field }, { party = true } } } }
local benched = { species = "CYNDAQUIL", dvs = {} }
eq(select(1, Chevrons.forParty(game, benched, "EMBER", true)), "▲▲", "a benched mon's move against the foe")
eq(select(2, Chevrons.forParty(game, benched, "EMBER", true)), "up", "and its colour")
eq(Chevrons.forParty(game, benched, "GROWL", true), nil, "a status move: nothing")
eq(Chevrons.forParty(game, benched, "EMBER", false), nil, "EFFECTIVENESS off: nothing")
eq(Chevrons.forParty(game, benched, "EMBER"), nil, "the option not wired: nothing")
eq(Chevrons.forParty({ stack = { states = { {} } } }, benched, "EMBER", true), nil, "out of battle: nothing")
eq(Chevrons.forParty(nil, benched, "EMBER", true), nil, "no game: nothing")
field.cartFirstMeet = { PARAS = true }
eq(Chevrons.forParty(game, benched, "EMBER", true), nil, "a first meeting: nothing")
field.cartFirstMeet = nil
eq(Chevrons.COLORS, require("cart.runtime.ui.BattleCards").MARK_COL, "one colour table for every screen")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
