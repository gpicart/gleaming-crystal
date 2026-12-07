-- The house's trophy case (docs/dev/house-life-plan.md, PR 5; Trophies.lua,
-- ui/TrophyCase.lua): every trophy's state from a save, the tiers'
-- colours, an empty save, the cursor, the figures, the footer.
--   luajit tests/polished_cart_trophies_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart trophies")
local check, eq = S.check, S.eq

local Trophies = require("cart.runtime.Trophies")
local Case = require("cart.runtime.ui.TrophyCase")
local Figures = require("cart.runtime.ui.TrophyFigures")
local SmallFont = require("cart.runtime.ui.SmallFont")

eq(#Trophies.LIST, 33, "33 trophies")
eq(Trophies.pages(), 3, "three pages")
local keys = {}
for _, t in ipairs(Trophies.LIST) do
  check(not keys[t.key], t.key .. " once")
  keys[t.key] = true
  check(Figures[t.figure] ~= nil, t.name .. " has a figure")
  local rows = Figures[t.figure] or {}
  eq(#rows, 18, t.name .. ": 18 rows")
  for _, r in ipairs(rows) do
    if #r ~= 18 or r:find("[^%.123rwoy]") then check(false, t.name .. ": a row of 18 known inks (" .. r .. ")") end
  end
  check(SmallFont.width(t.what) <= 148, t.name .. "'s line fits (" .. SmallFont.width(t.what) .. " px)")
  check(#t.name <= 9, t.name .. " fits the footer")
  if t.kind == "tier" then check(#t.tiers >= 3, t.name .. " has tiers") end
end
-- Every mark of RECORDS and RECORDS 2 is a trophy but the tiered ones
-- (20 Badges is the Badges trophy's last tier).
local Records = require("cart.runtime.Records")
for _, list in ipairs({ Records.LIST, Records.LIST2 }) do
  for _, r in ipairs(list) do
    local tiered = r[1] == "badges" or r[1] == "badges20" or r[1] == "dex" or r[1] == "shiny"
    check(tiered or keys[r[1]], "RECORDS' " .. r[1] .. " on the shelf")
  end
end

-- The colours.
eq(Trophies.colour(1, 5), "bronze", "tier 1: bronze")
eq(Trophies.colour(4, 5), "platinum", "tier 4 of 5: platinum")
eq(Trophies.colour(5, 5), "crystal", "the last: crystal")
eq(Trophies.colour(4, 4), "crystal", "the last of four: crystal")
eq(Trophies.colour(3, 3), "crystal", "Badges' 20: crystal")
eq(Trophies.colour(0, 5), nil, "none")

-- An empty save: nothing won.
local empty = Trophies.state({}, {})
eq(Trophies.wonCount(empty), 0, "an empty save: nothing")
for _, s in ipairs(empty) do
  check(not s.won and s.colour == nil, s.trophy.name .. " not won")
  if s.trophy.kind == "tier" then check(s.nextAt ~= nil, s.trophy.name .. ": a next tier") end
end

-- A save with things done.
local save = {
  player = { badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true, MINERAL = true,
    GLACIER = true, RISING = true }, kantoBadges = { BOULDER = true } },
  gleamingCounters = { caught = 180, trainerWins = 600, wildKOs = 40, steps = 42000, hatched = 0 },
  gleamingRecords = { shinies = 3 },
  gleamingRedBeaten = true,
  gleamingFinale = { won = true },
  gleamingChallenge = { completed = { solo = true } },
  gleamingCup = { wins = 4 },
  gleamingChallenger = { streak = 2, best = 11 },
}
local env = { hofEntered = true, caught = 137, species = 254, orangeBadges = 0 }
local st = Trophies.state(save, env)
local by = {}
for _, s in ipairs(st) do by[s.trophy.key] = s end
check(by.champion.won and by.champion.colour == "gold", "Champion: a gold mark")
check(by.red.won and by.summit.won and by.solo.won, "Red, Summit, Solo")
check(not by.orange.won and not by.hardcore.won, "not Orange, not Hardcore")
eq(by.badges.value, 9, "nine badges")
eq(by.badges.colour, "bronze", "past eight: bronze")
eq(by.badges.nextAt, 16, "next at 16")
eq(by.dex.value, 137, "the Pokédex: 137")
eq(by.dex.colour, "silver", "137: silver")
eq(by.dex.nextAt, 150, "next at 150")
eq(Trophies.tiersOf(Trophies.LIST[12], env)[5], 254, "the Pokédex's last tier: the species count")
eq(by.caught.colour, "platinum", "180 caught: platinum")
eq(by.trainerWins.colour, "crystal", "600 trainers: crystal")
eq(by.trainerWins.nextAt, nil, "no next tier")
eq(by.wildKOs.colour, "bronze", "40 wild KOs: bronze")
eq(by.hatched.won, false, "none hatched")
eq(by.shinies.value, 3, "three shinies")
eq(by.cups.value, 4, "four cups")
eq(by.defenses.value, 11, "the best defense streak")
eq(by.defenses.colour, "silver", "11 defenses: silver")
eq(by.steps.colour, "silver", "42,000 steps: silver")

-- The footer.
eq(Case.tierLabel(by.champion), "Won", "a mark: Won")
eq(Case.tierLabel(by.orange), "Not yet", "Not yet")
eq(Case.tierLabel(by.caught), "Platinum", "a tier's name")
eq(Case.progress(by.dex), "137/150", "137/150")
eq(Case.progress(by.steps), "42,000/50,000", "with commas")
eq(Case.progress(by.trainerWins), "600", "the last tier: the value alone")
eq(Case.progress(by.champion), nil, "no progress for a mark")

-- The cursor.
local function step(p, i, k) local a, b = Trophies.step(p, i, k) return a .. ":" .. b end
eq(step(1, 1, "right"), "1:2", "right")
eq(step(1, 4, "right"), "2:1", "right off the board: the next page, the first column")
eq(step(1, 8, "right"), "2:5", "same board on the next page")
eq(step(2, 5, "left"), "1:8", "left off the board: the last column before")
eq(step(1, 1, "left"), "1:1", "held at the first")
eq(step(1, 2, "down"), "1:6", "down")
eq(step(1, 10, "down"), "1:10", "held at the bottom")
eq(step(2, 12, "right"), "3:9", "to page 3, its third board")
eq(step(3, 9, "right"), "3:9", "the last trophy holds")
eq(step(3, 5, "down"), "3:9", "page 3 has a third board")
eq(step(3, 6, "down"), "3:6", "with one trophy on it")
eq(step(2, 9, "right"), "2:10", "right on the third board")

-- The layout: the figures in their inks, the cursor, the bar's count.
local list = Case.layout({ states = st, page = 1, index = 12 })
local figs, frame, count = 0, false, false
for _, d in ipairs(list) do
  if d.glyph and d.inks then figs = figs + 1 end
  if d.outline then frame = true end
  if d.small == ("%d/33"):format(Trophies.wonCount(st)) then count = true end
end
eq(figs, 12, "twelve figures on a page")
check(frame and count, "the cursor and the count")
eq(Case.inks(nil)["1"][1], 54, "a silhouette")
eq(Case.inks("crystal")["2"][3], 255, "crystal's blue")
local foot = {}
for _, d in ipairs(list) do if d.small or d.text then foot[#foot + 1] = d.small or d.text end end
local joined = table.concat(foot, "|")
check(joined:find("Pokédex", 1, true) and joined:find("137/150", 1, true) and joined:find("Silver", 1, true),
  "the footer: " .. joined)
local last = Case.layout({ states = st, page = 3, index = 8 })
figs = 0
for _, d in ipairs(last) do if d.glyph and d.inks then figs = figs + 1 end end
eq(figs, 9, "page 3: nine")

S.finish()
