-- DIFFICULTY Hard and Ultra's held items for ordinary trainers
-- (cart/runtime/battle/challenge/Items.lua and Challenge.lua, phase 18,
-- PR 3), on synthetic Pokemon.  With POKEPORT_POLISHED_CACHE pointing at a
-- cache, every repertoire item is checked against the ROM's items.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Items = require("cart.runtime.battle.challenge.Items")
local Challenge = require("cart.runtime.battle.challenge.Challenge")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- Moves: id = { power, type, effect, accuracy }
local MOVES = {
  TACKLE = { 40, "NORMAL", "EFFECT_NORMAL_HIT" }, BODY_SLAM = { 85, "NORMAL", "EFFECT_PARALYZE_HIT" },
  EMBER = { 40, "FIRE", "EFFECT_BURN_HIT" }, FLAMETHROWER = { 90, "FIRE", "EFFECT_BURN_HIT" },
  BITE = { 60, "DARK", "EFFECT_FLINCH_HIT" }, EARTHQUAKE = { 100, "GROUND", "EFFECT_EARTHQUAKE" },
  ROCK_SLIDE = { 75, "ROCK", "EFFECT_FLINCH_HIT", 90 }, THUNDERBOLT = { 90, "ELECTRIC", "EFFECT_PARALYZE_HIT" },
  SURF = { 90, "WATER", "EFFECT_NORMAL_HIT" }, ICE_BEAM = { 90, "ICE", "EFFECT_FREEZE_HIT" },
  PSYCHIC_M = { 90, "PSYCHIC", "EFFECT_SP_DEF_DOWN_HIT" }, QUICK_ATTACK = { 40, "NORMAL", "EFFECT_PRIORITY_HIT" },
  SWORDS_DANCE = { 0, "NORMAL", "EFFECT_ATTACK_UP_2" }, TOXIC = { 0, "POISON", "EFFECT_TOXIC" },
  THUNDER_WAVE = { 0, "ELECTRIC", "EFFECT_PARALYZE" }, REST = { 0, "PSYCHIC", "EFFECT_HEAL" },
  PROTECT = { 0, "NORMAL", "EFFECT_PROTECT" }, HARDEN = { 0, "NORMAL", "EFFECT_DEFENSE_UP" },
}
local function moveDef(id)
  local m = MOVES[id]
  return m and { power = m[1], type = m[2], effect = m[3], accuracy = m[4] or 100 }
end
local function species(o)
  return { types = o.types or { "NORMAL" }, evolutions = o.evolves and { { into = "X" } } or {},
    baseStats = { hp = o.hp or 80, attack = o.atk or 80, defense = o.def or 80, speed = o.spe or 80,
      specialAttack = o.spa or 80, specialDefense = o.spd or 80 } }
