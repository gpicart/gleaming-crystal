-- Picking the starter (docs/dev/phase3-plan.md, PR 3).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/starter.lua
--
-- From a new game in the bedroom at 12:00, through the engine's own VM with
-- the cart's script link:
--
-- 1. Down the stairs (Mom's Pokegear event), out to the lab door, and Lyra's
--    event takes the player in to Elm (talk.lua checks those pages).
-- 2. The Cyndaquil ball: Elm's question, yes, `givepoke` with Polished's
--    operands: Cyndaquil at level 5 holding an Oran Berry, with
--    the nickname question.
-- 3. The scene after it (Lyra picks hers, `getmonname`), and the lab lets
--    the player leave.
--
-- The pages are Polished's text, so they go to the log and SHOT_DIR only.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)

local HOUR = 12
local CYNDAQUIL = 155

local function logPages(label, pages)
  for i, page in ipairs(pages) do
    L.say("%s page %d: %s", label, i, (page:gsub("\n", " / ")))
  end
end

local function untilScript(game, dir, n)
  local since = game.world.lastText or false
  local function started()
    local world = game.world
    return (world.vm and world.vm:running()) or W.waiting(world)
  end
  for _ = 1, n do
    if started() then return true, since end
    W.step(game, dir, true)
  end
  return started() and true or false, since
end

-- Presses A through the script like W.talkThrough, and through what waits
-- without a text box: the `waitbutton` after the pokepic, and the naming
-- screen (the nickname question answered YES opens it), where the presses
-- type a name.
local function pickThrough(game, label, maxFrames)
  local world = game.world
  local pages, last = {}, world.lastText
  local idle, stuck = 0, 0
  for _ = 1, maxFrames or 6000 do
    world = game.world
    if world.lastText ~= last and world.lastText ~= nil then
      last = world.lastText
      pages[#pages + 1] = last
    end
    if world.pokePic and not world.cartStarterPicShot then
      world.cartStarterPicShot = true
      L.U.wait(10)
      L.U.shot(game, L.out .. "/starter-pokepic.png")
    end
    local top = game.stack:top()
    if top and top.battle then
      -- Lyra's battle on the way out: FIGHT and the first move.
      idle = 0
      L.U.tap(game, "a")
      L.U.wait(3)
    elseif W.waiting(world) then
      idle = 0
      L.U.tap(game, "a")
      L.U.wait(6)
    elseif world:busy() or (world.player and world.player.moving) then
      -- `waitbutton` with no text box up (after a pokepic) waits for A too
      idle = 0
      stuck = stuck + 1
      if stuck % 90 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
    else
      idle = idle + 1
      if idle >= 30 then return pages end
      L.U.wait(1)
    end
  end
  local w = game.world
  local vm = w.vm or {}
  local fields = {}
  for _, k in ipairs({ "mapSetup", "textbox", "moveState", "choicebox", "fieldMove", "pendingTrainerBattle" }) do
    if w[k] ~= nil then fields[#fields + 1] = k end
  end
  for k, v in pairs(vm) do
    if type(v) ~= "table" and type(v) ~= "function" then fields[#fields + 1] = "vm." .. k .. "=" .. tostring(v) end
  end
  L.say("stuck: %s", table.concat(fields, " "))
  L.fail("%s: the script did not finish (%d pages so far)", label, #pages)
end

return function(game)
  L.open("starter")
  L.U.wait(5)
  if L.profile then L.profile.newGame(game) end
  local world = game.world
  L.check(world and world.map, "a world is up")
  world.clockHour = HOUR
  W.settle(world)

  -- 1. To the lab.
  W.walk(game, "right", 1)
  W.goTo(game, 7, 1)
  W.through(game, "up", 2)
  L.U.wait(20)
  local started, since = untilScript(game, "down", 6)
  L.check(started, "Mom's event starts")
  W.talkThrough(game, "Mom's event", nil, nil, since)
  W.goTo(game, 9, 6)
  W.through(game, "down", 3)
  L.U.wait(20)
  W.goTo(game, 6, 5)
  started, since = untilScript(game, "up", 2)
  L.check(started, "Lyra's event starts at the lab door")
  W.talkThrough(game, "Lyra and Elm", 12000, nil, since)
  W.at(world, "ELMS_LAB", nil, nil, "in the lab")
  L.check(world.mapScenes.ELMS_LAB == 1, "the lab is at scene 1 (%s)", tostring(world.mapScenes.ELMS_LAB))

  -- 2. The balls on the table.
  local balls = {}
  for _, npc in ipairs(world.npcs) do
    if npc.def and npc.def.sprite == "SPRITE_BALL_CUT_FRUIT" then balls[#balls + 1] = npc end
    L.say("lab object %s at (%d,%d) script %s", tostring(npc.def and npc.def.sprite), npc.cellX,
      npc.cellY, tostring(npc.def and npc.def.script))
  end
  table.sort(balls, function(a, b) return a.cellX < b.cellX end)
  L.check(#balls == 3, "three balls on the table (%d)", #balls)
  local ball = balls[1]
  W.goTo(game, ball.cellX, ball.cellY + 1)
  W.step(game, "up", true)
  L.U.shot(game, L.out .. "/starter-table.png")
  local before = #(game.save and game.save.party or {})
  -- The pokepic: the window comes up with the mon's pic, not just the cry.
  local picAsked, picShown = nil, false
  local showPokePic = world.showPokePic
  world.showPokePic = function(self, index, ...)
    picAsked = index
    local r = showPokePic(self, index, ...)
    if self.pokePic then picShown = true end
    return r
  end
  L.U.tap(game, "a")
  L.U.wait(2)
  local pages = pickThrough(game, "the Cyndaquil ball")
  logPages("ball", pages)
  world.showPokePic = nil
  L.say("pokepic asked for species index %s", tostring(picAsked))
  L.check(picAsked ~= nil, "the ball's script opens the pokepic")
  L.check(picShown, "the pokepic window has the mon's pic (index %s)", tostring(picAsked))
  -- With Gmarc's voxel mod in 3D the window is drawn over the 3D frame
  -- (compat/Voxel.lua drawScreenOverlays; playtest 2026-11-16).
  local Voxel = require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime.compat.Voxel")
  if Voxel.state and Voxel.state.api then
    L.say("voxel mod on: %d frames over 3D, %d with the pokepic", Voxel.state.overlayFrames or 0,
      Voxel.state.pokepicFrames or 0)
    L.check((Voxel.state.overlayFrames or 0) == 0 or (Voxel.state.pokepicFrames or 0) > 0,
      "in 3D the pokepic window is drawn over the frame (%s)", tostring(Voxel.state.overlayError))
  end
  L.U.shot(game, L.out .. "/starter-after.png")
  local party = game.save and game.save.party or {}
  L.say("party: %d (before %d)", #party, before)
  local mon = party[1]
  L.check(mon ~= nil, "the player has a Pokemon")
  if mon then
    -- Phase 22, PR 3: anystarter.lua runs this with ANY STARTER's species.
    local want = ANYSTARTER_SPECIES or "CYNDAQUIL"
    L.check(mon.species == want,
      "it is %s (%s)", want, tostring(mon.species or mon.id))
    L.check(mon.level == 5, "at level 5 (%s)", tostring(mon.level))
    L.say("held item: %s, nickname: %s", tostring(mon.item or mon.heldItem), tostring(mon.nickname))
    -- Polished gives it an Oran Berry, which is Crystal's BERRY under
    -- Polished's name (Items.lua), never Crystal's item 68 (the S.S. Ticket).
    local item = mon.item or mon.heldItem
    L.check(item == "BERRY" and game.data.items.BERRY.name == "Oran Berry",
      "it holds an Oran Berry (%s)", tostring(item))
    L.check(mon.nickname ~= nil and mon.nickname ~= "", "the nickname question named it (%s)",
      tostring(mon.nickname))
    -- Phase 5, PR 4: Polished's caught data (CaughtData.lua), givepoke's
    -- ball byte included: level 5 in New Bark Town (landmark 1), a Poke Ball.
    local caught = mon.caught or {}
    L.check(caught.level == 5 and caught.location == 1 and caught.ball == "POKE_BALL"
      and type(caught.time) == "number",
      "caught at level 5 in New Bark Town in a Poke Ball (%s, %s, %s, time %s)",
      tostring(caught.level), tostring(caught.location), tostring(caught.ball), tostring(caught.time))
  end
  L.say("lab scene now %s", tostring(world.mapScenes.ELMS_LAB))

  -- Playtest (2026-11-16): saved and loaded here, Lyra still waits where
  -- she stood (ObjectCells), so her battle on the way out still comes.
  local function lyraCell()
    for _, npc in ipairs(game.world.npcs) do
      if npc.def and npc.def.sprite == "SPRITE_LYRA" then return npc.cellX, npc.cellY end
    end
  end
  local lx, ly = lyraCell()
  L.saveCheckpoint(game, "starter-picked")
  L.loadCheckpoint(game, "starter-picked", W.settle)
  world = game.world
  local ax, ay = lyraCell()
  L.check(lx ~= nil and ax == lx and ay == ly, "after a save and a load Lyra is still at (%s,%s): (%s,%s)",
    tostring(lx), tostring(ly), tostring(ax), tostring(ay))

  -- 3. Leaving: the lab's leave check is off now, and the door takes the
  -- player out.
  L.check(world.mapScenes.ELMS_LAB ~= 1, "the lab left scene 1 (%s)", tostring(world.mapScenes.ELMS_LAB))
  W.settle(world)
  local route = W.route(world, 4, 11)
  L.check(route ~= nil, "a way to the door")
  local battled = false
  -- On the way out the aide's scene can start (a coord event): read it
  -- through, then go on.
  for _ = 1, 6 do
    local _, px, py = W.where(game.world)
    if px == 4 and py == 11 then break end
    local path = W.route(game.world, 4, 11)
    if not path then L.fail("no way to the door from (%d,%d)", px, py) end
    for _, dir in ipairs(path) do
      W.step(game, dir, true)
      if W.waiting(game.world) or (game.world.vm and game.world.vm:running()) then
        local more = pickThrough(game, "on the way to the door")
        for _, page in ipairs(more) do
          if page:find("exciting battle", 1, true) then battled = true end
        end
        logPages("on the way to the door", more)
        break
      end
    end
  end
  L.check(battled, "Lyra's battle came on the way to the door")
  W.through(game, "down", 3)
  L.U.wait(30)
  W.settle(world, true)
  if W.waiting(world) or (world.vm and world.vm:running()) then
    local more = pickThrough(game, "on the way out")
    logPages("out", more)
  end
  L.say("now at %s (%d,%d)", W.where(game.world))
  W.at(game.world, "NEW_BARK_TOWN", nil, nil, "out of the lab with the starter")
  -- cherrygrove.lua goes on from here.
  if CART_DRIVER_CHAIN then return end
  L.pass("the starter is picked")
end
