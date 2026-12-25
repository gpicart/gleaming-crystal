-- The move tutors teach for free (cart/runtime/FreeTutors.lua): their leaf
-- rows become the cart's, their lines lose the price, the leaves stay.
--   luajit tests/polished_cart_free_tutors_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys
local IRON_HEAD, DOUBLE_EDGE = PLACE["Text_Route4TutorIronHead"], PLACE["Text_SafariZoneNorthTutorDoubleEdge"]

local S = require("tests.harness").suite("polished cart free tutors")
local check, eq = S.check, S.eq

local FreeTutors = require("cart.runtime.FreeTutors")

-- Polished's numbers: 225 Silver Leaf, 226 Gold Leaf, 228 Bottle Cap.
local NAMES = { [225] = "SILVER_LEAF", [226] = "GOLD_LEAF", [228] = "BOTTLE_CAP" }
local function nameOf(n) return NAMES[n] end

-- ------------------------------------------------------------ the scripts
-- A tutor's shape (Route 4's Iron Head), the Move Maniac's, and Mr. Hyper's.
local scripts = {
  ["21:7ced"] = { { op = "writetext", text = IRON_HEAD }, { op = "waitbutton" },
    { op = "checkitem", item = 225, args = { 225 } }, { op = "iffalsefwd", script = "21:7d08" },
    { op = "special", special = "Special_MoveTutor" } },
  ["21:7d0b"] = { { op = "takeitem", item = 225, quantity = 1, args = { 225, 1 } },
    { op = "jumpopenedtext", text = "21:7f25" } },
  ["29:705c"] = { { op = "checkitem", item = 226, args = { 226 } } },
  ["29:707d"] = { { op = "takeitem", item = 226, quantity = 1, args = { 226, 1 } } },
  ["46:7e21"] = { { op = "checkitem", item = 228 }, { op = "takeitem", item = 228, quantity = 1 } },
  movements = 3,
  odd = { 7, "x" },
}
eq(FreeTutors.patchScripts(scripts, nameOf), 4, "four leaf rows")
eq(scripts["21:7ced"][3].op, FreeTutors.CHECK_OP, "the tutor's check: the cart's")
eq(scripts["21:7ced"][3].cartFrom.item, 225, "the row it replaced is kept")
eq(scripts["21:7d0b"][1].op, FreeTutors.TAKE_OP, "the tutor's take: the cart's")
eq(scripts["21:7d0b"][2].op, "jumpopenedtext", "the line after it stays")
eq(scripts["29:705c"][1].op, FreeTutors.CHECK_OP, "the Move Maniac's Gold Leaf too")
eq(scripts["29:707d"][1].op, FreeTutors.TAKE_OP, "and his take")
eq(scripts["46:7e21"][1].op, "checkitem", "a Bottle Cap is still asked for")
eq(scripts["46:7e21"][2].op, "takeitem", "and still taken")
eq(FreeTutors.patchScripts(scripts, nameOf), 0, "a second pass finds nothing")
eq(FreeTutors.patchScripts({ a = { { op = "checkitem", item = "SILVER_LEAF" } } }), 1,
  "an id by name needs no numbering")

-- ------------------------------------------------------------ the ops
local OWN = {}
local mod = { game = { data = {
  gen2Scripts = { s = { { op = "checkitem", item = 225, args = { 225 } } } },
  gen2Text = {
    [IRON_HEAD] = "A stand-in line:\none Silver Leaf\12for Iron Head.{DONE}",
    [DOUBLE_EDGE] = "Something else entirely.{DONE}",
  },
} } }
local link = { OWN = OWN, item = function(n) return 99, NAMES[n] end }
FreeTutors.apply(mod, link, nil)
eq(mod.game.data.gen2Scripts.s[1].op, FreeTutors.CHECK_OP, "apply reads the numbering through the link")
local vm = { scriptVar = 0 }
OWN[FreeTutors.CHECK_OP](nil, { vm = vm })
eq(vm.scriptVar, 1, "the check always answers yes")
local before = vm.scriptVar
eq(OWN[FreeTutors.TAKE_OP](nil, { vm = vm }), nil, "the take does nothing")
eq(vm.scriptVar, before, "and leaves the answer alone")

-- ------------------------------------------------------------ the lines
eq(mod.game.data.gen2Text[IRON_HEAD], FreeTutors.TEXTS[IRON_HEAD], "a line naming the leaf is replaced")
eq(mod.game.data.gen2Text[DOUBLE_EDGE], "Something else entirely.{DONE}", "a line that names none is left alone")
eq(FreeTutors.patchTexts(nil), 0, "no text, nothing")

local count = 0
for key, line in pairs(FreeTutors.TEXTS) do
  count = count + 1
  check(key:match("^%x%x:%x%x%x%x$") ~= nil, "an address: " .. key)
  check(not line:find("Leaf") and not line:find("Leaves"), key .. " names no leaf")
  check(line:sub(-6) == "{DONE}", key .. " ends the text")
  for para in (line:gsub("{DONE}$", "") .. "\12"):gmatch("([^\12]*)\12") do
    local rows = 0
    for row in para:gmatch("[^\n]+") do
      rows = rows + 1
      local width = #row:gsub("[\128-\191]", "")
      check(width <= 18, key .. " fits: " .. row)
    end
    check(rows >= 1 and rows <= 2, key .. ": two lines a paragraph at most")
  end
end
eq(count, 28, "28 lines: every tutor's offer and the Move Maniac's two")

S.finish()
