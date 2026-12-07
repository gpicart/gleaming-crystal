-- A gift with a full party goes to the PC (cart/runtime/GiftBox.lua, and
-- ScriptLink's `givepoke`, `giveegg`, `givepokemail` and `readvar`).
--   scripts/test.sh, or with its LUA_PATH: luajit tests/polished_cart_giftbox_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart gift box")
local eq = S.eq

local GiftBox = require("cart.runtime.GiftBox")
local ScriptLink = require("cart.runtime.ScriptLink")
local Storage = require("cart.runtime.Storage")
local Boxes = require("src.core.gen2.Boxes")
local Mail = require("src.core.gen2.Mail")
-- Storage.apply's 20 boxes, put back at the end.
local numBoxes = Boxes.NUM_BOXES
Boxes.NUM_BOXES = Storage.NUM_BOXES

local function mon(species, extra)
  local m = { species = species, level = 10, hp = 12, maxHp = 30, moves = {}, dvs = {} }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
local function fullParty()
  local party = {}
  for i = 1, 6 do party[i] = mon("RATTATA", { nickname = "R" .. i }) end
  return party
end
local function fillBox(save, box)
  local list = Storage.list(save, box)
  for i = 1, Storage.MONS_PER_BOX do list[i] = mon("PIDGEY") end
end

-- 1. Where a gift goes.
local save = { party = { mon("RATTATA") }, boxes = {}, currentBox = 3 }
eq(GiftBox.room(save), nil, "room in the party: no box")
save.party = fullParty()
eq(GiftBox.room(save), 3, "a full party: the active box")
fillBox(save, 3)
eq(GiftBox.room(save), 4, "the active box full: the next one")
for box = 1, Storage.NUM_BOXES do fillBox(save, box) end
eq(GiftBox.room(save), false, "every box full: no room anywhere")

-- 2. The line.
local data = { pokemon = { EEVEE = { name = "Eevee", index = 133 }, TOGEPI = { name = "Togepi", index = 175 } } }
save = { party = fullParty(), boxes = {}, currentBox = 1, boxNames = { [2] = "FRIENDS" } }
eq(GiftBox.line(data, save, mon("EEVEE"), 1), "Eevee was\nsent to Box 1.", "the species' name and the box's")
eq(GiftBox.line(data, save, mon("EEVEE", { nickname = "Vee" }), 2), "Vee was\nsent to FRIENDS.",
  "the nickname and the player's box name")
eq(GiftBox.line(data, save, mon("TOGEPI", { isEgg = true, nickname = "EGG" }), 1), "Egg was\nsent to Box 1.", "an Egg")

-- 3. `givepoke` through the link.  The engine's stand-in builds the mon,
-- hands it to the VM's hook and keeps it out of a full party.
local game = { save = save, data = data }
local fakeWorld = { game = game }
local shown, built = {}, 0
local vm = { scriptVar = 0 }
vm.showRaw = function(_, body) shown[#shown + 1] = body end
function vm.givePokeFn(_, level)
  built = built + 1
  local m = mon("EEVEE", { level = level, caught = {}, moves = { { id = "TACKLE" } } })
  if #game.save.party < 6 then game.save.party[#game.save.party + 1] = m end
  return m, false
end
local function next(ctx, op, _, cmd)
  if op == "givepoke" then ctx.vm.givePokeFn(cmd.species, cmd.level, cmd.item) end
  if op == "giveegg" then
    if #game.save.party >= 6 then ctx.vm.scriptVar = 0 return end
    game.save.party[#game.save.party + 1] = mon("TOGEPI", { isEgg = true, nickname = "Egg" })
    ctx.vm.scriptVar = 2
  end
  if op == "givepokemail" then ctx.vm.mailed = (ctx.vm.mailed or 0) + 1 end
  if op == "readvar" then ctx.vm.scriptVar = #game.save.party end
end
local link = ScriptLink.new({
  period = function() return "DAY" end,
  world = function() return fakeWorld end,
  items = {}, engineItems = function() return {} end,
  itemNumbering = { regular = {}, key = {}, machine = {} },
  pokemon = function() return data.pokemon end,
  polishedPokemon = data.pokemon,
  moves = function() return { EXTREMESPEED = { pp = 5 } } end,
  moveOrder = { [245] = "EXTREMESPEED" },
  note = function() end,
})
local ctx = { vm = vm }
local give = { op = "givepoke", species = 133, level = 5, item = 0, trainer = 0, move = 245, args = {} }
link.call(next, ctx, "givepoke", {}, give)
eq(vm.scriptVar, 2, "a full party and a free box: 2, as Polished's givepoke answers")
eq(#save.party, 6, "the party is untouched")
local boxed = Storage.list(save, 1)[1]
eq(boxed and boxed.species, "EEVEE", "the gift is in the active box")
eq(boxed and boxed.hp, 30, "at full HP, as a boxed Pokemon")
eq(boxed and boxed.moves[2] and boxed.moves[2].id, "EXTREMESPEED", "with the script's special move")
eq(boxed and boxed.boxSlot, 1, "on the box's grid")
eq(shown[#shown], "Eevee was\nsent to Box 1.", "and the line says where")
eq(vm.givePokeFn ~= nil and built, 1, "the VM's hook is put back, the mon built once")

-- Its letter goes to the PC's Mailbox, not to the last party member.
link.call(next, ctx, "givepokemail", {}, { op = "givepokemail", mail = { item = "FLOWER_MAIL", message = "HI" } })
eq(vm.mailed, nil, "givepokemail after a boxed gift does not reach the party")
eq(Mail.mailboxCount(save), 1, "the letter is in the Mailbox")
link.call(next, ctx, "givepokemail", {}, { op = "givepokemail", mail = { item = "FLOWER_MAIL", message = "HI" } })
eq(vm.mailed, 1, "a later givepokemail is the engine's again")

-- Room in the party: the engine's own way, 1.
save.party[6] = nil
shown = {}
link.call(next, ctx, "givepoke", {}, give)
eq(vm.scriptVar, 1, "room in the party: 1")
eq(#save.party, 6, "into the party")
eq(#shown, 0, "no line")
eq(#Storage.list(save, 1), 1, "the box is as it was")

-- No room anywhere: nothing is built, 0.
for box = 1, Storage.NUM_BOXES do fillBox(save, box) end
built = 0
link.call(next, ctx, "givepoke", {}, give)
eq(vm.scriptVar, 0, "party and boxes full: 0, the giver's refusal")
eq(built, 0, "and no Pokemon is built")

-- 4. `giveegg`.
save = { party = fullParty(), boxes = {}, currentBox = 2 }
game.save = save
shown = {}
local last = save.party[6]
link.call(next, ctx, "giveegg", {}, { op = "giveegg", species = 175, level = 1, args = {} })
eq(vm.scriptVar, 2, "an Egg with a full party: 2")
eq(#save.party, 6, "the party keeps its six")
eq(save.party[6], last, "the last one back in its place")
eq(Storage.list(save, 2)[1] and Storage.list(save, 2)[1].isEgg, true, "the Egg is in the active box")
eq(shown[#shown], "Egg was\nsent to Box 2.", "and the line says where")
for box = 1, Storage.NUM_BOXES do fillBox(save, box) end
link.call(next, ctx, "giveegg", {}, { op = "giveegg", species = 175, level = 1, args = {} })
eq(vm.scriptVar, 0, "no room anywhere: 0")
eq(#save.party, 6, "the party as it was")

-- 5. The ROM's own party checks: Bill's Eevee passes with a free box,
-- Kenya's (the trainer arm) does not.
local eevee = { op = "readvar", var = 1, args = { 1 } }
local kenya = { op = "readvar", var = 1, args = { 1 } }
local other = { op = "readvar", var = 1, args = { 1 } }
data.gen2Scripts = {
  bill = { eevee, { op = "ifequalfwd", value = 6 }, { op = "givepoke", trainer = 0 } },
  guard = { kenya, { op = "ifequalfwd", value = 6 }, { op = "writetext" }, { op = "givepoke", trainer = 1 } },
  guard2 = { { op = "readvar", var = 1 }, { op = "ifequalfwd", value = 6 }, { op = "givepoke", trainer = 1 } },
  contest = { other, { op = "ifless", value = 6 } },
}
local marks = GiftBox.marks(data.gen2Scripts)
eq(marks[eevee], true, "Bill's check is marked")
eq(marks[kenya], nil, "Kenya's is not")
eq(marks[data.gen2Scripts.guard2[1]], nil, "nor a trainer-arm givepoke right behind its check")
save = { party = fullParty(), boxes = {}, currentBox = 1 }
game.save = save
link.call(next, ctx, "readvar", { 1 }, eevee)
eq(vm.scriptVar, 5, "Bill's check with a free box reads a party with room")
link.call(next, ctx, "readvar", { 1 }, kenya)
eq(vm.scriptVar, 6, "Kenya's check reads the party")
link.call(next, ctx, "readvar", { 1 }, other)
eq(vm.scriptVar, 6, "any other check reads the party")
for box = 1, Storage.NUM_BOXES do fillBox(save, box) end
link.call(next, ctx, "readvar", { 1 }, eevee)
eq(vm.scriptVar, 6, "Bill's check with every box full reads the full party")

-- 6. A script that names the box itself keeps its own line; the active
-- box follows the gift.
local kirk = { op = "givepoke", species = 133, level = 5, item = 0, trainer = 1, args = {} }
local plain = { op = "givepoke", species = 133, level = 5, item = 0, trainer = 0, args = {} }
data.gen2Scripts = {
  mania = { kirk, { op = "iffalse_jumpopenedtext" }, { op = "writetext" }, { op = "iffalsefwd", script = "said" } },
  said = { { op = "special", special = "GetCurBoxName" }, { op = "writetext" } },
  shrine = { plain, { op = "iffalse_jumpopenedtext" } },
}
local st = {}
eq(GiftBox.saysItself(st, data.gen2Scripts, kirk), true, "Kirk's script names the box itself")
eq(GiftBox.saysItself(st, data.gen2Scripts, plain), false, "a plain gift's does not")
save = { party = fullParty(), boxes = {}, currentBox = 1 }
game.save = save
fillBox(save, 1)
shown = {}
link.call(next, ctx, "givepoke", {}, kirk)
eq(vm.scriptVar, 2, "Kirk's gift is boxed")
eq(#shown, 0, "without the cart's line")
eq(#Storage.list(save, 2), 1, "in the next box, the active one being full")
eq(save.currentBox, 2, "which becomes the active box")
link.call(next, ctx, "givepoke", {}, plain)
eq(shown[#shown], "Eevee was\nsent to Box 2.", "a plain gift says its line")

Boxes.NUM_BOXES = numBoxes
S.finish()
