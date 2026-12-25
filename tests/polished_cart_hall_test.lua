-- The Battle Hall (phase 17, PR 2: cart/runtime/annex/Hall.lua, the Hall's
-- scenes in Annex.lua, ui/HallTypes.lua): the levels, EVs and points by
-- rank, the ranks' owner, the set picks and the last-three rule, a whole
-- challenge on a fake game (won, lost, saved and resumed, voided).  With
-- POKEPORT_POLISHED_CACHE set, also every type's sets in the pool.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local WAITING = PLACE["BattleTower1FContinueChallenge.ResumeChallenge#1"]

local Annex = require("cart.runtime.Annex")
local Hall = require("cart.runtime.annex.Hall")
local HallTypes = require("cart.runtime.ui.HallTypes")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the numbers

do
  eq(#Hall.TYPES, 18, "eighteen types")
  eq(Hall.level(1), 46, "rank 1: Lv46")
  eq(Hall.level(10), 55, "rank 10: Lv55")
  eq(Hall.level(12), 55, "the rank stops at 10")
  eq(Hall.evs(1, 0), 16, "rank 1, first battle: 16 EVs")
  eq(Hall.evs(5, 3), 128, "rank 5, fourth battle: 128")
  eq(Hall.evs(10, 6), 252, "16 and up: 252")
  local want = { 1, 1, 1, 2, 2, 3, 3, 4, 4, 5 }
  for r = 1, 10 do eq(Hall.points(r), want[r], "points at rank " .. r) end
  eq(Hall.tiers(1)[1], 0, "rank 1: tier D")
  eq(Hall.tiers(3)[2], 1, "rank 3: up to C")
  eq(Hall.tiers(6)[2], 2, "rank 6: up to B")
  eq(Hall.tiers(8)[2], 3, "rank 8: up to A")
  eq(#Hall.tiers(10), 1, "rank 10: A only")
end

-- ------------------------------------------------------------ the owner

do
  local save = {}
  local a = { species = "GENGAR", dvs = { attack = 1, defense = 2 }, otId = 7 }
  local b = { species = "GENGAR", dvs = { attack = 1, defense = 3 }, otId = 7 }
  eq(Hall.enter(save, a), false, "the first entry resets nothing")
  local s = Hall.state(save)
  s.ranks.FIRE = 4
  eq(Hall.enter(save, { species = "GENGAR", dvs = { defense = 2, attack = 1, specialAttack = nil }, otId = 7 }), false,
    "the same mon keeps its ranks")
  eq(Hall.rank(s, "FIRE"), 4, "rank kept")
  eq(Hall.enter(save, b), true, "another mon (other DVs) resets them")
  eq(Hall.rank(s, "FIRE"), 1, "back to 1")
  ok(Hall.isOwner(s, b), "the new owner")
  eq(Hall.ownerSlot(s, { a, { isEgg = true }, b }), 3, "the owner found in the party")
end

-- ------------------------------------------------------------ the sets

local function seq(list)
  local i = 0
  return function(n)
    i = i + 1
    local v = list[(i - 1) % #list + 1]
    return v % math.max(1, n)
  end
end

do
  local tiers = {
    { { species = "A" }, { species = "B" } },
    { { species = "C" }, { species = "A" } },
    { { species = "D" } },
    { { species = "E" } },
  }
  local types = { A = { "FIRE", "FLYING" }, B = { "WATER", "WATER" }, C = { "FIRE" }, D = { "DRAGON" }, E = { "FIRE" } }
  local by = Hall.setsByType(tiers, function(sp) return types[sp] end)
  eq(#by.FIRE[0], 1, "FIRE in tier D: A")
  eq(#by.FIRE[1], 2, "FIRE in tier C: C and A")
  eq(#by.WATER[0], 1, "a set once for a doubled type")
  ok(by.FLYING[0][1].index == 0, "a set under its second type too")
  local p = Hall.pickSet(by, "FIRE", 1, {}, seq({ 0 }))
  ok(p and (p.tier == 0 or p.tier == 1), "rank 1 picks of D or C")
  -- The last three: with D's one and C's two used, rank 1 goes out of band.
  local last = { { tier = 0, index = 0 }, { tier = 1, index = 0 }, { tier = 1, index = 1 } }
  p = Hall.pickSet(by, "FIRE", 1, last, seq({ 0 }))
  ok(p and p.tier == 3, "the last three skipped: another tier (" .. tostring(p and p.tier) .. ")")
  p = Hall.pickSet(by, "DRAGON", 10, { { tier = 2, index = 0 } }, seq({ 0 }))
  ok(p and p.tier == 2, "a type with one set repeats it rather than none")
  local a = { last = {} }
  for i = 1, 5 do Hall.remember(a, { tier = 0, index = i }) end
  eq(#a.last, 3, "three remembered")
  eq(a.last[1].index, 3, "the oldest dropped")
  local t = Hall.pickTrainer({ trainers = { 0, 1, 2 } }, 4, seq({ 0 }))
  eq(t, 3, "a trainer not met this challenge")
end

-- ------------------------------------------------------------ the screen

do
  eq(HallTypes.indexOf(0, 0), 1, "the first cell")
  eq(HallTypes.indexOf(2, 5), 18, "the last cell")
  eq(HallTypes.step(1, "up"), 6, "up wraps in the column")
  eq(HallTypes.step(6, "down"), 1, "down wraps")
  eq(HallTypes.step(3, "right"), 9, "right to the next column")
  eq(HallTypes.step(9, "left"), 3, "and back")
  eq(HallTypes.step(15, "right"), 3, "right wraps")
  eq(HallTypes.step(3, "left"), 15, "left wraps")
  eq(Hall.TYPES[HallTypes.indexOf(1, 0)], "BUG", "column by column: Bug heads the second")
  eq(Hall.TYPES[HallTypes.indexOf(2, 5)], "FAIRY", "Fairy last")
  local ranks = { FIRE = 10, WATER = 4 }
  local list = HallTypes.layout({ ranks = ranks, index = 9, colours = { STEEL = { 1, 2, 3 } } })
  local function smallOf(text)
    for _, d in ipairs(list) do if d.small == text then return d end end
  end
  local stars = 0
  for _, d in ipairs(list) do if d.star then stars = stars + 1 end end
  eq(stars, 1, "a star at rank 10")
  ok(smallOf("Steel") and smallOf("Fairy"), "the types' names in mixed case")
  ok(smallOf("4"), "Water's rank")
  ok(smallOf(("Steel   Rank 1   Foe Lv%d"):format(Hall.level(1))), "the picked type in the footer")
  ok(smallOf(HallTypes.HELP), "the keys in the footer")
  local steel
  for _, d in ipairs(list) do if d.rect and d.rect[1] == 1 and d.rect[2] == 2 then steel = d end end
  ok(steel and steel.w == HallTypes.PILL_W, "the pill in the type's colour, 36 px")
  local SmallFont, MonCard = require("cart.runtime.ui.SmallFont"), require("cart.runtime.ui.MonCard")
  for _, id in ipairs(Hall.TYPES) do
    ok(SmallFont.width(MonCard.typeName(id)) <= HallTypes.PILL_W - 2, id .. " fits its pill")
  end
end

-- ------------------------------------------------------------ a challenge

-- A fake game: the scenes' env, the answers to the yes/no questions in
-- order, the type list's picks, the battles' outcomes.
local function fakeEnv(opts)
  local env = { shown = {}, warps = {}, bp = 0, disk = nil, items = {} }
  local save = opts.save or { party = { { species = "GENGAR", dvs = { a = 1 }, otId = 1 } } }
  env.saveRef = save
  function env.save() return save end
  function env.maps()
    return { [Annex.LOBBY] = { group = 9, map = 43 }, [Annex.HALL_ROOM] = { group = 9, map = 44, objects = { {} } } }
  end
  function env.sprites() return {} end
  function env.setEvent() end
  function env.heal() env.healed = (env.healed or 0) + 1 end
  function env.monName(mon) return mon.species end
  function env.itemName(id) return id == "BOTTLE_CAP" and "Bottle Cap" or id end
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
  function env.hallSets()
    local by = {}
    for _, t in ipairs(Hall.TYPES) do
      by[t] = { [0] = { { tier = 0, index = 0 }, { tier = 0, index = 1 }, { tier = 0, index = 2 }, { tier = 0, index = 3 } },
        [1] = { { tier = 1, index = 0 } }, [2] = { { tier = 2, index = 0 } }, [3] = { { tier = 3, index = 0 } } }
    end
    return by
  end
  function env.typeName(t) return t end
  function env.entrants(list, level)
    env.playerLevel = level
    return list
  end
  function env.buildSets(picks, level, ev)
    env.foeLevels = env.foeLevels or {}
    env.foeLevels[#env.foeLevels + 1] = level
    env.lastEv = ev
    return picks
  end
  local battles = opts.battles or {}
  env.fought = 0
  function env.facilityBattle()
    env.fought = env.fought + 1
    return battles[env.fought] or "win"
  end
  function env.selectOne() return opts.slot or 1 end
  function env.quickSave() env.saved = (env.saved or 0) + 1 return opts.saveOk ~= false end
  local picks = opts.types or {}
  env.picked = 0
  function env.pickType()
    env.picked = env.picked + 1
    local p = picks[env.picked]
    if p == nil then return "FIRE" end
    return p or nil
  end
  function env.giveBP(n) env.bp = env.bp + (n or 0) end
  function env.writeHall(s) env.disk = Hall.state(s).active and Hall.state(s).active.where or "none" end
  return env
end

local function play(scene, env, answers)
  local vm = { shown = {} }
  function vm:showRaw(text) self.shown[#self.shown + 1] = text end
  local Specials = require("src.script.gen2.Specials")
  local shared = Specials.shared
  local held = shared.showRawHeld
  shared.showRawHeld = function(v, text) v:showRaw(text) end
  local runs = {}
  local function run(op, row) runs[#runs + 1] = { op = op, row = row } end
  local co = coroutine.create(function() return scene(vm, run, env) end)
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
  return table.concat(vm.shown, "|"), res, runs
end

do
  -- Ten wins on FIRE.
  local env = fakeEnv({})
  local text, res = play(Annex.hallDeskScene, env, { true })
  eq(res, "won", "ten wins: won")
  eq(env.fought, 10, "ten battles")
  local s = env.saveRef.gleamingHall
  eq(s.ranks.FIRE, 10, "FIRE climbed to rank 10")
  eq(env.foeLevels[1], 46, "the first foe at Lv46")
  eq(env.foeLevels[10], 55, "the tenth at Lv55 (rank 10)")
  eq(env.playerLevel, 50, "the player's at Lv50")
  -- 1+1+2+2+3+3+4+4+5+5 = 30
  eq(env.bp, 30, "the points by rank")
  eq(env.items[1], "BOTTLE_CAP", "the Bottle Cap")
  eq(s.streak, 10, "a streak of 10")
  eq(s.record, 10, "the record")
  eq(s.active, nil, "no challenge left")
  eq(env.saved, 1, "the game saved before the room")
  ok(text:find("rank 2", 1, true), "the rank's line")
end

do
  -- A loss on the third battle: the points so far, the streak back to 0.
  local env = fakeEnv({ battles = { "win", "win", "lose" } })
  local s = Hall.state(env.saveRef)
  s.streak, s.record = 5, 9
  s.owner = Hall.ownerOf(env.saveRef.party[1])
  s.ranks.FIRE = 3
  local _, res = play(Annex.hallDeskScene, env, { true })
  eq(res, "lost", "lost")
  eq(env.fought, 3, "three battles")
  eq(env.bp, 2 + 2, "two wins at ranks 4 and 5")
  eq(s.streak, 0, "the streak back to 0")
  eq(s.record, 9, "the record kept")
  eq(s.ranks.FIRE, 5, "the ranks kept after a loss")
  eq(#env.items, 0, "no prize")
end

do
  -- Saved and ended after two wins, voided by a reset, then saved and resumed.
  local env = fakeEnv({ types = { "WATER", "WATER", false } })
  local _, res = play(Annex.hallDeskScene, env, { true, true })
  eq(res, "saved", "B on the list, then yes: saved and ended")
  eq(env.disk, "saved", "the saved state on disk")
  local s = env.saveRef.gleamingHall
  eq(s.active.battle, 2, "two battles in")
  eq(s.streak, 2, "the streak so far")
  local env2 = fakeEnv({ save = env.saveRef })
  local text, res2 = play(Annex.hallDeskScene, env2, {})
  ok(text:find(WAITING, 1, true) or text:find("waiting", 1, true), "We've been waiting for you")
  eq(res2, "won", "resumed to the end")
  eq(env2.fought, 8, "eight battles left")
  -- WATER at ranks 2 and 3 (1 + 1), then FIRE from 2 to 9 (1+1+2+2+3+3+4+4).
  eq(env2.bp, 22, "the whole challenge's points paid at the end")
  -- A reset in the room: the challenge is void.
  local env3 = fakeEnv({ save = env.saveRef })
  Hall.start(env.saveRef, 1)
  env.saveRef.gleamingHall.streak = 4
  local _, res3 = play(Annex.hallDeskScene, env3, {})
  eq(res3, "void", "left the room unsaved: void")
  eq(env.saveRef.gleamingHall.streak, 0, "the streak lost")
  eq(env3.bp, 0, "no points")
end

do
  -- The ranks' owner changed: asked first; no keeps them.
  local save = { party = { { species = "GENGAR", dvs = { a = 1 }, otId = 1 }, { species = "ALAKAZAM", dvs = {}, otId = 1 } } }
  local s = Hall.state(save)
  s.owner = Hall.ownerOf(save.party[1])
  s.ranks.ICE = 6
  local env = fakeEnv({ save = save, slot = 2 })
  local text, res = play(Annex.hallDeskScene, env, { true, false })
  ok(text:find("start them over", 1, true), "asked before the ranks start over")
  eq(s.ranks.ICE, 6, "no: the ranks kept")
  eq(env.fought, 0, "no challenge")
  env = fakeEnv({ save = save, slot = 2 })
  play(Annex.hallDeskScene, env, { true, true })
  eq(s.ranks.ICE, nil, "yes: the ranks start over")
  ok(Hall.isOwner(s, save.party[2]), "the new owner")
end

do
  -- A full bag: the prize waits at the desk.
  local env = fakeEnv({ bagFull = true })
  play(Annex.hallDeskScene, env, { true })
  ok(env.saveRef.gleamingHall.prize, "the prize kept")
  local env2 = fakeEnv({ save = env.saveRef })
  play(Annex.hallDeskScene, env2, { false })
  eq(env2.items[1], "BOTTLE_CAP", "handed over next time")
  eq(env.saveRef.gleamingHall.prize, nil, "and cleared")
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/battle_tower.lua")
if f then
  f:close()
  local BT = dofile(root .. "/data/generated/battle_tower.lua")
  local P = dofile(root .. "/data/generated/pokemon.lua")
  local C = dofile(root .. "/data/generated/constants.lua")
  local pokemon = P.pokemon or P
  for _, t in ipairs(Hall.TYPES) do ok(C.types[t], t .. " is a type of Polished's") end
  local by = Hall.setsByType(BT.tiers, function(sp) return pokemon[sp] and pokemon[sp].types end)
  for _, t in ipairs(Hall.TYPES) do
    local n = 0
    for tier = 0, 3 do n = n + #((by[t] or {})[tier] or {}) end
    ok(n >= 10, ("%s: %d sets"):format(t, n))
    for r = 1, 10 do
      local p = Hall.pickSet(by, t, r, {}, function(_k) return 0 end)
      ok(p ~= nil, ("%s at rank %d: a set"):format(t, r))
      if p then
        local set = BT.tiers[p.tier + 1][p.index + 1]
        local types = pokemon[set.species].types
        ok(types[1] == t or types[2] == t, ("%s at rank %d: %s has the type"):format(t, r, set.species))
      end
    end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
