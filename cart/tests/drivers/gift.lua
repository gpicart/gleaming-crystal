-- Phase 21, PR 5: the daily Mystery Gift in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/MysteryGift.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gift.lua
--
--   1. The player's PC in the bedroom: MYSTERY GIFT after MAIL BOX, before
--      DECORATION; today's gift (a decoration home, or an item in the bag)
--      and "No new gift today." on a second try.
--   2. The next days: a gift each, a decoration never twice, an item to the
--      PC when the bag is full.
--
-- Stand-ins, all logged: the warp, the PC opened by World:openPc (as the
-- PC's script does), the row chosen by the menu's own call, the days.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("gift")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Gift = cartModule(game, "MysteryGift")
  local Decorations = require("src.core.gen2.Decorations")

  world:warpToMapId("PLAYERS_HOUSE_2F", 2, 2, "up")
  L.U.wait(90)
  save[Gift.KEY] = nil
  L.say("stand-in: in the bedroom, today's gift not taken")

  local function openPc()
    world:openPc({ house = true })
    L.U.wait(10)
    local pc = game.stack:top()
    L.waitFor("the PC's boot line", function()
      if not pc.message then return true end
      L.U.tap(game, "a")
    end, 300)
    return pc
  end
  local function choose(pc, label, shot)
    local idx
    for i, e in ipairs(pc.entries) do if e.id == Gift.ENTRY.id then idx = i end end
    pc.index = idx
    pc:choose()
    local lines = {}
    for _, page in ipairs(pc.message and pc.message.pages or {}) do
      for _, line in ipairs(page) do lines[#lines + 1] = line end
    end
    L.U.wait(30)
    if shot then L.U.shot(game, L.out .. "/" .. shot) end
    L.waitFor(label, function()
      if not pc.message then return true end
      L.U.tap(game, "a")
    end, 600)
    return table.concat(lines, " ")
  end

  -- ------------------------------------------------ 1: today
  local pc = openPc()
  local ids = {}
  for _, e in ipairs(pc.entries) do ids[#ids + 1] = e.id end
  L.say("rows: %s", table.concat(ids, " "))
  L.check(table.concat(ids, " ") == "withdraw deposit toss mailbox cart_gift decoration cart_guide turnoff",
    "MYSTERY GIFT after MAIL BOX, before DECORATION, the GUIDE before TURN OFF")
  L.U.wait(10)
  L.U.shot(game, L.out .. "/gift-1-menu.png")
  local text = choose(pc, "today's gift", "gift-2-received.png")
  local gift = Gift.state.last
  L.say("gift: %s (%s)", text, type(gift) == "table" and (gift.kind .. " " .. tostring(gift.name)) or tostring(gift))
  L.check(type(gift) == "table" and text:find("A gift has", 1, true), "a gift today")
  if gift.kind == "deco" then
    L.check(world.events:get(gift.flag), "%s is home (flag %d)", gift.name, gift.flag)
  else
    local id = cartModule(game, "Items").engineId(gift.item)
    L.check(((save.inventory or {})[id] or 0) > 0 or gift.pc, "%s in the bag", gift.item)
  end
  text = choose(pc, "a second try")
  L.check(Gift.state.last == "none" and text:find("No new gift", 1, true), "no new gift today")
  pc:close()
  L.U.wait(20)

  -- ------------------------------------------------ 2: the next days
  local day = require("src.core.gen2.BugContest").now().day
  local decos, items, owned = 0, 0, {}
  for d = day + 1, day + 30 do
    local _, g = Gift.receive(save, world.events, data, d)
    L.check(g ~= nil, "a gift on day %d", d)
    if g.kind == "deco" then
      L.check(not owned[g.flag], "a decoration never twice (%s)", g.name)
      owned[g.flag] = true
      decos = decos + 1
    else
      items = items + 1
    end
  end
  L.say("stand-in: thirty days of gifts: %d decorations, %d items", decos, items)
  L.check(decos > 0 and items > 0, "decorations and items over a month")

  local Bag = require("src.inventory.Bag")
  local add = Bag.add
  Bag.add = function() return false end
  L.say("stand-in: a full bag (Bag.add answers no room)")
  local text2, g2
  for d = day + 31, day + 80 do
    text2, g2 = Gift.receive(save, world.events, data, d)
    if g2 and g2.kind == "item" then break end
  end
  Bag.add = add
  L.check(g2 and g2.pc and text2:find("went to the PC", 1, true), "an item to the PC when the bag is full (%s)", tostring(text2))
  local id = cartModule(game, "Items").engineId(g2.item)
  L.check(((save.pcItems or {})[id] or 0) > 0, "%s in the PC", id)

  L.pass("the daily Mystery Gift: the PC's row, today's gift, none twice a day, a month of gifts, the PC when the bag is full")
end
