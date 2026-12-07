-- Polished's own Pokedex, PR 1 (docs/dev/pokedex-plan.md): the list
-- (cart/runtime/ui/pokedex/DexList.lua), the forms record
-- (cart/runtime/DexForms.lua), the compositor's SCX/SCY events (ui/Gbc.lua),
-- the area index and its map, the mode menu's rules and the search.
-- Without LOVE.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Gbc = require("cart.runtime.ui.Gbc")
local DexList = require("cart.runtime.ui.pokedex.DexList")
local DexForms = require("cart.runtime.DexForms")
local Pokedex = require("cart.runtime.ui.Pokedex")

local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  check(a == b, label .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")")
end

-- ------------------------------------------------------------ DexList

eq(DexList.national(1), 1, "national: id 1")
eq(DexList.national(254), 254, "national: id 254")
eq(DexList.national(257), 255, "national: ids 255 and 256 are skipped")

-- A small dex: A (no forms), B (forms 2, 3), C, D; numbers 1, 2, 4, 9.
local numbers = { A = 1, B = 2, C = 4, D = 9 }
local statuses = {}
local function info()
  return {
    order = function() return { "A", "B", "C", "D" } end,
    number = function(s) return numbers[s] end,
    forms = function(s) return s == "B" and { 2, 3 } or {} end,
    status = function(s, f) return statuses[s .. f] end,
  }
end

statuses = { A1 = "caught", B2 = "seen", B3 = "caught", C1 = "seen" }
local list = DexList.build(info(), DexList.REGIONAL)
eq(list.seen, 3, "seen counts species")
eq(list.owned, 2, "owned counts species")
eq(list.mons[2].form, 3, "a caught form wins over a seen one")
check(list.mons[2].caught, "B's slot is caught")
eq(list.mons[4].species, "C", "C at its number")
check(list.mons[3] == nil, "slot 3 blank")
eq(list.final, 4, "the list ends at the last slot written")
eq(list.rows, 1, "one row")
eq(DexList.blankNumber(list, 3), 3, "a blank slot inside the list keeps its number")
check(DexList.blankNumber(list, 5) == nil, "nothing past the list")

statuses = { B1 = "seen", B2 = "caught", B3 = "caught" }
list = DexList.build(info(), DexList.REGIONAL)
eq(list.mons[2].form, 2, "the first caught form wins")
statuses = { B1 = "caught", B3 = "caught" }
list = DexList.build(info(), DexList.REGIONAL)
eq(list.mons[2].form, 1, "a caught plain form ends the walk")
statuses = { B2 = "seen", B3 = "seen" }
list = DexList.build(info(), DexList.REGIONAL)
eq(list.mons[2].form, 3, "of the seen ones, the last walked shows")
check(not list.mons[2].caught, "seen only")

