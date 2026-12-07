-- Phase 13, PR 3: Polished's variable sprites (cart/runtime/VariableSprites.lua).
-- Copycat's object carries "SPRITE_COPYCAT" (Polished's $fd); the cart
-- resolves it through the engine's slot table at Polished's slot (8), with
-- the sprite `variablesprite` wrote there in Polished's sprite order.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VariableSprites = dofile("cart/runtime/VariableSprites.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- constants/sprite_constants.asm: SPRITE_VARS is $f5, then CONSOLE ..
-- LINK_TRAINER ($ff), eleven slots.
local POLISHED_VARS = 0xf5
local order = { "SPRITE_CONSOLE", "SPRITE_DOLL_1", "SPRITE_DOLL_2", "SPRITE_BIG_DOLL", "SPRITE_FUCHSIA_GYM_1",
  "SPRITE_FUCHSIA_GYM_2", "SPRITE_FUCHSIA_GYM_3", "SPRITE_FUCHSIA_GYM_4", "SPRITE_COPYCAT",
  "SPRITE_JANINE_IMPERSONATOR", "SPRITE_LINK_TRAINER" }
local count = 0
for _ in pairs(VariableSprites.SLOTS) do count = count + 1 end
eq(count, #order, "eleven slots")
for i, name in ipairs(order) do
  eq(VariableSprites.SLOTS[name], (POLISHED_VARS + i - 1) - POLISHED_VARS, name .. "'s slot")
  eq(VariableSprites.engineSprite(name), 0xf0 + i - 1, name .. " as the engine's number")
end
eq(VariableSprites.engineSprite("SPRITE_LASS"), "SPRITE_LASS", "a plain sprite is unchanged")
eq(VariableSprites.engineSprite(0x74), 0x74, "a number is unchanged")

-- Through the engine's World:resolveSprite, with the wrap applied.
local World = require("src.world.gen2.World")
local said
VariableSprites.apply({ say = function(fmt, ...) said = fmt:format(...) end })
check(said ~= nil, "apply logs")
-- Polished's order: SPRITE_NONE ($00) at [1], so sprite n is [n + 1].
local spriteOrder = { "SPRITE_NONE" }
spriteOrder[0x74 + 1] = "SPRITE_LASS"
spriteOrder[0x2 + 1] = "SPRITE_CHRIS"
spriteOrder[0x74] = "SPRITE_LADY"
local world = setmetatable({ variableSprites = {}, constants = { spriteOrder = spriteOrder } }, { __index = World })
eq(world:resolveSprite("SPRITE_COPYCAT"), nil, "an empty slot: the Copycat does not spawn")
world.variableSprites[8] = 0x74 -- variablesprite SPRITE_COPYCAT, SPRITE_LASS
eq(world:resolveSprite("SPRITE_COPYCAT"), "SPRITE_LASS", "the callback's lass")
world.variableSprites[8] = 0x2 -- variablesprite SPRITE_COPYCAT, SPRITE_CHRIS
eq(world:resolveSprite("SPRITE_COPYCAT"), "SPRITE_CHRIS", "mimicking the player")
eq(world:resolveSprite("SPRITE_LASS"), "SPRITE_LASS", "a named sprite passes through")
world.variableSprites[4] = 0x74
eq(world:resolveSprite(0xf4), "SPRITE_LASS", "a slot by number, Polished's numbering (not order[n])")
local crystal = setmetatable({ variableSprites = { [8] = 0x74 }, constants = { spriteOrder = { [0x74] = "SPRITE_LASS" } } }, { __index = World })
eq(crystal:resolveSprite("SPRITE_COPYCAT"), "SPRITE_LASS", "a Crystal order keeps the engine's arm")

-- The day-care pair: Crystal's numbers, which the engine resolves to the
-- deposited mons (tools/coverage.lua's first report).
eq(VariableSprites.engineSprite("SPRITE_DAYCARE_MON_1"), 0xe0, "the day-care man's mon")
eq(VariableSprites.engineSprite("SPRITE_DAYCARE_MON_2"), 0xe1, "the day-care lady's mon")

print(("saffron: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
