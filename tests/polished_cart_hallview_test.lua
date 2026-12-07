-- The Hall of Fame's stage, cards and team photo (docs/dev/
-- moment-screens-plan.md, PR 3), without LOVE.  The real run is
-- cart/tests/drivers/halloffame.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local HallView = require("cart.runtime.ui.HallView")
local MomentView = require("cart.runtime.ui.MomentView")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function find(list, pred)
  for _, d in ipairs(list) do if pred(d) then return d end end
end
local function smallIs(text) return function(d) return d.small == text end end
local function inside(list)
  for _, d in ipairs(list) do
    if d.small then check(d.x >= 0 and d.x + SmallFont.width(d.small) <= 160, "inside: " .. d.small) end
  end
end

-- ------------------------------------------------------------ the card
local row = { species = "QUILAVA", nickname = "Quilava", level = 36, otId = 50360, gender = "male", shiny = true }
local def = { name = "QUILAVA", dex = 5, types = { "FIRE", "FIRE" } }
local view = HallView.view(row, def, { FIRE = { 240, 128, 48 } })
eq(view.name, "Quilava", "the nickname")
eq(view.species, "Quilava", "the species in mixed case")
eq(#view.types, 1, "a single type once")
check(view.shiny, "shiny from the entry")
local card = HallView.card(view)
check(find(card, function(d) return d.text == "Quilava" end), "the name")
check(find(card, smallIs("♂")), "the gender")
check(find(card, function(d) return d.star end), "the star")
check(find(card, smallIs("Lv36")), "the level")
check(find(card, smallIs("Fire")), "the type")
check(find(card, smallIs("No.005")), "the number")
check(find(card, smallIs("ID 50360")), "the ID")
inside(card)
local plain = HallView.card(HallView.view({ species = "UNOWN", nickname = "UNOWN", level = 5, otId = 7 },
  { name = "UNOWN", dex = 201, types = { "PSYCHIC" } }))
eq(find(plain, function(d) return d.text end).text, "Unown", "an old name in capitals, mixed")
check(not find(plain, function(d) return d.star end), "no star")
check(find(plain, smallIs("ID 00007")), "the ID in five digits")
local nickname = HallView.view({ species = "TYPHLOSION", nickname = "Blaze", level = 50 },
  { name = "TYPHLOSION", dex = 157, types = { "FIRE" } })
eq(nickname.name, "Blaze", "a nickname kept")
eq(nickname.species, "Typhlosion", "and the species beside its ID")

eq(HallView.countNote(2, { mons = { {}, {}, {}, {}, {}, {} } }), "2/6", "2/6")
eq(HallView.countNote(1, { mons = {} }), nil, "no team, no count")

-- ------------------------------------------------------------ the photo
for count = 1, 6 do
  local places = HallView.places(count)
  local mons, players, seen = 0, 0, {}
  for _, p in ipairs(places) do
    if p.player then players = players + 1 else mons = mons + 1; seen[p.mon] = true end
    check(p.x + 56 > HallView.INSIDE[1] and p.x < HallView.INSIDE[1] + HallView.INSIDE[3],
      ("%d: a place in the frame"):format(count))
  end
  eq(mons, count, ("%d: every Pokémon placed"):format(count))
  eq(players, 1, ("%d: the player once"):format(count))
  for i = 1, count do check(seen[i], ("%d: Pokémon %d"):format(count, i)) end
  check(places[#places].player, ("%d: the player drawn last"):format(count))
end
local six = HallView.places(6)
eq(six[1].y, HallView.BACK_Y, "back row first")
eq(six[1].x, 2, "the back row from the left")
eq(six[4].x, 102, "to the right")
local three = HallView.places(3)
eq(three[1].x, HallView.PLAYER_X, "one behind: centred")
local two = HallView.places(2)
eq(two[1].mon, 1, "two: the first in front")
eq(two[2].mon, 2, "and the second")

local photo = HallView.photo(3, { name = "Kris", hours = 23, minutes = 41, badges = 8, caught = 124 })
check(find(photo, function(d) return d.small == "No.3" end), "No.3 on the bar")
check(find(photo, function(d) return d.text == "Kris" end), "the name")
check(find(photo, smallIs("Champion")), "Champion")
check(find(photo, smallIs("Time 23:41")), "the time")
check(find(photo, smallIs("8 badges, Pok\xc3\xa9dex 124")), "badges and Pokédex")
check(find(photo, smallIs(MomentView.NEXT)), "A Next")
check(find(photo, function(d) return d.call == "photo" end), "the pictures")
inside(photo)
local bare = HallView.photo(1, { name = "Kris" })
check(not find(bare, function(d) return d.small and d.small:find("Time", 1, true) end), "no caption kept: no time")

local summary = { name = "Kris", badges = 8, caught = 124, hours = 23, minutes = 41, map = "X" }
eq(HallView.playerOf(summary).caught, 124, "the caption from the summary")
eq(HallView.playerOf(summary).map, nil, "only what the caption shows")

-- ------------------------------------------------------------ the player's cutout
-- A 5x5 stub: white around a black ring with white inside it.
local px = {}
for y = 0, 4 do
  for x = 0, 4 do
    local ring = (x >= 1 and x <= 3 and y >= 1 and y <= 3) and not (x == 2 and y == 2)
    px[y * 5 + x] = ring and { 0, 0, 0, 1 } or { 1, 1, 1, 1 }
  end
end
local stub = {
  getDimensions = function() return 5, 5 end,
  getPixel = function(_, x, y) local c = px[y * 5 + x]; return c[1], c[2], c[3], c[4] end,
  setPixel = function(_, x, y, r, g, b, a) px[y * 5 + x] = { r, g, b, a } end,
}
HallView.clearEdges(stub)
eq(px[0][4], 0, "the white at the edge made clear")
eq(px[2 * 5 + 2][4], 1, "the white inside kept")
eq(px[1 * 5 + 1][4], 1, "the outline kept")

-- ------------------------------------------------------------ the viewer's keys
local function keys(set)
  return { wasPressed = function(_, k) return set[k] == true end }
end
local team = { mons = { {}, {}, {} } }
eq(HallView.viewStep("photo", false, 1, team, keys({ a = true })), "first", "A on the photo: the first")
eq(HallView.viewStep("photo", true, 1, team, keys({ a = true })), "team", "A on the closing photo: next team")
eq(HallView.viewStep("photo", false, 1, team, keys({ start = true })), "team", "START: next team")
eq(HallView.viewStep("photo", false, 1, team, keys({ b = true })), "out", "B leaves")
eq(HallView.viewStep("photo", false, 1, team, keys({})), "stay", "nothing pressed")
eq(HallView.viewStep("display", false, 3, team, keys({ a = true })), "photo", "A on the last: the photo")
eq(HallView.viewStep("display", false, 2, team, keys({ a = true })), nil, "A on another: the engine's")
eq(HallView.viewStep("display", false, 3, team, keys({ b = true })), nil, "B on a Pokémon: the engine's")
-- House life plan, PR 6: left and right go from one team to the next.
eq(HallView.viewStep("photo", false, 1, team, keys({ right = true }), 1, 3), "team", "right: the next team")
eq(HallView.viewStep("photo", false, 1, team, keys({ right = true }), 3, 3), "stay", "right on the last: stays")
eq(HallView.viewStep("photo", false, 1, team, keys({ left = true }), 2, 3), "prev", "left: the team before")
eq(HallView.viewStep("photo", false, 1, team, keys({ left = true }), 1, 3), "stay", "left on the first: stays")
-- The date on the photo.
local dated = HallView.playerOf(summary, { year = 2026, month = 11, day = 26 })
eq(HallView.dateText(dated.date), "26 Nov 2026", "the induction's day")
eq(HallView.dateText(nil), nil, "an old entry: no date")
local function smalls(list)
  local out = {}
  for _, d in ipairs(list) do if d.small then out[#out + 1] = d.small end end
  return table.concat(out, "|")
end
check(smalls(HallView.photo(3, dated)):find("26 Nov 2026", 1, true), "the photo shows it")
check(not smalls(HallView.photo(3, HallView.playerOf(summary, { year = 2026, month = 1, day = 2 }))):find("Nov"),
  "another day, another date")
local undated = HallView.playerOf(summary)
undated.date = nil
check(not smalls(HallView.photo(3, undated)):find("20%d%d"), "none without one")

-- ------------------------------------------------------------ the screen's flow
-- The engine's HallOfFame with the patches, driven by hand.
local HallOfFame = require("src.ui.gen2.HallOfFame")
local Core = require("src.core.gen2.HallOfFame")
check(HallView.apply({}, { root = "", data = function() return {} end }, nil), "the patches go on")
local function mon(species) return { species = species, nickname = species, level = 40, otId = 1 } end
local save = { player = { name = "Kris", badges = { a = true } }, playTime = { hours = 2, minutes = 5 },
  pokedex = { caught = { A = true, B = true } } }
Core.addEntry(save, { winCount = 1, mons = { mon("ABRA") } })
local second = Core.buildParty(save, { mon("QUILAVA"), mon("TOGEPI") })
second.winCount = 2
Core.addEntry(save, second)
eq(second.cartPlayer and second.cartPlayer.caught, 2, "the induction keeps the caption")
eq(second.cartPlayer and second.cartPlayer.hours, 2, "and the time")

local pressed = {}
local done = false
local game = { data = {}, input = { wasPressed = function(_, k) return pressed[k] == true end } }
local screen = HallOfFame.new(game, { mode = "view", save = save, onDone = function() done = true end })
local function press(k)
  pressed = { [k] = true }
  screen:update(1 / 60)
  pressed = {}
  for _ = 1, 400 do screen:update(1 / 60) end
end
eq(screen.phase, "photo", "the viewer opens on the photo")
eq(screen.entry and screen.entry.winCount, 2, "the newest team")
press("a")
eq(screen.phase, "display", "A: the first Pokémon")
eq(screen.index, 1, "index 1")
press("a")
eq(screen.index, 2, "A: the second")
press("a")
eq(screen.phase, "photo", "A on the last: the photo again")
check(screen.cartClosing, "the closing photo")
press("a")
eq(screen.phase, "photo", "A: the next team's photo")
eq(screen.entry and screen.entry.winCount, 1, "the older team")
check(not screen.cartClosing, "its opening photo")
press("start")
check(done, "START past the last team: out")

local induct = HallOfFame.new(game, { mode = "induct", save = save, entry = second,
  onDone = function() done = "credits" end })
done = false
for _ = 1, 3000 do induct:step() end
eq(induct.phase, "player", "the induction reaches the photo")
check(not done, "the photo waits")
pressed = { a = true }
induct:step()
eq(done, "credits", "A: the credits")

print(("polished cart hall of fame view: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
