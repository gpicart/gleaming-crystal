-- Phase 28, PR 5: the trainer card's COMPLETION page (cart/runtime/Completion.lua).
--   luajit tests/polished_cart_completion_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart completion")
local check, eq = S.check, S.eq

local Completion = dofile("cart/runtime/Completion.lua")
local LIST = {
  { "champion", "CHAMPION" }, { "badges", "16BADGES" }, { "orange", "ORANGE" }, { "red", "RED" },
  { "hall", "HALL" }, { "arcade", "ARCADE" }, { "tower", "TOWER 21" }, { "factory", "FACTORY" },
}
local LIST2 = { { "monotype", "MONOTYPE" }, { "chain50", "CHAIN 50" } }

local function env(extras)
  return {
    extras = extras, caught = 126, species = 252, badges = 16, orangeBadges = 2,
    trainers = { 300, 600 }, items = { 50, 200 }, decor = { 55, 55 },
    marks = { champion = true, red = true, tower = true, hall = true }, marks2 = { chain50 = true },
    list = LIST, list2 = LIST2, hof = true, red = true, finale = false,
  }
end

local rows = Completion.rows(env(true))
eq(#rows, 8, "eight rows")
local by = {}
for _, row in ipairs(rows) do by[row.key] = row end
eq(by.dex.pct, 50, "the Pokedex at half")
eq(by.badges.all, 20, "with EXTRAS, twenty badges")
eq(by.badges.done, 18, "sixteen and two Orange")
eq(by.trainers.pct, 50, "trainers")
eq(by.items.pct, 25, "items")
check(Completion.full(by.decor), "every decoration: full")
eq(by.records.all, 10, "RECORDS: every mark of both pages")
eq(by.records.done, 5, "five met")
eq(by.facility.all, 4, "four facilities with EXTRAS")
eq(by.facility.done, 2, "the Tower and the Hall")
eq(by.story.all, 4, "four story ends with EXTRAS")
eq(by.story.done, 2, "the Hall of Fame and Red; the Orange badges and the finale not yet")
local sum = 0
for _, row in ipairs(rows) do sum = sum + row.pct end
eq(Completion.total(rows), math.floor(sum / 8), "the total is the mean of the rows")

local off = Completion.rows(env(false))
local o = {}
for _, row in ipairs(off) do o[row.key] = row end
eq(o.badges.all, 16, "EXTRAS Off: sixteen badges")
eq(o.badges.done, 16, "the Orange ones not counted")
eq(o.records.all, 7, "the extras' marks left out (ORANGE, HALL, ARCADE)")
eq(o.facility.all, 2, "the Tower and the Factory only")
eq(o.story.all, 2, "the Hall of Fame and Red only")

-- The lines fit 16 glyphs, the label first and the count at the end.
for _, row in ipairs(rows) do
  local line = Completion.line(row)
  local glyphs = 0
  for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do glyphs = glyphs + 1 end
  eq(glyphs, Completion.WIDTH, row.key .. ": 16 glyphs")
  check(line:sub(1, #row.label) == row.label and line:sub(-#tostring(row.all)) == tostring(row.all),
    row.key .. ": label and count")
end
eq(Completion.line({ label = "POKéDEX", done = 251, all = 253 }), "POKéDEX  251/253", "é counts as one glyph")

-- An empty part counts as done, so a save without one is not held back.
local empty = Completion.rows({ extras = false })
check(#empty == 8 and empty[3].pct == 100, "a part with nothing to do is at 100")

-- MapMarks' landmark lists summed.
local t, i = Completion.marks({ a = { trainers = { 1, 2, 3 }, items = { 4 } }, b = { trainers = { 5 }, items = { 6, 7 } } },
  function(f) return f % 2 == 1 end)
eq(t[1] .. "/" .. t[2], "3/4", "trainers summed")
eq(i[1] .. "/" .. i[2], "1/3", "items summed")

S.finish()
