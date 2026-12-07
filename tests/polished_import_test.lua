-- Polished Crystal import, checked on a real cache (phase 1, PR 7).
-- Needs a cache the player's ROM produced, so it skips without one; the
-- ROM-free tests (polished_*_test.lua) cover the stages' logic.
--
--   POKEPORT_IMPORT_ONLY=1 POKEPORT_VERSION=polishedcrystal \
--     POKEPORT_IMPORT_ROM=<rom> love .
--   luajit tests/polished_import_test.lua
--
-- The cache is looked up in POKEPORT_POLISHED_CACHE, or in LOVE's save
-- directory for POKEPORT_IDENTITY (default pokemon-love2d).  What it checks
-- are counts and a few spot values (names, numbers), never the game's text:
-- nothing from the ROM is committed.
package.path = "./?.lua;./?/init.lua;" .. package.path

local CacheFormat = require("src.polished.CacheFormat")

local SHA1 = "6930b48af5844d373e3c9130f26d6dd1084cf4ed"

local function cacheDir()
  local explicit = os.getenv("POKEPORT_POLISHED_CACHE")
  if explicit and explicit ~= "" then return explicit end
  local identity = os.getenv("POKEPORT_IDENTITY")
  if not identity or identity == "" then identity = "pokemon-love2d" end
  local appdata = os.getenv("APPDATA")
  if appdata and appdata ~= "" then
    return appdata .. "/LOVE/" .. identity .. "/polishedcrystal"
  end
  local home = os.getenv("XDG_DATA_HOME")
  if home and home ~= "" then return home .. "/love/" .. identity .. "/polishedcrystal" end
  return (os.getenv("HOME") or ".") .. "/.local/share/love/" .. identity .. "/polishedcrystal"
end

local dir = cacheDir()
local marker = io.open(dir .. "/rom-cache.complete", "r")
if not marker then
  -- `return`, not os.exit: tests/run_tests.lua dofile's this suite.
  print("polished_import_test: skipped (no Polished cache at " .. dir .. ")")
  return
end
local markerText = marker:read("*a")
marker:close()

local S = require("tests.harness").suite("polished import (ROM cache)")
local check, eq = S.check, S.eq

local function exists(path)
  local handle = io.open(dir .. "/" .. path, "rb")
  if handle then handle:close() end
  return handle ~= nil
end

local function size(path)
  local handle = io.open(dir .. "/" .. path, "rb")
  if not handle then return nil end
  local bytes = handle:seek("end")
  handle:close()
  return bytes
end

local loaded = {}
local function load(name)
  if not loaded[name] then
    local chunk = assert(loadfile(dir .. "/data/generated/" .. name .. ".lua"))
    loaded[name] = chunk()
  end
  return loaded[name]
end

local function count(map, keep)
  local n = 0
  for key, value in pairs(map or {}) do
    if not keep or keep(key, value) then n = n + 1 end
  end
  return n
end

-- ------- 1. the marker and the files

eq(markerText:gsub("%s+$", ""), CacheFormat.MARKER_FORMAT .. SHA1,
  "the marker names the format and Polished 3.2.3's SHA-1")
for _, path in ipairs(CacheFormat.REQUIRED_FILES) do
  check(exists(path), "required file " .. path)
end

-- ------- 2. counts

local pokemon = load("pokemon")
eq(count(pokemon, function(_, v) return type(v) == "table" and v.baseStats ~= nil end), 290,
  "290 species with base data (the 291 ids minus the hole)")
eq(count(load("maps")), 605, "605 maps")
eq(count(load("moves"), function(_, v) return type(v) == "table" end) > 250, true,
  "more than 250 moves")
eq(count(load("items"), function(_, v) return type(v) == "table" end), 258, "258 items")
eq(count(load("trainers").classes), 147, "147 trainer classes")
eq(count(load("pokedex").entries), 289, "289 species Pokedex entries")
local encounters = load("encounters")
eq(count(encounters.grass), 163, "163 grass maps")
eq(count(encounters.water), 107, "107 water maps")
eq(count(encounters.fishGroups), 15, "15 fish groups")
eq(count(load("landmarks").landmarks), 145, "145 landmarks")
eq(count(load("menu_gfx").graphics), 832, "832 catalogue graphics (phase 5: 43 more under table_width labels)")

