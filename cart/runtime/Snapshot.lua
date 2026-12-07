-- Snapshots of a settled overworld, for the autosave and
-- the boss retry.
--
-- A snapshot is the save table the engine's own SAVE would write
-- (Game2:snapshotSave, the live world folded into game.save), taken only
-- when the world is settled: no screen over it, no battle, no script, text
-- box, choice, warp or field animation (World:busy), the player standing on
-- a tile.  Those are the conditions the engine's checkpoint facade applies
-- to Gen 1's overworld (src/core/Checkpoint.lua), read on Gold's world.  A
-- snapshot is loaded with Game2:continueGame, the call the title's CONTINUE
-- makes, after the migrations a save read from disk goes through.
--
-- Nothing here writes the save file: the slot is written only by SAVE
-- (Game2:writeSave), which this module never calls.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Snapshot = {}

-- Maps where no snapshot is taken: the facilities and Trial Isle decide
-- their own losses (the Battle Tower and Factory, and every map the cart
-- added, which are Trial Isle's, its annex's and the rooms).
Snapshot.EXCLUDED = { "^CART_", "BATTLE_TOWER", "BATTLE_FACTORY" }

function Snapshot.excludedMap(mapId)
  if type(mapId) ~= "string" then return true end
  for _, pattern in ipairs(Snapshot.EXCLUDED) do
    if mapId:find(pattern) then return true end
  end
  return false
end

-- Whether something holds the world (a screen, a battle, a script, a text
-- box, a warp), regardless of the player's step.
function Snapshot.busy(game)
  if type(game) ~= "table" or game.phase ~= "play" then return true end
  local world = game.world
  if not (world and world.map and world.player) then return true end
  if game.stack and game.stack.top and game.stack:top() ~= nil then return true end
  if world.battleActive or world.pendingWarp ~= nil then return true end
  if world.busy and world:busy() then return true end
  return false
end

-- Settled: not busy, and the player on a tile.
function Snapshot.settled(game)
  if Snapshot.busy(game) then return false end
  local player = game.world.player
  if player.moving or player.targetX ~= nil or player.targetY ~= nil then return false end
  return true
end

-- The stamp a snapshot carries: when (os.time), where (the map and its
-- landmark's name when the data has one), the play time, whose game (the
-- player's name and ID, so an unsaved new game over the slot is not offered
-- as the slot's).
function Snapshot.stamp(game, save)
  local world = game and game.world
  local mapId = world and world.map and world.map.id
  local t = (save and save.playTime) or {}
  local player = (save and save.player) or {}
  -- The map sign's name (World:landmarkName), on one line.
  local place
  pcall(function()
    local name = world and world.landmarkName and world:landmarkName()
    if type(name) == "string" and name ~= "" then place = (name:gsub("\n", " ")) end
  end)
  return {
    time = os.time(), map = mapId, place = type(place) == "string" and place or nil,
    hours = tonumber(t.hours) or 0, minutes = tonumber(t.minutes) or 0,
    player = player.name, id = player.id or player.trainerId,
  }
end

-- The save as SAVE would write it, as a string (SaveSerializer's), so it
-- does not change with the live game.
function Snapshot.encode(game)
  local SaveSerializer = require("src.core.SaveSerializer")
  local ok, text = pcall(function() return SaveSerializer.encode(game:snapshotSave()) end)
  if not ok then return nil, text end
  return text
end

function Snapshot.decode(text)
  if type(text) ~= "string" then return nil end
  local SaveSerializer = require("src.core.SaveSerializer")
  return SaveSerializer.decode(text)
end

-- Loads a save table into the game: the migrations and normalization a save
-- read from disk goes through, then continueGame.
function Snapshot.load(game, save)
  if type(save) ~= "table" then return false end
  local Save = require("src.core.gen2.Save")
  Save.migrate(save)
  Save.normalize(save)
  game:continueGame(save)
  return true
end

-- Same game: the stamp's player matches the save's.
function Snapshot.sameGame(stamp, save)
  local player = type(save) == "table" and save.player or nil
  if type(stamp) ~= "table" or type(player) ~= "table" then return false end
  local id = player.id or player.trainerId
  return stamp.player == player.name and stamp.id == id
end

-- The per-step hook every snapshot user hangs on: World:tickFrameClocks,
-- which Game2 runs once per fixed step whatever is on top.
Snapshot.listeners = {}

function Snapshot.onStep(fn)
  Snapshot.listeners[#Snapshot.listeners + 1] = fn
end

function Snapshot.patch(World, _game)
  if World.cartSnapshotPatched then return end
  World.cartSnapshotPatched = true
  local tick = Patch.original(World, "tickFrameClocks")
  Patch.wrap(World, "tickFrameClocks", function(self, ...)
    local r = tick(self, ...)
    local g = Snapshot.state.game
    if g and g.world == self then
      for _, fn in ipairs(Snapshot.listeners) do
        local ok, err = pcall(fn, g)
        if not ok and Snapshot.state.log then Snapshot.state.log.say("snapshot listener: %s", tostring(err)) end
      end
    end
    return r
  end)
end

Snapshot.state = { game = nil, log = nil }

function Snapshot.apply(mod, Log)
  Snapshot.state.game = mod.game
  Snapshot.state.log = Log
  mod.events:on("game.ready", function() Snapshot.state.game = mod.game end)
  mod.events:on("save.loaded", function() Snapshot.state.game = mod.game end)
  Snapshot.patch(require("src.world.gen2.World"))
end

return Snapshot
