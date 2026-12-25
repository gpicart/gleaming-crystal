-- The Tree Mallet (cart/runtime/TreeMallet.lua, docs/dev/tree-mallet-plan.md):
-- its item record and icon, the Ilex Forest tutor's offer, the tutor's two
-- script commands, and the world's tree arm on a stand-in World (the
-- mallet's question and line, no picture, the question once a map).
-- FieldMoveRules.malletUser is in polished_cart_fieldmoves_test.lua.
--   luajit tests/polished_cart_tree_mallet_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local PLACE = require("cart.runtime.RomPlaces").keys

local S = require("tests.harness").suite("polished cart tree mallet")
local check, eq = S.check, S.eq

-- ------------------------------------------------------------ a stand-in World
-- The engine's tree arm, as src/world/gen2/World.lua writes it, recording
-- what it showed.
local log = {}
local World = {}
function World.isHeadbuttTree(coll) return coll == 0x15 end
function World.cellCollisionAcross(_, _, x) return x == 9 and 0 or 0x15 end
function World.romLine(_, label) return "[" .. label .. "]" end
function World.showText(_, body, onDone)
  log[#log + 1] = body
  if onDone then onDone() end
end
function World:askYesNo(fn)
  log[#log + 1] = "yesno"
  fn(self.answer ~= false)
end
function World:partyMoveUser() return self.user end
function World:tryHeadbuttOW(cx, cy)
  if not World.isHeadbuttTree(self:cellCollisionAcross(self.map, cx, cy)) then return false end
  local mon = self:partyMoveUser("HEADBUTT")
  if not mon then return false end
  self:showText(self:romLine("_AskHeadbuttText"), function()
    self:askYesNo(function(yes) if yes then self:runHeadbutt(cx, cy, mon) end end)
  end)
  return true
end
function World:runHeadbutt(_, _, mon)
  log[#log + 1] = "mon:" .. tostring(mon and mon.species)
  self:showText(self:romLine("_UseHeadbuttText"))
  log[#log + 1] = "shake"
end
package.loaded["src.world.gen2.World"] = World

local TreeMallet = require("cart.runtime.TreeMallet")
local Items = require("cart.runtime.Items")
local ItemIcon = require("cart.runtime.ui.ItemIcon")

-- ------------------------------------------------------------ the item
local polished = {
  RARE_BONE = { index = 120, name = "Rare Bone", price = 10000, pocket = "ITEM",
    fieldMenu = "ITEMMENU_NOUSE", battleMenu = "ITEMMENU_NOUSE", description = "A bone." },
  POTION = { index = 18, name = "Potion", price = 200, pocket = "MEDICINE" },
  keyItems = { BICYCLE = { index = 1, name = "Bicycle", description = "A bike." } },
}
local records = Items.records(polished, {}, function() return nil end)
local mallet, at, boneAt
for i, e in ipairs(records) do
  if e.id == "TREE_MALLET" then mallet, at = e.record, i end
  if e.id == "RARE_BONE" then boneAt = i end
end
check(mallet ~= nil, "the Tree Mallet is registered")
check(at > boneAt, "after Polished's items, so no index of theirs moves")
eq(mallet.name, "Tree Mallet", "its name")
check(#mallet.name <= 12, "twelve letters at most")
eq(mallet.pocket, "KEY_ITEM", "the Key Items pocket")
eq(mallet.canToss, false, "not tossable")
eq(mallet.price, 0, "no price")
eq(mallet.fieldMenu, "ITEMMENU_NOUSE", "no use from the bag")
eq(mallet.battleMenu, "ITEMMENU_NOUSE", "nor in battle")
eq(mallet.polishedId, nil, "not one of Polished's")
eq(mallet.description, "A mallet to shake\nHeadbutt trees.", "the plan's description")
for line in mallet.description:gmatch("[^\n]+") do check(#line <= 18, "description line fits: " .. line) end
local ui = { itemIcons = { RARE_BONE = "RareBoneIcon" }, keyItemIcons = {}, keyItemColors = {} }
local icon = ItemIcon.lookup(ui, {}, mallet)
eq(icon and icon.label, "RareBoneIcon", "a key item of the cart's draws its picture too")
eq(icon and icon.colors[2][1], 197, "in the Old Rod's wood")
local keyUi = { keyItemIcons = { BICYCLE = "BicycleIcon" }, keyItemColors = { BICYCLE = { { 1, 1, 1 }, { 2, 2, 2 } } } }
local bike = ItemIcon.lookup(keyUi, {}, { id = "BICYCLE", polishedId = "BICYCLE", pocket = "KEY_ITEM" })
eq(bike and bike.label, "BicycleIcon", "Polished's key items keep theirs")

-- ------------------------------------------------------------ the tutor
local function offer()
  return {
    { op = "writetext", text = PLACE["Text_IlexForestTutorHeadbutt"] }, { op = "waitbutton" },
    { op = "checkitem", item = 225 },
    { op = "special", special = "Special_MoveTutor" },
  }
end
local scripts, text = { [TreeMallet.OFFER] = offer() }, {}
eq(TreeMallet.patchScripts(scripts, text), true, "the offer is found")
eq(scripts[TreeMallet.MOVED][1].text, PLACE["Text_IlexForestTutorHeadbutt"], "his offer moved, whole")
local rows = scripts[TreeMallet.OFFER]
eq(rows[1].op, TreeMallet.CHECK_OP, "the bag first")
eq(rows[2].op, "iftrue", "with a mallet")
eq(rows[2].script, TreeMallet.MOVED, "straight to the offer")
eq(rows[5].op, TreeMallet.GIVE_OP, "without one, the mallet")
eq(rows[#rows].op, "continue", "then the offer")
eq(rows[#rows].script, TreeMallet.MOVED, "the same offer")
for _, line in pairs(TreeMallet.TEXT) do
  check(text[line.key] ~= nil, "his line " .. line.key)
  for row in line.text:gsub("{%u+}", ""):gmatch("[^\n\11\12]+") do
    check(#row <= 18, "fits the box: " .. row)
  end
end
for label, line in pairs(TreeMallet.LINES) do
  for row in line:gsub("{PLAYER}", "PLAYERX"):gsub("{%u+}", ""):gmatch("[^\n\11\12]+") do
    check(#row <= 18, label .. " fits the box: " .. row)
  end
end
eq(TreeMallet.patchScripts(scripts, text), false, "patched once: the moved offer is not patched again")
eq(TreeMallet.patchScripts({ [TreeMallet.OFFER] = { { op = "writetext", text = "2a:0000" } } }), false,
  "a ROM whose offer moved is left alone")
eq(TreeMallet.patchScripts(nil), false, "no scripts")

eq(TreeMallet.has({ inventory = { TREE_MALLET = 1 } }), true, "in the bag")
eq(TreeMallet.has({ inventory = {} }), false, "not in the bag")
eq(TreeMallet.has(nil), false, "no save")

eq(TreeMallet.label("_UseHeadbuttText", true), TreeMallet.USE, "the mallet's use line")
eq(TreeMallet.label("_AskHeadbuttText", true), TreeMallet.ASK, "the mallet's question")
eq(TreeMallet.label("_UseHeadbuttText", false), "_UseHeadbuttText", "the move's own line")
eq(TreeMallet.label("_UseCutText", true), "_UseCutText", "no other line")

-- ------------------------------------------------------------ apply
local save = { inventory = {}, party = {} }
local data = { text = {}, gen2Scripts = { [TreeMallet.OFFER] = offer() }, gen2Text = {},
  items = { TREE_MALLET = { index = 300 } } }
local OWN, given = {}, {}
local link = { OWN = OWN, call = function(_, _, op, args, row)
  given[#given + 1] = { op = op, item = row.item, args = args }
end }
local mod = { game = { save = save, data = data }, events = { on = function() end } }
eq(TreeMallet.apply(mod, link, nil), true, "applied, the offer patched")
check(data.text[TreeMallet.ASK] ~= nil and data.text[TreeMallet.USE] ~= nil, "the tree's lines are in the text")

local vm = {}
OWN[TreeMallet.CHECK_OP](nil, { vm = vm })
eq(vm.scriptVar, 0, "no mallet: the check answers 0")
OWN[TreeMallet.GIVE_OP](nil, { vm = vm })
eq(given[1] and given[1].op, "verbosegiveitem", "the engine's give")
eq(given[1] and given[1].item, 300, "on the mallet's own index")
save.inventory.TREE_MALLET = 1
OWN[TreeMallet.CHECK_OP](nil, { vm = vm })
eq(vm.scriptVar, 1, "with it: 1, no second mallet")

-- The tree.
local magikarp = { species = "MAGIKARP", moves = { { id = "SPLASH" } } }
local heracross = { species = "HERACROSS", moves = { { id = "HEADBUTT" } } }
local w = setmetatable({ map = {}, player = {} }, { __index = World })

w.user = nil
eq(w:tryHeadbuttOW(3, 3), false, "nobody: the A press does nothing")
eq(#log, 0, "not even a line")

w.user = magikarp
eq(w:tryHeadbuttOW(3, 3), true, "the mallet takes the press")
eq(log[1], "[" .. TreeMallet.ASK .. "]", "its own question")
eq(log[2], "yesno", "then YES/NO")
eq(log[3], "mon:nil", "the engine's Headbutt with no mon: no picture, no cry")
eq(log[4], "[" .. TreeMallet.USE .. "]", "its own line")
eq(log[5], "shake", "and the shake")
eq(w.cartTreeMallet, nil, "the mark is gone after the swing")

log = {}
eq(w:tryHeadbuttOW(4, 3), true, "the next tree on the map")
eq(log[1], "mon:nil", "skips the question")
eq(log[2], "[" .. TreeMallet.USE .. "]", "still the mallet's line")

-- A new map: FieldMoveRules' map.entered clears cartAutoFieldMoves.
w.cartAutoFieldMoves = nil
log = {}
w.user = heracross
eq(w:tryHeadbuttOW(3, 3), true, "a mon that knows Headbutt")
eq(log[1], "[_AskHeadbuttText]", "asks the move's question")
eq(log[3], "mon:HERACROSS", "with itself")
eq(log[4], "[_UseHeadbuttText]", "and the move's line")

log = {}
eq(w:tryHeadbuttOW(4, 3), true, "the next tree")
eq(log[1], "mon:HERACROSS", "skips the question for the move too")

w.cartAutoFieldMoves = nil
log = {}
w.user, w.answer = magikarp, false
eq(w:tryHeadbuttOW(3, 3), true, "NO to the mallet")
eq(#log, 2, "the question and the answer only")
eq(w.cartAutoFieldMoves, nil, "no Headbutt: the question stays")

log = {}
eq(w:tryHeadbuttOW(9, 3), false, "not a tree: the engine's arm")

-- The DexNav's call runs World:runHeadbutt with the mon it found.
log = {}
w:runHeadbutt(5, 5, magikarp)
eq(log[1], "mon:nil", "a DexNav call with the mallet: no picture")
eq(log[2], "[" .. TreeMallet.USE .. "]", "the mallet's line")

S.finish()
