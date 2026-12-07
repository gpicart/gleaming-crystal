-- Phase 14, PR 1: the debts.  The spin slide's squeak and turning step,
-- and the four clerks' marts with their own lines and no SELL.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SpinTiles = require("cart.runtime.SpinTiles")
local Items = require("cart.runtime.Items")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- .spin: SFX_SQUEAK and STEP_SPIN's turning step, for a step under way.
local sfx, spun = {}, nil
local world = {
  player = { moving = true, stepFrames = 16, scriptSpin = function(_, frames) spun = frames end },
  playSfxNamed = function(_, name) sfx[#sfx + 1] = name end,
}
check(SpinTiles.spinStep(world), "a slide step taken")
eq(sfx[1], "Sfx_Squeak", "the squeak")
eq(spun, 16, "the turn for the step's length")
eq(world.cartSpinSteps, 1, "counted")
world.player.moving = false
check(not SpinTiles.spinStep(world), "no step under way: no squeak")
eq(#sfx, 1, "nothing more played")

-- The clerks' marts: Polished's numbers, HerbShop's flow, the ROM's labels.
eq(Items.MART_DIALOG.MARTTYPE_SILPH, 5, "Silph's dialog")
eq(Items.MART_DIALOG.MARTTYPE_ADVENTURER, 6, "the adventurer's")
eq(Items.MART_DIALOG.MARTTYPE_INFORMAL, 7, "the informal clerk's")
eq(Items.MART_DIALOG.MARTTYPE_BAZAAR, 8, "the bazaar's")
eq(Items.MART_DIALOG.MARTTYPE_STANDARD, 0, "the standard mart unchanged")
local menu = {
  MART_TYPES = { [0] = "STANDARD", [1] = "BITTER", [2] = "BARGAIN", [3] = "PHARMACY" },
  TEXTS = { PHARMACY = { intro = "pharmacy intro", howMany = "How many?" } },
  LABELS = {},
}
Items.registerClerkMarts(menu)
eq(menu.MART_TYPES[5], "SILPH", "5 is Silph")
eq(menu.MART_TYPES[8], "BAZAAR", "8 is the bazaar")
eq(menu.LABELS.SILPH.intro, "SilphMartIntroText", "Silph's intro")
eq(menu.LABELS.SILPH.thanks, "_BargainShopThanksText", "Silph's thanks (Text_SilphMart_HereYouGo)")
eq(menu.LABELS.ADVENTURER.finalPrice, "_MartFinalPriceText", "the adventurer's price line")
eq(menu.LABELS.INFORMAL.comeAgain, "_PharmacyComeAgainText", "the informal clerk's come-again")
eq(menu.LABELS.BAZAAR.comeAgain, "AdventurerMartComeAgainText", "the bazaar's come-again")
eq(menu.TEXTS.SILPH.howMany, "How many?", "a missing label falls back to the pharmacy's transcription")
local state = { lists = {}, special = {} }
local d, slot = Items.martFor(state, "MARTTYPE_SILPH", 30, function() end)
eq(d .. "/" .. slot, "5/30", "Silph's mart in its own slot")

-- gen1recomp v0.4.7's shape: LABELS only, MART_TYPES local to the engine,
-- so the clerk's number reaches MartMenu.new as the type's name.
local seen
local menu047 = { LABELS = {}, new = function(_game, opts) seen = opts.martType return opts end }
eq(Items.registerClerkMarts(menu047), true, "v0.4.7: registered")
eq(menu047.LABELS.BP.intro, "BTMartHowMayIHelpYouText", "v0.4.7: the BP mart's labels")
menu047.new(nil, { martType = 11 })
eq(seen, "BP", "v0.4.7: 11 reaches the engine as BP")
menu047.new(nil, { martType = 0 })
eq(seen, 0, "v0.4.7: the standard number goes through")

print(("debts14: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
