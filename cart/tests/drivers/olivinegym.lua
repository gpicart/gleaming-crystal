-- Olivine Gym's two trainers battle (OlivineGymTrainers.lua): Polished's
-- talking trainers (`trainer 0, 0`) get a party each.  Each spots the
-- player, walks up, says the cart's line, battles, and then lets the
-- player by with its flag set.  With Gmarc's Gen 2 Voxel Mod installed,
-- the walk runs in 3D too (VOXEL=0 keeps it in 2D).
--
-- OG_SAVE=<a save file> starts from a player's own save; TAPS=1 presses A
-- every 20 frames through the scripts, as a player does, instead of the
-- walk's own helper (it then also fights through P.through).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/olivinegym.lua
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "olivinegym")
local Mon = require("src.battle.gen2.Mon")

-- Polished's event flags (constants/event_flags.asm, counted from 0).
local EV = { LASS = 36, GENTLEMAN = 37, JASMINE_RETURNED = 38, GOT_SECRETPOTION = 41, BEAT_JASMINE = 744 }

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function state(world)
  local top = world.game and world.game.stack and world.game.stack:top()
  local vm = world.vm
  local cmd = vm and vm.cmdList and vm.cmdIndex and vm.cmdList[vm.cmdIndex]
  return ("op=%s busy=%s vm=%s textbox=%s pending=%s battleActive=%s moveState=%s top=%s"):format(
    tostring(cmd and cmd.op), tostring(world:busy()), tostring(world.vm and world.vm:running()),
    tostring(world.textbox ~= nil),
    tostring(world.pendingTrainerBattle ~= nil), tostring(world.battleActive), tostring(world.moveState ~= nil),
    tostring(top and (top.name or (top.battle and "battle") or tostring(top))))
end

return function(game)
  L.open("olivinegym")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  L.start(game, "olivinegym", {
    badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM" },
    events = { EV.JASMINE_RETURNED, EV.GOT_SECRETPOTION },
  })
  -- OG_SAVE=<a save file>: a player's own save (e.g. gpicart's slot1.lua),
  -- loaded as it is, then the walk from the gym's door.
  local own = os.getenv("OG_SAVE")
  if own and own ~= "" then
    local f = assert(io.open(own, "r"), "no save at " .. own)
    local raw = f:read("*a"); f:close()
    local SaveSerializer = require("src.core.SaveSerializer")
    local Save = require("src.core.gen2.Save")
    local decoded = SaveSerializer.decode(raw)
    Save.migrate(decoded); Save.normalize(decoded)
    game:continueGame(decoded)
    L.U.wait(60)
    L.say("the player's own save: %s", own)
  end
  local data, save = game.data, game.save
  if not own or own == "" then
  local lead = Mon.new(data, "TYPHLOSION", 50)
  lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  save.party = { lead }
  game.world.events:set(EV.LASS, false)
  game.world.events:set(EV.GENTLEMAN, false)
  -- Polished hides the gym's people (Jasmine and both trainers) while she
  -- is at the Lighthouse (EVENT_OLIVINE_GYM_JASMINE, 1700).
  game.world.events:set(1700, false)
  end

  local ok, Voxel = pcall(cartModule, game, "compat.Voxel")
  local voxel = ok and Voxel.state and Voxel.state.api and os.getenv("VOXEL") ~= "0"
  if voxel then
    require("src.render.Pipelines").setLevel("voxel", tonumber(os.getenv("VOXEL_LEVEL") or "1") or 1)
    L.say("3D: the voxel mod is on")
  else
    L.say("2D (%s)", ok and tostring(Voxel.state and Voxel.state.reason) or "no compat.Voxel")
  end

  game.world:warpToMapId("OLIVINE_GYM", 4, 15, "up")
  P.settle(game)
  W.at(game.world, "OLIVINE_GYM", 4, 15, "the gym's door")

  -- Column 4, north: the Gentleman (3,10) looks right at row 10, the Lass
  -- (6,7) looks left at row 7.
  local seen = {}
  for _ = 1, 10 do
    local world = game.world
    if world.player.cellY <= 6 then break end
    W.step(game, "up", true)
    world = game.world
    if world:busy() or W.waiting(world) then
      local at = world.player.cellY
      L.say("a script runs at (4,%d): %s", at, state(world))
      local battles = {}
      P.input = function(top)
        local b = top and type(top.battle) == "table" and top.battle
        if b and not battles[b] then
          battles[b] = true
          local tr = b.trainer or (b.state and b.state.trainer) or {}
          battles[#battles + 1] = tostring(tr.className or tr.classId or tr.class) .. " " .. tostring(tr.name)
        end
        return nil
      end
      local pages
      local okTalk, err = pcall(function()
        if os.getenv("TAPS") == "1" then
          -- A pressed every 20 frames, as a player does, until the world
          -- lets go (or 2400 frames); a battle is fought by the walk's helper.
          for f = 1, 2400 do
            if P.inBattle(game) then P.input(game.stack:top()); P.fight(game, "trainer at row " .. at) end
            if not game.world:busy() and not W.waiting(game.world) and not P.inBattle(game) then return end
            if f % 20 == 0 then L.U.tap(game, "a") end
            if f % 240 == 0 then L.say("frame %d: %s", f, state(game.world)) end
            L.U.wait(1)
          end
          error("the talk never ends: " .. state(game.world), 0)
        end
        pages = P.through(game, "trainer at row " .. at)
      end)
      P.input = nil
      if not okTalk then
        L.say("stuck: %s", state(game.world))
        L.U.shot(game, L.out .. "/olivinegym-stuck.png")
        error(err, 0)
      end
      L.say("pages: %s", table.concat(pages or {}, " | "):sub(1, 400))
      L.check(#battles == 1, "row %d: one battle (%s)", at, table.concat(battles, ", "))
      L.check(not P.inBattle(game), "row %d: back on the map", at)
      seen[#seen + 1] = at
    end
  end
  L.check(game.world.events:get(EV.GENTLEMAN), "the Gentleman's flag is set")
  L.check(game.world.events:get(EV.LASS), "the Lass's flag is set")
  L.check(not game.world:busy(), "the player walks on (%s)", state(game.world))
  L.check(game.world.player.cellY <= 6, "past both trainers (at row %d)", game.world.player.cellY)
  L.U.shot(game, L.out .. "/olivinegym-past.png")
  L.check(#seen == 2, "two trainers spotted the player (rows %s)", table.concat(seen, ","))
  L.pass("Olivine Gym: both trainers battle and let the player by (%s)", voxel and "3D" or "2D")
end
