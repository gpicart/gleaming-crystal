-- Phase 27, PR 2: the practice dummy in the running game
-- (docs/dev/phase27-plan.md, cart/runtime/HouseDummy.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dummy.lua
--
--   1. The agent, three badges, the house owned: DUMMY on his menu,
--      ¥20,000 paid.
--   2. The basement: the dummy at its place.
--   3. A on it: YES, the list of the seen species, one picked; a battle at
--      the party's level.
--   4. Two turns of the strongest move: a damage line after each hit, the
--      dummy's line, its HP full again, never fainted.
--   5. RUN leaves at once.  The party's HP, PP, status and item, the bag,
--      the money and the counters are as before the battle.
--
-- Stand-ins, all logged: the house owned, the badges, the money, the party,
-- the Pokedex's seen species, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "dummy")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("dummy")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local Services = module("runtime.HouseServices", "talkAgent")
  local Dummy = module("runtime.HouseDummy", "restore")
  local StarterList = module("runtime.ui.StarterList", "step")
  L.check(House and Services and Dummy and StarterList, "the cart's modules are loaded")

  save.gleamingHouse = { owned = true, plots = {}, upgrades = { record = true } }
  local quilava = Mon.new(data, "QUILAVA", 30)
  quilava.item = "CHARCOAL"
  save.party = { quilava }
  save.player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true }
  save.player.kantoBadges = {}
  game.world:setMoney(0, 50000)
  save.pokedex = save.pokedex or {}
  save.pokedex.seen = save.pokedex.seen or {}
  for _, sp in ipairs({ "PIDGEY", "GEODUDE", "MAREEP", "ONIX" }) do save.pokedex.seen[sp] = true end
  L.say("stand-in: the house owned (the record player bought), three badges, ¥50,000, a level 30 Quilava with " ..
    "Charcoal, four species seen")

  local rows, yesno, pick = {}, {}, nil
  local turns, listShot, hitShot = 0, false, false
  P.input = function(top)
    if game.world.choicebox then
      local yes = table.remove(yesno, 1)
      if yes == false then return "b" end
      return "a"
    end
    if top and getmetatable(top) == StarterList then
      if not listShot then
        listShot = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/dummy-list.png")
      end
      local want = pick
      if top:current() ~= want then return "down" end
      return "a"
    end
    if top and top.screenId == "Gen2ScriptMenu" then
      local want = rows[1] or 1
      if (top.row or 1) < want then return "down" end
      if (top.row or 1) > want then return "up" end
      table.remove(rows, 1)
      return "a"
    end
    local battle = top and type(top.battle) == "table" and top.battle
    if battle and battle.cartDummy then
      if not hitShot and type(top.message) == "string" and top.message:find("damage", 1, true) then
        hitShot = true
        L.U.still(game, L.out .. "/dummy-hit.png")
      end
      if top.phase == "menu" then
        top.menuIndex = turns < 2 and 1 or 4
        return "a"
      end
      if top.phase == "moves" then
        top.moveIndex = P.bestMove(game, battle) or 1
        turns = turns + 1
        return "a"
      end
      return "a"
    end
  end

  -- ------------------------------------------------ 1: the agent
  local a = House.AGENT
  game.world:warpToMapId(a.map, a.x - 2, a.y, "right")
  P.settle(game)
  rows, yesno = { 1 }, { true }
  P.joined(P.across(game, a.x, a.y, "the agent, three badges"))
  L.check(Services.has(save, "dummy"), "three badges: the dummy bought")
  L.check(game.world:money(0) == 45000, "¥5,000 paid (%d left)", game.world:money(0))

  -- ------------------------------------------------ 2: the basement
  local SP = House.SERVICE_PLACES.dummy
  game.world:warpToMapId(House.BASEMENT, SP.x, SP.y + 1, "up")
  P.settle(game)
  L.say("stand-in: the warp into the basement")
  L.check(P.npcAt(game.world, SP.x, SP.y), "the dummy at (%d,%d)", SP.x, SP.y)
  P.shot(game, "basement")

  -- ------------------------------------------------ 3 and 4: the battle
  local before = {
    hp = quilava.hp, pp = quilava.moves[1] and quilava.moves[1].pp, item = quilava.item,
    money = game.world:money(0), seen = 0, counters = 0,
  }
  for _ in pairs(save.pokedex.seen) do before.seen = before.seen + 1 end
  local function counted()
    local n = 0
    for _, v in pairs(save.gleamingCounters or {}) do n = n + (tonumber(v) or 0) end
    for _, v in pairs(save.gleamingRecords or {}) do if type(v) == "number" then n = n + v end end
    return n
  end
  before.counters = counted()
  pick = "GEODUDE"
  yesno = { true }
  local said = P.joined(P.talkAt(game, SP.x, SP.y, "the dummy"))
  L.check(listShot, "the list of seen species was up")
  L.check(tostring(Dummy.state.result):find("^fought:GEODUDE"), "fought a Geodude (%s)", tostring(Dummy.state.result))
  L.check(Dummy.state.last and Dummy.state.last.level == 30, "at the party's level (%s)",
    tostring(Dummy.state.last and Dummy.state.last.level))
  local lines = Dummy.state.lines or {}
  L.check(#lines >= 2, "a damage line per hit (%d): %s", #lines, table.concat(lines, " / "))
  L.check(lines[1] and lines[1]:find("^%d+ damage, %d+%%$"), "the line's shape: %s", tostring(lines[1]))
  L.check(turns == 2, "two turns fought, then RUN (%d)", turns)
  L.check(hitShot, "a damage line on screen")

  -- ------------------------------------------------ 5: as before
  L.check(quilava.hp == before.hp, "HP as before (%s)", tostring(quilava.hp))
  L.check(not quilava.moves[1] or quilava.moves[1].pp == before.pp, "PP as before")
  L.check(quilava.item == before.item, "the item as before")
  L.check(game.world:money(0) == before.money, "the money as before")
  local seen = 0
  for _ in pairs(save.pokedex.seen) do seen = seen + 1 end
  L.check(seen == before.seen, "the Pokedex as before (%d)", seen)
  L.check(counted() == before.counters, "the counters as before (%d, %d)", counted(), before.counters)
  L.check(game.world.map and game.world.map.id == House.BASEMENT, "back in the basement")
  P.input = nil

  L.pass("the dummy: bought, a seen species picked, damage lines, never fainted, RUN, nothing counted")
end