end
local function mon(id, moves, item)
  local m = { species = id, moves = {}, level = 30, item = item }
  for _, mv in ipairs(moves) do m.moves[#m.moves + 1] = { id = mv } end
  return m
end

-- ------------------------------------------------------------ roles
local roles = {
  { "an unevolved mon", species({ evolves = true }), { "TACKLE", "SWORDS_DANCE" }, "nfe" },
  { "a set-up mon", species({}), { "SWORDS_DANCE", "BODY_SLAM", "EARTHQUAKE" }, "setup" },
  { "a status set", species({}), { "TOXIC", "PROTECT", "BODY_SLAM" }, "support" },
  { "four attacks, Attack higher", species({ atk = 120, spa = 60 }), { "BODY_SLAM", "EARTHQUAKE", "ROCK_SLIDE", "BITE" },
    "sweeper_physical" },
  { "three attacks, Sp. Atk higher", species({ atk = 60, spa = 120, types = { "WATER" } }),
    { "SURF", "ICE_BEAM", "PSYCHIC_M", "PROTECT" }, "sweeper_special" },
  { "one attack and Harden", species({ def = 130 }), { "TACKLE", "HARDEN" }, "wall" },
  { "Rest and attacks", species({ types = { "PSYCHIC" } }), { "REST", "PSYCHIC_M", "SURF" }, "wall" },
  { "Swords Dance with Toxic", species({}), { "SWORDS_DANCE", "TOXIC", "TACKLE" }, "setup" },
  { "no moves at all", species({}), {}, "wall" },
}
for _, r in ipairs(roles) do
  local role = Items.role(mon("X", r[3]), r[2], moveDef)
  eq(role, r[4], "role: " .. r[1])
end
do
  local _, facts = Items.role(mon("X", { "EMBER", "FLAMETHROWER", "BITE" }), species({ types = { "FIRE" } }), moveDef)
  eq(facts.stabType, "FIRE", "the best STAB type")
  eq(facts.attacks, 3, "three attacks")
  local _, rest = Items.role(mon("X", { "REST", "TACKLE" }), species({}), moveDef)
  check(rest.rest, "Rest seen")
  local _, fast = Items.role(mon("X", { "TACKLE" }), species({ spe = 110, hp = 50, def = 50, spd = 50 }), moveDef)
  check(fast.fast, "fast and frail")
end

-- ------------------------------------------------------- repertoire tiers
local function tierOf(id) return Items.REPERTOIRE[id][1] end
do
  local sweeper = { attacks = 4, statuses = 0, stabType = "FIRE", physical = true, fast = true }
  for _, badges in ipairs({ 1, 2, 3, 5, 6, 8, 9, 16 }) do
    for _, role in ipairs({ "nfe", "setup", "support", "sweeper_physical", "sweeper_special", "wall" }) do
      local list = Items.candidates(role, sweeper, badges, "PIKACHU")
      check(#list > 0, ("%s at %d badges has candidates"):format(role, badges))
      for _, id in ipairs(list) do
        check(tierOf(id) <= badges, ("%s at %d badges: %s is of its tier (%d)"):format(role, badges, id, tierOf(id)))
      end
    end
  end
  local early = Items.candidates("sweeper_physical", sweeper, 1, nil)
  check(early[1] == "CHARCOAL" or early[1] == "QUICK_CLAW", "1 badge: a type item or Quick Claw for an attacker")
  local list6 = Items.candidates("sweeper_physical", sweeper, 6, nil)
  eq(list6[1], "CHOICE_BAND", "6 badges: Choice Band first for four physical attacks")
  local spec = Items.candidates("sweeper_special", sweeper, 6, nil)
  eq(spec[1], "CHOICE_SPECS", "Choice Specs for four special attacks")
  local nfe3 = Items.candidates("nfe", sweeper, 3, nil)
  eq(nfe3[1], "EVIOLITE", "3 badges: Eviolite for an unevolved mon")
  local nfe1 = Items.candidates("nfe", sweeper, 1, nil)
  check(nfe1[1] ~= "EVIOLITE", "1 badge: no Eviolite yet")
  eq(Items.candidates("wall", { attacks = 1, statuses = 1 }, 9, "PIKACHU")[1], "LIGHT_BALL",
    "9 badges: Pikachu's Light Ball")
  check(Items.candidates("wall", { attacks = 1, statuses = 1 }, 8, "PIKACHU")[1] ~= "LIGHT_BALL",
    "8 badges: not yet")
  eq(Items.candidates("wall", { attacks = 1, statuses = 1, rest = true }, 1, nil)[1], "CHESTO_BERRY",
    "Rest: a Chesto Berry")
end

-- ------------------------------------------------------- hash and pick
do
  eq(Items.hash(41, 3, 2), Items.hash(41, 3, 2), "the hash is a function of the row")
  check(Items.hash(41, 3, 2) ~= Items.hash(41, 3, 3), "a slot moves it")
  -- the spread: over many rows, every candidate of a list of four comes up
  local seen = {}
  for member = 1, 40 do
    for slot = 1, 6 do seen[Items.pick({ "A", "B", "C", "D" }, Items.hash(33, member, slot), {}) or "?"] = true end
  end
  check(seen.A and seen.B and seen.C and seen.D, "the hash reaches every candidate")
  eq(Items.pick({ "LEFTOVERS", "BRIGHTPOWDER" }, 0, { LEFTOVERS = true }), "BRIGHTPOWDER", "no repeat")
  eq(Items.pick({ "SITRUS_BERRY" }, 0, { SITRUS_BERRY = true }), "SITRUS_BERRY", "the berries may repeat")
  eq(Items.pick({ "CHARCOAL" }, 5, { CHARCOAL = true }), "CHARCOAL", "the type items may repeat")
  eq(Items.pick({ "LEFTOVERS" }, 0, { LEFTOVERS = true }), "SITRUS_BERRY", "all taken: a Sitrus Berry")
end

-- ------------------------------------------------------------ teams
local SPECIES = {
  GEODUDE = species({ types = { "ROCK", "GROUND" }, evolves = true, def = 100 }),
  ONIX = species({ types = { "ROCK", "GROUND" }, def = 160, atk = 45 }),
  MACHOKE = species({ types = { "FIGHTING" }, evolves = true, atk = 100 }),
  ARCANINE = species({ types = { "FIRE" }, atk = 110, spa = 100, spe = 95 }),
  NINETALES = species({ types = { "FIRE" }, atk = 76, spa = 81, spe = 100 }),
  RAPIDASH = species({ types = { "FIRE" }, atk = 100, spa = 80, spe = 105 }),
}
local function env(badges)
  return { badges = badges, classIndex = 40, member = 7, species = function(id) return SPECIES[id] end,
    moveDef = moveDef, itemId = function(id) return id end }
end
local function hikerTeam()
  return { mon("GEODUDE", { "TACKLE", "ROCK_SLIDE" }), mon("ONIX", { "ROCK_SLIDE", "EARTHQUAKE", "HARDEN" }),
    mon("MACHOKE", { "TACKLE" }, "BLACK_BELT") }
end
do
  local team = hikerTeam()
  eq(Items.team(team, env(3)), 2, "two of three get an item")
  eq(team[1].item, "EVIOLITE", "Geodude at 3 badges: Eviolite")
  check(team[2].item ~= nil and tierOf(team[2].item) <= 3,
    "Onix: an item of the 3-5 tier or below (" .. tostring(team[2].item) .. ")")
  eq(team[3].item, "BLACK_BELT", "Machoke keeps its row's item")
  local again = hikerTeam()
  Items.team(again, env(3))
  check(again[1].item == team[1].item and again[2].item == team[2].item, "the same trainer, the same items")
  -- no repeat within a team
  local fire = { mon("ARCANINE", { "FLAMETHROWER", "BITE", "BODY_SLAM", "EARTHQUAKE" }),
    mon("NINETALES", { "FLAMETHROWER", "BITE", "BODY_SLAM", "QUICK_ATTACK" }),
    mon("RAPIDASH", { "FLAMETHROWER", "BITE", "BODY_SLAM", "TACKLE" }) }
  Items.team(fire, env(6))
  local seen, dup = {}, false
  for _, m in ipairs(fire) do
    if seen[m.item] and not Items.free(m.item) then dup = true end
    seen[m.item] = true
  end
  check(not dup, ("no repeated item in a team (%s, %s, %s)"):format(fire[1].item, fire[2].item, fire[3].item))
  local one = hikerTeam()
  Items.team(one, env(1))
  for _, m in ipairs(one) do check(tierOf(m.item) <= 1 or m.item == "BLACK_BELT", "1 badge: " .. tostring(m.item)) end
end

-- ------------------------------------------------------------ the gate
do
  local hiker = { class = { index = 40 }, member = 7, trainer = { party = { { species = "GEODUDE" } } } }
  local falkner = { class = { index = 4 }, member = 1, trainer = { party = { { species = "PIDGEY" } } } }
  local tower = { class = { index = 40 }, member = 1, trainer = { party = { { species = "ONIX", stats = {} } } } }
  eq(Challenge.kind(hiker, { difficulty = "normal" }, 5), nil, "Normal: nothing")
  eq(Challenge.kind(hiker, { difficulty = "hard" }, 0), nil, "Hard, no badge: an ordinary trainer is the ROM's")
  eq(Challenge.kind(hiker, { difficulty = "hard" }, 1), "trainer", "Hard, one badge: the rules")
  eq(Challenge.kind(hiker, { difficulty = "ultra" }, 1), "trainer", "Ultra as Hard")
  eq(Challenge.kind(falkner, { difficulty = "hard" }, 0), "boss", "Falkner: the boss tables, from no badge")
  eq(Challenge.kind(tower, { difficulty = "hard" }, 8), nil, "a prebuilt team: left alone")
  eq(Challenge.kind({ class = { index = 27 }, member = 1, trainer = { party = {} } }, { difficulty = "hard" }, 3),
    "trainer", "Rival0 is not a boss (Scaling's rule)")
  local data = { pokemon = SPECIES, moves = setmetatable({}, { __index = function(_, k) return moveDef(k) end }) }
  local team = hikerTeam()
  eq(Challenge.trainerParty(hiker, team, { settings = { difficulty = "normal" }, badges = 5, data = data }), nil,
    "Normal: the step does nothing")
  check(team[1].item == nil, "Normal: no item added")
  eq(Challenge.trainerParty(hiker, team, { settings = { difficulty = "hard" }, badges = 3, data = data }), "trainer",
    "Hard: the step runs")
  eq(team[1].item, "EVIOLITE", "Hard: the item added through the step")
  local bossTeam = { mon("ONIX", { "TACKLE" }) }
  Challenge.trainerParty(falkner, bossTeam, { settings = { difficulty = "hard" }, badges = 3, data = data })
  eq(bossTeam[1].item, nil, "a boss gets no rule item (its table, PRs 5-6)")
end

-- --------------------------------------------- every item is served
-- Each repertoire item's held effect (or, for the species items and
-- Eviolite, its own id) is answered somewhere in the cart's battle modules.
do
  local text = ""
  for _, f in ipairs({ "HeldItems", "HeldItems2", "Berries", "Rules", "Abilities", "Damage" }) do
    local h = assert(io.open("cart/runtime/battle/" .. f .. ".lua", "rb"))
    text = text .. h:read("*a")
    h:close()
  end
  for id, r in pairs(Items.REPERTOIRE) do
    local effect = r[2]
    local served = (effect ~= "HELD_NONE" and text:find('"' .. effect .. '"', 1, true))
      or text:find('"' .. id .. '"', 1, true) or text:find(id .. " =", 1, true)
    check(served, "served by the cart: " .. id .. " (" .. effect .. ")")
  end
  for t, id in pairs(Items.TYPE_ITEM) do check(Items.REPERTOIRE[id] ~= nil, "the type item for " .. t .. " is in the repertoire") end
end

-- --------------------------------------------- with a cache: the ROM's items
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local f = io.open(cacheDir .. "/data/generated/items.lua", "rb")
  check(f ~= nil, "the cache has items.lua")
  if f then
    local items = assert(loadstring(f:read("*a")))()
    f:close()
    for id, r in pairs(Items.REPERTOIRE) do
      local item = items[id]
      check(item ~= nil, "the ROM has " .. id)
      if item then eq(item.heldEffect, r[2], id .. "'s held effect") end
    end
  end
else
  print("  (no POKEPORT_POLISHED_CACHE: the ROM's items not checked)")
end

-- The Pokefans' Pikachu hold a Light Ball in place of their berry (gpicart,
-- 2026-12-03), every one of them; another class's Pikachu keeps its row's.
do
  SPECIES.PIKACHU = species({ types = { "ELECTRIC" }, evolves = true, spa = 50, spe = 90 })
  local function fans()
    return { mon("PIKACHU", { "THUNDERBOLT" }, "SITRUS_BERRY"), mon("PIKACHU", { "THUNDERBOLT" }, "SITRUS_BERRY") }
  end
  local e = env(8)
  e.classId = "POKEFANM"
  local t = fans()
  eq(Items.team(t, e), 2, "Joshua: both get one")
  eq(t[1].item .. " " .. t[2].item, "LIGHT_BALL LIGHT_BALL", "a Light Ball each, the berry gone")
  check(t[1].cartChallengeItem, "  marked as the challenge's")
  e.classId = "POKEFANF"
  t = fans()
  Items.team(t, e)
  eq(t[1].item, "LIGHT_BALL", "Ruth's too")
  e.classId = "TWINS"
  t = fans()
  Items.team(t, e)
  eq(t[1].item, "SITRUS_BERRY", "the twins' Pikachu keeps its row's berry")
end

print(("polished_cart_challenge_items_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
