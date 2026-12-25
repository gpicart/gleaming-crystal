-- The Battle Arcade's effects (phase 17, PR 4: cart/runtime/annex/Arcade.lua,
-- the Arcade's scenes in Annex.lua): every panel on a built pair of parties
-- (the immunities skipped, HP halved as the engine rounds, SWAP distinct
-- and reversible, the points' floor at 0), the field panels on a battle,
-- the Tower's points per battle, a whole challenge on a fake game (won with
-- the PP Max, lost, saved and resumed with a new roll, voided).  With
-- POKEPORT_POLISHED_CACHE set, also the prize and the berry in the items.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local WAITING = PLACE["BattleTower1FContinueChallenge.ResumeChallenge#1"]

local Annex = require("cart.runtime.Annex")
local Arcade = require("cart.runtime.annex.Arcade")
local Hall = require("cart.runtime.annex.Hall")
local L = require("cart.runtime.annex.Lines")
local Rivals = require("cart.runtime.Rivals")
local Rogue = require("cart.runtime.Rogue")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the panels

do
  eq(#Arcade.ORDER, 19, "nineteen effects")
  for _, e in ipairs(Arcade.ORDER) do
    local def = Arcade.EFFECTS[e]
    ok(def and #def.label <= 6, e .. ": a label of 6 at most")
    ok(L.effect[e], e .. ": a line")
  end
  local all = Arcade.allPanels()
  for _, id in ipairs(all) do ok(Arcade.panel(id) ~= nil, "panel " .. id) end
  eq(Arcade.panel("SUN").who, "both", "a one-side effect leaves the side out")
  eq(Arcade.panel("SUN:player"), nil, "SUN hits both only")
  eq(Arcade.panel("ATK_UP:both"), nil, "no ATK UP for both")
  eq(Arcade.panel("BOGUS"), nil, "no such effect")
  eq(#Arcade.BOARD, 16, "sixteen panels on the board")
  for _, id in ipairs(Arcade.BOARD) do ok(Arcade.panel(id) ~= nil, "board panel " .. id) end
end

-- ------------------------------------------------------------ the numbers

do
  local want = { 1, 2, 2, 3, 3, 4, 5 }
  for b = 0, 6 do eq(Arcade.points(0, b), want[b + 1], "first challenge, battle " .. (b + 1)) end
  eq(Arcade.points(7, 0), 2, "second challenge: one more")
  eq(Arcade.points(7, 6), 6, "second challenge's seventh")
  eq(Arcade.points(49, 6), 8, "8 at most")
  eq(Arcade.points(300, 0), 8, "past 255: 8")
  local lv = Arcade.levels(Arcade.panel("LEVEL_UP:player"))
  eq(lv.player, 55, "LEVEL UP: the player's at 55")
  eq(lv.foe, 50, "the foe's at 50")
  lv = Arcade.levels(Arcade.panel("LEVEL_DOWN:foe"))
  eq(lv.foe, 45, "LEVEL DOWN on the foe: 45")
  eq(Arcade.levels(nil).player, 50, "no panel: 50")
end

-- ------------------------------------------------------------ the mons

local TYPES = {
  CHARIZARD = { "FIRE", "FLYING" }, MUK = { "POISON", "POISON" }, SKARMORY = { "STEEL", "FLYING" },
  JOLTEON = { "ELECTRIC", "ELECTRIC" }, SNORLAX = { "NORMAL", "NORMAL" }, GENGAR = { "GHOST", "POISON" },
}
local function team(...)
  local out = {}
  for i, sp in ipairs({ ... }) do out[i] = { species = sp, hp = 151, maxHp = 151, item = (i == 1) and 7 or nil } end
  return out
end
local ctx = {
  typesOf = function(mon) return TYPES[mon.species] end,
  itemId = function(id) return id == "SITRUS_BERRY" and 99 or id end,
  random = function() return 0 end,
}
local function sides() return { player = team("CHARIZARD", "MUK", "SNORLAX"), foe = team("SKARMORY", "JOLTEON", "GENGAR") } end

do
  local s = sides()
  eq(Arcade.applyMons(Arcade.panel("HP_DOWN:foe"), s, ctx), 3, "HP DOWN on the foe: three")
  eq(s.foe[1].hp, 75, "151 halved rounds down to 75")
  eq(s.player[1].hp, 151, "the player's untouched")
  s.player[2].maxHp = 1
  Arcade.applyMons(Arcade.panel("HP_DOWN:player"), s, ctx)
  eq(s.player[2].hp, 1, "at least 1 HP")

  s = sides()
  eq(Arcade.applyMons(Arcade.panel("POISON:both"), s, ctx), 3, "POISON on both: Muk, Skarmory and Gengar skipped")
  eq(s.player[2].status, nil, "a Poison type is not poisoned")
  eq(s.foe[1].status, nil, "a Steel type is not poisoned")
  eq(s.player[1].status, "poison", "Charizard poisoned")
  s = sides()
  eq(Arcade.applyMons(Arcade.panel("BURN:player"), s, ctx), 2, "BURN: the Fire type skipped")
  eq(s.player[1].status, nil, "Charizard not burned")
  s = sides()
  eq(Arcade.applyMons(Arcade.panel("PARALYZE:foe"), s, ctx), 2, "PARALYZE: the Electric type skipped")
  eq(s.foe[2].status, nil, "Jolteon not paralyzed")
  s = sides()
  eq(Arcade.applyMons(Arcade.panel("SLEEP:foe"), s, ctx), 3, "SLEEP: no immunity")
  eq(s.foe[1].status, "sleep", "asleep")
  eq(s.foe[1].statusTurns, 1, "its turns rolled")

  s = sides()
  eq(Arcade.applyMons(Arcade.panel("BERRY:player"), s, ctx), 2, "BERRY: the two with no item")
  eq(s.player[1].item, 7, "a held item kept")
  eq(s.player[2].item, 99, "a Sitrus Berry given")
  eq(s.foe[2].item, nil, "the foe's untouched")
  s.player[1].isEgg = true
  eq(Arcade.applyMons(Arcade.panel("HP_DOWN:player"), s, ctx), 2, "an egg is skipped")

  for _, id in ipairs({ "SUN", "LEVEL_UP:player", "ATK_UP:foe", "BP_UP", "SWAP", "NOTHING" }) do
    s = sides()
    eq(Arcade.applyMons(Arcade.panel(id), s, ctx), 0, id .. ": nothing on the mons")
  end
end

do
  local mine, foes = { "m" }, { "f" }
  local a, b = Arcade.swap(Arcade.panel("SWAP"), mine, foes)
  ok(a == foes and b == mine, "SWAP: the player gets the foe's three")
  local c, d = Arcade.swap(Arcade.panel("SWAP"), a, b)
  ok(c == mine and d == foes, "SWAP twice is no swap")
  a, b = Arcade.swap(Arcade.panel("NOTHING"), mine, foes)
  ok(a == mine and b == foes, "no SWAP: as built")
end

do
  eq(Arcade.field(Arcade.panel("RAIN")).weather, "rain", "RAIN: the weather")
  eq(Arcade.field(Arcade.panel("SAND")).weather, "sandstorm", "SAND: a sandstorm")
  eq(Arcade.field(Arcade.panel("HAIL")).weather, "hail", "HAIL")
  eq(Arcade.field(Arcade.panel("SPEED_UP:foe")).stages.enemy.speed, 1, "SPEED UP on the foe's lead")
  eq(Arcade.field(Arcade.panel("DEF_UP:player")).stages.player.defense, 1, "DEF UP on the player's")
  eq(Arcade.field(Arcade.panel("HP_DOWN:foe")), nil, "HP DOWN: nothing on the field")
  -- On a battle as it opens.
  local events = {}
  local b = { stages = { player = { attack = 0 }, enemy = { speed = 0 } }, player = {}, enemy = {} }
  function b:emit(e) events[#events + 1] = e end
  function b:battlerName() return "MON" end
  function b.romText(_, label) return label == "SunGotBrightText" and "The sunlight\nturned harsh!" or "?" end
  Annex.applyField(b, Arcade.field(Arcade.panel("SUN")))
  eq(b.weather, "sun", "the sun is out")
  eq(b.weatherTurns, 5, "for five turns")
  eq(events[1] and events[1].kind, "weather", "its line")
  eq(events[1] and events[1].text, "The sunlight\nturned harsh!", "SunGotBrightText's line, not the label")
  Annex.applyField(b, Arcade.field(Arcade.panel("ATK_UP:player")))
  eq(b.stages.player.attack, 1, "the lead's Attack +1")
  ok(events[2] and tostring(events[2].text):find("Attack", 1, true), "its line")
end

do
  local a = { points = 2 }
  eq(Arcade.applyPoints(Arcade.panel("BP_DOWN"), a), -2, "BP DOWN from 2: down to 0")
  eq(a.points, 0, "never below 0")
  eq(Arcade.applyPoints(Arcade.panel("BP_UP"), a), 3, "BP UP: +3")
  eq(a.points, 3, "3")
  eq(Arcade.applyPoints(Arcade.panel("SUN"), a), 0, "SUN: no points")
end

-- ------------------------------------------------------------ a challenge

local function fakeEnv(opts)
  local env = { bp = 0, items = {}, battles = {}, rolls = 0 }
  local save = opts.save or { party = {
    { species = "CHARIZARD", dvs = { attack = 1 }, otId = 1 },
    { species = "MUK", dvs = { attack = 2 }, otId = 1 },
    { species = "SNORLAX", dvs = { attack = 3 }, otId = 1 },
  } }
  env.saveRef = save
  function env.save() return save end
  function env.maps()
    return { [Annex.LOBBY] = { group = 9, map = 43 }, [Annex.ARCADE_ROOM] = { group = 9, map = 45, objects = { {} } } }
  end
  function env.sprites() return {} end
  function env.setEvent() end
  function env.heal() end
  function env.itemName(id) return id end
  function env.giveItem(id)
    if opts.bagFull then return false end
    env.items[#env.items + 1] = id
    return true
  end
  function env.tower()
    local trainers = {}
    for i = 1, 132 do trainers[i] = { name = "T" .. i, class = "ARTIST" } end
    return { trainers = trainers, classSprites = {} }
  end
  function env.numTrainers() return 132 end
  function env.random(n) return 0 % math.max(1, n) end
  function env.drawTeam(bp, seen)
    env.lastBp, env.lastSeen = bp, #seen
    return { { tier = 0, index = env.rolls }, { tier = 0, index = 50 + env.rolls }, { tier = 1, index = env.rolls } }
  end
  function env.arcadeEvs() return 0 end
  function env.monCtx() return ctx end
  local panels = opts.panels or {}
  function env.roll()
    env.rolls = env.rolls + 1
    return panels[(env.rolls - 1) % math.max(1, #panels) + 1] or "NOTHING"
  end
  function env.entrants(list, level)
    local out = {}
    for i, m in ipairs(list) do out[i] = { species = m.species, level = level, hp = 100, maxHp = 100, side = "mine" } end
    return out
  end
  function env.buildSets(picks, level)
    local out = {}
    for i in ipairs(picks) do out[i] = { species = "SNORLAX", level = level, hp = 100, maxHp = 100, side = "foe" } end
    return out
  end
  local outcomes = opts.outcomes or {}
  function env.facilityBattle(_vm, trainer, mine, foes)
    local n = #env.battles + 1
    env.battles[n] = { trainer = trainer, mine = mine, foes = foes, field = Annex.state.field }
    return outcomes[n] or "win"
  end
  function env.select() return opts.slots or { 1, 2, 3 } end
  function env.quickSave() return opts.saveOk ~= false end
  function env.giveBP(n) env.bp = env.bp + (n or 0) end
  function env.writeArcade(s) env.disk = Arcade.state(s).active and Arcade.state(s).active.where or "none" end
  return env
end

local function play(scene, env, answers)
  local vm = { shown = {} }
  function vm:showRaw(text) self.shown[#self.shown + 1] = text end
  local Specials = require("src.script.gen2.Specials")
  local shared = Specials.shared
  local held = shared.showRawHeld
  shared.showRawHeld = function(v, text) v:showRaw(text) end
  local co = coroutine.create(function() return scene(vm, function() end, env) end)
  local i = 0
  local okc, res = coroutine.resume(co)
  while okc and coroutine.status(co) == "suspended" do
    i = i + 1
    local a = answers and answers[i]
    if a == nil then a = true end
    okc, res = coroutine.resume(co, a)
  end
  shared.showRawHeld = held
  ok(okc, "the scene ran (" .. tostring(res) .. ")")
  return table.concat(vm.shown, "|"), res
end

-- The answers: yes to the challenge, then no to "Save and end" six times.
local SIX_NO = { true, false, false, false, false, false, false }

do
  local env = fakeEnv({ panels = { "LEVEL_UP:player", "SWAP", "BP_UP", "HP_DOWN:foe", "RAIN", "BERRY:player", "BP_DOWN" } })
  local text, res = play(Annex.arcadeDeskScene, env, SIX_NO)
  eq(res, "won", "seven wins: won")
  eq(#env.battles, 7, "seven battles")
  eq(env.battles[1].mine[1].level, 55, "LEVEL UP: the player's copies at 55")
  eq(env.battles[1].foes[1].level, 50, "the foe at 50")
  eq(env.battles[2].mine[1].side, "foe", "SWAP: the player fights with the foe's")
  eq(env.battles[2].foes[1].side, "mine", "and the foe with the player's")
  eq(env.battles[4].foes[1].hp, 50, "HP DOWN on the foe")
  eq(env.battles[5].field and env.battles[5].field.weather, "rain", "RAIN on the battle's field")
  eq(Annex.state.field, nil, "the field gone after the battle")
  eq(env.battles[6].mine[1].item, 99, "BERRY: Sitrus Berries")
  -- 1+2+2 (+3 BP UP) +3+3+4 (-3 BP DOWN) +5 = 20
  eq(env.bp, 20, "the Tower's points, BP UP and BP DOWN")
  eq(env.items[1], "PP_MAX", "the PP Max")
  local s = env.saveRef.gleamingArcade
  eq(s.streak, 7, "a streak of 7")
  eq(s.record, 7, "the record")
  eq(s.active, nil, "no challenge left")
  ok(text:find("roulette stops", 1, true), "the roulette's line")
  ok(text:find("Your Pokémon:\nLv.55!", 1, true), "the panel's line")
  eq(env.lastSeen, 9, "the last three teams are not drawn again")
  -- The second challenge: the points one higher, the streak kept.
  local env2 = fakeEnv({ save = env.saveRef })
  play(Annex.arcadeDeskScene, env2, SIX_NO)
  eq(env2.bp, 2 + 3 + 3 + 4 + 4 + 5 + 6, "the second challenge's points")
  eq(env2.saveRef.gleamingArcade.streak, 14, "a streak of 14")
end

do
  -- A loss on the third: the points so far, the streak back to 0.
  local env = fakeEnv({ outcomes = { "win", "win", "lose" } })
  local s = Arcade.state(env.saveRef)
  s.streak, s.record = 0, 9
  local _, res = play(Annex.arcadeDeskScene, env, SIX_NO)
  eq(res, "lost", "lost")
  eq(#env.battles, 3, "three battles")
  eq(env.bp, 1 + 2, "two wins' points")
  eq(s.streak, 0, "the streak back to 0")
  eq(s.record, 9, "the record kept")
  eq(#env.items, 0, "no prize")
end

do
  -- Saved and ended after two wins, resumed: the roulette rolls again for
  -- the pending battle.
  local env = fakeEnv({ panels = { "NOTHING" } })
  local _, res = play(Annex.arcadeDeskScene, env, { true, false, true })
  eq(res, "saved", "yes to \"Save and end\": saved")
  eq(env.disk, "saved", "the saved state on disk")
  local a = env.saveRef.gleamingArcade.active
  eq(a.battle, 2, "two battles in")
  eq(env.rolls, 2, "two rolls")
  local env2 = fakeEnv({ save = env.saveRef, panels = { "SUN" } })
  local text, res2 = play(Annex.arcadeDeskScene, env2, { false, false, false, false })
  ok(text:find(WAITING, 1, true) or text:find("waiting", 1, true), "We've been waiting for you")
  eq(res2, "won", "resumed to the end")
  eq(#env2.battles, 5, "five battles left")
  eq(env2.rolls, 5, "a roll for each, the pending one too")
  eq(env2.bp, 1 + 2 + 2 + 3 + 3 + 4 + 5, "the whole challenge's points")
  -- A mon of the three gone: the challenge is over.
  local env3 = fakeEnv({})
  play(Annex.arcadeDeskScene, env3, { true, false, true })
  table.remove(env3.saveRef.party, 2)
  local env4 = fakeEnv({ save = env3.saveRef })
  local text4, res4 = play(Annex.arcadeDeskScene, env4, {})
  eq(res4, "void", "an entered mon gone: void")
  ok(text4:find("isn't in", 1, true), "its line")
  -- Left the room unsaved: void.
  local env5 = fakeEnv({})
  Arcade.start(env5.saveRef, { 1, 2, 3 }, {})
  env5.saveRef.gleamingArcade.streak = 4
  local _, res5 = play(Annex.arcadeDeskScene, env5, {})
  eq(res5, "void", "left the room unsaved: void")
  eq(env5.saveRef.gleamingArcade.streak, 0, "the streak lost")
  eq(env5.bp, 0, "no points")
end

do
  -- The slots found again after the party was reordered.
  local party = { { species = "B", dvs = {}, otId = 1 }, { species = "A", dvs = {}, otId = 1 }, { species = "A", dvs = {}, otId = 1 } }
  local owners = { Hall.ownerOf(party[2]), Hall.ownerOf(party[1]), Hall.ownerOf(party[3]) }
  local slots = Annex.arcadeSlots(party, owners)
  ok(slots and slots[1] == 2 and slots[2] == 1 and slots[3] == 3, "each entered mon in a slot of its own")
  eq(Annex.arcadeSlots({ party[1] }, owners), nil, "one missing: nil")
end

do
  -- A full bag: the PP Max waits at the desk.
  local env = fakeEnv({ bagFull = true })
  play(Annex.arcadeDeskScene, env, SIX_NO)
  ok(env.saveRef.gleamingArcade.prize, "the prize kept")
  local env2 = fakeEnv({ save = env.saveRef })
  play(Annex.arcadeDeskScene, env2, { false })
  eq(env2.items[1], "PP_MAX", "handed over next time")
end

-- ------------------------------------------------------------ the lines

do
  local lines = { L.arcadeRules, L.arcadeAsk, L.arcadeGone, L.arcadeNext, L.arcadeStop, L.arcadeSaved, L.arcadeLost,
    L.arcadeWon, L.arcadeBp, L.arcadeWin }
  for _, panel in ipairs(Arcade.allPanels()) do lines[#lines + 1] = Annex.panelLines(Arcade.panel(panel)) end
  for _, line in ipairs(lines) do
    local body = Rogue.fill(line, { N = "7", BP = "56", LABEL = "SPD UP" }):gsub("<PK><MN>", "PM")
    local errs = Rivals.lineErrors(body)
    eq(#errs, 0, ("18 glyphs (%s)"):format(errs[1] or line))
    ok(not body:find("{%u"), "every field filled: " .. body)
  end
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/items.lua")
if f then
  f:close()
  local I = dofile(root .. "/data/generated/items.lua")
  local items = I.items or I
  ok(items[Arcade.PRIZE], "the PP Max is an item")
  ok(items[Arcade.BERRY], "the Sitrus Berry is an item")
  local BT = dofile(root .. "/data/generated/battle_tower.lua")
  for bp = 1, 8 do ok(BT.tierTable and BT.tierTable[bp], "the tier table's row for " .. bp .. " points") end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
