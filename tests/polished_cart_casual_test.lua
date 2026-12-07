-- Phase 30, PR 2: CASUAL's prices and pay (cart/runtime/Casual.lua,
-- Options.price, the cart's prices that ask it).
--   luajit tests/polished_cart_casual_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart casual")
local check, eq = S.check, S.eq

local Options = require("cart.runtime.Options")
local Casual = require("cart.runtime.Casual")
local Services = require("cart.runtime.HouseServices")
local Market = require("cart.runtime.UndergroundMarket")

local ON = { gleamingOptions = { casual = true } }
local OFF = {}

-- ------------------------------------------------------------ the prices
eq(Options.price(OFF, 50000), 50000, "off: as it is")
eq(Options.price(ON, 50000), 25000, "on: half")
eq(Options.price(ON, 500), 200, "rounded down to ¥100")
eq(Options.price(ON, 3000), 1500, "the Egg move: ¥1,500")
eq(Options.price(ON, 100), 100, "never under ¥100")
eq(Options.price(ON, 0), 0, "free stays free")
eq(Options.payFactor(OFF), 1, "off: the ROM's pay")
eq(Options.payFactor(ON), 2, "on: double")

-- ------------------------------------------------------------ the pay
local opts = { baseMoney = 40, level = 30, amuletCoin = true }
check(Casual.awardOpts(OFF, opts) == opts, "off: the award untouched")
local doubled = Casual.awardOpts(ON, opts)
eq(doubled.baseMoney, 80, "on: the base doubled")
eq(doubled.amuletCoin, true, "the Amulet Coin still its own")
eq(opts.baseMoney, 40, "the caller's table untouched")
local Prize = require("src.battle.gen2.Prize")
local save = { player = { money = 0 } }
Prize.award(save, Casual.awardOpts(ON, { baseMoney = 40, level = 30 }))
eq(save.player.money, 40 * 30 * 4 * 2, "the engine pays double (¥9,600)")

-- ------------------------------------------------------------ the upgrades
eq(Services.price(OFF, "trainer"), 25000, "the trainer: ¥25,000")
eq(Services.price(ON, "trainer"), 12500, "with CASUAL: ¥12,500")
local house = { gleamingHouse = { owned = true }, gleamingOptions = { casual = true } }
local spent = 0
local ok = Services.buy(house, "dummy", { badges = 3 }, { money = function() return 2500 end,
  spend = function(n) spent = spent + n end })
check(ok, "the dummy bought with ¥2,500")
eq(spent, 2500, "at half its ¥5,000")

-- The TM counter: the cart's tiers are marked, the ROM's prices are not.
local rows = Services.tmRows({ { id = "TM_SWIFT", number = 1, move = "SWIFT" }, { id = "TM_ROCK", number = 2, move = "ROCK" } },
  function() return 60 end,
  { lists = { { id = "MART_GOLDENROD_5F_TM", items = { { item = "TM_ROCK", price = 3000 } } } } })
check(rows[1].cart and not rows[2].cart, "a tier's row is the cart's, a counter's is the ROM's")

-- Only the armed rows are halved, once.
Casual.armMart(ON, { TM_SWIFT = true })
local armed = Casual.state.pending
local entries = { { id = "TM_SWIFT", price = 10000 }, { id = "TM_ROCK", price = 3000 } }
Casual.halve(entries, armed)
Casual.halve(entries, armed)
eq(entries[1].price, 5000, "the cart's row: half")
eq(entries[2].price, 3000, "the ROM's row: as it is")
Casual.armMart(OFF, { TM_SWIFT = true })
eq(Casual.state.pending, nil, "off: nothing armed")

-- ------------------------------------------------------------ the market
local data = { items = { BOTTLE_CAP = { price = 100 }, RARE_CANDY = { price = 4800 }, PP_UP = { price = 9800 } } }
for _, row in ipairs(Market.rowsFor({ gleamingOptions = { casual = true }, player = { id = 1 } }, data, 5)) do
  local full
  for _, r in ipairs(Market.rowsFor({ player = { id = 1 } }, data, 5)) do if r.item == row.item then full = r.price end end
  eq(row.price, Options.price(ON, full), row.item .. ": half with CASUAL")
end

S.finish()
