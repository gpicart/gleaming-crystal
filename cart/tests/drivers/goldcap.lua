-- Phase 30, PR 1: the Gold Bottle Cap at Celadon's Mr. Hyper
-- (docs/dev/phase30-plan.md, cart/runtime/GoldCap.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/goldcap.lua
--
-- 1. A Gold Bottle Cap alone in the bag: Mr. Hyper starts (his checkitem is
--    the cart's), asks ALL, trains every stat of a level 50 lead, and the
--    gold cap is the one taken.  The bag's ITEM pocket shot with it.
-- 2. A Bottle Cap and a gold one, ALL refused: one stat, the ordinary cap
--    taken, the gold one kept.
-- 3. CASUAL on, a Bottle Cap alone: ALL with it.
--
-- Stand-ins, all logged: the party (a level 50 lead), the caps, the warp
-- into the Hotel's Room 2.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "goldcap")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")

return function(game)
  L.open("goldcap")
  L.U.wait(30)
  local save, data = game.save, game.data
  local Items = require("mods.gleaming_crystal.runtime.Items")
  local Options = require("mods.gleaming_crystal.runtime.Options")
  local function count(id) return (save.inventory or {})[Items.engineId(id)] or 0 end
  local def = data.items and data.items.GOLD_BOTTLE_CAP
  L.check(def and def.name == "Gold Cap" and def.pocket == "ITEM", "the item is registered (%s, index %s)",
    tostring(def and def.name), tostring(def and def.index))

  local yesno, choices = {}, {}
  -- One answer per question: a box stays up for a few frames.
  local box, answer
  P.input = function(top)
    local id = top and top.screenId
    local cb = game.world.choicebox
    if cb then
      if cb ~= box then box, answer = cb, table.remove(yesno, 1) end
      if answer == false then return "b" end
      return "a"
    end
    box = nil
    if id == "Gen2ScriptMenu" then
      local want = choices[1]
      if want == nil then return "b" end
      local row, col = want[1], want[2]
      if (top.row or 1) < row then return "down" end
      if (top.row or 1) > row then return "up" end
      if (top.col or 1) < col then return "right" end
      if (top.col or 1) > col then return "left" end
      table.remove(choices, 1)
      return "a"
    end
  end
  local function trainedCount(mon)
    local n = 0
    for _, v in pairs(mon.dvs.hyperTrained or {}) do if v then n = n + 1 end end
    return n
  end
  local function hyper(label)
    game.world:warpToMapId("CELADON_HOTEL_ROOM_2", 3, 4, "up"); P.settle(game)
    local m = P.mark()
    P.talkAt(game, 3, 2, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local function fresh()
    local mon = Mon.new(data, "QUILAVA", 50)
    mon.dvs.hyperTrained = {}
    save.party = { mon }
    return mon
  end

  -- 1. A gold cap alone: ALL.
  Options.set(save, "casual", false)
  local lead = fresh()
  save.inventory[Items.engineId("BOTTLE_CAP")] = nil
  save.inventory[Items.engineId("GOLD_BOTTLE_CAP")] = 1
  L.say("stand-in: a level 50 Quilava, a Gold Bottle Cap alone, CASUAL off")
  local Screens = require("src.ui.Screens")
  if pcall(Screens.push, game, "Gen2PackMenu", {}) then
    L.U.wait(20)
    P.shot(game, "goldcap-bag")
    if game.stack and game.stack:top() then game.stack:pop() end
    P.settle(game)
  end
  yesno, choices = { true, true, false }, {}
  local said = hyper("Mr. Hyper, a gold cap")
  L.say("Mr. Hyper: %s", said:gsub("\n", " "):sub(1, 500))
  L.check(said:find("GOLD CAP", 1, true), "he asks ALL")
  L.check(trainedCount(lead) == 6, "all six trained (%d)", trainedCount(lead))
  L.check(count("GOLD_BOTTLE_CAP") == 0, "the gold cap taken")

  -- 2. Both caps, ALL refused: one stat with the ordinary cap.
  lead = fresh()
  save.inventory[Items.engineId("BOTTLE_CAP")] = 1
  save.inventory[Items.engineId("GOLD_BOTTLE_CAP")] = 1
  L.say("stand-in: a fresh Quilava, a Bottle Cap and a Gold Bottle Cap")
  yesno, choices = { true, false, false }, { { 1, 2 } }
  said = hyper("Mr. Hyper, one stat")
  L.check(trainedCount(lead) == 1 and lead.dvs.hyperTrained.speed, "Speed alone (%d)", trainedCount(lead))
  L.check(count("BOTTLE_CAP") == 0 and count("GOLD_BOTTLE_CAP") == 1, "the ordinary cap taken, the gold kept")

  -- 3. CASUAL: a Bottle Cap trains six.
  Options.set(save, "casual", true)
  lead = fresh()
  save.inventory[Items.engineId("BOTTLE_CAP")] = 1
  save.inventory[Items.engineId("GOLD_BOTTLE_CAP")] = 1
  L.say("stand-in: CASUAL on, a Bottle Cap and a Gold Bottle Cap")
  yesno, choices = { true, true, false }, {}
  said = hyper("Mr. Hyper, CASUAL")
  L.check(trainedCount(lead) == 6, "CASUAL: all six with a Bottle Cap (%d)", trainedCount(lead))
  L.check(count("BOTTLE_CAP") == 0 and count("GOLD_BOTTLE_CAP") == 1, "the ordinary cap spent first")
  Options.set(save, "casual", false)

  P.input = nil
  L.pass("the Gold Bottle Cap: Mr. Hyper's ALL, one stat with a Bottle Cap, CASUAL's caps")
end
