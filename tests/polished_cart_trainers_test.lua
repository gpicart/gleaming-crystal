-- The cart's trainers (cart/runtime/Trainers.lua): Polished's classes in
-- the engine's record shape, and map trainer objects in the struct the
-- engine reads.  Stand-in data only; the counts on a real cache are in the
-- boot log and cart/tests/drivers/cherrygrove.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Trainers = require("cart.runtime.Trainers")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ display name

eq(Trainers.displayName("<PK><MN> Trainer"), "PKMN Trainer", "the PK MN codes become PKMN")
eq(Trainers.displayName("Youngster"), "Youngster", "a plain name is kept")
eq(Trainers.displayName(nil), "", "no name is empty")

-- ------------------------------------------------------------------ record

local knownSpecies = { RATTATA = true, PIDGEY = true, CYNDAQUIL = true }
local knownMoves = { TACKLE = true, EMBER = true }
local env = {
  known = function(kind, id)
    if kind == "pokemon" then return knownSpecies[id] == true end
    return knownMoves[id] == true
  end,
  baseLevels = { [0] = 5, [1] = 10 },
  itemId = function(id) return id == "ORAN_BERRY" and "BERRY" or id end,
  asset = function(path) return "cache/" .. path end,
}
local class = {
  index = 32, name = "Youngster", baseMoney = 4, attributes = { "AGGRESSIVE" },
  items = { "POTION", "ORAN_BERRY" }, encounterMusic = "Music_YoungsterEncounter",
  pic = "gfx/trainers/youngster.png",
  trainers = {
    [1] = { id = "JOEY1", name = "Joey", party = {
      { level = 4, species = "RATTATA" },
      { level = 180, species = "PIDGEY" },
      { level = 6, species = "MISSINGMON" },
    } },
    [2] = { id = "MIKEY", name = "Mikey", party = {
      { level = 9, species = "CYNDAQUIL", moves = { "TACKLE", "EMBER", "FUTURE_MOVE" }, item = "ORAN_BERRY" },
    } },
  },
}
local record, relative, counts = Trainers.record("YOUNGSTER", class, env)
eq(record.index, 32, "Polished's own class index")
eq(record.name, "Youngster", "the class name")
eq(record.items[2], "BERRY", "the class items are engine ids")
eq(record.pic, "cache/gfx/trainers/youngster.png", "the pic is rebased on the cache")
eq(record.encounterMusic, "Music_YoungsterEncounter", "a named song is kept")
local joey = record.trainers[1]
eq(joey.index, 1, "a trainer keeps its member number")
eq(joey.id, "JOEY1", "and its id")
eq(#joey.party, 2, "a species the engine lacks is dropped")
eq(joey.trainerType, "TRAINERTYPE_NORMAL", "no moves, no item: normal")
eq(joey.party[2].level, 7, "a badge-relative level is the level at no badges (5 + 180 - 178)")
eq(#relative, 1, "one relative row")
eq(relative[1].byte, 180, "with its byte")
check(relative[1].row == joey.party[2], "the relative row is the party row")
local mikey = record.trainers[2]
eq(mikey.trainerType, "TRAINERTYPE_ITEM_MOVES", "moves and an item")
eq(#mikey.party[1].moves, 2, "a move the engine lacks is dropped")
eq(mikey.party[1].item, "BERRY", "a held item is the engine id")
eq(counts.trainers, 2, "two trainers")
eq(counts.mons, 3, "three mons")
eq(counts.dropped, 1, "one dropped")
eq(counts.relative, 1, "one relative")

local quiet = Trainers.record("X", { index = 1, name = "X", encounterMusic = 12, trainers = {} }, env)
eq(quiet.encounterMusic, nil, "an unnamed song is no song")
eq(Trainers.record("X", { index = 1, encounterMusic = "Music_Nothing" }, env).encounterMusic, nil,
  "Music_Nothing is no song")

-- --------------------------------------------------------------- normalize

local scripts = {}
local def = { objects = {
  { index = 2, trainer = { class = 32, id = 1, eventFlag = "EVENT_BEAT_YOUNGSTER_JOEY",
    seenText = "a", winText = "b", afterScript = "2e:7000" } },
  { index = 3, trainer = { class = 32, id = 2, eventFlag = "EVENT_BEAT_YOUNGSTER_MIKEY",
    seenText = "c", winText = "d", afterText = "2e:7100" } },
  { index = 4 },
} }
eq(Trainers.normalize("ROUTE_30", def, scripts), 2, "two trainer objects")
local t1, t2 = def.objects[1].trainer, def.objects[2].trainer
eq(t1.member, 1, "member is the trainer id")
eq(t1.event, "EVENT_BEAT_YOUNGSTER_JOEY", "event is the flag")
eq(t1.scriptKey, "2e:7000", "the after-battle script")
eq(t2.scriptKey, "cart:trainer:ROUTE_30:3", "a generic trainer gets its own script")
eq(scripts[t2.scriptKey][1].op, "endifjustbattled", "silent straight after the battle")
local said = scripts[t2.scriptKey][2]
eq(said.op .. ":" .. said.text, "jumptext:2e:7100", "then says the line when talked to")
eq(Trainers.normalize("ROUTE_30", def, scripts), 0, "a second pass changes nothing")

print(("polished cart trainers: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
