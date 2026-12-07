-- The decorations with Polished's whole table (phase 25, PR 1):
-- cart/runtime/Decorations.lua.  ROM-free rows first; then, with a cache,
-- the ROM's 63 rows, their names, the categories, Mom's lists and the
-- translation of Crystal's rows.
--   luajit tests/polished_cart_decorations_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart decorations")
local check, eq = S.check, S.eq

local Decorations = require("cart.runtime.Decorations")
local Engine = require("src.core.gen2.Decorations")
local K = Decorations.KIND

local NAMES = { [0] = "Cancel", "Put it away", "Magna Plant", "Tropic Plant", "Jumbo Plant", "Town Map",
  "Diploma", "Super NES", "Nintendo 64", "GameCube", "Wii", "Gold Trophy", "Silver Trophy",
  "Surf Pikachu Doll", " Bed", " Carpet", " Poster", " Doll", "Big ", "Feathery", "Pikachu",
  "Pink", "PolkaDot", "Red", "Blue", "Yellow", "Green" }
local SPECIES = { [25] = { "PIKACHU", "Pikachu" }, [143] = { "SNORLAX", "Snorlax" }, [60] = { "POLIWAG", "Poliwag" } }
local function speciesName(i) return SPECIES[i] and SPECIES[i][2] end
local function speciesKey(i) return SPECIES[i] and SPECIES[i][1] end

-- ---------------------------------------------------------------- names

eq(Decorations.COMMANDS[1], "SET_UP_BED", "command 1 sets up a bed")
eq(Decorations.COMMANDS[14], "PUT_AWAY_DOLL", "fourteen commands")
eq(Decorations.label({ type = K.BED, name = 19 }, NAMES), "Feathery Bed", "a bed: colour + \" Bed\"")
eq(Decorations.label({ type = K.CARPET, name = 23 }, NAMES), "Red Carpet", "a carpet")
eq(Decorations.label({ type = K.PLANT, name = 6 }, NAMES), "Diploma", "a plain row: its own name")
eq(Decorations.label({ type = K.POSTER, name = 25 }, NAMES, speciesName), "Pikachu Poster", "a poster: the species")
eq(Decorations.label({ type = K.DOLL, name = 60 }, NAMES, speciesName), "Poliwag Doll", "a doll")
eq(Decorations.label({ type = K.BIGDOLL, name = 143 }, NAMES, speciesName), "Big Snorlax", "a big doll")
local _, base = Decorations.label({ type = K.BIGDOLL, name = 143 }, NAMES, speciesName)
eq(base, "Snorlax", "the base is the species")

-- ---------------------------------------------------------------- rows

local rows = {
  [0] = { type = 1, name = 0, command = 0, flag = 0, sprite = 0 },
  { type = 1, name = 1, command = 2, flag = 0, sprite = 0 },
  { type = 2, name = 19, command = 1, flag = 549, sprite = 131 },
  { type = 1, name = 1, command = 8, flag = 0, sprite = 0 },
  { type = 1, name = 6, command = 7, flag = 564, sprite = 156 },
  { type = 4, name = 25, command = 7, flag = 561, sprite = 109 },
  { type = 1, name = 1, command = 14, flag = 0, sprite = 0 },
  { type = 5, name = 60, command = 13, flag = 580, sprite = 240 },
  { type = 1, name = 1, command = 12, flag = 0, sprite = 0 },
  { type = 6, name = 143, command = 11, flag = 602, sprite = 172 },
  { type = 1, name = 7, command = 9, flag = 565, sprite = 183 },
}
local recs, notes = Decorations.records(rows, NAMES, speciesName, speciesKey)
eq(recs[0].action, nil, "row 0 has no action")
eq(recs[2].action, "SET_UP_BED", "the command as the engine's action")
eq(recs[2].name, "Feathery Bed", "the registry's name is the ROM's")
eq(recs[2].flag, 549, "the flag")
eq(recs[2].sprite, 131, "the block")
eq(notes[7].species, "POLIWAG", "a doll knows its species")
eq(notes[2].species, nil, "a bed does not")

