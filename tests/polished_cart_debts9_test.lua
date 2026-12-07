-- Phase 9, PR 1: the debts.  A form on a mon (cart/runtime/Forms.lua): the
-- names from the extspecies/form byte, GenerateWildForm's rolls, the form's
-- record over its species', Mon.new, Mon.stats and Battle.speciesDef read
-- through the form, the wild slots' forms, the grottoes' form; Polished's
-- battle types on the engine's numbers (BattleTypes.lua); the ball at a foe
-- in Fly or Dig and the ball from the bag (battle/Balls.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Forms = dofile("cart/runtime/Forms.lua")
local BattleTypes = dofile("cart/runtime/BattleTypes.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end
local function ok(v, label) eq(v and true or false, true, label) end

-- The cache's shape (pokemon.lua's `forms`, constants.lua's `forms`), cut down.
local pokemon = {
  GYARADOS = { index = 130, forms = {
    GYARADOS_RED_FORM = { kind = "variant", form = 21, types = { "WATER", "FLYING" },
      baseStats = { hp = 95, attack = 125, defense = 79, speed = 81, specialAttack = 60, specialDefense = 100 },
      abilities = { "INTIMIDATE", "MOXIE", "MOLD_BREAKER" }, catchRate = 45, baseExp = 214,
      levelMoves = { { level = 1, move = "BITE" }, { level = 1, move = "NOPE" } },
      palettes = { normal = { { 206, 165, 66 }, { 222, 82, 41 } }, shiny = { { 206, 165, 66 }, { 222, 82, 41 } } },
      spriteFront = "assets/generated/battle/front/gyarados_red.png",
      spriteBack = "assets/generated/battle/back/gyarados_red.png" } } },
  RATTATA = { index = 19, forms = {
    ALOLAN_FORM = { kind = "variant", types = { "DARK", "NORMAL" },
      baseStats = { hp = 30, attack = 56, defense = 35, speed = 72, specialAttack = 25, specialDefense = 35 },
      spriteFront = "assets/generated/battle/front/rattata_alolan.png" } } },
  ARBOK = { index = 24, forms = {
    ARBOK_KANTO_FORM = { kind = "cosmetic", form = 2, spriteFront = "assets/generated/battle/front/arbok_kanto.png" } } },
  MAGIKARP = { index = 129, forms = {} },
}
local constants = { forms = {
  bySpecies = {
    ARBOK = { { form = 1, name = "ARBOK_JOHTO_FORM" }, { form = 2, name = "ARBOK_KANTO_FORM" } },
    GYARADOS = { { form = 21, name = "GYARADOS_RED_FORM" } },
    MAGIKARP = { { form = 2, name = "MAGIKARP_SKELLY_FORM" }, { form = 20, name = "MAGIKARP_RAINDROP_FORM" } },
    DUDUNSPARCE = { { form = 1, name = "DUDUNSPARCE_TWO_SEGMENT_FORM" }, { form = 2, name = "DUDUNSPARCE_THREE_SEGMENT_FORM" } },
  },
  regional = { { form = 2, name = "ALOLAN_FORM" }, { form = 3, name = "GALARIAN_FORM" } },
} }
Forms.index(pokemon, constants)
Forms.state.assetPath = function(p) return "/cache/" .. p end
Forms.state.typeId = function(t) return t == "PSYCHIC" and "PSYCHIC_TYPE" or t end

-- 1. The names.
eq(Forms.nameOf("GYARADOS", 21), "GYARADOS_RED_FORM", "Gyarados's form 21 is the red one")
eq(Forms.nameOf("GYARADOS", 0x20 + 21), "GYARADOS_RED_FORM", "the extspecies bit is not the form")
eq(Forms.nameOf("GYARADOS", 1), nil, "PLAIN_FORM is no form")
eq(Forms.nameOf("GYARADOS", 0), nil, "and so is 0")
eq(Forms.nameOf("RATTATA", 2), "ALOLAN_FORM", "a species with no forms of its own reads the regional ones")
eq(Forms.nameOf("EKANS", 2), "ARBOK_KANTO_FORM", "Ekans carries Arbok's forms")
eq(Forms.numberOf("GYARADOS", "GYARADOS_RED_FORM"), 21, "and back")

-- 2. GenerateWildForm.
local seq
local function scripted(list)
  local i = 0
  return function(n) i = i + 1; local v = list[i] or 0; assert(v < n, "roll out of range"); return v end
end
eq(Forms.randomWild("MAGIKARP", scripted({ 19 })), "MAGIKARP_RAINDROP_FORM",
  "Magikarp: BattleRandomRange 20, +1 (19 -> 20)")
eq(Forms.randomWild("MAGIKARP", scripted({ 0 })), nil, "Magikarp's 1 is its plain pattern")
eq(Forms.randomWild("EKANS", scripted({ 1 })), "ARBOK_KANTO_FORM", "Ekans: Johto or Kanto (1 -> 2)")
eq(Forms.randomWild("ARBOK", scripted({ 0 })), nil, "Arbok's Johto form is its plain one")
eq(Forms.randomWild("DUNSPARCE", scripted({ 0 })), "DUDUNSPARCE_THREE_SEGMENT_FORM",
  "Dunsparce: three segments one time in 25")
eq(Forms.randomWild("DUNSPARCE", scripted({ 7 })), "DUDUNSPARCE_TWO_SEGMENT_FORM", "else two")
eq(Forms.randomWild("PIDGEY", scripted({})), nil, "no roll for the rest")

-- 3. The form's record over its species'.
local engine = {
  pokemon = {
    GYARADOS = { name = "GYARADOS", types = { "WATER", "FLYING" }, catchRate = 45, baseExp = 214,
      baseStats = { hp = 95, attack = 125, defense = 79, speed = 81, specialAttack = 60, specialDefense = 100 },
      levelMoves = { { level = 1, move = "TACKLE" } }, spriteFront = "/cache/gyarados.png" },
    RATTATA = { name = "RATTATA", types = { "NORMAL", "NORMAL" }, catchRate = 255, baseExp = 51,
      baseStats = { hp = 30, attack = 56, defense = 35, speed = 72, specialAttack = 25, specialDefense = 35 },
      levelMoves = { { level = 1, move = "TACKLE" } }, spriteFront = "/cache/rattata.png" },
    ARBOK = { name = "ARBOK", types = { "POISON", "POISON" }, baseStats = { hp = 60 }, spriteFront = "/cache/arbok.png" },
  },
  moves = { BITE = { pp = 25 }, TACKLE = { pp = 35 } },
}
local red = Forms.def(engine, "GYARADOS", "GYARADOS_RED_FORM")
ok(red, "the red Gyarados has a record")
eq(red.spriteFront, "/cache/assets/generated/battle/front/gyarados_red.png", "its own front pic")
eq(red.spriteBack, "/cache/assets/generated/battle/back/gyarados_red.png", "and back pic")
eq(#red.levelMoves, 1, "its learnset keeps only the engine's moves")
eq(red.levelMoves[1].move, "BITE", "its own learnset")
eq(red.name, "GYARADOS", "the rest is the species' (the name)")
eq(Forms.def(engine, "GYARADOS", "GYARADOS_RED_FORM"), red, "built once")
local alolan = Forms.def(engine, "RATTATA", "ALOLAN_FORM")
eq(alolan.types[1], "DARK", "Alolan Rattata is Dark")
eq(alolan.catchRate, 255, "with the species' rate where the form has none")
local kanto = Forms.def(engine, "ARBOK", "ARBOK_KANTO_FORM")
eq(kanto.types[1], "POISON", "a cosmetic form keeps the species' types")
eq(kanto.spriteFront, "/cache/assets/generated/battle/front/arbok_kanto.png", "and has its own pic")
eq(Forms.def(engine, "ARBOK", "ARBOK_JOHTO_FORM"), nil, "a form with no record is the species")

-- 4. The colours: a variant's own palette, a cosmetic form's the species'.
local mon = { species = "GYARADOS", form = "GYARADOS_RED_FORM" }
local c = Forms.colors(engine, mon, { { 1, 1, 1 }, {}, {}, { 2, 2, 2 } })
eq(c[2][1] .. "," .. c[2][2] .. "," .. c[2][3], "206,165,66", "the red Gyarados's light colour")
eq(c[3][1] .. "," .. c[3][2] .. "," .. c[3][3], "222,82,41", "its dark colour")
eq(c[1][1], 1, "white is the base palette's")
eq(Forms.colors(engine, { species = "ARBOK", form = "ARBOK_KANTO_FORM" }, nil), nil,
  "a cosmetic form has no palette of its own")

-- 5. The patches, on a stand-in Mon and Battle.
local built = {}
local FakeMon
FakeMon = {
  new = function(data, species, level, opts)
    local def = data.pokemon[species]
    built[#built + 1] = def
    return { species = species, level = level, dvs = opts and opts.dvs or {}, types = def.types,
      stats = FakeMon.stats(def.baseStats, opts and opts.dvs or {}, level) }
  end,
  stats = function(base) return { hp = base.hp } end,
  gainExperience = function(mon2, _amount, data) return data.pokemon[mon2.species].levelMoves end,
}
local FakeBattle = { speciesDef = function(self, m) return self.data.pokemon[m.species] end }
local FakeState = { cachedMonColors = function() return { { 1 }, { 2 }, { 3 }, { 4 } } end }
Forms.patch(FakeMon, FakeBattle, FakeState, function() return engine end)

Forms.pend("GYARADOS", "GYARADOS_RED_FORM")
local g = FakeMon.new(engine, "GYARADOS", 35, { wild = true, dvs = {} })
eq(g.form, "GYARADOS_RED_FORM", "loadwildmon's form reaches the mon")
eq(g.dvs.form, "GYARADOS_RED_FORM", "and its DVs (MON_FORM lives with the gender)")
eq(built[#built], red, "the mon is built from the form's record")
eq(Forms.state.pending, nil, "the pending form is taken")
local again = FakeMon.new(engine, "GYARADOS", 35, { wild = true, dvs = {} })
eq(again.form, nil, "the next Gyarados is a plain one")

Forms.pend("RATTATA", "ALOLAN_FORM")
local other = FakeMon.new(engine, "GYARADOS", 10, { wild = true, dvs = {} })
eq(other.form, nil, "a pending form waits for its own species")
local r = FakeMon.new(engine, "RATTATA", 10, { wild = true, dvs = {} })
eq(r.form, "ALOLAN_FORM", "and goes to it")
eq(r.types[1], "DARK", "with the form's types")

Forms.pend("MAGIKARP", false)
local orig = Forms.random
Forms.random = scripted({ 19 })
engine.pokemon.MAGIKARP = { name = "MAGIKARP", types = { "WATER" }, baseStats = { hp = 20 } }
local karp = FakeMon.new(engine, "MAGIKARP", 5, { wild = true, dvs = {} })
eq(karp.form, nil, "loadwildmon's PLAIN_FORM rolls no pattern")
Forms.random = scripted({ 19 })
karp = FakeMon.new(engine, "MAGIKARP", 5, { wild = true, dvs = {} })
eq(karp.form, "MAGIKARP_RAINDROP_FORM", "a wild Magikarp with none named rolls one")
Forms.random = scripted({ 19 })
karp = FakeMon.new(engine, "MAGIKARP", 5, { dvs = {} })
eq(karp.form, nil, "a gift does not roll")
Forms.pend("MAGIKARP", nil)
Forms.random = scripted({ 1 })
karp = FakeMon.new(engine, "MAGIKARP", 5, { wild = true, dvs = {} })
eq(karp.form, "MAGIKARP_SKELLY_FORM", "a grotto's mon with no form named rolls as a wild one")
Forms.random = orig

-- An evolution keeps the form: the DVs travel.
local evolved = FakeMon.new(engine, "RATTATA", 20, { dvs = r.dvs })
eq(evolved.form, "ALOLAN_FORM", "a mon built with a form's DVs keeps the form")

-- Mon.stats reads the form's base stats by the species' table.
engine.pokemon.RATTATA.baseStats = { hp = 30 }
pokemon.RATTATA.forms.ALOLAN_FORM.baseStats = { hp = 99 }
Forms.state.defs = {}
eq(FakeMon.stats(engine.pokemon.RATTATA.baseStats, { form = "ALOLAN_FORM" }, 10).hp, 99,
  "a restat of an Alolan Rattata reads the form's stats")
eq(FakeMon.stats(engine.pokemon.RATTATA.baseStats, {}, 10).hp, 30, "a plain one its species'")
eq(FakeMon.gainExperience(r, 100, engine)[1].move, "TACKLE",
  "Alolan Rattata's level-up moves come from the form (none of its own here)")
local learned = FakeMon.gainExperience(g, 100, engine)
eq(learned[1].move, "BITE", "the red Gyarados learns the form's moves")
eq(FakeBattle.speciesDef({ data = engine }, r).types[1], "DARK", "the battle reads the form's types")
eq(FakeBattle.speciesDef({ data = engine }, { species = "RATTATA" }).types[1], "NORMAL",
  "and a plain mon's the species'")
local cols = FakeState.cachedMonColors({ cartVaryMon = g }, "GYARADOS", false)
eq(cols[2][1], 206, "the battle pic's colours are the form's")

-- 6. The sprite hook.
eq(Forms.sprite(engine, "/cache/gyarados.png", { mon = g, side = "front", kind = "battle" }),
  red.spriteFront, "the battle's front pic")
eq(Forms.sprite(engine, "/cache/gyarados.png", { mon = g, side = "back", kind = "battle" }),
  red.spriteBack, "the back pic")
eq(Forms.sprite(engine, "/cache/gyarados.png", { mon = { species = "GYARADOS" }, side = "front" }),
  "/cache/gyarados.png", "a plain mon's is the species'")

-- 7. The wild slots' forms (Encounters.build beside the rows).
local Encounters = dofile("cart/runtime/Encounters.lua")
local enc = { badgeBaseLevels = { [0] = 4 },
  grass = { ROUTE_34 = { map = "ROUTE_34", rates = { MORN = 10, DAY = 10, NITE = 10 },
    slots = { MORN = { { species = "MISSINGNO", level = 5 }, { species = "RATTATA", level = 6, form = "ALOLAN_FORM" } },
      DAY = { { species = "RATTATA", level = 6 } }, NITE = { { species = "RATTATA", level = 6, form = "ALOLAN_FORM" } } } } },
  water = { LAKE = { map = "LAKE", rate = 4, slots = { { species = "GYARADOS", level = 30, form = "GYARADOS_RED_FORM" } } } },
}
local _, _, counts, forms = Encounters.build(enc, function(id) return id ~= "MISSINGNO" end)
eq(counts.dropped, 1, "a species the engine lacks is dropped")
Forms.state.slotForms = forms
eq(Forms.slotForm({ mapId = "ROUTE_34", terrain = "grass", daytime = "MORN" }, 1), "ALOLAN_FORM",
  "the morning's first slot, once the dropped one is gone, is the Alolan Rattata")
eq(Forms.slotForm({ mapId = "ROUTE_34", terrain = "grass", daytime = "DAY" }, 1), nil, "the day's is plain")
eq(Forms.slotForm({ mapId = "ROUTE_34", terrain = "grass", daytime = "DARK" }, 1), "ALOLAN_FORM",
  "DARK reads the night's")
eq(Forms.slotForm({ mapId = "LAKE", terrain = "water" }, 1), "GYARADOS_RED_FORM", "a water slot")

-- 8. The battle types.
eq(BattleTypes.toEngine(BattleTypes.POLISHED.TRAP), 9, "TRAP is the engine's 9 (it was Crystal's CELEBI)")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.FORCEITEM), 10, "FORCEITEM 10 (it was SUICUNE)")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.NEVER_SHINY), 9, "NEVER_SHINY cannot be fled")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.LEGENDARY), 9, "nor LEGENDARY")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.TUTORIAL), 3, "TUTORIAL is 3")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.FISH), 4, "FISH 4")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.TREE), 8, "TREE 8")
eq(BattleTypes.toEngine(BattleTypes.POLISHED.CANLOSE), 1, "CANLOSE stays")
eq(BattleTypes.nameOf(13), "NEVER_SHINY", "13 is NEVER_SHINY")
ok(BattleTypes.legendaryOpening("NEVER_SHINY"), "the red Gyarados opens with \"<MON> appeared!\"")
ok(not BattleTypes.legendaryOpening("TRAP"), "Sudowoodo with \"Wild <MON> appeared!\"")

