-- Phase 10, PR 1: the debts (docs/dev/phase10-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts10.lua
--
-- 1. Route 41's whirlpool by the north-west island, by Polished's rules
--    (Script_UsedWhirlpool, Script_AutoWhirlpool): "A whirlpool is in the
--    way. Want to use Whirlpool?", YES, "<MON> used Whirlpool!", two slow
--    steps through it, and the whirlpool is still there.  Back through it on
--    the same map: no question and no line (ENGINE_AUTOWHIRLPOOL_ACTIVE).
-- 2. The north-west island: landed on, into its cave.
-- 3. The Whirl Islands inside: down to B1F, its Full Restore ball and a
--    hidden item picked up, B2F, and the Lugia chamber with no Lugia
--    (Polished shows it only with the Silver Wing, which is Kanto's).
-- 4. Polished's Mystery Gift, which is not a main menu entry (3.2.3's main
--    menu has none) but the Department Store 5F twin's daily Berry.
--
-- Stand-ins, all logged: the party and the seven badges, the warp onto
-- Route 41's water north of the whirlpool and the surf state, and any cell
-- the islands' walk cannot reach (route.lua's walkTo logs each).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts10")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

-- Presses A facing `dir` and reads through what follows (YES to any
-- question); returns the pages and whether a question was asked.
local function pressFacing(game, dir, label)
  local asked = false
  P.input = function()
    if game.world.choicebox then asked = true return "a" end
  end
  game.world.player.facing = dir
  local since = game.world.lastText or false
  L.U.tap(game, "a"); L.U.wait(10)
  local pages = P.through(game, label, since)
  W.settle(game.world)
  P.input = nil
  return pages, asked
end

local function count(game, item) return (game.save.inventory or {})[item] or 0 end

