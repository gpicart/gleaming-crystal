-- Phase 29, PR 4, and the category prizes: COMPLETION's prizes
-- (cart/runtime/CompletionPrizes.lua).
--   luajit tests/polished_cart_prizes_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart completion prizes")
local check, eq = S.check, S.eq

local Prizes = require("cart.runtime.CompletionPrizes")
local Completion = require("cart.runtime.Completion")

-- The total: only 100% since the category prizes (docs/dev/category-prizes-plan.md).
local save = {}
eq(Prizes.waiting(save, 25), nil, "25%: the total pays nothing now")
eq(Prizes.waiting(save, 99), nil, "99%: nothing")
eq(Prizes.waiting(save, 100), 100, "100%: the star")
eq(Prizes.give(save, 25, {}), nil, "the old 25% prize is gone")

local said, got = {}, {}
local function env()
  said, got = {}, {}
  return {
    say = function(t) said[#said + 1] = t end,
    giveItem = function(id, n) got[#got + 1] = id .. "x" .. n; return id, true end,
    plural = function(name, n) return n > 1 and name .. "S" or name end,
  }
end
Prizes.give(save, 100, env())
eq(table.concat(got, ","), "GOLD_BOTTLE_CAPx1", "100%: a Gold Bottle Cap (phase 30)")
eq(save.cartBattlePoints, 50, "50 BP")
local star = false
for _, t in ipairs(said) do if t == Prizes.TEXT.star then star = true end end
check(star, "and the star said")
check(Prizes.given(save, 100), "the star on the card")
eq(Prizes.waiting(save, 100), nil, "all given")

-- An old save that took 25 and 75 keeps them; 50 is not owed.
local old = { gleamingPrizes = { [25] = true, [75] = true } }
eq(Prizes.waiting(old, 80), nil, "an old save at 80%: nothing from the total")

-- The categories.
local function rows(t)
  local out = {}
  for _, key in ipairs(Prizes.ROW_ORDER) do
    local r = t[key] or { 0, 10 }
    local pct = r[2] > 0 and math.min(100, math.floor(100 * r[1] / r[2])) or 100
    out[#out + 1] = { key = key, done = r[1], all = r[2], pct = pct }
  end
  return out
end
local function keys(list)
  local out = {}
  for _, o in ipairs(list) do out[#out + 1] = o.key .. o.mark end
  return table.concat(out, ",")
end
for _, key in ipairs(Prizes.ROW_ORDER) do
  check(Prizes.ROWS[key] and Prizes.ROW_TEXT[key], key .. ": prizes and a line")
  for _, mark in ipairs(Prizes.rowMarks(key)) do
    check(Prizes.ROWS[key][mark], key .. " " .. mark .. ": a prize")
  end
end
eq(#Prizes.rowMarks("dex"), 4, "Pokedex, a long row: four marks")
eq(#Prizes.rowMarks("story"), 2, "Story, a short row: two marks")
save = {}
eq(keys(Prizes.rowsOwed(save, rows({}))), "", "a new save: nothing")
eq(keys(Prizes.rowsOwed(save, rows({ dex = { 26, 100 } }))), "dex25", "26% of the dex: 25")
eq(keys(Prizes.rowsOwed(save, rows({ dex = { 80, 100 }, badges = { 8, 16 } }))), "dex25,dex50,dex75,badges50",
  "a save past several marks of two rows: all of them, the page's order")
eq(keys(Prizes.rowsOwed(save, rows({ badges = { 7, 16 }, story = { 1, 4 } }))), "", "short rows: nothing under 50")
eq(keys(Prizes.rowsOwed(save, rows({ items = { 0, 0 } }))), "", "a row with nothing to count pays nothing")

-- One call, everything.
local given = Prizes.giveRows(save, rows({ dex = { 80, 100 }, decor = { 30, 100 }, badges = { 16, 16 } }), env())
eq(keys(given), "dex25,dex50,dex75,badges50,badges100,decor25", "one go: six prizes")
eq(#got, 4 + 4 + 1 + 2 + 3, "the items: four stones, three stones + egg, a Master Ball, the badges' two sets")
eq(got[9], "MASTER_BALLx1", "75% of the dex: a Master Ball")
eq(got[10], "ABILITY_CAPx1", "half the badges: an Ability Capsule")
eq(got[11], "EXP_CANDY_Lx3", "half the badges: three Exp. Candy L")
eq(got[12], "MASTER_BALLx1", "all the badges: a Master Ball")
eq(got[13], "ABILITYPATCHx1", "all the badges: an Ability Patch")
eq(got[14], "GOLD_BOTTLE_CAPx1", "all the badges: a Gold Bottle Cap")
eq(save.cartBattlePoints, 10, "Decor 25%: 10 BP")
check(Prizes.rowGiven(save, "dex", 75), "marked given")
eq(keys(Prizes.rowsOwed(save, rows({ dex = { 80, 100 }, decor = { 30, 100 } }))), "", "never twice")
local plural = false
for _, t in ipairs(said) do if t:find("3 EXP_CANDY_LS", 1, true) then plural = true end end
check(plural, "a count above one pluralized")

-- EXTRAS Off: Facility of two cells, one done = 50%.
local base = {
  caught = 63, species = 252, badges = 16, orangeBadges = 0,
  trainers = { 300, 600 }, items = { 100, 200 }, decor = { 10, 55 },
  marks = { tower = true }, marks2 = {}, list = {}, list2 = {}, hof = true, red = false,
}
base.extras = false
eq(keys(Prizes.rowsOwed({}, Completion.rows(base))),
  "dex25,badges50,badges100,trainers25,trainers50,items25,items50,facility50,story50",
  "EXTRAS Off: the rows' own denominators")
base.extras = true
eq(keys(Prizes.rowsOwed({}, Completion.rows(base))), "dex25,badges50,trainers25,trainers50,items25,items50",
  "EXTRAS On: more to do for the same marks")

-- A full bag: the PC, said, for a category too.
save = {}
local e = env()
e.giveItem = function(id) return id, false end
Prizes.giveRow(save, "story", 50, e)
eq(said[#said], Prizes.TEXT.full, "a full bag: sent to the PC")

-- The drivers written before: no category prize at all.
Prizes.state.rowsOff = true
eq(#Prizes.rowsOwed({}, rows({ dex = { 100, 100 } })), 0, "rowsOff: nothing owed")
Prizes.state.rowsOff = nil

-- The call: into the slot when empty, never over another.
local slot = 0
local phone = {
  hasSpecialCall = function() return slot ~= 0 end,
  queueSpecialCall = function(_, id) slot = id end,
}
check(not Prizes.ring({}, phone, 0), "nothing owed: no call")
check(Prizes.ring({}, phone, 2) and slot == Prizes.CALL_ID, "owed: Elm's call queued")
slot = 9
check(not Prizes.ring({}, phone, 2) and slot == 9, "a ROM call waiting: left alone")


-- Every line fits.
local Rivals = require("cart.runtime.Rivals")
local lines = {}
for k, text in pairs(Prizes.TEXT) do lines[k] = text end
for k, text in pairs(Prizes.ROW_TEXT) do lines["row " .. k] = text end
for k, text in pairs(lines) do
  local errs = Rivals.lineErrors((text:gsub("%%d", "100"):gsub("%%s", "WWWWWWWWWWWW")))
  eq(#errs, 0, "the line " .. k .. " fits (" .. tostring(errs[1]) .. ")")
end
-- None of the prizes is a row of COMPLETION: no decoration.
for mark, prize in pairs(Prizes.LIST) do
  check(prize.deco == nil, mark .. ": no decoration")
end
for key, marks in pairs(Prizes.ROWS) do
  for mark, prize in pairs(marks) do check(prize.deco == nil, key .. " " .. mark .. ": no decoration") end
end

-- Elm is the one in his lab.
local world = { map = { id = "ELMS_LAB" } }
check(Prizes.isElm(world, { def = { sprite = "SPRITE_ELM", scriptKey = 1 } }), "Elm in his lab")
check(not Prizes.isElm(world, { def = { sprite = "SPRITE_SCIENTIST", scriptKey = 1 } }), "not his aide")
check(not Prizes.isElm({ map = { id = "NEW_BARK_TOWN" } }, { def = { sprite = "SPRITE_ELM", scriptKey = 1 } }),
  "not Elm elsewhere")

S.finish()