-- 9. The balls.
package.loaded["cart.runtime.Items"] = package.loaded["cart.runtime.Items"] or { engineId = function(x) return x end }
local Balls = dofile("cart/runtime/battle/Balls.lua")
local player = { name = "KRIS", id = 1234 }
local own = { species = "PIDGEY", nickname = "BIRDY", otName = "KRIS", otId = 1234, caught = { ball = "POKE_BALL" } }
local res = Balls.replaceBall(own, "GREAT_BALL", "Great Ball", player)
ok(res.used, "a Great Ball on the player's own Pidgey is used")
eq(own.caught.ball, "GREAT_BALL", "and the Pidgey is in it")
eq(res.text, "Put BIRDY in\nthe Great Ball.", "BallReplacedText")
res = Balls.replaceBall(own, "GREAT_BALL", "Great Ball", player)
ok(not res.used, "the same ball again is not used")
eq(res.text, Balls.SAME_LINE, "AlreadyInThatBallText")
local traded = { species = "PIDGEY", otName = "JOEY", otId = 1, caught = { ball = "POKE_BALL" } }
res = Balls.replaceBall(traded, "GREAT_BALL", "Great Ball", player)
ok(not res.used and traded.caught.ball == "POKE_BALL", "a traded mon keeps its ball")
eq(res.text, Balls.TRADED_LINE, "CantChangeTradedMonBallText")
local old = { species = "PIDGEY", otName = "KRIS", otId = 1234 }
Balls.replaceBall(old, "ULTRA_BALL", "Ultra Ball", player)
eq(old.caughtBall, "ULTRA_BALL", "a mon with no caught record keeps the ball beside it")

-- The hidden foe.
local thrown = false
local State = { isVanished = function(m) return m.volatile and m.volatile.vanished end }
-- The `item.use` link (phase 36, PR 3), on a hook chain of one.
local link
Balls.patchHidden(State, function(t) return t end,
  { hooks = { wrap = function(_, chain, fn) if chain == "item.use" then link = fn end end } })
State.useItem = function(screen, id) return link(function() thrown = true end, screen.game, screen, id) end
local screen = { game = { data = { items = { POKE_BALL = { pocket = "BALL" }, POTION = { pocket = "ITEM" } } } },
  battle = { wild = true, enemy = { volatile = { vanished = true } } } }
State.useItem(screen, "POKE_BALL")
ok(not thrown, "a ball at a foe in Fly or Dig is not thrown")
ok(screen.message ~= nil and screen.phase == "resolving", "the line shows and the turn is not taken")
State.useItem(screen, "POTION")
ok(thrown, "a Potion is still used")
thrown = false
screen.battle.enemy.volatile.vanished = false
State.useItem(screen, "POKE_BALL")
ok(thrown, "and a ball once the foe is back")

print(("%d/%d passed"):format(passed, total))
os.exit(passed == total and 0 or 1)
