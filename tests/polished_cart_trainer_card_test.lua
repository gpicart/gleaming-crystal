-- The trainer card (docs/dev/trainer-card-plan.md) without the ROM:
-- ui/CardView.lua's draw lists for each screen, the badge rows a save shows
-- (ui/TrainerCardScreen.lua), the cursor's moves and wraps, the marks and
-- the counters.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local CardView = require("cart.runtime.ui.CardView")
local Screen = require("cart.runtime.ui.TrainerCardScreen")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local ORANGE = { gyms = {
  { key = "rudy", badgeName = "Spike Shell", leader = { name = "Rudy", class = "ORANGE_RUDY", face = { 12, 0 } } },
  { key = "luana", badgeName = "Jade Star", leader = { name = "Luana", class = "ORANGE_LUANA" } },
  { key = "danny", badgeName = "Sea Ruby", leader = { name = "Danny", class = "ORANGE_DANNY" } },
  { key = "cissy", badgeName = "Coral-Eye", leader = { name = "Cissy", class = "ORANGE_CISSY" } },
} }

local function rows(save, orange)
  return Screen.badgeRows({ save = save, orange = ORANGE,
    orangeHas = function(key) return (orange or {})[key] or false end })
end

local function find(list, f)
  for _, d in ipairs(list) do if f(d) then return d end end
end
local function small(list, text) return find(list, function(d) return d.small == text end) end

-- ------------------------------------------------------------ the badge rows

