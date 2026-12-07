-- Another Repel when one wears off (cart/runtime/RepelAgain.lua): which kind
-- it offers, and the wear-off on a stand-in World (the ROM's line, the
-- question naming the repel, YES uses it, NO and an empty bag do nothing).
--   luajit tests/polished_cart_repel_again_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart repel again")
local check, eq = S.check, S.eq

-- ------------------------------------------------------------ a stand-in World
local STEPS = { REPEL = 100, SUPER_REPEL = 200, MAX_REPEL = 250 }
local log = {}
local World = {}
function World:romLine(label, arg)
  local t = self.game.data.text[label]
  return "[" .. label .. (arg and (":" .. arg) or "") .. "]" .. (t and (" " .. t) or "")
end
function World.showText(_, body, onDone)
  log[#log + 1] = body
  if onDone then onDone() end
end
function World:askYesNo(fn)
  log[#log + 1] = "yesno"
  fn(self.answer)
end
function World:useRepel(id)
  local save = self.game.save
  if (save.repelSteps or 0) > 0 then return "repel_active" end
  save.repelSteps = STEPS[id]
  local left = (save.inventory[id] or 1) - 1
  save.inventory[id] = left > 0 and left or nil
  return "repel_used"
end
function World:repelWoreOff()
  self:showText(self:romLine("_RepelWoreOffText"))
end
package.loaded["src.world.gen2.World"] = World

local RepelAgain = require("cart.runtime.RepelAgain")

-- ------------------------------------------------------------ the pick
eq(RepelAgain.pick({ inventory = {} }), nil, "an empty bag offers nothing")
eq(RepelAgain.pick({ inventory = { MAX_REPEL = 2, SUPER_REPEL = 1 } }), "SUPER_REPEL",
  "no kind used yet: the weakest in the bag")
eq(RepelAgain.pick({ cartLastRepel = "MAX_REPEL", inventory = { REPEL = 3, MAX_REPEL = 1 } }), "MAX_REPEL",
  "the kind last used while the bag holds one")
eq(RepelAgain.pick({ cartLastRepel = "MAX_REPEL", inventory = { REPEL = 3, SUPER_REPEL = 1 } }), "REPEL",
  "the kind last used is gone: the weakest left")
eq(RepelAgain.pick({ cartLastRepel = "POTION", inventory = { POTION = 3, SUPER_REPEL = 1 } }), "SUPER_REPEL",
  "a stray last kind is not a repel")
eq(RepelAgain.name({ items = { SUPER_REPEL = { name = "Super Repel" } } }, "SUPER_REPEL"), "Super Repel",
  "the bag's name")

-- ------------------------------------------------------------ the wear-off
RepelAgain.apply({}, nil)

local function world(inv, answer, last)
  local w = setmetatable({ answer = answer, game = {
    data = { text = {}, items = { REPEL = { name = "Repel" }, SUPER_REPEL = { name = "Super Repel" },
      MAX_REPEL = { name = "Max Repel" } } },
    save = { inventory = inv, repelSteps = 0, cartLastRepel = last },
  } }, { __index = World })
  return w
end

-- Using one from the bag remembers its kind.
local w = world({ MAX_REPEL = 2, REPEL = 5 }, true)
eq(w:useRepel("MAX_REPEL"), "repel_used", "the bag's use")
eq(w.game.save.cartLastRepel, "MAX_REPEL", "the kind is remembered")
w.game.save.repelSteps = 0

-- It wears off: the line, the question naming it, YES uses another.
log = {}
w:repelWoreOff()
eq(log[1], "[_RepelWoreOffText]", "the ROM's line first")
eq(log[2], "[_CartUseAnotherRepelText] Use another\nMax Repel?{DONE}", "the question names the repel")
eq(log[3], "yesno", "YES/NO over it")
eq(log[4], "[_ItemUsedText:Max Repel]", "the PACK's used line")
eq(w.game.save.repelSteps, 250, "the steps are a Max Repel's")
eq(w.game.save.inventory.MAX_REPEL, nil, "the last one left the bag")

-- None of that kind left: the weakest the bag holds.
w.game.save.repelSteps = 0
log = {}
w:repelWoreOff()
eq(log[2], "[_CartUseAnotherRepelText] Use another\nRepel?{DONE}", "the fallback is named")
eq(w.game.save.inventory.REPEL, 4, "a Repel was used")
eq(w.game.save.cartLastRepel, "REPEL", "and is now the kind last used")

-- NO: nothing used.
w = world({ SUPER_REPEL = 2 }, false, "SUPER_REPEL")
log = {}
w:repelWoreOff()
eq(#log, 3, "line, question, YES/NO and nothing after")
eq(w.game.save.inventory.SUPER_REPEL, 2, "NO keeps the bag")
eq(w.game.save.repelSteps, 0, "and no steps")

-- An empty bag: the engine's line alone.
w = world({ POTION = 1 }, true, "REPEL")
log = {}
w:repelWoreOff()
eq(#log, 1, "one line")
eq(log[1], "[_RepelWoreOffText]", "the engine's own")
check(w.game.data.text._CartUseAnotherRepelText == nil, "no question written")

S.finish()
