-- Phase 13, PR 6: Fuchsia and the south.  Victor's surfing Pikachu, Route
-- 13's old man and Lucky Island, the Rock Smash routines Route 19's rocks
-- call, and Polished's variable sprites by number (Janine's doubles).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Specials = require("cart.runtime.Specials")
local ScriptLink = require("cart.runtime.ScriptLink")
local Addresses = require("cart.runtime.Addresses")
local VariableSprites = require("cart.runtime.VariableSprites")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- A VM whose world answers partyMoveUser from a fixed mon.
local function vmWith(surfer, save)
  local world = { game = { save = save or {} } }
  function world:partyMoveUser(move) return move == "SURF" and surfer or nil end
  return { specials = { world = world } }
end

local surf = Specials.HANDLERS.CheckForSurfingPikachu
local vm = vmWith({ species = "PIKACHU" })
surf(vm)
eq(vm.scriptVar, 1, "a Pikachu surfs: Victor battles")
vm = vmWith({ species = "FERALIGATR" })
surf(vm)
eq(vm.scriptVar, 0, "a Feraligatr surfs: no battle")
vm = vmWith(nil)
surf(vm)
eq(vm.scriptVar, 0, "nobody surfs")

local lucky = Specials.HANDLERS.CheckIfTrendyPhraseIsLucky
vm = vmWith(nil, {})
lucky(vm)
eq(vm.scriptVar, 0, "a new game's phrase is \"Nothing\"")
vm = vmWith(nil, { trendyPhrase = "Lucky" })
lucky(vm)
eq(vm.scriptVar, 1, "\"Lucky\": Lucky Island")

-- Route 19's rocks: AskRockSmashScript's two routines are answered.
eq(ScriptLink.ASM[Addresses.routines.HasRockSmash], "HasRockSmash", "callasm HasRockSmash")
eq(ScriptLink.ASM[Addresses.routines.PrepareOverworldMove], "PrepareOverworldMove",
  "callasm PrepareOverworldMove")

-- Polished's sprite numbers count from SPRITE_NONE = 0.
local order = { "SPRITE_NONE" }
order[0x1c + 1] = "SPRITE_JANINE"
order[0x1c] = "SPRITE_ERIKA"
local world = { constants = { spriteOrder = order }, variableSprites = { [4] = 0x1c } }
eq(VariableSprites.slotSprite(world, 0xf4), "SPRITE_JANINE", "SPRITE_FUCHSIA_GYM_1 holding $1c is Janine")
eq(VariableSprites.slotSprite(world, 0xf5), nil, "an empty slot is nothing")
eq(VariableSprites.slotSprite(world, 0xe0), false, "a day-care byte is the engine's")
eq(VariableSprites.slotSprite(world, "SPRITE_LASS"), false, "a name is the engine's")

print(("fuchsia: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