-- ------- 3. spot checks

local bulbasaur = pokemon.BULBASAUR.baseStats
eq(table.concat({ bulbasaur.hp, bulbasaur.attack, bulbasaur.defense, bulbasaur.speed,
  bulbasaur.specialAttack, bulbasaur.specialDefense }, "/"), "45/49/49/45/65/65",
  "Bulbasaur's base stats")
eq(load("moves").KARATE_CHOP.category, "PHYSICAL", "Karate Chop is physical")
local newBark = load("maps").NEW_BARK_TOWN
eq(newBark.width .. "x" .. newBark.height, "10x9", "New Bark Town is 10x9 blocks")
eq(load("items").MASTER_BALL.name, "Master Ball", "item names are decoded")

local falkner = load("trainers").classes.FALKNER.trainers[1]
local party = {}
for _, mon in ipairs(falkner.party) do party[#party + 1] = mon.species .. ":" .. mon.level end
eq(table.concat(party, " "), "NATU:10 HOOTHOOT:11 PIDGEOTTO:13", "Falkner's first party")
check(falkner.consistent, "Falkner's party matches its size byte")

-- Huffman text: every text decodes, and almost none falls back to raw bytes
-- (the few left are tables that are not text).  Only counted, not compared.
local texts, raw = 0, 0
for _, value in pairs(load("rom_text")) do
  if type(value) == "string" then
    texts = texts + 1
    if value:find("{BYTE:", 1, true) then raw = raw + 1 end
  end
end
check(texts > 1000, "more than 1000 engine texts (" .. texts .. ")")
check(raw * 100 < texts, "fewer than 1% of engine texts have raw bytes (" .. raw .. ")")

-- ------- 4. PR 7: title, intro, credits, audio, stubs

local title = load("title")
eq(title.layout, "crystal_title", "the title uses Crystal's layout")
eq(title.engine, "polished", "the title says it is Polished's")
check(exists("assets/generated/title/copyright_splash.png"), "the copyright splash exists")

local intro = load("intro")
eq(count(intro.acts), 8, "eight intro tilemap acts")
check(count(intro.fades) > 0, "the intro has fade palettes")

local credits = load("credits")
eq(credits.script[#credits.script].op, "CREDITS_END", "the credits script ends")
eq(#credits.stringOrder, 103, "103 credits strings")
eq(count(credits.strings), 103, "every credits string decodes")
eq(#credits.palettes, 8, "eight credits palette sets")

local audio = load("audio")
eq(#audio.bankOrder, 65, "65 sound banks")
eq(size(audio.programFile), 65 * 0x4000, "programs.bin holds the 65 banks")
eq(count(audio.songs), #audio.musicOrder, "every song has a pointer")
eq(audio.cries.BULBASAUR.cry, "Cry_Bulbasaur", "Bulbasaur's cry header")
eq(audio.mapSongs.NEW_BARK_TOWN, "Music_NewBarkTown", "New Bark Town's song")

eq(load("field").engine, "polished", "field.lua is the Polished stub")

-- Phase 5, PR 2: the battle screen's colours.
local ui = load("battle_ui")
eq(ui.typeCount, 19, "19 types")
eq(count(ui.types), 19, "a colour per type")
eq(count(ui.status), 8, "eight status colours")
eq(count(ui.categories), 3, "three categories")
local green = ui.hpBar.green[2]
check(green[2] > green[1] and green[2] > green[3], "the HP bar's green fill is green")
local ok = ui.status.OK
check(ok[1] > 240 and ok[2] > 240 and ok[3] > 240, "the OK status colour is white")
check(load("menu_gfx").graphics.TypeIconGFX ~= nil and load("menu_gfx").graphics.CategoryIconGFX ~= nil,
  "the type and category icons are in the catalogue")

-- Phase 5, PR 3: the summary screen's data.
local sum = load("summary_ui")
eq(sum.abilities.STURDY, "Cannot be knocked\nout with one hit.", "Sturdy's description")
eq(sum.itemIcons.LEFTOVERS, "LeftoversIcon", "Leftovers' icon label")
eq(sum.itemIcons.POKE_BALL, "PokeBallIcon", "the Poke Ball's icon label")
check(load("menu_gfx").graphics[sum.itemIcons.LEFTOVERS] ~= nil, "the Leftovers icon is in the catalogue")
local poke = sum.itemColors.POKE_BALL
check(poke and poke[2][1] > 200 and poke[2][2] < 120, "the Poke Ball's second colour is red")
-- PR 4: the characteristics, the egg page's lines and the egg pic.
eq(sum.characteristics[0], "Loves to\neat", "the first characteristic (HP, 0)")
eq(sum.characteristics[29], "Quick to\nflee", "the last (Speed, 4)")
eq(sum.eggStatus[1]:sub(1, 11), "It's making", "the first hatch line")
eq(#sum.eggStatus, 4, "four hatch lines")
check(sum.eggPic and exists(sum.eggPic), "the egg pic is on disk")

-- Phase 12, PR 6a: Bill's PC's themes and colours.
local pc = load("pc_ui")
eq(#pc.themes, 33, "33 box themes")
eq(pc.themes[1].name, "Standard", "the first theme's name")
eq(pc.themes[27].name, "Grass", "theme 27 is Grass")
eq(#pc.defaultThemes, 20, "a default theme per box")
eq(pc.defaultThemes[1], 27, "box 1 is Grass")
eq(#pc.cursorModes, 6, "two cursor colours per mode")
check(load("menu_gfx").graphics.BillsPC_TileGFX ~= nil, "the PC's tiles are in the catalogue")

-- Phase 7, PR 1b: the received item's icon, the hidden grottoes, Smeargle's paints.
eq(sum.keyItemIcons.BICYCLE, "BicycleIcon", "the Bicycle's key item icon")
check(sum.keyItemColors.BICYCLE and #sum.keyItemColors.BICYCLE == 2, "the Bicycle's two colours")
eq(sum.tmIcon, "TMHMIcon", "the TM icon label")
check(sum.tmColors.FIRE and #sum.tmColors.FIRE == 2, "the Fire type's TM colours")
check(sum.smearglePaint and #sum.smearglePaint.normal == 16 and #sum.smearglePaint.shiny == 16,
  "Smeargle's 16 paints, normal and shiny")
eq(sum.overworldIconPals.EKANS and sum.overworldIconPals.EKANS[1], 4, "Ekans walks the map in PAL_OW_PURPLE")
local grottoes = encounters.hiddenGrottoes
eq(grottoes and #grottoes.grottoes, 22, "22 hidden grottoes")
local r32 = grottoes and grottoes.grottoes[1]
eq(r32 and r32.id, "HIDDENGROTTO_ROUTE_32", "the first grotto is Route 32's")
eq(r32 and r32.item, "EVERSTONE", "Route 32's rare item")
eq(r32 and r32.level, 5, "Route 32's level")
eq(r32 and r32.mons[1].species, "MAREEP", "Route 32's first Pokemon")
eq(grottoes and grottoes.mons.total, 40, "the Pokemon table's weights")
-- Phase 7, PR 2: the contest's rivals and flags, and the two-buffer texts.
local rivals = encounters.bugContestants
eq(rivals and #rivals, 10, "ten contest rivals")
eq(rivals and rivals[2].class, "BUG_CATCHER", "Ed is a Bug Catcher")
eq(rivals and rivals[2].mons[1].species, "YANMA", "Ed's best catch is a Yanma")
eq(rivals and rivals[2].mons[1].score, 286, "scored 286")
eq(rivals and rivals[9].class, "SCHOOLBOY", "slot 9 is a Schoolboy (Johnny)")
eq(#(load("constants").bugContestFlags or {}), 10, "the ten rival flags")
eq(load("constants").bugContestFlags[1], 1774, "EVENT_BUG_CATCHING_CONTESTANT_1A")
local twoBuffers = 0
for _, v in pairs(load("text_buffers")) do if type(v) == "table" then twoBuffers = twoBuffers + 1 end end
check(twoBuffers >= 15, "the texts that read two string buffers (" .. twoBuffers .. ")")

-- Every catalogue image the cache names is on disk.
local missing = 0
for _, record in pairs(load("menu_gfx").graphics) do
  if not exists(record.image) then missing = missing + 1 end
end
eq(missing, 0, "every catalogue image is on disk")

S.finish()
