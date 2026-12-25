-- Polished's Cut tree split (cart/runtime/CutTreeAnim.lua) without LOVE: the
-- frames, the tree found by the object the script hid, and the script held
-- for the animation.  The real run is cart/tests/drivers/fieldmoves.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local CutTreeAnim = require("cart.runtime.CutTreeAnim")
local ScriptLink = require("cart.runtime.ScriptLink")
local Addresses = require("cart.runtime.Addresses")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The frames: whole, 2 px apart, then 4 and 8 in turn.
eq(CutTreeAnim.offset(0), 0, "frame 0: the whole tree")
eq(CutTreeAnim.offset(1), 0, "frame 1: the whole tree")
eq(CutTreeAnim.offset(2), 2, "frame 2: 2 px apart")
eq(CutTreeAnim.offset(17), 2, "frame 17: 2 px apart")
eq(CutTreeAnim.offset(18), 4, "frame 18: 4 px")
eq(CutTreeAnim.offset(19), 8, "frame 19: 8 px")
eq(CutTreeAnim.FRAMES, 34, "2 frames, then Cut_WaitAnimSFX's 32")

-- CutDownTree by Polished's address.
eq(ScriptLink.ASM[Addresses.routines.CutDownTree], "CutDownTree", "callasm CutDownTree is the cart's")

-- The NPC the pool keeps for the object.
local npc = { px = 160, py = 432 }
local world = { map = { id = "ILEX_FOREST" }, npcPool = { ILEX_FOREST_obj_7 = npc } }
eq(CutTreeAnim.npcFor(world, { index = 7 }), npc, "the tree's NPC by its pool key")
eq(CutTreeAnim.npcFor(world, { index = 8 }), nil, "no NPC for another object")

-- Nothing hidden, or no LOVE: no animation, and the script is not held.
local waited = 0
local vm = { waitFrames = function(_, n) waited = waited + n end }
check(not CutTreeAnim.run({}, vm), "no hidden object: nothing plays")
eq(waited, 0, "and the script goes on")

-- A started animation steps to its end.
local w = { cartCutTree = { frame = 0 } }
for _ = 1, CutTreeAnim.FRAMES - 1 do CutTreeAnim.step(w) end
check(w.cartCutTree ~= nil, "still playing on its last frame")
CutTreeAnim.step(w)
eq(w.cartCutTree, nil, "over after its frames")

print(("polished_cart_cuttree_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