local cats = Decorations.categories(rows)
eq(#cats, 7, "seven categories")
eq(cats[1].label, "Bed", "Polished's labels")
eq(cats[1].id, 1, "the bed category's own row is its PUT IT AWAY row")
eq(table.concat(cats[1].members, ","), "2", "its members")
eq(cats[4].id, 3, "posters")
eq(table.concat(cats[4].members, ","), "4,5", "the diploma and the Pikachu poster")
eq(cats[6].label, "Ornament", "ornaments before big dolls, as the menu lists them")
eq(cats[6].id, 6, "the ornament header")
eq(table.concat(cats[6].members, ","), "7", "the doll")
eq(cats[7].label, "Big Doll", "big dolls last")
eq(table.concat(cats[7].members, ","), "9", "the big doll")
eq(#cats[3].members, 0, "a kind with no rows is empty")

-- ---------------------------------------------------------------- Crystal's rows

local C = Engine.ATTRIBUTES
-- v0.4.7: Crystal's rows name labels of the ROM's text; Crystal's names for
-- the ones these checks read (DecorationNames in Crystal's order).
Decorations.state.text = {}
for i, n in ipairs({ "CANCEL", "PUT IT AWAY", "MAGNAPLANT", "TROPICPLANT", "JUMBOPLANT", "TOWN MAP",
    "NES", "SUPER NES", "NINTENDO 64", "VIRTUAL BOY", "GOLD TROPHY", "SILVER TROPHY",
    "SURF PIKACHU DOLL", " BED", " CARPET", " POSTER", " DOLL", "BIG ", "FEATHERY", "PIKACHU",
    "PINK", "POLKADOT", "RED", "BLUE", "YELLOW", "GREEN" }) do
  Decorations.state.text["DecorationNames#" .. i] = n
end
eq(Decorations.translate(C[2], recs, notes), 2, "Crystal's feathery bed is Polished's")
eq(Decorations.translate(C[17], recs, notes), 5, "Crystal's Pikachu poster (17) is Polished's 5 here")
eq(Decorations.translate(C[26], recs, notes), 9, "Crystal's big Snorlax")
eq(Decorations.translate(C[37], recs, notes), 7, "Crystal's Poliwag doll")
eq(Decorations.translate(C[22], recs, notes), 10, "the Super NES by name")
eq(Decorations.translate(C[21], recs, notes), nil, "the NES has no counterpart")
eq(Decorations.translate(C[0], recs, notes), nil, "nor CANCEL")

local save = { decorations = { bed = 2, poster = 17, bigDoll = 26, console = 21, leftOrnament = 37 } }
local changes = Decorations.migrate(save, function(id) return C[id] end, recs, notes)
eq(#changes, 4, "four slots past row 16")
eq(save.decorations.bed, 2, "row 2 kept")
eq(save.decorations.poster, 5, "the poster translated")
eq(save.decorations.bigDoll, 9, "the big doll translated")
eq(save.decorations.console, 0, "the NES put away")
eq(save.decorations.leftOrnament, 7, "the doll translated")
eq(#Decorations.migrate(save, function(id) return C[id] end, recs, notes), 0, "once")
local fresh = {}
Decorations.migrate(fresh, function(id) return C[id] end, recs, notes)
check(fresh[Decorations.MIGRATED], "a save with no room is marked too")

local state = { bed = 4, poster = 4, leftOrnament = 9 }
eq(Decorations.sanitize(state, function(id) return recs[id] end), 2,
  "a poster in the bed slot and a big doll on a shelf")
eq(state.bed, 0, "emptied")
eq(state.poster, 4, "the diploma stays a poster")

-- ---------------------------------------------------------------- the room and Mom

local slots, poster = Decorations.roomFlags({
  objects = {
    { sprite = "SPRITE_CONSOLE", eventFlag = 1817 }, { sprite = "SPRITE_DOLL_1", eventFlag = 1818 },
    { sprite = "SPRITE_DOLL_2", eventFlag = 1819 }, { sprite = "SPRITE_BIG_DOLL", eventFlag = 1820 },
    { sprite = "SPRITE_MOM", eventFlag = 5 },
  },
  bgEvents = { { event = "BGEVENT_UP" }, { event = "BGEVENT_IFSET", eventFlag = 599 } },
})
eq(slots.console, 1817, "the console's flag from the map")
eq(slots.bigDoll, 1820, "the big doll's")
eq(slots.rightOrnament, 1819, "the right doll's")
eq(poster, 599, "the poster's")

local flags = { [716] = true }
local ev = { get = function(_, f) return flags[f] end, set = function(_, f, v) flags[f] = v or nil end }
local s = {}
eq(table.concat(Decorations.repair(s, ev), ","), "716", "Koji's flag cleared")
eq(#Decorations.repair(s, ev), 0, "once per save")
flags = { [716] = true, [1153] = true }
eq(#Decorations.repair({}, ev), 0, "kept once Koji is beaten")

local mom = Decorations.momRows({ { trigger = 900, cost = 630, kind = 1, item = 26 },
  { trigger = 10000, cost = 1800, kind = 2, item = 42 } }, function(i) return i == 26 and "SUPER_POTION" or nil end)
eq(mom[1].item, "SUPER_POTION", "an item row names the engine's item")
eq(mom[2].item, 42, "a doll row keeps the decoration's row")
eq(Decorations.momRows({ { kind = 1, item = 999 } }, function() return nil end), nil, "an unknown item: no list")

-- ---------------------------------------------------------------- the ROM's table

local CacheFormat = require("src.polished.CacheFormat")
local dir = os.getenv("POKEPORT_POLISHED_CACHE") or ((os.getenv("HOME") or "")
  .. "/.local/share/love/pokeport-test-caches/mod_cache/gleaming_crystal/polished-v" .. CacheFormat.VERSION)
local okD, deco = pcall(dofile, dir .. "/data/generated/decorations.lua")
local okP, pokemon = pcall(dofile, dir .. "/data/generated/pokemon.lua")
if okD and okP and type(deco) == "table" and type(pokemon) == "table" then
  local byIndex = {}
  for k, def in pairs(pokemon) do if type(def) == "table" and def.index then byIndex[def.index] = { k, def.name } end end
  local r, n = Decorations.records(deco.rows, deco.names,
    function(i) return byIndex[i] and byIndex[i][2] end, function(i) return byIndex[i] and byIndex[i][1] end)
  eq(#r, 62, "the ROM: rows 0 to 62")
  eq(r[17].name, "Diploma", "row 17 is the diploma")
  eq(r[18].name, "Pikachu Poster", "18 the Pikachu poster")
  eq(r[22].name, "Super NES", "the consoles from 22")
  eq(r[25].name, "Wii", "to 25")
  eq(r[27].name, "Big Snorlax", "the big dolls from 27")
  eq(r[33].name, "Surf Pikachu Doll", "the surfing Pikachu")
  eq(r[62].name, "Silver Trophy", "the silver trophy last")
  eq(r[2].flag, 549, "flags from 549")
  local dolls = 0
  for id = 31, 60 do if n[id].species then dolls = dolls + 1 end end
  eq(dolls, 29, "29 species dolls (the surfing Pikachu is a name)")
  local cs = Decorations.categories(deco.rows)
  local count = 0
  for _, c in ipairs(cs) do count = count + #c.members end
  eq(count, 55, "55 decorations in the seven categories (five posters with the diploma)")
  eq(cs[6].id, 30, "the ornaments' own row")
  eq(cs[7].id, 26, "the big dolls'")
  -- Every Crystal row past 16 that Polished has.  Since gen1recomp v0.4.7
  -- the engine names the consoles and trophies by a text label
  -- ("DecorationNames#7"), which the game reads from Crystal's text
  -- (Decorations.apply sets state.text): the test does the same from the
  -- Crystal cache (phase 37, PR 1).
  local crystalDir = os.getenv("POKEPORT_CRYSTAL_CACHE") or ((os.getenv("HOME") or "")
    .. "/.local/share/love/pokeport-test-caches/crystal")
  local okT, crystalText = pcall(dofile, crystalDir .. "/data/generated/rom_text.lua")
  if okT and type(crystalText) == "table" then
    local saved = Decorations.state.text
    Decorations.state.text = crystalText
    local missing = {}
    for id = 17, 52 do
      local a = Engine.ATTRIBUTES[id]
      if a.action and a.action:find("^SET_UP") and not Decorations.translate(a, r, n) then
        missing[#missing + 1] = Decorations.crystalName(a.name)
      end
    end
    Decorations.state.text = saved
    eq(table.concat(missing, ","), "JIGGLYPUFF,NES,VIRTUAL BOY,DIGLETT,STARYU,SHELLDER,GRIMER,WEEDLE,MACHOP,TENTACOOL",
      "Crystal's rows Polished does not have: two consoles and eight dolls")
  else
    print("  (no Crystal cache: Crystal's rows are not translated)")
  end
  eq(#deco.momItems2, 10, "Mom's ladder: ten rows")
  local dollsMom = {}
  for _, row in ipairs(deco.momItems2) do if row.kind == 2 then dollsMom[#dollsMom + 1] = r[row.item].name end end
  eq(table.concat(dollsMom, ","), "Poliwag Doll,Clefairy Doll,Pikachu Doll,Togepi Doll", "Mom's four dolls")
  eq(#deco.momItems1, 5, "and five consolation buys")
else
  print("  (no Polished cache: the ROM's table is not checked)")
end

S.finish()
