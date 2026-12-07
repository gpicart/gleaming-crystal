-- Brick Break on the rocks (playtest 2026-11-27: "when Brick Break is used
-- on the rocks nothing ever happens").
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rocksmash.lua
--
-- Polished's AutoRockSmashScript (engine/events/overworld.asm): the rock
-- breaks, RockMonEncounter may give a wild mon (40 %, only on the maps of
-- RockMonMaps), else RockItemEncounter rolls RockItems
-- (data/items/rock_items.asm, 206 in 256 an item) and the player gets it.
--
-- 1. Route 40, the mon roll pinned to nothing, the item roll to 200
--    (Brick Piece's band, 142..205): the rock breaks and the Brick Piece is in the
--    bag, "found" in the box.
-- 2. A rock on a map with no rock mons (none of RockMonMaps): the item roll
--    pinned to 0 (Helix Fossil).
-- 3. Route 40 again, the item roll pinned to 250 (NO_ITEM's band,
--    206..255): nothing, and no box.
-- 4. Route 40, the mon roll pinned to a mon: the battle starts.
-- 5. From the party menu, facing a rock: "... used Brick Break!" first
--    (RockSmashFromMenuScript falls through into RockSmashScript; the
--    engine jumped to AutoRockSmashScript, with no line).
--
-- Stand-ins, all logged: the party, the bag, the warps, the rolls.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rocksmash")
local Mon = require("src.battle.gen2.Mon")

local function mv(id) return { id = id, pp = 10, maxPp = 10 } end

local DIRS = { { 0, 1, "up" }, { 0, -1, "down" }, { 1, 0, "left" }, { -1, 0, "right" } }

local function isRock(obj)
  return obj.polishedMovement == "SPRITEMOVEDATA_SMASHABLE_ROCK" or obj.movement == "SPRITEMOVEDATA_SMASHABLE_ROCK"
end

-- Warps onto `map` and returns its first rock with a walkable cell beside
-- it, the player standing there facing it.
local function besideRock(game, map, skip)
  local def = game.data.gen2Maps and game.data.gen2Maps[map]
  for _, obj in ipairs(def and def.objects or {}) do
    if isRock(obj) and not (skip and skip[obj.x .. "," .. obj.y]) then
      game.world:warpToMapId(map, obj.x, obj.y + 1, "up"); P.settle(game)
      for _, d in ipairs(DIRS) do
        local nx, ny = obj.x + d[1], obj.y + d[2]
        if game.world.map:isWalkableCell(nx, ny) and not game.world:npcAt(nx, ny)
            and game.world:npcAt(obj.x, obj.y) then
          game.world:warpToMapId(map, nx, ny, d[3]); P.settle(game)
          game.world.player.facing = d[3]
          return obj
        end
      end
    end
  end
end

return function(game)
  L.open("rocksmash")
  L.game = game
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  local lead = Mon.new(data, "MACHAMP", 40)
  lead.moves = { mv("ROCK_SMASH"), mv("CROSS_CHOP") }
  save.party = { lead }
  save.inventory = save.inventory or {}
  L.say("stand-in: a Machamp (Brick Break, Cross Chop) at L40")

  local function count(id) return save.inventory[id] or 0 end
  local enc = world.encounters or {}

  -- 1. Route 40, no mon, the last item row.
  world.rockmonRandom = function(n) return n - 1 end
  world.rockItemRandom = function() return 200 end
  local rock = besideRock(game, "ROUTE_40")
  L.check(rock ~= nil, "Route 40 has a rock to stand beside")
  local before = count("BRICK_PIECE")
  local pages = P.talkAt(game, rock.x, rock.y, "route 40 rock")
  L.U.wait(60)
  L.say("route 40: %s", P.joined(pages))
  L.check(P.npcAt(game.world, rock.x, rock.y) == nil, "the rock is smashed")
  L.check(count("BRICK_PIECE") == before + 1, "a Brick Piece in the bag (%d -> %d)", before, count("BRICK_PIECE"))
  L.check(P.joined(pages):lower():find("brick piece", 1, true), "the box names it")

  -- 2. A map with no rock mons.
  local others = {}
  for id, def in pairs(data.gen2Maps or {}) do
    if not enc.rocks[id] then
      for _, obj in ipairs(def.objects or {}) do
        if isRock(obj) then others[#others + 1] = id break end
      end
    end
  end
  table.sort(others)
  L.say("maps with rocks and no rock mons: %s", table.concat(others, ", "))
  game.world.rockItemRandom = function() return 0 end
  local other, rock2
  for _, id in ipairs(others) do
    rock2 = besideRock(game, id)
    if rock2 then other = id break end
  end
  L.check(rock2 ~= nil, "a rock to stand beside on a map with no rock mons (%s)", tostring(other))
  local helix = count("HELIX_FOSSIL")
  local pages2 = P.talkAt(game, rock2.x, rock2.y, other .. " rock")
  L.U.wait(60)
  L.check(count("HELIX_FOSSIL") == helix + 1, "a Helix Fossil on %s (%d -> %d)", other, helix, count("HELIX_FOSSIL"))
  L.say("%s: %s", other, P.joined(pages2))

  -- 3. NO_ITEM's band.
  game.world.rockItemRandom = function() return 250 end
  local items = 0
  for _, n in pairs(save.inventory) do items = items + (tonumber(n) or 0) end
  local rock3 = besideRock(game, "ROUTE_40", { [rock.x .. "," .. rock.y] = true })
  if rock3 then
    local pages3 = P.talkAt(game, rock3.x, rock3.y, "empty rock")
    L.U.wait(60)
    local after = 0
    for _, n in pairs(save.inventory) do after = after + (tonumber(n) or 0) end
    L.check(after == items, "nothing from an empty roll (%d -> %d)", items, after)
    L.say("empty: %s", P.joined(pages3))
  end

  -- 4. The mon roll.
  game.world:warpToMapId("ROUTE_40", 14, 10, "down"); P.settle(game)
  game.world.rockmonRandom = function() return 0 end
  local rock4 = besideRock(game, "ROUTE_40")
  L.check(rock4 ~= nil, "Route 40 has its rocks back after the map reloads")
  local battled
  local startBattle = game.world.startBattle
  game.world.startBattle = function(self, opts, ...)
    battled = battled or (opts and opts.wild and opts.wild.species) or true
    return startBattle(self, opts, ...)
  end
  local pages4 = P.talkAt(game, rock4.x, rock4.y, "mon rock")
  game.world.startBattle = nil
  L.say("mon rock: %s; battle %s", P.joined(pages4), tostring(battled))
  L.check(battled, "a wild mon comes out of the rock")
  P.settle(game)

  -- 5. From the party menu.
  game.world:warpToMapId("ROUTE_40", 14, 10, "down"); P.settle(game)
  game.world.rockmonRandom = function(n) return n - 1 end
  game.world.rockItemRandom = function() return 200 end
  local rock5 = besideRock(game, "ROUTE_40")
  L.check(rock5 ~= nil, "a rock for the menu")
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local menu = PartyMenu.new(game, {})
  -- The last page is the mon rock's own "used Brick Break!": a page equal
  -- to it would not read as new.
  game.world.lastText = nil
  local since = false
  local bricks = count("BRICK_PIECE")
  menu:useFieldMove("ROCK_SMASH", save.party[1])
  L.check(game.world.queuedScript ~= nil, "the menu queues RockSmashFromMenuScript")
  L.U.wait(20)
  local pages5 = P.through(game, "menu rock", since)
  L.U.wait(60)
  L.check(P.joined(pages5):find("used", 1, true) and P.joined(pages5):find("Brick Break", 1, true),
    "from the menu: the mon's line (%s)", P.joined(pages5))
  L.check(P.npcAt(game.world, rock5.x, rock5.y) == nil, "and the rock is smashed")
  L.check(count("BRICK_PIECE") == bricks + 1, "and its item (%d -> %d)", bricks, count("BRICK_PIECE"))
  L.U.shot(game, L.out .. "/rocksmash-menu.png")

  game.world.rockmonRandom = nil
  game.world.rockItemRandom = nil
  L.pass("Brick Break on the rocks: items, an empty roll, the wild mon, the party menu's line")
end
