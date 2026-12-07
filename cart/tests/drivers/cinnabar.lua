-- Phase 13, PR 7: Cinnabar and the Seafoam Islands
-- (docs/dev/phase13-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cinnabar.lua
--
-- 1. Fuchsia west along Route 18 to the Uraga Channel; Scary Cave and its
--    shipwreck, crossed east to west on its currents; Route 21.
-- 2. Cinnabar Island's harbor: Blue refuses below fifteen badges, and he
--    stands in the one pass to the island's north half.
-- 3. East by the harbor's sea to Route 20 and the Seafoam Islands: the
--    cave-in clears Route 19's rocks; Blaine's gym inside, the Volcano
--    Badge and TM61; Articuno at L65 on B4F.
-- 4. Route 19 by Surf to Fuchsia, over the cleared rocks.
-- 5. With fifteen badges Blue leaves: the Pokemon Mansion's two floors and
--    the Old Sea Map, the Volcano's three floors and Moltres at L65.
--
-- Stand-ins, all logged: the party, the League beaten, HM Strength and
-- TM Rock Smash, the Bicycle, the warp to Fuchsia, the Kanto badges
-- of PR 2 to 6 and PR 8's Boulder Badge for Blue's fifteen, the flight
-- back from Fuchsia to Cinnabar.
--
-- Chain mode (phase 31, tools/longrun.sh): from fuchsia.lua's save in
-- Lavender, walked to Fuchsia.  Brock's Boulder Badge (pallet.lua, after
-- this segment) stays a stand-in for Blue's fifteen.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "cinnabar")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  CINNABAR_ROCKS_CLEARED = 328, GOT_TM61_WILL_O_WISP = 340, BEAT_BLAINE = 759,
  OLD_SEA_MAP = 1968, LISTENED_TO_BLUE_INTRO = 2034, BLUE_IN_CINNABAR = 2035,
  ARTICUNO = 2046, MOLTRES = 2049, VOLCANO_1F_BOULDER = 2078,
}