-- The cursor, on a list of 60 (twelve rows), six rows in view (the
-- restyle's list; the ROM's three with the same rules).
local long = { mons = {}, final = 60, rows = 12 }
local cur = { pos = 0, offset = 0 }
DexList.move(cur, long, 1); eq(cur.pos, 1, "right")
DexList.move(cur, long, -1); DexList.move(cur, long, -1)
eq(cur.pos, 0, "left from the first slot stays (nothing above)")
eq(cur.offset, 0, "no scroll above the top")
cur = { pos = 4, offset = 0 }
DexList.move(cur, long, 1); eq(cur.pos, 0x10, "right from the last column runs into the next row")
cur = { pos = 0x10, offset = 0 }
DexList.move(cur, long, -1); eq(cur.pos, 0x04, "left from the first column goes to the row above's last")
cur = { pos = 0x21, offset = 0 }
DexList.move(cur, long, 16)
check(cur.pos == 0x31 and cur.offset == 0, "down from the third row moves on: six rows in view")
cur = { pos = 0x51, offset = 0 }
DexList.move(cur, long, 16)
check(cur.pos == 0x51 and cur.offset == 1, "down from the sixth row scrolls")
cur = { pos = 0x54, offset = 0 }
DexList.move(cur, long, 1)
check(cur.pos == 0x50 and cur.offset == 1, "right from the last slot in view scrolls onto the next row")
cur = { pos = 0x51, offset = 6 }
DexList.move(cur, long, 16)
check(cur.pos == 0x54 and cur.offset == 6, "down at the bottom parks on the last slot of row 6")
cur = { pos = 0x01, offset = 2 }
DexList.move(cur, long, -16)
check(cur.pos == 0x01 and cur.offset == 1, "up from the first row scrolls back")
eq(DexList.cursorNumber({ pos = 0x12, offset = 2 }), 18, "row 1 col 2 at offset 2 is #18")
eq(DexList.scrollAt({ offset = 0 }, long, 100), 0, "the scroll mark at the top")
eq(DexList.scrollAt({ offset = 6 }, long, 100), 100, "the scroll mark at the bottom")
check(DexList.scrollAt({ offset = 0 }, { rows = 6 }, 100) == nil, "no scroll mark when six rows fit")
eq(DexList.maxOffset(long), 6, "the largest offset")
eq(DexList.maxOffset({ rows = 2 }), 0, "a short list does not scroll")
local on = DexList.cursorOn(long, 57)
check(on.offset == 6 and on.pos == 0x51, "cursorOn #57: as low as the list allows")
on = DexList.cursorOn(long, 7)
check(on.offset == 1 and on.pos == 0x01, "cursorOn #7: its row on top")

-- ------------------------------------------------------------ DexForms

package.loaded["cart.runtime.Forms"] = {
  of = function(mon) return mon.form end,
  numberOf = function(species, name)
    if species == "RATTATA" and name == "ALOLAN_FORM" then return 2 end
  end,
}
local save = { pokedex = { seen = { RATTATA = true, PIDGEY = true }, caught = { RATTATA = true } },
  gleamingDexForms = { RATTATA = { ALOLAN_FORM = true } },
  party = { { species = "PIDGEY" } } }
eq(DexForms.status(save, "PIDGEY", 1), "seen", "no record: the plain form from the engine")
check(DexForms.status(save, "PIDGEY", 2) == nil, "no record: no other form")
check(DexForms.fill(save), "the fill runs")
check(not DexForms.fill(save), "... once")
eq(DexForms.status(save, "RATTATA", 2), "caught", "a gleamingDexForms variant is caught")
eq(DexForms.status(save, "RATTATA", 1), "seen", "the plain form only seen when a variant was the catch")
eq(DexForms.status(save, "PIDGEY", 1), "caught", "the party is caught")
DexForms.mark(save, "PIDGEY", 1, "seen")
eq(DexForms.status(save, "PIDGEY", 1), "caught", "caught is never taken back")
check(DexForms.status(save, "ZUBAT", 1) == nil, "an unseen species is unseen in every form")
save.pokedex.seen.ZUBAT = nil
DexForms.mark(save, "ZUBAT", 1, "seen")
check(DexForms.status(save, "ZUBAT", 1) == nil, "the engine's flags are the floor")
DexForms.markMon(save, { species = "RATTATA", isEgg = true }, "caught")
eq(DexForms.formOf({ species = "RATTATA", form = "ALOLAN_FORM" }), 2, "formOf: a variant's number")
eq(DexForms.formOf({ species = "PIDGEY" }), 1, "formOf: plain")

