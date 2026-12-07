-- Full-screen move effects in 3D (docs/dev/voxel-screen-effects-plan.md,
-- compat/VoxelScreenFx.lua).  One wild battle staged on the map: each turn
-- the foe uses the next move of the list on the player's Pokemon.  On the
-- frames where the move's registers move or recolour the whole screen
-- (VoxelScreenFx.read answers), the cart must draw the 3D picture itself;
-- for a move without such frames (Tackle) it must not.  The first move
-- with frames is played again with FIELD FX off, which is the look before
-- this work.  Shots of those frames, in SHOT_DIR.
--
--   tools/voxel_mod.sh
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelscreenfx.lua
--
-- VOXEL_FX_MOVES  the moves, comma separated (default below)
-- VOXEL_WINDOW    the window, e.g. 1024x768 (default 1280x720)
-- VOXEL_FX_2D=1   the same turns in 2D, for shots to compare (no checks)
-- VOXEL_FX_SHOT_FRAMES  frames of each animation to shoot as well, e.g.
--                 16,50,62 (for a before/after of a move's objects)
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function settle(game)
  for _ = 1, 600 do
    local w = game.world
    local busy = w and (w.mapSetup or (w.vm and w.vm.running and w.vm:running()) or w.textbox or w.choicebox)
    if w and not busy then return end
    if w and (w.textbox or w.choicebox) then L.U.tap(game, "b") end
    L.U.wait(2)
  end
end

-- Moves without a whole-screen frame: the cart must leave the draw alone.
-- (Confuse Ray's and Moonblast's CYCLE_BGPALS_INVERTED count as whole-screen
-- work: the cart draws the 3D picture, unflashed, to set the cards' rBGP;
-- VoxelScreenFx.cycling.)
local PLAIN = { TACKLE = true }
-- Moves whose script waves the whole screen (PR 2).
local WAVES = { WATER_PULSE = true, PSYCHIC_M = true, WHIRLPOOL = true }
local SHOTS_PER_MOVE = 10
local SHOT_FRAMES = {}
for n in (os.getenv("VOXEL_FX_SHOT_FRAMES") or ""):gmatch("%d+") do SHOT_FRAMES[tonumber(n)] = true end

return function(game)
  L.open("voxelscreenfx")
  L.game = game
  L.U.wait(10)
  local Voxel = cartModule(game, "compat.Voxel")
  if not Voxel.state.api then
    return L.pass("no voxel mod (%s): no battle in 3D", tostring(Voxel.state.reason))
  end
  local Fx = cartModule(game, "compat.VoxelScreenFx")
  local Play = cartModule(game, "battle.anims.Play")
  local Options = cartModule(game, "Options")
  local ww, wh = (os.getenv("VOXEL_WINDOW") or "1280x720"):match("^(%d+)x(%d+)$")
  love.window.setMode(tonumber(ww), tonumber(wh), { resizable = true })
  if love.resize then love.resize(tonumber(ww), tonumber(wh)) end
  L.U.wait(5)
  local Pipelines = require("src.render.Pipelines")
  local flat = os.getenv("VOXEL_FX_2D") == "1"
  Pipelines.setLevel("voxel", flat and 0 or 1)
  local world = game.world
  world.mapScenes.ELMS_LAB, world.mapScenes.PLAYERS_HOUSE_1F, world.mapScenes.NEW_BARK_TOWN = 6, 1, 1
  world:warpToMapId("ROUTE_30", 8, 40, "left")
  settle(game)

  local moves = {}
  for m in (os.getenv("VOXEL_FX_MOVES") or "TACKLE,EARTHQUAKE,THUNDERBOLT,DAZZLINGLEAM,CONFUSE_RAY,MOONBLAST,ROLLOUT"):gmatch("[%w_]+") do
    moves[#moves + 1] = m
  end
  local data, save = game.data, game.save
  local lead = Mon.new(data, "QUILAVA", 100)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lead.item, lead.status = nil, nil
  save.party = { lead }
  local wild = Mon.new(data, "PIKACHU", 30, { wild = true })
  wild.item = nil
  local function useNext(move)
    wild.moves = { { id = move, pp = 20, maxPp = 20 } }
  end
  -- The repeat with FIELD FX off: the first move after TACKLE.
  local plan, repeated = {}, false
  for _, m in ipairs(moves) do
    plan[#plan + 1] = { move = m, on = true }
    if not PLAIN[m] and not repeated then
      plan[#plan + 1] = { move = m, on = false }
      repeated = true
    end
  end
  useNext(plan[1].move)
  Options.set(save, "fieldFx", plan[1].on)
  L.check(world:startBattle({ wild = wild }), "a wild battle starts")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  local results = {}
  for index, turn in ipairs(plan) do
    local move = turn.move
    useNext(move)
    Options.set(save, "fieldFx", turn.on)
    local tag = move:lower() .. (turn.on and "" or "-off")
    local last = Fx.state.frames
    local active, shots, frame, seen, drawn, others, waves = 0, 0, 0, false, 0, {}, 0
    -- A move that misses plays no animation: the turn is played again.
    for try = 1, 4 do
      if seen or game.stack:top() ~= screen then break end
      L.say("%s: turn %d", tag, try)
      local left = false
      L.U.tap(game, "a")
      L.waitFor("the move list", function() return screen.phase == "moves" end, 120)
      L.U.tap(game, "a")
      L.waitFor(("the turn of %s"):format(move), function()
        local anim = screen.anim
        local foe = anim and tostring(anim.animId or ""):find(move, 1, true) ~= nil
        -- The cart's draws since the last step, put down to the animation
        -- on screen (Growl's turn and the stat arrows are not counted).
        local now = Fx.state.frames
        local drewNow = now > last
        if now > last then
          if foe then drawn = drawn + (now - last)
          else
            local id = tostring(anim and anim.animId or "none")
            others[id] = (others[id] or 0) + (now - last)
          end
          last = now
        end
        -- Every frame drawn while the foe's move plays; the rest at the
        -- driver's speed.
        game.driverSpeed = foe and 1 or nil
        if foe then
          seen = true
          frame = frame + 1
          if SHOT_FRAMES[frame] then L.U.shot(game, ("%s/%s-f%03d.png"):format(L.out, tag, frame)) end
          -- The registers read here, or the cart's draw since the last
          -- step (Rollout's shake can fall between two reads).
          local fx = Fx.read(anim, Play.wholeBgTint, require("src.ui.gen2.BattleAnimView").scanlines) or (drewNow and turn.on)
          if fx then
            active = active + 1
            if type(fx) == "table" and fx.rows then waves = waves + 1 end
            if shots < SHOTS_PER_MOVE and active % 3 == 1 then
              shots = shots + 1
              L.U.shot(game, ("%s/%s-%02d.png"):format(L.out, tag, shots))
            end
          elseif PLAIN[move] and shots < 2 and frame % 8 == 4 then
            shots = shots + 1
            L.U.shot(game, ("%s/%s-%02d.png"):format(L.out, tag, shots))
          end
        end
        if screen.phase ~= "menu" then left = true end
        if screen.phase == "menu" and left then return true end
        if game.stack:top() ~= screen then return true end
        if not anim and screen.phase ~= "moves" and screen.phase ~= "menu" then L.U.tap(game, "a") end
        L.U.wait(1)
        return false
      end, 6000)
    end
    for id, n in pairs(others) do L.say("%s: %d cart draws during %s", tag, n, id) end
    results[#results + 1] = { tag = tag, active = active, drawn = drawn }
    L.say("%s: %d frames of the animation, %d with whole-screen work (%d waves), %d drawn by the cart, %d shots",
      tag, frame, active, waves, drawn, shots)
    L.check(seen, "%s was played", tag)
    if flat then
      L.say("%s in 2D: no checks", tag)
    elseif PLAIN[move] then
      L.check(active == 0 and drawn == 0, "%s: the mod's own draw throughout", tag)
    elseif not turn.on then
      L.check(drawn == 0, "%s with FIELD FX off: the mod's own draw", tag)
    else
      L.check(active > 0, "%s moves or recolours the whole screen", tag)
      L.check(drawn > 0, "%s: the cart drew the 3D picture (%d of %d frames)", tag, drawn, active)
      if WAVES[move] then L.check(waves > 0, "%s waves the whole field (%d frames)", tag, waves) end
    end
    if game.stack:top() ~= screen then
      L.check(index == #plan, "the battle lasted until the last move")
      break
    end
  end
  game.driverSpeed = nil
  Options.set(save, "fieldFx", true)
  Pipelines.setLevel("voxel", 0)
  L.pass("%d moves in 3D, whole-screen effects on the 3D picture", #results)
end
