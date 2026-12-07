-- The tables where the Judge Machine stood (docs/dev/pokecom-tables-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/pokecom.lua
--
-- Goldenrod's PokeCom Center 1F: the corner's blocks, every seat on a
-- stool drawn as the room's own (the tiles of the cell Polished's Gramps
-- sits on), the corner in 2D, then each of the six people at the tables
-- talked to with their line shown, the hidden Rare Candy found, and a rug
-- walked over.
--
-- Stand-in, logged: the warp into the map.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "pokecom")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("pokecom")
  L.game = game
  L.U.wait(30)
  local data, world = game.data, game.world
  local T = cartModule(game, "PokecomTables")
  local def = data.gen2Maps[T.MAP]

  -- The blocks and the seats.
  local ok = true
  for row, ids in ipairs(T.BLOCKS) do
    for col, id in ipairs(ids) do
      if def.blocks[(row - 1) * def.width + T.BLOCK_X + col] ~= id then ok = false end
    end
  end
  L.check(ok, "the corner's blocks: plain wall, two glass tables, floor")
  for _, bg in ipairs(def.bgEvents or {}) do
    L.check(not T.machineScript(data.gen2Scripts[bg.scriptKey or ""]), "no bg event runs the machine (%d,%d)",
      bg.x, bg.y)
  end
  L.check(#(def.callbacks or {}) == 0, "no callback lights the screen")

  -- Between the tables, the wall and the news ball in view; the map's
  -- banner waited out.
  world:warpToMapId(T.MAP, 26, 5, "down")
  P.settle(game)
  L.say("stand-in: the warp into the PokeCom Center")
  L.U.wait(240)

  -- A seat's four tiles as the game draws them, against the stool Polished
  -- seats its Gramps on (18, 13).
  local tileset = data.gen2Tilesets and data.gen2Tilesets[def.tileset]
  local function tilesAt(x, y)
    local b = def.blocks[math.floor(y / 2) * def.width + math.floor(x / 2) + 1]
    local block = tileset and tileset.blocks and tileset.blocks[b + 1]
    if not block then return nil end
    local i = (y % 2) * 8 + (x % 2) * 2 + 1
    return table.concat({ block[i], block[i + 1], block[i + 4], block[i + 5] }, " ")
  end
  local stool = tilesAt(18, 13)
  L.say("the room's stool at (18,13): %s", tostring(stool))
  local stools = T.stoolCells(def)
  L.check(stools[13 * 4096 + 18] and stools[14 * 4096 + 12], "Polished's Gramps and Matron sit on stools")
  for who, at in pairs(T.SEATS) do
    L.check(stools[at.y * 4096 + at.x], "%s's seat (%d,%d) is a stool cell", who, at.x, at.y)
    L.check(stool ~= nil and tilesAt(at.x, at.y) == stool, "%s's seat is drawn as a stool (%s)", who,
      tostring(tilesAt(at.x, at.y)))
    L.check(P.npcAt(world, at.x, at.y), "%s is there", who)
  end
  L.U.still(game, L.out .. "/pokecom-corner.png")

  -- The six, each line shown.
  local function words(s) return (s:gsub("[\n\f\v]", " "):gsub("{DONE}", ""):gsub("%s+", " ")) end
  local talks = {
    { "engineer", "Judge Machine" }, { "dexnav", "DEXNAV" }, { "missions", "AGENDA" },
    { "rematch", "REMATCH" }, { "cap", "I'm the coder" }, { "rocker" },
  }
  for _, t in ipairs(talks) do
    local at = T.SEATS[t[1]]
    local said = words(P.joined(P.talkAt(game, at.x, at.y, t[1]) or {}))
    L.say("%s: %s", t[1], said)
    if t[2] then
      L.check(said:find(t[2], 1, true) ~= nil, "%s says his line", t[1])
    else
      L.check(#said > 0, "%s says Polished's line", t[1])
    end
    if t[1] == "cap" then L.U.still(game, L.out .. "/pokecom-cap.png") end
  end

  -- The hidden Rare Candy, from below: the cell is floor, so the player
  -- turns to it instead of stepping.
  local before = game.save.inventory.RARE_CANDY or 0
  P.walkTo(game, 24, 4)
  world.player.facing = "up"
  local since = world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  local found = P.joined(P.through(game, "the hidden Rare Candy", since) or {})
  L.say("the hidden Rare Candy: %s", words(found))
  L.check((game.save.inventory.RARE_CANDY or 0) == before + 1, "the hidden Rare Candy is found (%d)",
    game.save.inventory.RARE_CANDY or 0)
  -- A rug under a table: walked over as floor (the door mat it copies is a
  -- warp carpet), then the room from below.
  P.walkTo(game, 24, 10)
  W.step(game, "down", true)
  L.U.wait(30)
  L.check(world.map.id == T.MAP, "the rug is floor, not a way out (%s)", world.map.id)
  P.walkTo(game, 26, 13)
  world.player.facing = "up"
  L.U.wait(20)
  L.U.still(game, L.out .. "/pokecom-rugs.png")
  L.pass("the PokeCom Center's tables: the corner, six seated people, the hidden Rare Candy")
end