return function(game)
  L.open("cinnabar")
  L.U.wait(30)
  local world, save = game.world, game.save
  L.check(world and world.map, "the world is up")
  local function ev(name) return game.world.events:get(EV[name]) and true or false end
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  P.input = function() if game.world.choicebox then return "a" end end
  local function clear()
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
  end
  local S = K.sea(game, W, P)
  local goTo, talkBySea = S.goTo, S.talk
  local function seaClimb(to, within) return S.climb(to, within) end
  local function leave(dir, to) clear(); return P.leave(game, dir, to) end
  local function sail(dir, to) return P.sail(game, dir, to) end
  local function down(to, within, where)
    clear()
    local ok = S.climb(to, within, where)
    L.check(ok and game.world.map.id == to, "down to %s (%s)", to, game.world.map.id)
  end

  local chained = L.start(game, "cinnabar", {
    badges = K.JOHTO, party = 1, level = 85, partyLevel = 85, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      save.inventory.HM_STRENGTH = 1
      save.inventory.TM_ROCK_SMASH = 1
      L.say("stand-in: HM Strength (Cianwood's) and TM Rock Smash (Ecruteak's)")
      save.inventory[require("mods.gleaming_crystal.runtime.Items").engineId("BICYCLE")] = 1
      L.say("stand-in: the Bicycle (Goldenrod's)")
    end,
  })
  world, save = game.world, game.save
  if chained then
    L.check((save.inventory.HM_STRENGTH or 0) > 0 and (save.inventory.TM_ROCK_SMASH or 0) > 0,
      "chain: HM Strength and TM Rock Smash from Johto")
  end
  P.reach(game, "FUCHSIA_CITY", 6, 21, "left", "Fuchsia City (PR 6 ends in Lavender)")
  local standInsBefore = #P.standIns

  -- 1. West along Route 18 to the Uraga Channel, and through Scary Cave:
  -- its water runs west and south (COLL_CURRENT_*), so the cave is crossed
  -- from the channel's east half to its west half, by the shipwreck.
  leave("left", "ROUTE_18_EAST")
  goTo("ROUTE_18_GATE")
  goTo("ROUTE_18_WEST")
  sail("left", "URAGA_CHANNEL_EAST")
  L.check(game.world.map.id == "URAGA_CHANNEL_EAST", "west to the Uraga Channel (%s)", game.world.map.id)
  goTo("SCARY_CAVE_1F")
  L.check(game.world.map.id == "SCARY_CAVE_1F", "into Scary Cave (%s)", game.world.map.id)
  P.shot(game, "scary-cave")
  local cave = { SCARY_CAVE_1F = true, SCARY_CAVE_B1F = true, SCARY_CAVE_SHIPWRECK = true }
  seaClimb("SCARY_CAVE_SHIPWRECK", cave)
  L.check(game.world.map.id == "SCARY_CAVE_SHIPWRECK", "the shipwreck (%s)", game.world.map.id)
  goTo("SCARY_CAVE_1F")
  seaClimb("URAGA_CHANNEL_WEST", { SCARY_CAVE_1F = true, SCARY_CAVE_B1F = true, URAGA_CHANNEL_WEST = true })
  L.check(game.world.map.id == "URAGA_CHANNEL_WEST", "out west to the channel (%s)", game.world.map.id)
  sail("left", "ROUTE_21")
  L.check(game.world.map.id == "ROUTE_21", "Route 21 (%s)", game.world.map.id)
  sail("down", "CINNABAR_ISLAND")
  L.check(game.world.map.id == "CINNABAR_ISLAND", "Cinnabar Island (%s)", game.world.map.id)
  P.shot(game, "cinnabar")

  -- 2. Blue stands in the one pass between the harbor and the island's
  -- north half (the Mansion, the Volcano) until fifteen badges.
  P.voyage(game, 19, 14)
  local m = P.mark()
  P.talkAt(game, 20, 14, "Blue")
  P.settle(game)
  L.say("Blue: %s", short(text(m), 400))
  L.check(ev("LISTENED_TO_BLUE_INTRO"), "Blue's intro heard")
  L.check(not ev("BLUE_IN_CINNABAR") and P.npcAt(game.world, 20, 14),
    "Blue stays in the pass: fewer than fifteen badges")
  L.check(not W.route(game.world, 20, 12), "the north half is shut")

  -- 3. The Seafoam Islands, by the harbor's sea east (its bottom row).
  sail("right", "ROUTE_20")
  goTo("SEAFOAM_ISLANDS_1F")
  L.check(game.world.map.id == "SEAFOAM_ISLANDS_1F", "the Seafoam Islands (%s)", game.world.map.id)
  L.check(ev("CINNABAR_ROCKS_CLEARED"), "the cave-in: Route 19's rocks cleared")
  goTo("SEAFOAM_GYM")
  K.heal(game)
  m = P.mark()
  -- Phase 34, PR 3: a loss is fought again, healed (phase 33's long run:
  -- Blaine won once against a party at L89; the driver does not switch).
  P.boss(game, "Blaine", {
    fight = function() P.talkAt(game, 12, 11, "Blaine") end,
    won = function() return ev("BEAT_BLAINE") end,
  })
  L.say("Blaine: %s", short(text(m), 600))
  L.check(ev("BEAT_BLAINE") and K.hasKanto(save, "VOLCANO"), "Blaine beaten, the Volcano Badge")
  L.check(ev("GOT_TM61_WILL_O_WISP"), "TM61 Will-O-Wisp")
  P.shot(game, "blaine")
  goTo("SEAFOAM_ISLANDS_1F")
  local seafoam = { SEAFOAM_ISLANDS_1F = true, SEAFOAM_ISLANDS_B1F = true, SEAFOAM_ISLANDS_B2F = true,
    SEAFOAM_ISLANDS_B3F = true, SEAFOAM_ISLANDS_B4F = true }
  -- B1F: the boulder in the east ladder's corridor, pushed west out of it.
  goTo("SEAFOAM_ISLANDS_B1F")
  -- B1F's boulder at (32,10) shuts the corridor to the east ladder; a
  -- floor left and entered again puts it back.  Pushed west from the east
  -- side, east from the west side.
  local function b1fBoulder()
    if game.world.map.id ~= "SEAFOAM_ISLANDS_B1F" then return end
    for _ = 1, 3 do -- a wild battle on the way stops a push: again from where it stands
      local bx
      for x = 30, 32 do if P.npcAt(game.world, x, 10) then bx = x end end
      if not bx then return end
      local east = W.route(game.world, 33, 10)
      local gx = east and 29 or 33
      if not P.boulderPlan(game.world, bx, 10, gx, 10, {}) then return end
      P.pushBoulder(game, bx, 10, gx, 10, {}, "B1F's boulder")
    end
  end
  b1fBoulder()
  L.check(P.npcAt(game.world, 29, 10), "B1F's boulder out of the corridor")
  -- On the way back: the west boulder at (7,11) shuts the climb from the
  -- west ladder (7,15) to the north-west one (3,3); pushed east a cell.
  local function b1fWest()
    if game.world.map.id ~= "SEAFOAM_ISLANDS_B1F" or not P.npcAt(game.world, 7, 11) then return end
    if P.boulderPlan(game.world, 7, 11, 8, 11, {}) then
      P.pushBoulder(game, 7, 11, 8, 11, {}, "B1F's west boulder")
    end
  end
  S.onArrive = function(map) if map == "SEAFOAM_ISLANDS_B1F" then b1fBoulder(); b1fWest() end end
  -- A floor left and entered again puts its boulders back: down without
  -- going back up to 1F.
  -- B4F's ladders land in pockets: Articuno's ledge is reached from the
  -- sea below it, which only the west ladder's pocket opens on.
  down("SEAFOAM_ISLANDS_B4F", { SEAFOAM_ISLANDS_B1F = true, SEAFOAM_ISLANDS_B2F = true,
    SEAFOAM_ISLANDS_B3F = true, SEAFOAM_ISLANDS_B4F = true },
    function() return P.seaRoute(game.world, 22, 14) ~= nil end)
  K.heal(game)
  m = P.mark()
  talkBySea(22, 13, "Articuno")
  P.settle(game)
  L.say("Articuno: %s", short(text(m), 300))
  L.check(ev("ARTICUNO"), "Articuno met (EVENT_SEAFOAM_ISLANDS_ARTICUNO)")
  P.shot(game, "articuno")
  -- Out by the north-west mouth (5,5) (B1F's west ladder): it opens on
  -- Route 20's island, whose shore reaches the sea east of the wall; the
  -- south mouth's cove does not.
  local function northWest()
    for _, w in ipairs(P.warpsTo(game.world.map.def, "ROUTE_20")) do
      if w.x == 5 and w.y == 5 then return w end
    end
  end
  down("SEAFOAM_ISLANDS_1F", seafoam, function() return P.reachable(game.world, northWest()) end)
  L.check(not P.npcAt(game.world, 7, 11), "B1F's west boulder pushed out of the way")
  local mouth = northWest()
  P.takeWarp(game, mouth, "ROUTE_20")

  -- 4. Route 19 to Fuchsia, over the cleared rocks.
  sail("right", "ROUTE_19")
  goTo("ROUTE_19_FUCHSIA_GATE")
  goTo("FUCHSIA_CITY")
  L.check(game.world.map.id == "FUCHSIA_CITY", "over the cleared rocks to Fuchsia (%s)", game.world.map.id)

  -- 5. Fifteen badges: Blue leaves for Viridian's gym, and the north half
  -- opens (the Mansion, the Volcano).
  -- In chain mode only the badges the run has not earned are lent, and
  -- taken back once Blue has gone: Brock's (pallet.lua) is still ahead,
  -- and his script skips the battle when the badge is there.
  local lent = {}
  for _, b in ipairs({ "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH" }) do
    if not K.hasKanto(save, b) then lent[#lent + 1] = b end
  end
  K.badges(save, { "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH" })
  L.say("stand-in: the Kanto badges %s lent for Blue's fifteen", table.concat(lent, ", "))
  -- Route 20's lane east of the Seafoam Islands meets the west half only
  -- through the caves: a player flies back.
  P.flyTo(game, "SPAWN_CINNABAR", "CINNABAR_ISLAND", 19, 15, "up", "Cinnabar's harbor")
  world = game.world
  m = P.mark()
  P.talkAt(game, 20, 14, "Blue")
  P.settle(game)
  L.say("Blue: %s", short(text(m), 300))
  L.check(ev("BLUE_IN_CINNABAR") and not P.npcAt(game.world, 20, 14), "Blue gone to Viridian with fifteen badges")
  if chained then
    for _, b in ipairs(lent) do save.player.kantoBadges[b] = nil end
    L.say("the lent badges taken back (%s)", table.concat(lent, ", "))
  end
  goTo("POKEMON_MANSION_1F")
  goTo("POKEMON_MANSION_B1F")
  L.check(game.world.map.id == "POKEMON_MANSION_B1F", "the Mansion's basement (%s)", game.world.map.id)
  for _ = 1, 3 do -- a wild battle on the way stops the walk: again
    if ev("OLD_SEA_MAP") then break end
    P.talkAt(game, 4, 23, "the Old Sea Map ball")
    P.settle(game)
  end
  L.check(ev("OLD_SEA_MAP") and P.has(game, "OLD_SEA_MAP"), "the Old Sea Map")
  goTo("POKEMON_MANSION_1F")
  goTo("CINNABAR_ISLAND")
  goTo("CINNABAR_VOLCANO_1F")
  -- The Volcano's boulders (CinnabarVolcano1FBouldersFall,
  -- CinnabarVolcanoB1FBouldersFall): each falls through its hole and the
  -- floor below changes its blocks where it lands.  Pushed in whichever
  -- order the room allows, again after a wild battle stops a push.
  local function boulders(list, label)
    local avoid = {}
    for _, w in ipairs(game.world.map.def.warps or {}) do avoid[w.x .. "," .. w.y] = true end
    local left = {}
    for i, b in ipairs(list) do
      if P.npcAt(game.world, b[1], b[2]) then left[#left + 1] = { i = i, x = b[1], y = b[2], hx = b[3], hy = b[4] } end
    end
    for _ = 1, 3 * #list do
      if #left == 0 then break end
      local pick
      for k, e in ipairs(left) do
        local here = avoid[e.hx .. "," .. e.hy]
        avoid[e.hx .. "," .. e.hy] = nil
        if P.boulderPlan(game.world, e.x, e.y, e.hx, e.hy, avoid) then pick = k end
        avoid[e.hx .. "," .. e.hy] = here
        if pick then break end
      end
      if not pick then break end
      local e = left[pick]
      avoid[e.hx .. "," .. e.hy] = nil
      local _, _, b = P.pushBoulder(game, e.x, e.y, e.hx, e.hy, avoid, ("%s boulder %d"):format(label, e.i))
      avoid[e.hx .. "," .. e.hy] = true
      P.settle(game)
      if not P.npcAt(game.world, e.x, e.y) and not P.npcAt(game.world, e.hx, e.hy) then
        table.remove(left, pick)
      else
        local npc = b or P.npcAt(game.world, e.hx, e.hy)
        if npc and npc.cellX then e.x, e.y = npc.cellX, npc.cellY end
      end
    end
    return #left
  end
  local VOLCANO_BOULDERS = {
    CINNABAR_VOLCANO_1F = { { 6, 16, 8, 21 }, { 15, 22, 20, 19 }, { 19, 4, 18, 9 }, { 5, 4, 10, 7 } },
    CINNABAR_VOLCANO_B1F = { { 6, 5, 8, 9 } },
  }
  local function volcanoBoulders(map)
    clear()
    if VOLCANO_BOULDERS[map] then boulders(VOLCANO_BOULDERS[map], map) end
  end
  -- The first boulder the entrance reaches falls (its event set, so it
  -- stays down); the rest of the puzzle reaches the others from B1F's
  -- ladders, which the driver does not solve: a stand-in to Moltres's room.
  volcanoBoulders("CINNABAR_VOLCANO_1F")
  local fell = 0
  for i = 1, 4 do if game.world.events:get(EV.VOLCANO_1F_BOULDER + i - 1) then fell = fell + 1 end end
  L.check(fell >= 1, "a 1F boulder fell through its hole (%d)", fell)
  L.say("stand-in: the rest of the Volcano's boulders; warped to Moltres's room on B2F")
  world = game.world
  world:warpToMapId("CINNABAR_VOLCANO_B2F", 18, 23, "up"); P.settle(game)
  K.heal(game)
  m = P.mark()
  P.talkAt(game, 18, 22, "Moltres")
  P.settle(game)
  L.say("Moltres: %s", short(text(m), 300))
  L.check(ev("MOLTRES"), "Moltres met (EVENT_CINNABAR_VOLCANO_MOLTRES)")
  P.shot(game, "moltres")
  S.onArrive = nil
  down("CINNABAR_VOLCANO_1F", { CINNABAR_VOLCANO_1F = true, CINNABAR_VOLCANO_B1F = true, CINNABAR_VOLCANO_B2F = true },
    function() return P.reachable(game.world, P.warpsTo(game.world.map.def, "CINNABAR_ISLAND")[1]) end)
  goTo("CINNABAR_ISLAND")
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "Cinnabar, the Volcano, the Seafoam Islands and the two birds")
end