-- A new variant form is new dex data (item_effects.asm's CheckCosmeticCaughtMon).
check(not DexForms.newForm(save, { species = "RATTATA", form = "ALOLAN_FORM" }), "a caught variant is not new")
check(DexForms.newForm(save, { species = "RATTATA" }), "the plain form, only seen, is new")
check(not DexForms.newForm(save, { species = "ZUBAT" }), "an uncaught species: the engine's own check")
save.pokedex.caught.MAGIKARP = true
check(not DexForms.newForm(save, { species = "MAGIKARP", form = "MAGIKARP_SKELLY_FORM" }), "a cosmetic form never is")
-- The catch: pushCaught sees the species unknown for the new form only.
local knewSeen = {}
local FakeBattle = { pushCaught = function(self, enemy)
  knewSeen[#knewSeen + 1] = self.save.pokedex.caught[enemy.species] and true or false
  self.save.pokedex.caught[enemy.species] = true
  DexForms.markMon(self.save, enemy, "caught")
end }
DexForms.patchCatch(FakeBattle)
local bs = setmetatable({ save = save }, { __index = FakeBattle })
bs:pushCaught({ species = "RATTATA" }, "POKE_BALL")
bs:pushCaught({ species = "RATTATA" }, "POKE_BALL")
bs:pushCaught({ species = "RATTATA", form = "ALOLAN_FORM" }, "POKE_BALL")
check(knewSeen[1] == false, "the first plain Rattata after an Alolan one opens the entry")
check(knewSeen[2] == true and knewSeen[3] == true, "known forms do not")
eq(save.pokedex.caught.RATTATA, true, "the engine's flag is back")

-- The battle HUD's caught ball asks the form (DrawEnemyHUD's
-- CheckCosmeticCaughtMon): a Galarian Moltres caught, a plain one met.
package.loaded["cart.runtime.Forms"].numberOf = function(_species, name)
  if name == "ALOLAN_FORM" or name == "GALARIAN_FORM" then return 2 end
end
local hudSave = { pokedex = { seen = { MOLTRES = true, MAGIKARP = true, PIDGEY = true },
  caught = { MOLTRES = true, MAGIKARP = true, PIDGEY = true } },
  party = {} }
DexForms.mark(hudSave, "MOLTRES", 2, "caught")
DexForms.mark(hudSave, "MOLTRES", 1, "seen")
DexForms.fill(hudSave)
local FakeHud = { dexCaught = function(self, mon)
  return (mon and self.save.pokedex.caught[mon.species]) and true or false
end }
DexForms.patchMarker(FakeHud)
local hud = setmetatable({ save = hudSave }, { __index = FakeHud })
check(not hud:dexCaught({ species = "MOLTRES" }), "a plain Moltres: no ball when only the Galarian one is caught")
check(hud:dexCaught({ species = "MOLTRES", form = "GALARIAN_FORM" }), "the Galarian one: the ball")
check(hud:dexCaught({ species = "MAGIKARP", form = "MAGIKARP_SKELLY_FORM" }), "a cosmetic form shares the flag")
check(not hud:dexCaught({ species = "ZUBAT" }), "an uncaught species: the engine's own no")
hudSave.party = { { species = "MOLTRES" } }
check(hud:dexCaught({ species = "MOLTRES" }), "a plain Moltres in the party (a gift) counts")
check(not hud:dexCaught(nil), "no mon: no ball")

-- The DexNav's rows carry the form's name, the dex its number: both find it.
local formCtx = { constants = { forms = { regional = { { form = 2, name = "ALOLAN_FORM" } } } },
  icons = { species = { VULPIX = { mini = "vulpix.png" } },
    forms = { VULPIX = { ALOLAN_FORM = { mini = "vulpix_alolan.png" } } } } }
eq(Pokedex.formName(formCtx, "VULPIX", 2), "ALOLAN_FORM", "formName by number")
eq(Pokedex.formName(formCtx, "VULPIX", "ALOLAN_FORM"), "ALOLAN_FORM", "formName by name")
eq(Pokedex.miniPath(formCtx, "VULPIX", "ALOLAN_FORM"), "vulpix_alolan.png", "the DexNav's Alolan Vulpix mini")
eq(Pokedex.miniPath(formCtx, "VULPIX", nil), "vulpix.png", "the plain mini")
package.loaded["cart.runtime.Forms"] = nil

-- ------------------------------------------------------------ Gbc SCX/SCY

local g = Gbc.new()
g.scx, g.scy = 4, 4
g.interrupts = { { 0x3f, "scx", 0 }, { 0x3f, "scy", 8 } }
local lines = g:backgroundLines()
local cols = g:backgroundColumns()
eq(lines[0], 4, "line 0 reads background line 4")
eq(lines[63], 67, "line 63 still SCY 4 (events act from the next line)")
eq(lines[64], 72, "line 64 reads with SCY 8")
eq(cols[0], 4, "SCX 4 on top")
eq(cols[63], 4, "SCX 4 down to line 63")
eq(cols[64], 0, "SCX 0 on the list")

-- ------------------------------------------------------------ Info (PR 2)
local function testInfo()

  local Info = require("cart.runtime.ui.pokedex.Info")
  local seenForms = { [1] = true, [3] = true, [5] = true }
  local st = function(f) return seenForms[f] and "seen" or nil end
  eq(Info.nextForm({ 2, 3, 4, 5 }, st, 1), 3, "START from the plain form: the first seen variant")
  eq(Info.nextForm({ 2, 3, 4, 5 }, st, 3), 5, "then the next seen one")
  eq(Info.nextForm({ 2, 3, 4, 5 }, st, 5), 1, "then back to the plain form")
  seenForms[1] = nil
  eq(Info.nextForm({ 2, 3, 4, 5 }, st, 5), 3, "the plain form unseen: the first seen variant")
  seenForms = { [1] = true }
  check(Info.nextForm({ 2, 3 }, st, 1) == nil, "nothing else seen: no change")
  check(not Info.hasOtherForms({}, st, 1), "no forms: no indicator")
  eq(Info.entry({ entries = { A = { kind = "a" } }, forms = { A = { F = { kind = "f" } } } }, "A", "F").kind, "f",
    "a form's own entry")

end
testInfo()

-- ------------------------------------------------------------ the ring (restyle PR 2)
local function testPages()
  local Pages = require("cart.runtime.ui.pokedex.Pages")
  local rows14 = {}
  for i = 1, 14 do rows14[i] = "row" .. i end
  local shown, block, blocks = Pages.block(rows14, 0)
  check(#shown == 12 and blocks == 2 and block == 0, "twelve rows a block")
  shown, block = Pages.block(rows14, 1)
  check(shown[1] == "row13" and shown[3] == nil and block == 1, "the second block")
  local _, wrapped = Pages.block(rows14, 2)
  eq(wrapped, 0, "A wraps to the first block")
  eq(Pokedex.turn("info", 1, true), "stats", "Info RIGHT: Stats when caught")
  eq(Pokedex.turn("info", 1, false), "bio", "Info RIGHT: Bio when only seen (Stats skipped)")
  eq(Pokedex.turn("stats", 1, true), "bio", "Stats RIGHT: Bio")
  -- Moves for a seen species needs the Move Chip (docs/dev/info-unlocks-plan.md).
  eq(Pokedex.turn("bio", 1, false), "area", "Bio RIGHT, seen only, no Move Chip: Area")
  eq(Pokedex.turn("bio", 1, true), "moves", "Bio RIGHT, caught: Moves")
  local OptionsM = require("cart.runtime.Options")
  local chipSave = { inventory = { MOVE_CHIP = 1 } }
  OptionsM.state.save = chipSave
  eq(Pokedex.turn("bio", 1, false), "moves", "Bio RIGHT: Moves")
  eq(Pokedex.turn("bio", -1, false), "info", "Bio LEFT, seen only: Info")
  eq(Pokedex.turn("moves", 1, true), "area", "Moves RIGHT: Area")
  eq(Pokedex.turn("info", -1, true), "area", "Info LEFT: Area")
  eq(Pokedex.turn("area", 1, false), "info", "Area RIGHT: Info")
  eq(Pokedex.turn("area", -1, false), "moves", "Area LEFT: Moves")
  OptionsM.state.save = nil
  eq(Pokedex.turn("area", -1, false), "bio", "Area LEFT, seen only, no Move Chip: Bio")
end
testPages()

-- PR 4, Area.
local function testArea()
  local Area = require("cart.runtime.ui.pokedex.Area")
  local marks = { PALLET_TOWN = 68, SHAMOUTI_ISLAND = 130 }
  eq(Area.regionOf(2, marks), 1, "Route 29: Johto")
  eq(Area.regionOf(68, marks), 2, "Pallet Town: Kanto")
  eq(Area.regionOf(131, marks), 3, "past Shamouti: the Orange Islands")
  local lm = {
    R29 = { index = 2, x = 100, y = 80 }, R30 = { index = 3, x = 90, y = 70 },
    PARK = { index = 20, x = 50, y = 60 }, R1 = { index = 69, x = 10, y = 10 },
  }
  local mapMark = { ROUTE_29 = lm.R29, ROUTE_30 = lm.R30, ROUTE_30_GATE = lm.R30, NATIONAL_PARK = lm.PARK,
    ROUTE_1 = lm.R1 }
  local pages = {
    ROUTE_29 = { { id = "GRASS_NITE", rows = { { species = "HOOTHOOT" } } },
      { id = "GRASS_EVE", rows = { { species = "HOOTHOOT" } } } },
    ROUTE_30 = { { id = "GRASS_NITE", rows = { { species = "HOOTHOOT" },
      { species = "RATTATA", form = "ALOLAN_FORM" } } },
      { id = "HEADBUTT", rows = { { species = "HOOTHOOT" } } } },
    ROUTE_30_GATE = { { id = "GRASS_NITE", rows = { { species = "HOOTHOOT" } } } },
    ROUTE_1 = { { id = "GRASS_NITE", rows = { { species = "HOOTHOOT" } } } },
  }
  local index = Area.collect({
    maps = { "ROUTE_1", "ROUTE_29", "ROUTE_30", "ROUTE_30_GATE" },
    pages = function(id) return pages[id] end,
    landmark = function(id) return mapMark[id] end,
    regionOf = function(i) return Area.regionOf(i, marks) end,
    tableRegion = function(id) return id == "ROUTE_1" and 2 or 1 end,
    contest = { { species = "SCYTHER" } },
    roamers = { { species = "RAIKOU", map = "ROUTE_29" }, { species = "ENTEI" } },
  })
  eq(#index[3], 5, "Night: four maps of Hoothoot, one of Alolan Rattata")
  eq(#index[2], 0, "the evening's page is no list")
  eq(#index[Area.CONTEST], 1, "the Bug Contest in the National Park")
  eq(#index[Area.ROAMING], 1, "a roamer with no map is left out")
  local hoot = Area.matcher("HOOTHOOT", nil, false)
  local nests, highlight = Area.nests(index, 3, 1, hoot, "ROUTE_30_GATE")
  check(#nests == 1 and nests[1] == lm.R29 and highlight == lm.R30,
    "one nest per landmark; the player's map is the highlight")
  nests = Area.nests(index, 3, 2, hoot)
  check(#nests == 1 and nests[1] == lm.R1, "Kanto's nests on Kanto's map")
  local rattata = Area.matcher("RATTATA", nil, false)
  eq(#Area.nests(index, 3, 1, rattata), 0, "plain Rattata: not the Alolan's nest")
  eq(#Area.nests(index, 3, 1, Area.matcher("RATTATA", "ALOLAN_FORM", false)), 1, "Alolan Rattata's nest")
  eq(#Area.nests(index, 3, 1, Area.matcher("RATTATA", nil, true)), 1, "a cosmetic form matches by species")
  return index, hoot, lm
end

local function testAreaModes(Area, index, hoot)
  local valid = Area.valid(index, hoot, { true, false, false })
  check(valid[3][1] and valid[8][1] and not valid[3][2], "Johto's lists; Kanto locked")
  eq(Area.count(valid, 1), 2, "two lists in Johto")
  eq(Area.cycle(valid, 1, 4), 8, "from Surfing on: Headbutt")
  eq(Area.cycle(valid, 1, 9), 3, "past Roaming: back to Night")
  local mode = Area.reset(valid, { region = 1, type = 2, last = 2 })
  check(mode.type == 3 and not mode.unknown, "Day has none: the next list, Night")
  check(Area.pressA(valid, mode) and mode.type == 8 and mode.last == 8, "A: Headbutt, remembered")
  check(Area.pressA(valid, mode) and mode.type == 3, "A again: Night")
  check(Area.pressSelect(valid, mode, { true, false, false }) and mode.region == 1,
    "SELECT without the Hall of Fame stays in Johto")
  valid = Area.valid(index, hoot, { true, true, false })
  check(Area.pressSelect(valid, mode, { true, true, false }) and mode.region == 2 and mode.type == 3,
    "SELECT: Kanto, Night")
  check(Area.pressSelect(valid, mode, { true, true, false }) and mode.region == 1, "SELECT: no Orange yet, Johto")
  local none = Area.valid(index, Area.matcher("FERALIGATR", nil, false), { true, true, true })
  mode = Area.reset(none, { region = 1, type = 3, last = 3 })
  check(mode.unknown and not Area.pressA(none, mode) and not Area.pressSelect(none, mode, { true }),
    "no nests: Area Unknown, A and SELECT do nothing")
end

local function testAreaLayout(Area, lm)
  local areaView = { ui = { pals = {} }, region = 1, nests = { lm.R29 }, highlight = lm.R30 }
  local ag = Area.layout(areaView, Gbc.new(), Pokedex)
  check(ag.objRows[2] and ag.objRows[17] and not ag.objRows[18], "the map rows read vTiles0")
  eq(ag.scy, Area.MAP_SCY, "the map from the top, under the bar")
  local nest = ag.oam[Area.NEST_SLOT]
  check(nest and nest.y == 80 + 11 and nest.x == 100 + 4 and nest.attr == 0x0b, "a nest at the landmark, OBJ 3")
  check(ag.oam[6] and ag.oam[6].attr == 0x0a, "the highlight in OBJ 2")
  areaView.unknown, areaView.region = true, 3
  ag = Area.layout(areaView, Gbc.new(), Pokedex)
  check(ag.oam[Area.NEST_SLOT] == nil and ag.oam[6] == nil, "Area Unknown: no nests")
end
do
  local Area = require("cart.runtime.ui.pokedex.Area")
  local index, hoot, lm = testArea()
  testAreaModes(Area, index, hoot)
  testAreaLayout(Area, lm)
end

-- ------------------------------------------------------------ Mode, Search, Unown (PR 5)
local function testMode()
  local Mode = require("cart.runtime.ui.pokedex.Mode")
  eq(Mode.step(1, 1, false), 3, "DOWN from National skips a locked Unown Mode")
  eq(Mode.step(3, -1, false), 1, "UP from Cancel skips it too")
  eq(Mode.step(1, 1, true), 2, "an unlocked Unown Mode is a row")
  eq(Mode.step(0, -1, true), 3, "UP from the top wraps to Cancel")
  eq(Mode.unownForm(0), 1, "the first slot is A")
  eq(Mode.unownForm(0x11), 9, "row 1, column 1: I")
  eq(Mode.unownForm(0x36), 28, "the last slot: ?")
  eq(Mode.moveUnown(0, "left"), 6, "LEFT from the first column wraps to the seventh")
  eq(Mode.moveUnown(6, "right"), 0, "RIGHT from the seventh wraps to the first")
  eq(Mode.moveUnown(0, "up"), 0x30, "UP from the top row wraps to the bottom")
  eq(Mode.moveUnown(0x30, "down"), 0, "DOWN from the bottom wraps to the top")
end
testMode()

local function testSearch()
  local Search = require("cart.runtime.ui.pokedex.Search")
  local consts = {
    types = { NORMAL = 0, GRASS = 11, UNKNOWN_T = 18 },
    eggGroupOrder = { "UNUSED_00", "EGG_MONSTER", "EGG_PLANT", "EGG_NONE" },
    bodyColorOrder = { "BODY_COLOR_RED", "BODY_COLOR_GREEN", "BODY_COLOR_PINK" },
    shapeOrder = { "SHAPE_HEAD", "SHAPE_QUADRUPED", "SHAPE_INSECTOID" },
  }
  local ranges = Search.ranges(consts)
  eq(ranges[2], 19, "types: every type but ???, and none")
  eq(ranges[4], 4, "egg groups: EGG_NONE in reach (decision 7)")
  eq(ranges[6], 4, "colours: the last one in reach")
  eq(ranges[7], 4, "shapes: the last one in reach")
  eq(Search.shapeName(consts, ranges[7] - 1), "SHAPE_INSECTOID", "the last shape value")
  eq(Search.groupName(consts, ranges[4] - 1), "EGG_NONE", "the last group value")
  eq(Search.colorName(consts, ranges[6] - 1), "BODY_COLOR_PINK", "the last colour value")
  local fields = Search.fresh()
  check(Search.isNull(fields), "fresh fields are a null search")
  Search.cycle(fields, 1, -1, ranges)
  eq(fields[2], 18, "LEFT from ---- wraps to the last type")
  check(not Search.cycle(fields, Search.START, 1, ranges), "nothing to cycle on the Search button")
  eq(Search.moveCursor(0, -1), 7, "UP from Order wraps to the Search button")
  eq(Search.typeName(consts, 12), "GRASS", "type value 12 is GRASS")
  eq(Search.groupName(consts, 2), "EGG_PLANT", "group value 2 is the second egg group")
  eq(Search.colorName(consts, 2), "BODY_COLOR_GREEN", "colour value 2")
  eq(Search.shapeName(consts, 2), "SHAPE_QUADRUPED", "shape value 2")

  local records = {
    A1 = { types = { "GRASS", "GRASS" }, groups = { "EGG_PLANT" }, color = "BODY_COLOR_GREEN", shape = "SHAPE_HEAD" },
    B1 = { types = { "NORMAL" }, groups = { "EGG_MONSTER" } },
    B2 = { types = { "NORMAL" }, groups = { "EGG_MONSTER" } },
    B3 = { types = { "GRASS" }, groups = { "EGG_MONSTER" } },
    C1 = { types = { "GRASS" } },
    D1 = { types = { "GRASS" } },
  }
  local function record(s, f) return records[s .. f] end
  statuses = { A1 = "caught", B1 = "seen", B2 = "caught", B3 = "caught", C1 = "seen", D1 = "caught" }
  fields = Search.fresh()
  fields[2] = 12
  local match = Search.matcher(consts, fields, record)
  local res = Search.results(info(), DexList.REGIONAL, DexList.REGIONAL, false, match)
  eq(res.final, 3, "Grass: A, B's grass form, D")
  eq(res.mons[2].form, 3, "a caught form that does not match is skipped")
  eq(res.mons[3].species, "D", "packed: no gaps")
  eq(Search.count(res), 3, "Results: 3")
  res = Search.results(info(), DexList.REGIONAL, DexList.REGIONAL, true, function() return true end)
  eq(res.final, 4, "a null search lists the seen too")
  eq(res.mons[2].form, 2, "a later caught form takes the seen one's slot")
  fields = Search.fresh()
  fields[6] = 2
  res = Search.results(info(), DexList.REGIONAL, DexList.REGIONAL, false, Search.matcher(consts, fields, record))
  eq(res.final, 1, "Green: only A")
  statuses = {}
  res = Search.results(info(), DexList.REGIONAL, DexList.REGIONAL, false, match)
  eq(res.final, 0, "nothing caught: no results")
  eq(Search.count(res), 0, "Results: 0")
end
testSearch()


print(string.format("%d/%d checks passed", passed, total))
if passed ~= total then os.exit(1) end
