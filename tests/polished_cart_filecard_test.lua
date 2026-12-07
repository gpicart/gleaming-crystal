-- The file card (docs/dev/moment-screens-plan.md, PR 1), without LOVE:
-- the view from a save, the place from the cache's maps, the layout's
-- states.  The real run is cart/tests/drivers/save.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local FileCard = require("cart.runtime.ui.FileCard")
local MomentView = require("cart.runtime.ui.MomentView")
local BagIcons = require("cart.runtime.ui.BagIcons")
local Save = require("src.core.gen2.Save")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local function count(list, pred)
  local n = 0
  for _, d in ipairs(list) do if pred(d) then n = n + 1 end end
  return n
end

-- ------------------------------------------------------------ the tiles
for _, id in pairs(MomentView.TILES) do
  check(BagIcons.valid(BagIcons.POCKETS[id] and BagIcons.POCKETS[id].rows), id .. " is a 10x10 drawing")
end
for moment in pairs(MomentView.TILES) do
  check(MomentView.COLOURS[moment] and MomentView.LABELS[moment], moment .. " has a colour and a name")
end

-- ------------------------------------------------------------ the bar
do
  local out = {}
  MomentView.bar(out, "save", nil, "Tue 4:07 PM")
  local tile = find(out, function(d) return d.tile end)
  eq(tile and tile.tile, "MO_SAVE", "the save's tile")
  eq(tile and tile.label, "Save", "its name")
  local note = find(out, function(d) return d.small == "Tue 4:07 PM" end)
  check(note and note.x + require("cart.runtime.ui.SmallFont").width(note.small) == MomentView.NOTE_RIGHT,
    "the note right-aligned at 155")
  local plain = {}
  MomentView.bar(plain, "evolve")
  eq(count(plain, function(d) return d.small end), 0, "no note, nothing at the right")
end

-- ------------------------------------------------------------ the view
local function mon(species, over)
  local m = { species = species, level = 30 }
  for k, v in pairs(over or {}) do m[k] = v end
  return m
end
local save = {
  player = { name = "KRIS", gender = "female", badges = { ZEPHYR = true, HIVE = true },
    kantoBadges = { BOULDER = true } },
  pokedex = { caught = { [1] = true, [4] = true, [7] = false } },
  playTime = { hours = 23, minutes = 4 },
  position = { map = "GOLDENROD_CITY" },
  party = { mon("QUILAVA"), mon("NOCTOWL"), mon("EGG", { isEgg = true }), mon("AMPHAROS"), mon("UMBREON"),
    mon("HERACROSS"), mon("TOGEPI") },
}
local view = FileCard.view(save, Save.summary(save), "Goldenrod\nCity")
eq(view.name, "KRIS", "the name")
eq(view.badges, 3, "Johto and Kanto badges counted")
eq(view.caught, 2, "the caught count")
eq(view.place, "Goldenrod City", "the place on one line")
eq(#view.party, 6, "six minis at most")
check(view.party[3].egg and not view.party[1].egg, "the egg is an egg")
eq(FileCard.time(23, 4), "23:04", "the time")
eq(FileCard.view(nil, nil), nil, "no save, no view")
eq(#FileCard.view({ player = { name = "A" } }, Save.summary({ player = { name = "A" } })).party, 0, "no party")

-- ------------------------------------------------------------ the place
local landmarks = {
  order = { "NEW_BARK_TOWN", "GOLDENROD_CITY", "SPECIAL_MAP" },
  landmarks = { NEW_BARK_TOWN = { name = "New Bark Town" }, GOLDENROD_CITY = { name = "Goldenrod\nCity" },
    SPECIAL_MAP = { name = "?" } },
}
local maps = {
  GOLDENROD_CITY = { landmark = "GOLDENROD_CITY" }, NEW_BARK_TOWN = { landmark = 0 },
  PLAYERS_HOUSE_2F = { landmark = "SPECIAL_MAP" }, NOWHERE = {},
}
eq(FileCard.place("GOLDENROD_CITY", maps, landmarks), "Goldenrod City", "a landmark by name")
eq(FileCard.place("NEW_BARK_TOWN", maps, landmarks), "New Bark Town", "a landmark by number")
eq(FileCard.place("PLAYERS_HOUSE_2F", maps, landmarks), nil, "a SPECIAL_MAP has no sign")
eq(FileCard.place("NOWHERE", maps, landmarks), nil, "no landmark, no place")
eq(FileCard.place("ROUTE_99", maps, landmarks), nil, "an unknown map")
eq(FileCard.place("GOLDENROD_CITY", nil, nil), nil, "no cache")

-- ------------------------------------------------------------ the layout
local plain = FileCard.layout(view)
eq(count(plain, function(d) return d.call == "mini" end), 6, "six minis")
check(find(plain, function(d) return d.call == "bust" end), "the bust")
check(find(plain, function(d) return d.text == "KRIS" end), "the name in the game's font")
check(find(plain, function(d) return d.small == "Goldenrod City" end), "the place")
check(find(plain, function(d) return d.small == "23:04" end), "the time's value")
check(not find(plain, function(d) return d.small == FileCard.LABELS.play end), "not lit: no A Play")
check(not find(plain, function(d) return d.small == FileCard.LABELS.saved end), "not saved: no pill")
local lit = FileCard.layout(view, { lit = true })
check(find(lit, function(d) return d.small == FileCard.LABELS.play end), "lit: A Play")
check(find(lit, function(d) return d.outline == MomentView.COL.outline end), "lit: the orange outline")
local saved = FileCard.layout(view, { saved = true })
check(find(saved, function(d) return d.small == FileCard.LABELS.saved end), "saved: the pill")
local minis = {}
for _, d in ipairs(plain) do if d.call == "mini" then minis[#minis + 1] = d end end
eq(minis[2].x - minis[1].x, 16, "minis 16 px apart")
check(minis[6].x + 16 <= FileCard.PILL_X, "six minis clear of the pill")
for _, d in ipairs(lit) do
  if d.x and d.w then check(d.x >= 0 and d.x + d.w <= 160, "inside the screen") end
end
local noPlace = FileCard.layout(FileCard.view(save, Save.summary(save), nil))
check(not find(noPlace, function(d) return d.small == "Goldenrod City" end), "no place, no line")

print(("polished cart file card: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