return function(game)
  L.open("debts10")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")

  local lead = Mon.new(data, "FERALIGATR", 60)
  lead.nickname = "FERALIGATR"
  lead.moves = { mv("SURF"), mv("WHIRLPOOL"), mv("STRENGTH"), mv("FLASH") }
  local second = Mon.new(data, "TYPHLOSION", 60)
  second.moves = { mv("FLAMETHROWER"), mv("CRUNCH"), mv("EARTHQUAKE", 10) }
  save.party = { lead, second }
  save.player.badges = save.player.badges or {}
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER" }) do save.player.badges[b] = true end
  L.say("stand-in: a Feraligatr L60 (Surf, Whirlpool, Strength, Flash) and a Typhlosion L60, seven badges")

  -- 1. The whirlpool.
  L.say("stand-in: warped onto Route 41's water north of the north-west island's whirlpool, surfing")
  world:warpToMapId("ROUTE_41", 22, 10, "down"); P.settle(game)
  world = game.world
  world:applyPlayerState("surf")
  W.step(game, "down", true)
  local _, x0, y0 = W.where(game.world)
  L.check(x0 == 22 and y0 == 11, "beside the whirlpool (%d,%d)", x0, y0)
  L.check(not W.step(game, "down", true), "the whirlpool cannot be swum into")
  local pages, asked = pressFacing(game, "down", "the whirlpool")
  local text = P.joined(pages)
  L.say("the whirlpool: %s", text:gsub("\n", " "))
  L.check(asked, "Polished asks first")
  L.check(text:find("Want to use", 1, true) ~= nil, "\"Want to use Whirlpool?\"")
  L.check(text:find("used", 1, true) ~= nil and text:find("Whirlpool!", 1, true) ~= nil,
    "\"... used Whirlpool!\" in Polished's case")
  local m, x1, y1 = W.where(game.world)
  L.check(m == "ROUTE_41" and x1 == 22 and y1 == 13, "two slow steps through it (%d,%d)", x1, y1)
  local coll = game.world:cellCollisionAcross(game.world.map, 22, 12)
  L.check(coll == 0x24, "the whirlpool is still there (collision %02x)", coll or -1)
  P.shot(game, "crossed")
  pages, asked = pressFacing(game, "up", "the whirlpool again")
  L.say("back through: %s", P.joined(pages):gsub("\n", " "))
  m, x1, y1 = W.where(game.world)
  L.check(not asked, "the second time on the map: no question")
  L.check(not P.joined(pages):find("used", 1, true), "and no line")
  L.check(x1 == 22 and y1 == 11, "back through it (%d,%d)", x1, y1)
  pressFacing(game, "down", "the whirlpool a third time")
  m, x1, y1 = W.where(game.world)
  L.check(x1 == 22 and y1 == 13, "and through again (%d,%d)", x1, y1)

  -- 2. The north-west island: its south shore, into the cave.
  -- Behind the whirlpool: the island's north shore, over it on foot, and
  -- Surf again round to its south shore and the cave.
  L.check(P.voyage(game, 13, 18, heal), "round the north-west island to its cave (%d,%d)",
    game.world.player.cellX, game.world.player.cellY)
  L.check(game.world.playerState ~= "surf", "on foot by the cave")
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "WHIRL_ISLAND_NW", "into the Whirl Islands (%s)", game.world.map.id)
  P.shot(game, "nw")

  -- 3. Down to B1F: the Full Restore ball and a hidden item.
  P.input = function() if game.world.choicebox then return "a" end end
  P.goTo(game, "WHIRL_ISLAND_B1F")
  P.input = nil
  local ball
  for _, npc in ipairs(game.world.npcs or {}) do
    if npc.def and npc.def.itemball and npc.cellX == 7 and npc.cellY == 13 then ball = npc end
  end
  L.check(ball ~= nil and not ball.hidden, "B1F's ball at (7,13)")
  local item = ball.def.itemball.item
  local name = game.world:itemIdByIndex(item)
  L.say("the ball holds %s", tostring(name))
  local before = count(game, name)
  local got
  for _ = 1, 4 do
    if not P.npcAt(game.world, 7, 13) then break end
    got = P.talkAt(game, 7, 13, "the ball")
    heal(game)
  end
  L.say("the ball: %s", P.joined(got):gsub("\n", " "))
  L.check(count(game, name) == before + 1, "a %s from the ball (%d -> %d)", tostring(name), before, count(game, name))
  L.check(not P.npcAt(game.world, 7, 13), "the ball is gone")

  local hidden
  for _, ev in ipairs(game.world.map.def.bgEvents or game.world.map.def.signs or {}) do
    if ev.hiddenItem and ev.x == 2 and ev.y == 23 then hidden = ev end
  end
  L.check(hidden ~= nil, "B1F's hidden item at (2,23)")
  local hname = game.world:itemIdByIndex(hidden.hiddenItem.item)
  local hbefore = count(game, hname)
  for _ = 1, 4 do
    P.walkTo(game, 2, 22)
    pages = pressFacing(game, "down", "the hidden item")
    heal(game)
    if count(game, hname) > hbefore then break end
  end
  L.say("the hidden item: %s", P.joined(pages):gsub("\n", " "))
  L.check(count(game, hname) == hbefore + 1, "a hidden %s (%d -> %d)", tostring(hname), hbefore, count(game, hname))
  P.shot(game, "b1f")

  -- 4. B2F's lower part, over its water to the chamber: no Lugia.
  -- (The way there is a maze over three islands: the south-west island's
  -- lower part is reached from the north-west island's ladder by Surf.)
  L.say("stand-in: warped to B2F's ladder from the south-west island (13,31)")
  game.world:warpToMapId("WHIRL_ISLAND_B2F", 13, 31, "down"); P.settle(game)
  local _, bx, by = W.where(game.world)
  L.check(by > 25, "on B2F's lower part, below the waterfall (%d,%d)", bx, by)
  L.check(P.voyage(game, 7, 26, heal), "over B2F's water to the chamber's mouth")
  W.step(game, "up", true)
  P.settle(game)
  L.check(game.world.map.id == "WHIRL_ISLAND_LUGIA_CHAMBER", "into the chamber (%s)", game.world.map.id)
  local lugia = P.npcAt(game.world, 9, 5)
  L.check(lugia == nil, "no Lugia in the chamber without the Silver Wing")
  P.shot(game, "chamber")

  -- 5. Polished's Mystery Gift: the main menu has none (Continue, New Game,
  -- New Game+, Options, Music Player); it is the twin on the Department
  -- Store's 5F, who hands out a random Berry once a day
  -- (ENGINE_DAILY_MYSTERY_GIFT).
  L.say("stand-in: warped to the Goldenrod Department Store's 5F")
  game.world:warpToMapId("GOLDENROD_DEPT_STORE_5F", 13, 7, "up"); P.settle(game)
  local twin
  for _, npc in ipairs(game.world.npcs or {}) do
    if npc.def and npc.def.sprite == "SPRITE_TWIN" then twin = npc end
  end
  L.check(twin ~= nil, "the twin is on 5F")
  local function berries()
    local n = 0
    for id, c in pairs(game.save.inventory or {}) do
      local def = data.items and data.items[id]
      if type(def) == "table" and (def.pocket == "BERRIES" or def.pocket == "berries" or tostring(id):find("BERRY")) then n = n + c end
    end
    return n
  end
  local b0 = berries()
  local seenTwin = 0
  P.input = function()
    local t = game.world.lastText or ""
    if seenTwin == 0 and t:find("this Berry", 1, true) and game.world.textbox then
      seenTwin = 1
      L.U.wait(90)
      P.shot(game, "twin")
    end
  end
  local first = P.joined(P.talkAt(game, twin.cellX, twin.cellY, "the twin"))
  P.input = nil
  L.say("the twin: %s", first:gsub("\n", " "))
  L.check(berries() == b0 + 1, "a Berry from the twin (%d -> %d)", b0, berries())
  L.check(first:find("dizzy", 1, true) ~= nil, "in her words (\"... made me dizzy\")")
  game.world.lastText = nil
  local again = P.joined(P.talkAt(game, twin.cellX, twin.cellY, "the twin again"))
  L.say("again: %s", again:gsub("\n", " "))
  L.check(berries() == b0 + 1 and again:find("tomorrow", 1, true) ~= nil, "once a day: \"another Berry tomorrow\"")

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.pass("the Whirl Islands by Polished's Whirlpool: crossed, walked, an item ball and a hidden item, no Lugia; the twin's daily Berry")
end
