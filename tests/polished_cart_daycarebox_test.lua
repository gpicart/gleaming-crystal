-- The Day-Care and the PC boxes (cart/runtime/DayCareBox.lua).
--   luajit tests/polished_cart_daycarebox_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart day care box")
local check, eq = S.check, S.eq

local DCB = require("cart.runtime.DayCareBox")
local Storage = require("cart.runtime.Storage")
local Breeding = require("src.core.gen2.Breeding")
local BillsPC = require("cart.runtime.ui.BillsPC")
local BoxView = require("cart.runtime.ui.BoxView")
local Boxes = require("src.core.gen2.Boxes")
-- Storage.apply's 20 boxes, put back at the end.
local numBoxes = Boxes.NUM_BOXES
Boxes.NUM_BOXES = Storage.NUM_BOXES

local base = { hp = 40, attack = 45, defense = 40, speed = 56, specialAttack = 35, specialDefense = 35 }
local data = { pokemon = {
  PIDGEY = { name = "PIDGEY", baseStats = base, growthRate = "GROWTH_MEDIUM_SLOW", levelMoves = {},
    eggGroups = { "EGG_FLYING" }, gender = "GENDER_F50" },
  RATTATA = { name = "RATTATA", baseStats = base, growthRate = "GROWTH_MEDIUM_FAST", levelMoves = {},
    eggGroups = { "EGG_GROUND" }, gender = "GENDER_F50" },
} }

local function mon(species, level, extra)
  local m = { species = species, level = level or 10, experience = 1000, hp = 30, maxHp = 30, moves = {}, dvs = {} }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end

local function newSave()
  return {
    player = { name = "GOLD", id = 1, money = 10000 },
    party = { mon("RATTATA") },
    boxes = {},
    currentBox = 1,
  }
end

-- boxed: any non-egg mon in a box.
local save = newSave()
check(not DCB.boxed(save), "empty boxes: nothing boxed")
save.boxes[3] = { mon("PIDGEY", 5, { isEgg = true }) }
check(not DCB.boxed(save), "an egg alone does not count")
save.boxes[5] = { mon("PIDGEY", 12) }
check(DCB.boxed(save), "a Pidgey in Box 5")

-- The refusals.
local function loc(box, slot) return { box = box, slot = slot } end
Breeding.dayCare(save)
eq(DCB.refusal(Breeding, data, save, "man", loc(0, 1), save.party[1]), Breeding.REFUSE_LAST_MON,
  "the party's only Pokémon: the engine's 'only one'")
local egg = Storage.get(save, loc(3, 1))
eq(DCB.refusal(Breeding, data, save, "man", loc(3, 1), egg), Breeding.REFUSE_EGG, "a boxed egg: refused")
local pidgey = Storage.get(save, loc(5, 1))
eq(DCB.refusal(Breeding, data, save, "man", loc(5, 1), pidgey), nil, "a boxed Pidgey with one in the party: fine")
eq(DCB.refusal(Breeding, data, save, "man", loc(5, 1), pidgey.item and pidgey or mon("PIDGEY", 3, { item = "FLOWER_MAIL" })),
  Breeding.REFUSE_MAIL, "mail: refused")

