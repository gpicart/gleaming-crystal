-- Playtest fix: BuyMenuLoop's Premier Ball bonus (engine/items/mart.asm),
-- ten Balls bought at once give one Premier Ball.  The real screen is
-- the engine's MartMenu; here a stand-in with its completePurchase.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Mart = dofile("cart/runtime/ui/Mart.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local BALL, POTION = { pocket = "BALL" }, { pocket = "MEDICINE" }
eq(Mart.premierCount(BALL, 9), 0, "nine Balls: none")
eq(Mart.premierCount(BALL, 10), 1, "ten Balls: one")
eq(Mart.premierCount(BALL, 25), 2, "twenty-five: two (SimpleDivide)")
eq(Mart.premierCount(POTION, 30), 0, "not a Ball: none")
eq(Mart.premierCount(nil, 30), 0, "no item: none")

-- A stand-in MartMenu: completePurchase takes the money and says thanks
-- unless the money is short.
local said, sounds = {}, 0
local MartMenu = {}
function MartMenu:money() return self.save.money end
function MartMenu.playTransaction() sounds = sounds + 1 end
function MartMenu:say(pages, onDone) said[#said + 1] = pages; self.message = { pages = pages, onDone = onDone } end
function MartMenu:completePurchase(cost)
  if self.save.money < cost then self:say({ { "no money" } }); return end
  self.save.inventory[self.qtyItem.id] = (self.save.inventory[self.qtyItem.id] or 0) + self.qty
  self.save.money = self.save.money - cost
  self:say({ { "thanks" } })
end
Mart.applyPremier({ MartMenu = MartMenu, romText = {} })

local function buy(id, qty, money)
  said, sounds = {}, 0
  local menu = setmetatable({ save = { money = money, inventory = {} },
    items = { POKE_BALL = BALL, GREAT_BALL = BALL, POTION = POTION },
    qtyItem = { id = id }, qty = qty }, { __index = MartMenu })
  menu:completePurchase(qty * 200)
  -- The player presses through "Here you go".
  local m = menu.message
  menu.message = nil
  if m and m.onDone then m.onDone() end
  return menu
end

local m = buy("POKE_BALL", 10, 5000)
eq(m.save.inventory.PREMIER_BALL, 1, "ten Poke Balls: a Premier Ball")
eq(#said, 2, "thanks, then the bonus line")
eq(said[2], Mart.premierPages, "the bonus line is MartPremierBallText")
eq(sounds, 1, "the till rings for the bonus")
m = buy("GREAT_BALL", 20, 5000)
eq(m.save.inventory.PREMIER_BALL, 2, "twenty Great Balls: two")
m = buy("POKE_BALL", 9, 5000)
eq(m.save.inventory.PREMIER_BALL, nil, "nine: none")
eq(#said, 1, "nine: only thanks")
m = buy("POTION", 10, 5000)
eq(m.save.inventory.PREMIER_BALL, nil, "ten Potions: none")
m = buy("POKE_BALL", 10, 100)
eq(m.save.inventory.PREMIER_BALL, nil, "not bought: none")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