-- A new save: Johto's row alone, nothing won.
local fresh = rows({ player = {} })
eq(#fresh.rows, 1, "a new save: Johto's row alone")
eq(fresh.won, 0, "a new save: no badge")
eq(fresh.all, 8, "a new save: 8 shown")
eq(fresh.rows[1].label, "Johto", "the row's label")
eq(fresh.rows[1].slots[1].badge, "Zephyr Badge", "Falkner's badge")
eq(fresh.rows[1].slots[1].gym, "Violet City Gym", "Falkner's gym")
eq(fresh.rows[1].slots[5].leader, "Chuck", "Chuck fifth, in the order of the gyms")
eq(fresh.rows[1].slots[5].index, 5, "Storm is BadgeGFX's sixth (Polished's bit order)")
eq(fresh.rows[1].slots[6].index, 4, "Mineral is BadgeGFX's fifth")

-- Mid game: 8 Johto, 5 Kanto (by name), 1 Orange.
local mid = rows({ player = {
  badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true, MINERAL = true, GLACIER = true,
    RISING = true },
  kantoBadges = { BOULDER = true, CASCADE = true, THUNDER = true, RAINBOW = true, SOUL = true },
} }, { rudy = true })
eq(#mid.rows, 3, "mid game: three rows")
eq(mid.won, 14, "mid game: 14 won")
eq(mid.all, 20, "mid game: 20 shown")
eq(mid.rows[2].won, 5, "Kanto: 5")
eq(mid.rows[2].slots[5].badge, "Soul Badge", "Janine's Soul Badge")
eq(mid.rows[2].slots[5].index, 12, "Soul is BadgeGFX2's fifth (the bit order)")
eq(mid.rows[2].slots[6].won, false, "Marsh not won")
eq(mid.rows[2].slots[8].type, nil, "Blue's gym has no type")
eq(mid.rows[3].label, "Orange Islands", "Orange's row")

-- Each leader's face: the sheet and the row in it, as Polished's
-- gfx/trainer_card/johto_leaders.png and kanto_leaders.png draw them (the
-- gym's number, then the face's nine tiles).  Kanto's row once read the
-- save's store name, so Kanto's badges showed Johto's faces (Blue, Clair).
local FACES = {
  johto = { Falkner = 1, Bugsy = 2, Whitney = 3, Morty = 4, Chuck = 5, Jasmine = 6, Pryce = 7, Clair = 8 },
  kanto = { ["Lt. Surge"] = 1, Sabrina = 2, Misty = 3, Erika = 4, Janine = 5, Brock = 6, Blaine = 7, Blue = 8 },
}
local SHEETS = { johto = "LeaderGFX", kanto = "LeaderGFX2" }
local all8 = rows({ player = {
  badges = { ZEPHYR = true },
  kantoBadges = { BOULDER = true },
} })
for r, region in ipairs({ "johto", "kanto" }) do
  local row = all8.rows[r]
  eq(row.region, region, region .. "'s row")
  eq(#row.slots, 8, region .. ": eight leaders")
  for _, slot in ipairs(row.slots) do
    eq(slot.face, FACES[region][slot.leader], slot.leader .. "'s face row")
    eq(Screen.faceSheet(slot), SHEETS[region], slot.leader .. "'s face sheet")
  end
end
eq(mid.rows[3].slots[1].won, true, "Rudy's badge")
eq(mid.rows[3].slots[1].badge, "Spike Shell", "Orange's badge name as is")

-- A save keyed by slot (the engine's bit order).
local slotted = rows({ player = { badges = { [5] = true }, kantoBadges = {} } })
eq(slotted.rows[1].slots[6].won, true, "slot 5 is MINERAL")
eq(#slotted.rows, 1, "an empty Kanto table: no Kanto row")

-- Orange alone (no Kanto badge yet).
local orangeOnly = rows({ player = {} }, { luana = true })
eq(#orangeOnly.rows, 2, "Johto and Orange")
eq(orangeOnly.rows[2].region, "orange", "the second row is Orange")

-- ------------------------------------------------------------ the cursor

local function walk(counts, moves)
  local c = { row = 1, col = 1 }
  for _, m in ipairs(moves) do c = CardView.move(c, counts, m) end
  return c.row, c.col
end
eq(select(2, walk({ 8 }, { "left" })), 8, "left from the first wraps to the last")
eq(select(2, walk({ 8 }, { "right", "right" })), 3, "right twice")
eq(select(2, walk({ 8 }, { "left", "right" })), 1, "right from the last wraps to the first")
eq(walk({ 8 }, { "down" }), 1, "one row: down stays")
local r, c = walk({ 8, 8, 4 }, { "left", "down", "down" })
eq(r, 3, "down twice: Orange's row")
eq(c, 4, "the column clamped to Orange's four")
r = walk({ 8, 8, 4 }, { "up" })
eq(r, 3, "up from the first row wraps to the last")
r, c = walk({ 8, 8 }, { "right", "right", "down", "down" })
eq(r, 1, "two rows: down twice is back")
eq(c, 3, "the column kept")

-- ------------------------------------------------------------ the licence

local function view(extra)
  local v = {
    screen = "hub", pick = 1, name = "CHRIS", id = 58277, money = 48350, dex = 142, hours = 31, minutes = 7,
    badges = mid, cursor = { row = 1, col = 1 }, typeColours = { FLYING = { 136, 152, 240 } },
    records = Screen.marks({ LIST = { { "a", "Champion" }, { "b", "Badges" } }, LIST2 = { { "c", "Solo" } } },
      { a = true }, { c = true }),
    stats = { total = 37, counters = { { label = "Trainers", value = 412 } },
      parts = { { label = "Pokédex", done = 142, all = 289 } } },
  }
  for k, x in pairs(extra or {}) do v[k] = x end
  return v
end

eq(CardView.money(48350), "¥48,350", "money with a comma")
eq(CardView.money(0), "¥0", "no money")
eq(CardView.money(1234567), "¥1,234,567", "a million")
eq(CardView.playTime(31, 7), "31:07", "the play time")
eq(CardView.playTime(3, 5, false), "3 05", "the colon off")
eq(SmallFont.width("¥48,350") > 0 and not SmallFont.missing["¥"], true, "the small font has ¥")

local hub = CardView.layout(view())
check(find(hub, function(d) return d.text == "CHRIS" end), "the name in the game's font")
check(small(hub, "ID No. 58277"), "the ID")
check(small(hub, "¥48,350"), "the money")
check(small(hub, "142"), "the Pokédex count")
check(small(hub, "31:07"), "the play time")
check(small(hub, "14/20"), "Badges' number")
check(small(hub, "2/3"), "Records' number: records and challenges together")
check(small(hub, "37%"), "Stats' number")
check(not small(hub, "Seed"), "no seed line without the randomizer")
check(find(hub, function(d) return d.call == "portrait" end), "the player's picture")
local picked = find(hub, function(d) return d.rect == CardView.COL.picked end)
eq(picked and picked.x, 1, "the highlight on Badges")
picked = find(CardView.layout(view({ pick = 3 })), function(d) return d.rect == CardView.COL.picked end)
eq(picked and picked.x, 107, "the highlight on Stats")
local seeded = CardView.layout(view({ seed = "12345" }))
local seedLabel = small(seeded, "Seed")
eq(seedLabel and seedLabel.y, 80, "the seed: a fourth line")
check(small(seeded, "12345"), "the seed's value")
-- The rank stars.
local function rankStars(list, rank)
  local pale = CardView.paler(CardView.BANDS[rank])
  local lit, dim = 0, 0
  for _, d in ipairs(list) do
    if d.glyph == CardView.STAR then
      if d.colour[1] == pale[1] and d.colour[2] == pale[2] and d.colour[3] == pale[3] then dim = dim + 1 else lit = lit + 1 end
    end
  end
  return lit, dim
end
local lit, dim = rankStars(hub, 0)
eq(lit .. "/" .. dim, "0/4", "no rank: four dim stars")
lit, dim = rankStars(CardView.layout(view({ rank = { hof = true, dex = true } })), 2)
eq(lit .. "/" .. dim, "12/2", "two earned: two stars (each with its outline), two dim")
local all = CardView.layout(view({ rank = { hof = true, badges = true, dex = true, completion = true } }))
eq(CardView.rankCount(view({ rank = { hof = true, badges = true, dex = true, completion = true } })), 4, "all four")
local function band(list, rank)
  return find(list, function(d) return d.rect == CardView.BANDS[rank] end)
end
check(band(all, 4), "all four: the band's base")
local stripes = 0
for _, d in ipairs(all) do if d.rect and d.w == 1 and d.y >= 3 and d.y < 19 then stripes = stripes + 1 end end
eq(stripes, 158, "all four: a rainbow, one column per pixel")
local plain = 0
for _, d in ipairs(hub) do if d.rect and d.w == 1 then plain = plain + 1 end end
eq(plain, 0, "no rainbow before")
check(band(hub, 0), "no rank: the blue band")
check(band(CardView.layout(view({ rank = { hof = true, dex = true } })), 2), "two: the silver band")
for r2 = 0, 4 do check(CardView.BANDS[r2], "a band colour for rank " .. r2) end
local ranks = Screen.rank({ records = { list = { { key = "champion", met = true }, { key = "dex", met = false } } },
  stats = { total = 100 } }, false)
check(ranks.hof and not ranks.dex and not ranks.badges and ranks.completion, "the ranks from the marks and the total")
check(Screen.rank({}, true).completion, "the 100% prize already given")
for _, d in ipairs(seeded) do
  if d.small and d.y and d.y < CardView.LICENCE_END and d.y > 20 then
    check(d.y + SmallFont.HEIGHT <= CardView.LICENCE_END, "inside the licence: " .. d.small)
  end
end
check(small(hub, "Open") and small(hub, "Close"), "the hints")
-- A long name: the game's 7 letters fit before the right edge.
local long = CardView.layout(view({ name = "ABCDEFG" }))
local nameEntry = find(long, function(d) return d.text == "ABCDEFG" end)
check(nameEntry.x + 7 * 8 <= 158, "seven letters fit")

-- ------------------------------------------------------------ Badges

local badges = CardView.layout(view({ screen = "badges" }))
check(small(badges, "BADGES"), "the card's title")
check(small(badges, "14/20"), "the band's number")
check(small(badges, "8/8") and small(badges, "8/8").colour == CardView.COL.gold, "a full row in gold")
check(small(badges, "5/8").colour == CardView.COL.grey, "a row not full in grey")
local calls = 0
for _, d in ipairs(badges) do if d.call == "badge" then calls = calls + 1 end end
eq(calls, 14, "a badge drawn per one won")
check(find(badges, function(d) return d.text == "Falkner" end), "the footer: Falkner")
check(small(badges, "Violet City Gym"), "the footer: his gym")
check(small(badges, "Zephyr Badge"), "the footer: his badge")
check(small(badges, "Flying"), "the footer: the type's pill")
check(find(badges, function(d) return d.call == "face" end), "the footer: his face")
-- The cursor on a badge not won: "???" and the town, no face.
local unwon = CardView.layout(view({ screen = "badges", cursor = { row = 2, col = 6 } }))
check(find(unwon, function(d) return d.text == "???" end), "a badge not won: ???")
check(small(unwon, "Saffron City"), "a badge not won: the town")
check(not find(unwon, function(d) return d.call == "face" end), "a badge not won: no face")
-- Blue: no pill.
local blue = mid.rows[2].slots[8]
blue.won = true
local blueCard = CardView.layout(view({ screen = "badges", cursor = { row = 2, col = 8 } }))
check(small(blueCard, "Earth Badge") and not small(blueCard, "Normal"), "Blue: his badge, no pill")
blue.won = false
-- A new save: one row, the footer in its place.
local newCard = CardView.layout(view({ screen = "badges", badges = fresh }))
local rule = find(newCard, function(d) return d.rect == CardView.COL.rule and d.w == 152 end)
eq(rule and rule.y, CardView.FOOTER_Y, "the footer keeps its place with one row")
check(small(newCard, "0/8"), "a new save: 0/8")
-- Every entry on the screen.
for _, list in ipairs({ hub, badges, unwon, seeded }) do
  for _, d in ipairs(list) do
    if d.small then
      check(d.x >= 0 and d.x + SmallFont.width(d.small) <= 160, "on screen: " .. d.small)
    end
  end
end

-- ------------------------------------------------------------ Records and Stats

local recs = CardView.layout(view({ screen = "records" }))
check(small(recs, "Records") and small(recs, "Challenges"), "the two titles")
check(small(recs, "1/2") and small(recs, "1/1"), "their counts")
eq(small(recs, "Champion").colour, CardView.COL.ink, "a record met in ink")
eq(small(recs, "Badges").colour, CardView.COL.unmet, "a record not met in grey")
local stats = CardView.layout(view({ screen = "stats" }))
check(small(stats, "Counters") and small(stats, "Completion"), "the two columns")
check(small(stats, "412") and small(stats, "142/289"), "a counter and a part")
check(small(stats, "37%"), "the total in the band")

-- The memorial: the hint, the list, its scroll.
local function fallen(n)
  local out = {}
  for i = 1, n do out[i] = { name = "MON" .. i, level = i } end
  return out
end
check(not small(recs, "Memorial 0"), "no fallen: no memorial hint")
local function withFallen(n, extra)
  local v = view(extra)
  v.records.fallen = fallen(n)
  return v
end
check(small(CardView.layout(withFallen(3, { screen = "records" })), "Memorial 3"), "three fallen: the hint")
local mem = CardView.layout(withFallen(3, { screen = "memorial" }))
check(small(mem, "MEMORIAL") and small(mem, "MON1") and small(mem, "Lv3"), "the memorial: names and levels")
check(not find(mem, function(d) return d.glyph == CardView.UP or d.glyph == CardView.DOWN end), "three: no arrows")
mem = CardView.layout(withFallen(0, { screen = "memorial" }))
check(small(mem, "0") and not small(mem, "MON1"), "none: an empty list")
local ten = CardView.layout(withFallen(10, { screen = "memorial" }))
check(small(ten, "MON10") and not find(ten, function(d) return d.glyph == CardView.DOWN end), "ten fit")
local twelve = CardView.layout(withFallen(12, { screen = "memorial", scroll = 0 }))
check(not small(twelve, "MON11") and find(twelve, function(d) return d.glyph == CardView.DOWN end),
  "twelve: an arrow down")
eq(CardView.clampScroll(5, 12), 2, "the scroll stops at the last ten")
eq(CardView.clampScroll(-1, 12), 0, "and at the top")
eq(CardView.clampScroll(3, 4), 0, "four: no scroll")
twelve = CardView.layout(withFallen(12, { screen = "memorial", scroll = 2 }))
check(small(twelve, "MON12") and not small(twelve, "MON2") and find(twelve, function(d) return d.glyph == CardView.UP end),
  "scrolled: the last, an arrow up")
for _, d in ipairs(twelve) do
  if d.small then check(d.y + SmallFont.HEIGHT <= CardView.CARD_END or d.y == CardView.HINT_Y, "in the card: " .. d.small) end
end

-- Summit's star.
local starred = view({ screen = "records" })
starred.records.list2[1].star = true
check(small(CardView.layout(starred), "★"), "Summit's star after its name")
eq(Screen.summitStar({ gleamingFinale = { won = true, wonNo = true } }), true, "won answering NO")
eq(Screen.summitStar({ gleamingFinale = { won = true } }), false, "won answering YES")

-- Completion's bars and stars.
local full = view({ screen = "stats" })
full.stats.parts = { { label = "Story", done = 4, all = 4, full = true }, { label = "Items", done = 0, all = 351 },
  { label = "Decor", done = 1, all = 55 } }
local fl = CardView.layout(full)
local golds, stars = 0, 0
for _, d in ipairs(fl) do
  if d.rect == CardView.COL.gold then golds = golds + 1 end
  if d.small == "★" then stars = stars + 1 end
end
eq(golds, 1, "a full part's bar in gold")
eq(stars, 1, "and its star")
local tracks = 0
for _, d in ipairs(fl) do if d.rect == CardView.COL.track then tracks = tracks + 1 end end
eq(tracks, 3, "a bar per part")
check(find(fl, function(d) return d.rect == CardView.COL.purple and d.w == 2 end), "1/55: at least two pixels")

local marks = Screen.marks({ LIST = { { "a", "A" }, { "b", "B" } }, LIST2 = { { "c", "C" } } }, { b = true }, {})
eq(marks.met1, 1, "one record met")
eq(marks.met2, 0, "no challenge met")
eq(marks.list[2].met, true, "B met")

local Counters = { LIST = { { "trainerWins", "Trainers" }, { "playTime", "Time" } },
  value = function(_, key) return key == "trainerWins" and 9 or "1:00" end }
local counted = Screen.counters(Counters, {}, function(_, v) return v .. "/10" end)
eq(#counted, 1, "Time left out")
eq(counted[1].value, "9/10", "the next tier")

print(("trainer card: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
