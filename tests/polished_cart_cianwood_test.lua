-- Phase 8, PR 4: Cianwood and the Yellow Forest.  The bridges: the
-- extractor's walk over a `changebridgeblock` routine (src/polished/
-- Scripts.lua, Walker:bridge) and the cart's blocks and scene
-- (cart/runtime/Bridges.lua).  The routines are laid out as Polished's
-- (macros/code.asm, maps/YellowForest.asm, maps/Route47.asm); the addresses
-- are made up.
--   luajit tests/polished_cart_cianwood_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Scripts = require("src.polished.Scripts")
local Bridges = dofile("cart/runtime/Bridges.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A ROM of one bank of code (bank $36) and the four labels.
local BANK = 0x36
local mem = {}
local function put(address, bytes)
  for i, b in ipairs(bytes) do mem[address + i - 1] = b end
end
local rom = {
  data = string.rep("\0", 0x80 * 0x4000),
  byte = function(_, bank, address) return bank == BANK and (mem[address] or 0) or 0 end,
}
local symbols = {
  wOverworldMapBlocks = { 0, 0xc650 }, wWalkingOnBridge = { 1, 0xdc75 },
  BufferScreen = { 0, 0x21d2 }, GenericFinishBridge = { 0, 0x2269 },
}
local walker = Scripts.newWalker({ manifest = { constants = {}, scriptCommands = {} }, rom = rom, symbols = symbols })
local function lo(w) return w % 256 end
local function hi(w) return math.floor(w / 256) end
local function ldBlock(at, block) return { 0x21, lo(at), hi(at), 0x36, block } end
local function concat(...)
  local out = {}
  for _, t in ipairs({ ... }) do for _, b in ipairs(t) do out[#out + 1] = b end end
  return out
end

-- YellowForest_OverheadBridgeAsm: four blocks, then `jp BufferScreen`.
local base = 0xc650
put(0x4c9f, concat(ldBlock(base + 404, 0x9d), ldBlock(base + 405, 0x9e), ldBlock(base + 406, 0x9e),
  ldBlock(base + 407, 0x9f), { 0xc3, 0xd2, 0x21 }))
local over = walker:bridge(BANK, 0x4c9f)
eq(over and #over.blocks, 4, "the overhead routine writes four blocks")
eq(over and over.blocks[1][1], 404, "the first block's offset")
eq(over and over.blocks[4][2], 0x9f, "the last block")
eq(over and over.scene, nil, "and sets no scene")

-- The trigger's inline asm: `xor a`, `jr` to the shared finish, which
-- writes wWalkingOnBridge and the scene and jumps to GenericFinishBridge.
put(0x4cd6, { 0xaf, 0x18, 0x0b })
put(0x4ce4, { 0xea, 0x75, 0xdc, 0xea, 0x3d, 0xda, 0xc3, 0x69, 0x22 })
local inline = walker:bridge(BANK, 0x4cd6)
eq(inline and #inline.blocks, 0, "the overhead trigger's asm writes no block")
eq(inline and inline.scene, 0, "and sets scene 0")
put(0x4cf0, { 0x3e, 0x01, 0x00 })
eq(walker:bridge(BANK, 0x4cf0), nil, "a routine running into another opcode is not a bridge")
put(0x4d00, concat({ 0x3e, 0x01, 0x18 }, { (0x4ce4 - 0x4d04) % 256 }))
local under = walker:bridge(BANK, 0x4d00)
eq(under and under.scene, 1, "`ld a, 1` and a backward jr: scene 1")

-- Route 47's triggers: the blocks and the scene in one routine.
put(0x4e00, concat(ldBlock(base + 0x2bb, 0xe9), ldBlock(base + 0x2bc, 0xe7), { 0xaf, 0x18, 0x10 }))
put(0x4e1d, { 0xea, 0x75, 0xdc, 0xea, 0x24, 0xda, 0xc3, 0x69, 0x22 })
local both = walker:bridge(BANK, 0x4e00)
eq(both and #both.blocks, 2, "a trigger's blocks")
eq(both and both.scene, 0, "and its scene")

-- Not bridges.
put(0x5000, { 0xc9 })
eq(walker:bridge(BANK, 0x5000), nil, "a `ret` routine")
put(0x5010, { 0xc3, 0x00, 0x40 })
eq(walker:bridge(BANK, 0x5010), nil, "a jump elsewhere")
put(0x5020, concat(ldBlock(0xd000, 1), { 0xc3, 0xd2, 0x21 }))
eq(walker:bridge(BANK, 0x5020), nil, "a write outside wOverworldMapBlocks")
local blind = Scripts.newWalker({ manifest = { constants = {}, scriptCommands = {} }, rom = rom, symbols = {} })
eq(blind:bridge(BANK, 0x4c9f), nil, "an older manifest without the labels")

-- The cart: (32, 16) in cells is block (16, 8) of the Yellow Forest, 29
-- blocks wide; 404 = (8 + 3) * (29 + 6) + 16 + 3.
local cells = Bridges.cells(29, over)
eq(cells[1][1], 16, "block x")
eq(cells[1][2], 8, "block y")
eq(cells[4][1], 19, "the fourth block, three to the right")
local changed, scene = {}, nil
local world = { map = { width = 29 }, changeBlock = function(_, x, y, b) changed[#changed + 1] = { x, y, b } end }
local vm = { setSceneFn = function(s) scene = s end }
Bridges.run(world, vm, over)
eq(#changed, 4, "the world's blocks change")
eq(changed[2][3], 0x9e, "to the routine's")
eq(scene, nil, "no scene for the tile callback's routine")
Bridges.run(world, vm, under)
eq(scene, 1, "the trigger's scene")

print(("polished cart cianwood: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
