-- The Rocket heist (phase 24, PR 2; cart/runtime/Heist.lua): the period,
-- the place (never twice in a row, Kanto only after the Hall of Fame, the
-- story's events), the executives in turn, the prize table, the team
-- sizes, the Rocket pool filter (challenge/Generated.lua), the record's
-- reset, the AGENDA rows, and DailyObjects taking a list.  With a Polished
-- cache (POKEPORT_POLISHED_CACHE) the places' posts are checked to be on
-- their maps; the chain against the running game is the heist driver's.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Heist = require("cart.runtime.Heist")
local Generated = require("cart.runtime.challenge.Generated")
local DailyObjects = require("cart.runtime.DailyObjects")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The period and the days left.
eq(Heist.period(0), 0, "day 0: period 0")
eq(Heist.period(2), 0, "day 2: period 0")
eq(Heist.period(3), 1, "day 3: period 1")
eq(Heist.period(20001), 6667, "day 20001")
eq(Heist.daysLeft(3), 3, "the first day of a period: 3 left")
eq(Heist.daysLeft(5), 1, "the last day: 1 left")

-- Never the same place twice in a row, every place drawn.
for _, n in ipairs({ 2, 3, 5, 8 }) do
  for _, tid in ipairs({ 0, 12345, 54321, 65535 }) do
    local prev, repeats, seen, bad = nil, 0, {}, false
    for p = 0, 2000 do
      local i = Heist.placeIndex(p, tid, n)
      if not (i and i >= 1 and i <= n) then bad = true end
      if i == prev then repeats = repeats + 1 end
      seen[i] = (seen[i] or 0) + 1
      prev = i
    end
    eq(repeats, 0, ("n=%d tid=%d: no place twice in a row"):format(n, tid))
    local all = true
    for i = 1, n do if not seen[i] then all = false end end
    check(all and not bad, ("n=%d tid=%d: every place drawn"):format(n, tid))
  end
end
eq(Heist.placeIndex(7, 1, 1), 1, "one place: that one")
eq(Heist.placeIndex(7, 1, 0), nil, "no place: none")
check(Heist.placeIndex(40, 1, 5) ~= Heist.placeIndex(40, 2, 5) or Heist.placeIndex(41, 1, 5) ~= Heist.placeIndex(41, 2, 5),
  "two trainer IDs see different places")

-- The places that can be drawn.
local function maps(list) local out = {} for _, p in ipairs(list) do out[#out + 1] = p.map end return table.concat(out, ",") end
local none = function() return false end
local all = function() return true end
eq(maps(Heist.eligible({ kanto = false, event = none })),
  "UNDERGROUND_PATH_SWITCH_ROOM_ENTRANCES,RADIO_TOWER_1F,UNION_CAVE_1F", "no story event: three Johto places")
eq(maps(Heist.eligible({ kanto = false, event = all })),
  "SLOWPOKE_WELL_B1F,UNDERGROUND_PATH_SWITCH_ROOM_ENTRANCES,TEAM_ROCKET_BASE_B1F,RADIO_TOWER_1F,UNION_CAVE_1F",
  "Johto: five places")
eq(#Heist.eligible({ kanto = true, event = all }), 8, "after the Hall of Fame: eight")
eq(#Heist.eligible({ kanto = true, event = function(n) return n ~= 318 end }), 7, "the Power Plant waits for the power")
for _, p in ipairs(Heist.PLACES) do
  eq(#Heist.posts(p), 4, p.map .. ": four posts")
  check(type(p.name) == "string" and #p.name <= 16, p.map .. ": a name that fits the AGENDA")
end

-- The executives in turn, the grunts.
eq(Heist.executive(0).name, "Proton", "period 0: Proton")
eq(Heist.executive(1).name, "Petrel", "period 1: Petrel")
eq(Heist.executive(2).name, "Ariana", "period 2: Ariana")
eq(Heist.executive(3).name, "Archer", "period 3: Archer")
eq(Heist.executive(4).name, "Proton", "and round again")
local m4 = Heist.member(9, 1, 4)
check(m4.executive and m4.class == "PETREL", "slot 4 is the executive")
local m1 = Heist.member(9, 1, 1)
check(not m1.executive and (m1.class == "GRUNTM" or m1.class == "GRUNTF"), "slots 1-3 are grunts")

-- The prize: the table, the Master Ball about one in ten.
local masters, kinds = 0, {}
for p = 0, 9999 do
  local prize = Heist.prize(p, 4242)
  kinds[prize[1]] = true
  if prize[1] == "MASTER_BALL" then masters = masters + 1 end
end
check(masters > 800 and masters < 1200, ("about one Master Ball in ten (%d of 10000)"):format(masters))
for _, row in ipairs(Heist.PRIZES) do check(kinds[row[1]], row[1] .. " is drawn") end
eq(Heist.prize(17, 3), Heist.prize(17, 3), "the same period gives the same prize")

-- Each place's own prize and lines (PR 5): a stolen regional form given
-- back, the squad's greetings, the executive's hint of the next place.
do
  local function fits(text)
    for line in text:gmatch("[^\n\v]+") do
      local n = 0
      for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
      if n > 18 then return false end
    end
    return true
  end
  local forms = { ALOLAN_FORM = true, GALARIAN_FORM = true, HISUIAN_FORM = true }
  local seen = {}
  for _, p in ipairs(Heist.PLACES) do
    check(p.rescue and p.rescue.species and forms[p.rescue.form], p.map .. ": a regional form to rescue")
    check(not seen[p.rescue.species], p.map .. ": its own species")
    seen[p.rescue.species] = true
    eq(#p.greetings, #Heist.GRUNT_GREETINGS, p.map .. ": a greeting per grunt kind")
    for i, g in ipairs(p.greetings) do check(fits(g), ("%s greeting %d: 18 glyphs a line"):format(p.map, i)) end
    check(fits(p.execGreeting), p.map .. ": the executive's greeting fits")
    check(fits(Heist.EXEC_WIN_NEXT:format(p.name)), p.map .. ": the hint fits")
    local m = Heist.member(3, 1, 1)
    eq(Heist.greeting(p, m), p.greetings[m.greeting], p.map .. ": a grunt greets with the place's line")
    eq(Heist.greeting(p, Heist.member(3, 1, Heist.SQUAD)), p.execGreeting, p.map .. ": the executive too")
  end
  check(fits(Heist.RESCUE_FOUND) and fits(Heist.RESCUE_BOX), "the rescue's lines fit")
  eq(Heist.rescueLevel({ { level = 40 }, { level = 52 } }), 47, "the rescue: the top level minus 5")
  eq(Heist.rescueLevel({ { level = 7 } }), 5, "at least level 5")
  local mon, restated = { level = 20, dvs = { attack = 3, form = "GALARIAN_FORM" }, maxHp = 50, hp = 10 }, false
  Heist.perfect(mon, function() restated = true end)
  check(mon.dvs.attack == 15 and mon.dvs.hp == 15 and mon.dvs.specialDefense == 15, "perfect DVs")
  check(mon.dvs.abilitySlot == 3 and mon.dvs.form == "GALARIAN_FORM" and restated and mon.hp == 50,
    "the hidden ability, the form kept, stats again, full HP")
  local kindsP = {}
  for _, row in ipairs(Heist.PRIZES) do kindsP[row[1]] = true end
  check(kindsP.ABILITYPATCH and kindsP.GOLD_BOTTLE_CAP and not kindsP.AMULET_COIN,
    "Ability Patch and Gold Bottle Cap in the table")
end

-- The sizes and levels.
eq(Heist.gruntSize(8), 2, "a grunt with 8 badges: 2")
eq(Heist.gruntSize(12), 3, "with 12: 3")
eq(Heist.execSize(8), 4, "the executive with 8: 4")
eq(Heist.execSize(12), 5, "with 12: 5")
eq(Heist.execSize(16), 6, "with 16: 6")
local s, l = Heist.shape({}, 8, 40)
check(s == 2 and l == 38, "a grunt: the party's top minus 2")
s, l = Heist.shape({ executive = true }, 8, 40)
check(s == 4 and l == 40, "the executive: the party's top")

-- The Rocket pool.
local pokemon = {
  RATTATA = { types = { "NORMAL", "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" }, evolutions = { { method = "EVOLVE_LEVEL", level = 20, into = "RATICATE" } } },
  RATICATE = { types = { "NORMAL", "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" } },
  PIDGEY = { types = { "NORMAL", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" } },
  GEODUDE = { types = { "ROCK", "GROUND" }, baseStats = {}, eggGroups = { "EGG_MINERAL" } },
  ZUBAT = { types = { "POISON", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" }, evolutions = { { method = "EVOLVE_LEVEL", level = 22, into = "GOLBAT" } } },
  GOLBAT = { types = { "POISON", "FLYING" }, baseStats = {}, eggGroups = { "EGG_FLYING" } },
  HOUNDOUR = { types = { "DARK", "FIRE" }, baseStats = {}, eggGroups = { "EGG_GROUND" }, evolutions = { { method = "EVOLVE_LEVEL", level = 24, into = "HOUNDOOM" } } },
  HOUNDOOM = { types = { "DARK", "FIRE" }, baseStats = {}, eggGroups = { "EGG_GROUND" } },
}
local enc = { regions = { ROUTE_29 = "johto" }, grass = { ROUTE_29 = { { species = "RATTATA" }, { species = "GEODUDE" }, { species = "PIDGEY" } } } }
eq(table.concat(Generated.pool(enc, pokemon, { johto = true }), ","), "GEODUDE,PIDGEY,RATTATA",
  "no filter: the wild pool")
eq(table.concat(Generated.pool(enc, pokemon, { johto = true }, { types = Heist.TYPES, extra = { "GOLBAT", "HOUNDOOM" } }), ","),
  "HOUNDOUR,ZUBAT", "the Rocket pool: only the Rocket rows' lines by their first stage, nothing from the wild")
-- A species only a regional form evolves into counts from the form's
-- species: no Perrserker at any level.
do
  local pk = {
    MEOWTH = { types = { "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" },
      evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "PERSIAN", form = 1 } },
      forms = { GALARIAN_FORM = { kind = "variant", evolutions = { { method = "EVOLVE_LEVEL", level = 28, into = "PERRSERKER", form = 1 } } } } },
    PERSIAN = { types = { "NORMAL" }, baseStats = {}, eggGroups = { "EGG_GROUND" } },
    PERRSERKER = { types = { "STEEL" }, baseStats = {}, eggGroups = { "EGG_GROUND" } },
  }
  eq(Generated.base(pk, "PERRSERKER"), "MEOWTH", "Perrserker's line starts at Meowth")
  eq(table.concat(Generated.pool({}, pk, { johto = true }, { types = {}, extra = { "PERRSERKER" } }), ","), "MEOWTH",
    "the pool takes Perrserker's line as Meowth")
end
-- A grunt never gets a Tyranitar; the executive may.
do
  local pk = {
    LARVITAR = { types = { "ROCK", "GROUND" }, baseStats = {}, eggGroups = { "EGG_MONSTER" }, evolutions = { { method = "EVOLVE_LEVEL", level = 30, into = "PUPITAR" } } },
    PUPITAR = { types = { "ROCK", "GROUND" }, baseStats = {}, eggGroups = { "EGG_MONSTER" }, evolutions = { { method = "EVOLVE_LEVEL", level = 55, into = "TYRANITAR" } } },
    TYRANITAR = { types = { "ROCK", "DARK" }, baseStats = {}, eggGroups = { "EGG_MONSTER" } },
    ZUBAT = pokemon.ZUBAT, GOLBAT = pokemon.GOLBAT,
  }
  local function has(team, id) for _, m in ipairs(team) do if m.species == id then return true end end return false end
  check(has(Generated.team({ size = 2, level = 60, pool = { "LARVITAR", "ZUBAT" }, pokemon = pk, seed = 1 }),
    "TYRANITAR"),
    "no exclusion: Larvitar at 60 is a Tyranitar")
  local grunt = Generated.team({ size = 2, level = 60, pool = { "LARVITAR", "ZUBAT" }, pokemon = pk, seed = 1,
    exclude = Heist.GRUNT_NEVER })
  check(not has(grunt, "TYRANITAR"), "a grunt at 60: no Tyranitar")
  check(has(Generated.team({ size = 2, level = 40, pool = { "LARVITAR", "ZUBAT" }, pokemon = pk, seed = 1,
    exclude = Heist.GRUNT_NEVER }), "PUPITAR"), "a grunt at 40: a Pupitar is fine")
end
eq(table.concat(Heist.rocketSpecies({ GRUNTM = { trainers = { { party = { { species = "ZUBAT" }, { species = "EKANS" } } } } },
  PROTON = { trainers = { { party = { { species = "GOLBAT" } } } } }, FALKNER = { trainers = { { party = { { species = "PIDGEY" } } } } } }), ","),
  "EKANS,GOLBAT,ZUBAT", "the ROM's Rocket species")

-- The record starts again with a new period.
local save = {}
local rec = Heist.record(save, 5)
rec.beaten[1] = true
rec.done = true
eq(Heist.record(save, 5).beaten[1], true, "the same period keeps the beaten")
local fresh = Heist.record(save, 6)
check(next(fresh.beaten) == nil and fresh.done == false and fresh.period == 6, "a new period starts again")
eq(Heist.gruntsLeft({ beaten = { [1] = true, [3] = true } }), 1, "one grunt left")

-- DailyObjects takes a list.
do
  local def = { objects = { { x = 1, y = 1 } } }
  local world = { maps = { M = def } }
  DailyObjects.providers = {}
  DailyObjects.placed = {}
  DailyObjects.register("one", function() return { x = 5, y = 5, cartDaily = "one" } end)
  DailyObjects.register("list", function() return { { x = 6, y = 6 }, { x = 8, y = 6 } } end)
  eq(DailyObjects.sync(world, "M"), 3, "one object and a list of two")
  eq(#def.objects, 4, "on the map")
  eq(def.objects[4].index, 4, "indexed in order")
  DailyObjects.providers = {}
  eq(DailyObjects.sync(world, "M"), 0, "taken out again")
  eq(#def.objects, 1, "the map's own object stays")
end

-- The chain (docs/dev/heist-chain-plan.md, PRs 3 and 4): every place
-- chained (no free cells left), each post seeing, on the place's own map,
-- with people where they live.
do
  local want = { UNDERGROUND_PATH_SWITCH_ROOM_ENTRANCES = 0, TEAM_ROCKET_BASE_B1F = 0, POWER_PLANT = 7, CELADON_GAME_CORNER = 8,
    SLOWPOKE_WELL_B1F = 0, UNION_CAVE_1F = 0, MOUNT_MOON_1F = 0 }
  for _, p in ipairs(Heist.PLACES) do
    check(p.posts ~= nil and #p.posts == Heist.SQUAD and p.cells == nil, p.map .. ": four posts, no free cells")
    if want[p.map] then
      for i, post in ipairs(Heist.posts(p)) do
        check(post.map == p.map and post.sight > 0 and Heist.FACING[post.facing], ("%s post %d sees"):format(p.map, i))
      end
      eq(#(p.people or {}), want[p.map], p.map .. ": its people")
      check(want[p.map] == 0 or #(p.thanks or {}) == 1, p.map .. ": one thanks")
    end
  end
end

-- The chain (docs/dev/heist-chain-plan.md, PR 1): the tower's posts.
do
  local tower
  for _, p in ipairs(Heist.PLACES) do if p.map == "RADIO_TOWER_1F" then tower = p end end
  local posts = Heist.posts(tower)
  eq(#posts, Heist.SQUAD, "the tower: one post per squad member")
  eq(#Heist.maps(tower), 5, "the tower spans its five floors")
  check(Heist.onPlace(tower, "RADIO_TOWER_5F") and not Heist.onPlace(tower, "GOLDENROD_CITY"), "onPlace")
  for slot, post in ipairs(posts) do
    check(Heist.onPlace(tower, post.map), ("post %d on one of the tower's maps"):format(slot))
    check(post.sight > 0 and Heist.FACING[post.facing], ("post %d sees along its facing"):format(slot))
  end
  eq(posts[Heist.SQUAD].map, "RADIO_TOWER_5F", "the executive on 5F")
  local sc = Heist.sightCells(posts[1])
  check(#sc == 4 and sc[1][1] == 15 and sc[1][2] == 2 and sc[4][2] == 5, "grunt 1 sees four cells down")
  sc = Heist.sightCells(posts[4])
  check(#sc == 3 and sc[1][2] == 5 and sc[3][2] == 3, "the executive sees three cells up")
  local well = Heist.PLACES[1]
  eq(Heist.maps(well)[1], well.map, "a place of one map")

  -- The objects: trainers that see; the executive a guard while grunts stand;
  -- a post on the arrival cell waits; the beaten are gone.
  local save2 = { player = { id = 1 } }
  local rec2 = { period = 1, beaten = {}, done = false }
  local h = { period = 1, place = tower, map = tower.map, trainerId = 1, rec = rec2, daysLeft = 3 }
  local today = Heist.today
  Heist.today = function() return h end
  local classes = { GRUNTM = { index = 0x43 }, GRUNTF = { index = 0x44 } }
  for _, e in ipairs(Heist.EXECUTIVES) do classes[e.class] = { index = 0x50 } end
  local world = { game = { save = save2, data = { trainers = { classes = classes },
    audio = { songs = { [Heist.SONG] = true } } } } }
  local list = Heist.objects(world, "RADIO_TOWER_1F")
  eq(#list, 1, "1F: one grunt")
  local o = list[1]
  check(o.x == 15 and o.y == 1 and o.type == "OBJECTTYPE_GENERICTRAINER" and o.sight == 4,
    "grunt 1: a trainer that sees 4")
  check(o.trainer and o.trainer.class == classes[Heist.member(1, 1, 1).class].index
    and o.trainer.member == Heist.MEMBER .. 1, "grunt 1's trainer record")
  eq(o.cartHeistSlot, 1, "the slot on the object")
  eq(#(Heist.objects(world, "RADIO_TOWER_1F", 15, 1)), 0, "the player on the post's cell: it waits")
  eq(#(Heist.objects(world, "RADIO_TOWER_4F")), 0, "4F: no Rocket")
  local ex = Heist.objects(world, "RADIO_TOWER_5F")[1]
  check(ex and ex.type == "OBJECTTYPE_SCRIPT" and ex.sight == 0, "the executive a guard while grunts stand")
  -- Standing on the map when the last grunt falls: he starts seeing there.
  world.npcs = { { def = ex } }
  rec2.beaten = { true, true }
  Heist.armExecutive(world, h)
  check(ex.sight == 0 and not ex.trainer, "two grunts beaten: still a guard")
  rec2.beaten = { true, true, true }
  Heist.armExecutive(world, h)
  check(ex.type == "OBJECTTYPE_GENERICTRAINER" and ex.sight == 3 and ex.trainer,
    "the last grunt beaten: he sees at once")
  world.npcs = nil
  ex = Heist.objects(world, "RADIO_TOWER_5F")[1]
  check(ex and ex.type == "OBJECTTYPE_GENERICTRAINER" and ex.sight == 3 and ex.movement ~= nil, "then he sees")
  eq(#(Heist.objects(world, "RADIO_TOWER_1F")), 0, "a beaten grunt is gone")
  eq(Heist.objects(world, "GOLDENROD_CITY"), nil, "nothing elsewhere")

  -- The tower's people (PR 2): the frightened line while the squad is
  -- there, the thanks after; the beaten grunts change nothing.
  eq(#tower.people, 18, "the tower's 18 people")
  local key, text = Heist.personLine(world, "RADIO_TOWER_1F", { x = 8, y = 6 })
  check(key == Heist.personKey(tower, "people", 2) and text:find("Lucky Number", 1, true),
    "the Lucky Number man's line")
  eq(Heist.personLine(world, "RADIO_TOWER_1F", { x = 8, y = 6, trainer = {} }), nil, "a trainer keeps its script")
  eq(Heist.personLine(world, "RADIO_TOWER_2F", { x = 8, y = 6 }), nil, "only the person's own cell and floor")
  -- An A press on a walker mid-step gets the frightened line too: the
  -- Power Plant's (7,2) paces, and used to answer with his own script.
  local plant
  for _, pl in ipairs(Heist.PLACES) do if pl.map == "POWER_PLANT" then plant = pl end end
  h.place, h.map = plant, plant.map
  world.map = { id = "POWER_PLANT" }
  local walker = { moving = true, cellX = 8, cellY = 2, def = { x = 7, y = 2 } }
  local wkey = Heist.talkLine(world, walker)
  local wi
  for i, p in ipairs(plant.people) do if p.x == 7 and p.y == 2 then wi = i end end
  eq(wkey, Heist.personKey(plant, "people", wi), "the Power Plant walker, mid-step: the frightened line")
  walker.moving = false
  eq(Heist.talkLine(world, walker), wkey, "standing still: the same line")
  local trainer = { moving = true, def = { x = 7, y = 2, trainer = {} } }
  eq(Heist.talkLine(world, trainer), nil, "a walking trainer keeps its script")
  eq(Heist.talkLine(world, nil), nil, "nobody there")
  h.place, h.map, world.map = tower, tower.map, nil
  rec2.done = true
  eq(Heist.personLine(world, "RADIO_TOWER_1F", { x = 8, y = 6 }), nil, "after: the Lucky Number back")
  key = Heist.personLine(world, "RADIO_TOWER_5F", { x = 3, y = 6 })
  eq(key, Heist.personKey(tower, "thanks", 2), "after: the Director thanks you")
  rec2.done = false
  local lists = {}
  for _, pl in ipairs(Heist.PLACES) do
    lists[#lists + 1] = pl.people or {}
    lists[#lists + 1] = pl.thanks or {}
  end
  for _, list2 in ipairs(lists) do
    for _, p in ipairs(list2) do
      local ok = true
      for line in p.text:gmatch("[^\n\v]+") do
        local n = 0
        for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
        if n > 18 then ok = false end
      end
      check(ok, ("%s (%d,%d): 18 glyphs a line"):format(p.map, p.x, p.y))
    end
  end

  -- The music: Team Rocket's on the tower's floors while they hold it.
  eq(Heist.song(world, "RADIO_TOWER_3F"), Heist.SONG, "Rocket music on 3F")
  eq(Heist.song(world, "GOLDENROD_CITY"), nil, "not outside")
  rec2.done = true
  eq(Heist.song(world, "RADIO_TOWER_3F"), nil, "the tower's own song once driven out")
  rec2.done = false
  world.game.data.audio.songs = {}
  eq(Heist.song(world, "RADIO_TOWER_3F"), nil, "no such song: the map's own")
  Heist.today = today

  -- The scripts: seen runs the "!" and the walk first; talked to, the scene.
  local seen, talk = Heist.trainerScript(2, true), Heist.trainerScript(2, false)
  check(seen[2].op == "showemote" and seen[3].op == "trainerapproach", "seen: the ! and the walk")
  check(talk[1].op == "opentext" and talk[2].op == Heist.OP and talk[2].slot == 2, "talked to: the scene")
  eq(seen[#seen].op, "end", "the script ends")
end

-- With a cache: the posts and the cells they see on their maps.
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if cache then
  local okM, mapsData = pcall(dofile, cache .. "/data/generated/maps.lua")
  local all_maps = okM and (mapsData.maps or mapsData) or {}
  for _, p in ipairs(Heist.PLACES) do
    local def = all_maps[p.map]
    check(def ~= nil, p.map .. " exists")
    for i, post in ipairs(def and p.posts or {}) do
      local pd = all_maps[post.map]
      local cells = { { post.x, post.y } }
      for _, c in ipairs(Heist.sightCells(post)) do cells[#cells + 1] = c end
      for _, c in ipairs(cells) do
        check(pd and c[1] >= 0 and c[2] >= 0 and c[1] < (pd.width or 0) * 2 and c[2] < (pd.height or 0) * 2,
          ("%s post %d on its map"):format(p.map, i))
      end
    end
  end
else
  print("(no cache: the posts' map checks skipped)")
end

-- The way out: back on the map a beaten Rocket says a parting line and
-- warps out (DailyObjects.teleportOut); the executive after the prize, and
-- the stolen Pokemon is found once the squad is gone.
do
  local function fits(text)
    for line in text:gmatch("[^\n\v]+") do
      local n = 0
      for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
      if n > 18 then return false end
    end
    return true
  end
  local seenLine = {}
  for slot = 1, Heist.SQUAD - 1 do
    local line = Heist.leaving(Heist.member(3, 1, slot), slot)
    check(fits(line), ("grunt %d's parting line fits"):format(slot))
    check(not seenLine[line], ("grunt %d: its own parting line"):format(slot))
    seenLine[line] = true
  end
  eq(Heist.leaving(Heist.member(3, 1, Heist.SQUAD), Heist.SQUAD), Heist.EXEC_LEAVES, "the executive's line")
  check(fits(Heist.EXEC_LEAVES), "the executive's line fits")

  local active, party = Heist.active, Heist.party
  local place = { map = "M", rescue = { species = "MEOWTH", form = "GALARIAN_FORM" } }
  local function play(slot)
    local rec3 = { period = 3, beaten = {}, done = false }
    if slot == Heist.SQUAD then for i = 1, Heist.SQUAD - 1 do rec3.beaten[i] = true end end
    Heist.active = function() return true, { period = 3, trainerId = 1, place = place, rec = rec3 } end
    Heist.party = function() return { { species = "ZUBAT", level = 20 } }, { index = 1, name = "GRUNT" } end
    local log = {}
    local vm = { showRaw = function(_, text) log[#log + 1] = "say:" .. text end, lastTalked = 2 }
    local world = { sfxIdNamed = function(_, _, d) return d end }
    local save3 = { party = { { level = 30 } }, player = { name = "GOLD" } }
    local result = Heist.scene(vm, function(op, row)
      log[#log + 1] = op .. (row.movement and (":" .. row.movement) or "")
    end, { save = save3, world = world, data = {}, itemId = function(id) return id end,
      rescue = function() return { species = "MEOWTH" }, "party" end, monName = function() return "MEOWTH" end }, slot)
    Heist.active, Heist.party = active, party
    return result, log, rec3
  end
  local function index(log, entry)
    for i, e in ipairs(log) do if e == entry then return i end end
    return nil
  end
  local result, log, rec4 = play(2)
  eq(result, "beaten", "a grunt beaten")
  check(rec4.beaten[2], "the grunt's post is empty from now on")
  local said, warp, gone = index(log, "say:" .. Heist.leaving(nil, 2)), index(log, "applymovementlasttalked:" .. DailyObjects.TELEPORT_OUT), index(log, "disappear")
  check(said and warp and gone and index(log, "reloadmapafterbattle") < said and said < warp and warp < gone,
    "a grunt: the battle, the parting line, the warp out, gone")
  check(index(log, "playsound"), "the warp's sound")
  result, log, rec4 = play(Heist.SQUAD)
  eq(result, "won", "the executive beaten")
  check(rec4.done and rec4.rescued == "MEOWTH", "the squad is gone, the Pokemon found")
  local bp, leave = index(log, "say:" .. Heist.EXEC_BP), index(log, "say:" .. Heist.EXEC_LEAVES)
  gone = index(log, "disappear")
  local found = index(log, "say:" .. Heist.RESCUE_FOUND)
  check(bp and leave and gone and found and bp < leave and leave < gone and gone < found,
    "the executive: the prize, the parting line, the warp out, then the stolen Pokemon")
end

-- At midnight a squad does not leave while the player is in its place; it
-- goes once the player goes out.  One more period at most.
check(Heist.carried({ period = 24, beaten = { [1] = true }, done = false }, 25), "the period before: may be carried")
check(not Heist.carried({ period = 24, beaten = {}, done = true }, 25), "driven out: not carried")
check(not Heist.carried({ period = 23, beaten = {}, done = false }, 25), "one more period at most")
check(not Heist.carried({ period = 25, beaten = {}, done = false }, 25), "the same period is no carry")
do
  local world = { events = { get = function(_, n) return n == Heist.EVENT_CLEARED_RADIO_TOWER end }, map = { id = "NOWHERE" } }
  local sv = { player = { id = 14344 } }
  local h1 = Heist.today(sv, world, 74)
  h1.rec.beaten[1], h1.rec.beaten[2] = true, true
  world.map.id = Heist.maps(h1.place)[#Heist.maps(h1.place)]
  local h2 = Heist.today(sv, world, 75)
  check(h2 and h2.carried and h2.period == h1.period and h2.map == h1.map and h2.rec.beaten[2],
    "in the place past midnight: the same squad, the grunts still beaten")
  check(Heist.today(sv, world, 77).carried, "still there while the player stays")
  world.map.id = "NOWHERE"
  local h3 = Heist.today(sv, world, 77)
  check(not h3.carried and h3.period == Heist.period(77) and next(h3.rec.beaten) == nil,
    "the player goes out: the squad is gone, the next heist in full")
  world.map.id = Heist.maps(h1.place)[1]
  check(not Heist.today(sv, world, 77).carried, "and it does not come back")
  local sv2 = { player = { id = 14344 } }
  world.map.id = "NOWHERE"
  local g1 = Heist.today(sv2, world, 74)
  g1.rec.beaten[1] = true
  check(not Heist.today(sv2, world, 75).carried, "out of the place at midnight: gone")
end

print(("heist: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
