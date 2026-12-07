-- Argenta, the Hall Matron (phase 17, PR 3: cart/runtime/annex/Brains.lua,
-- Hall.brainFor, the brain's battle in Annex.hallBattle): the brain at the
-- 50th and the 170th win and at no other, her class record, her team picked
-- out of the pool (the index checked by species and item), the flags and
-- the records sign, her lines at 18 glyphs.  With POKEPORT_POLISHED_CACHE
-- set, also her two sets in the ROM's pool and the class she borrows.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Annex = require("cart.runtime.Annex")
local Hall = require("cart.runtime.annex.Hall")
local Brains = require("cart.runtime.annex.Brains")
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

-- ------------------------------------------------------------ when

do
  eq(Hall.brainFor(49), "silver", "the 50th win: silver")
  eq(Hall.brainFor(169), "gold", "the 170th win: gold")
  local others = 0
  for streak = 0, 400 do
    if streak ~= 49 and streak ~= 169 and Hall.brainFor(streak) then others = others + 1 end
  end
  eq(others, 0, "no brain at any other win")
end

-- ------------------------------------------------------------ the class

do
  local b = Brains.byKey("argenta")
  ok(b ~= nil, "Argenta listed")
  eq(Brains.byClass("ARGENTA"), b, "found by class")
  eq(b.index, 0xEE, "class $EE, past phase 15's")
  local trainers = { classes = {
    TOWERTYCOON = { ai = "AI_TYCOON", dvs = { 15 }, evs = 252, battleTheme = "MUSIC_X" },
    AGATHA = { pic = "gfx/trainers/agatha.png" },
  } }
  eq(Brains.prepare(trainers), #Brains.LIST, "every brain prepared")
  local c = trainers.classes.ARGENTA
  eq(c.name, "Hall Matron", "her class name")
  eq(c.ai, "AI_TYCOON", "the Tycoon's AI")
  eq(c.evs, 252, "the Tycoon's EVs")
  eq(c.pic, "gfx/trainers/agatha.png", "Agatha's picture")
  ok(c.boss, "a boss")
  eq(c.trainers[1].name, "Argenta", "her name")
  eq(trainers.palettes.ARGENTA, b.palette, "her palette")
  eq(Brains.prepare(nil), 0, "no table, nothing")
end

-- ------------------------------------------------------------ the team

do
  local b = Brains.byKey("argenta")
  local tiers = { {}, {}, {}, {} }
  for i = 1, 60 do tiers[4][i] = { species = "SP" .. i, item = "X" } end
  tiers[4][55] = { species = "MISMAGIUS", item = "LIFE_ORB" }
  tiers[4][12] = { species = "GENGAR", item = "LIFE_ORB" }
  local picks = Brains.team(tiers, b, "silver")
  ok(picks and picks[1].tier == 3 and picks[1].index == 54, "silver: the index as written")
  picks = Brains.team(tiers, b, "gold")
  ok(picks and picks[1].index == 11, "gold: an index that is off falls back by species and item")
  tiers[4][30] = { species = "GENGAR", item = "LIFE_ORB" }
  eq(Brains.team(tiers, b, "gold"), nil, "two matches: none")
  eq(Brains.team({ {}, {}, {}, {} }, b, "silver"), nil, "not in the pool: none")
  eq(Brains.team(tiers, b, "bronze"), nil, "no such medal")
end

-- ------------------------------------------------------------ the flags

do
  local save = {}
  eq(Brains.beaten(save, "argenta", "silver"), false, "not beaten yet")
  eq(Annex.recordsValues(save).HBRAIN, L.brainNone, "the sign: not yet")
  Brains.setBeaten(save, "argenta", "silver")
  ok(Brains.beaten(save, "argenta", "silver"), "silver set")
  eq(Annex.recordsValues(save).HBRAIN, L.brainSilver, "the sign: silver")
  Brains.setBeaten(save, "argenta", "gold")
  eq(Annex.recordsValues(save).HBRAIN, L.brainGold, "the sign: silver and gold")
end

-- ------------------------------------------------------------ the battle

local function fakeEnv(opts)
  local env = { items = {}, bp = 0, trainers = {}, levels = {}, evs = {}, picks = {} }
  local save = opts.save
  env.saveRef = save
  function env.save() return save end
  function env.maps()
    return { [Annex.LOBBY] = { group = 9, map = 43 }, [Annex.HALL_ROOM] = { group = 9, map = 44, objects = { {} } } }
  end
  function env.sprites() return {} end
  function env.setEvent() end
  function env.heal() end
  function env.monName(mon) return mon.species end
  function env.itemName(id) return id end
  function env.giveItem(id) env.items[#env.items + 1] = id return true end
  local tiers = { {}, {}, {}, {} }
  for t = 1, 4 do for i = 1, 60 do tiers[t][i] = { species = "SP" .. i, item = "X" } end end
  if not opts.noBrainSets then
    tiers[4][55] = { species = "MISMAGIUS", item = "LIFE_ORB" }
    tiers[4][8] = { species = "GENGAR", item = "LIFE_ORB" }
  end
  function env.tower()
    local trainers = {}
    for i = 1, 132 do trainers[i] = { name = "T" .. i, class = "ARTIST" } end
    return { trainers = trainers, classSprites = {}, tiers = tiers }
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
  function env.entrants(list) return list end
  function env.buildSets(picks, level, ev)
    env.levels[#env.levels + 1] = level
    env.evs[#env.evs + 1] = ev
    env.picks[#env.picks + 1] = picks
    return picks
  end
  local battles = opts.battles or {}
  env.fought = 0
  function env.facilityBattle(_vm, trainer)
    env.fought = env.fought + 1
    env.trainers[env.fought] = trainer
    return battles[env.fought] or "win"
  end
  function env.selectOne() return 1 end
  function env.quickSave() return true end
  function env.pickType() return opts.type or "FIRE" end
  function env.giveBP(n) env.bp = env.bp + (n or 0) end
  function env.writeHall() end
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

local function seeded(streak, rank)
  local save = { party = { { species = "GENGAR", dvs = { attack = 1 }, otId = 1 } } }
  local s = Hall.state(save)
  s.owner = Hall.ownerOf(save.party[1])
  s.streak, s.record = streak, streak
  s.ranks.FIRE = rank or 1
  return save
end

do
  -- A streak of 45: the fifth battle of the challenge is Argenta's (silver).
  local save = seeded(45, 3)
  local env = fakeEnv({ save = save })
  local text, res = play(Annex.hallDeskScene, env, { true })
  eq(res, "won", "the challenge won")
  local t = env.trainers[5]
  eq(t and t.class, "ARGENTA", "the fifth battle (the 50th win): Argenta")
  eq(t and t.medal, "silver", "silver")
  eq(t and t.greeting, L.argenta.silver.greeting, "her silver greeting")
  eq(t and t.lossText, L.argenta.silver.lost, "her line when she loses")
  eq(t and t.winText, L.argenta.silver.won, "her line when she wins")
  eq(t and t.sprite, "SPRITE_AGATHA", "Agatha's sprite")
  eq(env.picks[5][1].index, 54, "her Mismagius")
  eq(env.levels[5], Hall.level(7), "at the chosen type's rank's level (FIRE rank 7)")
  eq(env.evs[5], Hall.MAX_EV, "252 EVs")
  eq(env.trainers[4].class, "ARTIST", "the battle before: a Tower trainer")
  eq(env.trainers[6].class, "ARTIST", "and after")
  ok(Brains.beaten(save, "argenta", "silver"), "the silver flag set")
  ok(text:find("Hall Matron!", 1, true), "her battle announced")
  eq(save.gleamingHall.ranks.FIRE, 10, "her win still raised the type's rank")
  eq(save.gleamingHall.streak, 55, "the streak counts her")
  -- Back at 49 another time: "again".
  local save2 = seeded(49)
  Brains.setBeaten(save2, "argenta", "silver")
  local env2 = fakeEnv({ save = save2 })
  play(Annex.hallDeskScene, env2, { true })
  eq(env2.trainers[1].greeting, L.argenta.silver.again, "met again: her second greeting")
end

do
  -- A loss to her: no flag, the streak back to 0.
  local save = seeded(49)
  local env = fakeEnv({ save = save, battles = { "lose" } })
  local _, res = play(Annex.hallDeskScene, env, { true })
  eq(res, "lost", "lost to Argenta")
  eq(env.trainers[1].class, "ARGENTA", "she was the first battle")
  eq(Brains.beaten(save, "argenta", "silver"), false, "no flag")
  eq(save.gleamingHall.streak, 0, "the streak back to 0")
end

do
  -- Gold at 170.
  local save = seeded(169)
  local env = fakeEnv({ save = save })
  play(Annex.hallDeskScene, env, { true })
  eq(env.trainers[1].medal, "gold", "the 170th win: gold")
  eq(env.picks[1][1].index, 7, "her Gengar")
  ok(Brains.beaten(save, "argenta", "gold"), "the gold flag set")
  eq(env.trainers[2].class, "ARTIST", "no brain after")
end

do
  -- Her sets gone from the pool: a Tower trainer instead.
  local save = seeded(49)
  local env = fakeEnv({ save = save, noBrainSets = true })
  play(Annex.hallDeskScene, env, { true })
  eq(env.trainers[1].class, "ARTIST", "no team: a random trainer")
  eq(Brains.beaten(save, "argenta", "silver"), false, "and no flag")
end

-- ------------------------------------------------------------ the lines

do
  local all = { L.hallBrain, L.brainBeat, L.brainNone, L.brainSilver, L.brainGold }
  for _, medal in ipairs({ "silver", "gold" }) do
    for _, k in ipairs({ "greeting", "again", "won", "lost" }) do
      ok(L.argenta[medal][k], ("%s %s written"):format(medal, k))
      all[#all + 1] = L.argenta[medal][k]
    end
  end
  for _, line in ipairs(all) do
    local errs = Rivals.lineErrors(Rogue.fill(line, { N = "10" }))
    eq(#errs, 0, ("18 glyphs (%s)"):format(errs[1] or line))
  end
end

do
  -- {PLAYER} in the scenes' raw text: the player's name from the save.
  local saved = Rogue.state.env
  Rogue.state.env = { save = function() return { player = { name = "KRIS" } } end }
  eq(Rogue.fill(L.brainBeat), "KRIS beat the\nHall Matron!", "{PLAYER} filled from the save")
  eq(Rogue.fill(L.brainBeat, { PLAYER = "RED" }), "RED beat the\nHall Matron!", "a value given wins")
  Rogue.state.env = nil
  eq(Rogue.fill(L.brainBeat), L.brainBeat, "no save: left as written")
  Rogue.state.env = saved
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/battle_tower.lua")
if f then
  f:close()
  local BT = dofile(root .. "/data/generated/battle_tower.lua")
  local TR = dofile(root .. "/data/generated/trainers.lua")
  for _, b in ipairs(Brains.LIST) do
    for medal, team in pairs(b.teams) do
      local picks = Brains.team(BT.tiers, b, medal)
      ok(picks ~= nil, ("%s %s: in the pool"):format(b.key, medal))
      for i, m in ipairs(team) do
        local p = picks and picks[i]
        eq(p and p.index, m[2], ("%s %s %s: the index as written"):format(b.key, medal, m[3]))
      end
    end
    ok(TR.classes[b.pic] and TR.classes[b.pic].pic, b.key .. ": the borrowed picture's class")
    ok(TR.classes[Brains.BASE], b.key .. ": the base class")
    for id, c in pairs(TR.classes) do
      if id ~= b.class and c.index == b.index then ok(false, ("%s: $%X taken by %s"):format(b.key, b.index, id)) end
    end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