-- Deposit from a box: out of the box, into the man's place.
local ok, got = DCB.deposit(Breeding, data, save, "man", loc(5, 1), {})
check(ok and got == pidgey, "deposited")
eq(#save.boxes[5], 0, "its cell is empty")
check(save.dayCare.man.mon == pidgey and pidgey.boxSlot == nil, "the man has it")
eq(#save.party, 1, "the party untouched")
local ok2, why = DCB.deposit(Breeding, data, save, "man", loc(3, 1), {})
check(not ok2 and why == Breeding.REFUSE_EGG, "the egg stays")

-- Withdraw into a box with a full party.
save.party = { mon("RATTATA"), mon("RATTATA"), mon("RATTATA"), mon("RATTATA"), mon("RATTATA"), mon("RATTATA") }
local money = save.player.money
local okW, back, box = DCB.withdrawToBox(Breeding, data, save, "man")
check(okW, "taken back: " .. tostring(back))
eq(box, 1, "into the active box")
eq(#save.party, 6, "the party still six")
check(save.dayCare.man.mon == nil, "the man's place empty")
check(save.boxes[1][1] == back and back.boxSlot == 1, "in Box 1, cell 1")
check(save.player.money < money, "the fee paid")
check(back.hp == back.maxHp, "healed")

-- The active box full: the next with room.
save.dayCare.man.mon = mon("PIDGEY", 20)
save.boxes[1] = {}
for i = 1, Storage.MONS_PER_BOX do save.boxes[1][i] = mon("RATTATA") end
local _, _, box2 = DCB.withdrawToBox(Breeding, data, save, "man")
eq(box2, 2, "Box 1 full: Box 2")

-- Every box full: refused, nothing moved.
save.dayCare.man.mon = mon("PIDGEY", 20)
for b = 1, Storage.NUM_BOXES do
  save.boxes[b] = {}
  for i = 1, Storage.MONS_PER_BOX do save.boxes[b][i] = mon("RATTATA") end
end
local okF, whyF = DCB.withdrawToBox(Breeding, data, save, "man")
check(not okF and whyF == Breeding.REFUSE_PARTY_FULL, "all full: the engine's refusal")
check(save.dayCare.man.mon ~= nil, "still at the Day-Care")

-- The lines.
eq(DCB.sentLine(nil, "PIDGEY", "BOX 2"), "PIDGEY was\nsent to BOX 2.", "sent line (fallback)")
local pages = DCB.pcPages({ { "a", "b" }, { "c" } })
eq(pages[1], "a\nb", "pages as the PC's")
eq(pages[2], "c", "one-line page")

-- The PC's pick mode.
local ctx = { pcUi = {} }
local function input(key) return { wasPressed = function(_, k) return k == key end } end
local game = { save = newSave(), data = {} }
game.save.party = { mon("RATTATA"), mon("RATTATA") }
game.save.boxes[1] = { mon("PIDGEY", 7) }
local chosen, cancelled, checked
local pc = BillsPC.new(ctx, game, { pick = {
  startParty = true,
  check = function(l, _m) checked = l; if l.box == 0 and l.slot == 2 then return { "No." } end end,
  onChoose = function(l, m) chosen = { l, m } end,
  onCancel = function() cancelled = true end,
} })
eq(pc.mode, BillsPC.PICK, "the pick mode")
eq(pc.pos, BillsPC.PARTY_ROW * 16, "starts on the party")
pc.playSfx = function() end
game.input = input("select"); pc:update()
eq(pc.mode, BillsPC.PICK, "SELECT does not change mode")
game.input = input("right"); pc:update()
game.input = input("a"); pc:update()
check(pc.text and pc.text.pages[1] == "No." and not chosen, "a refusal said on the PC")
game.input = input("a"); pc:update()
check(pc.text == nil and not pc.closed, "the PC stays open")
pc.pos = 0x10
game.input = input("a"); pc:update()
check(chosen and chosen[1].box == 1 and chosen[1].slot == 1 and chosen[2].species == "PIDGEY",
  "the boxed Pidgey chosen")
check(pc.closed, "closed after the pick")
local pc2 = BillsPC.new(ctx, game, { pick = { onCancel = function() cancelled = true end } })
eq(pc2.pos, BillsPC.FIRST, "without startParty: the box's first cell")
game.input = input("b"); pc2:update()
check(cancelled and pc2.closed, "B cancels")
local pill = BoxView.pill(BillsPC.PICK)
check(pill.label == "Day-Care" and pill.selX == nil, "the pill: Day-Care, no SEL")
check(BoxView.pill(0).selX ~= nil, "the other modes keep SEL")

Boxes.NUM_BOXES = numBoxes
S.finish()
