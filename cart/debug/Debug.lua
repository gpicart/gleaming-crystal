-- The debug menu (docs/dev/debug-menu-plan.md; how to build and install it:
-- docs/dev/debug-menu.md).
--
-- Only a dev build has this folder (cart/build.sh --dev): the release is
-- built without it, and cart/main.lua's last row, which loads this module
-- when it is there, then does nothing.  No file under cart/runtime/ names
-- these modules (tests/polished_cart_debugmenu_test.lua).
--
--   the row       DEBUG at the end of START (the `ui.start_menu.items` hook,
--                 an icon on the phone, a line on the list)
--   the root      the menu's first page: the tools, then the switches
--   the save      the first debug action that changes the game copies the
--                 slot's file beside it (slotN.lua.pre-debug, never
--                 overwritten) and marks the save (save.gleamingDebug); the
--                 file card shows DEBUG on it
--   the switches  no wild encounters, walk through walls (nothing underfoot
--                 pushes the player either: currents, whirlpools, ice, spin
--                 arrows, the Cycling Road's roll), trainers do not
--                 see the player: off at every boot, never saved
--
-- PR 1 has the warp (debug/Warp.lua) and the heal; the party, the battles
-- and the world come in their own modules, which add their rows with
-- Debug.addRow.
local MODULE = ...
local BASE = (MODULE or "cart.debug.Debug"):gsub("debug%.Debug$", "")
local DebugList = require(BASE .. "debug.DebugList")
local Warp = require(BASE .. "debug.Warp")

local Debug = {}

Debug.KEY = "gleamingDebug"
Debug.COPY_SUFFIX = ".pre-debug"
Debug.LABEL = "Debug"

-- The links' places on the engine's hook chains.  Outermost on START, so
-- the row is the last one whatever the cart's own links add; the
-- collision link sits alone on its chain (cart/runtime/HookOrder.lua has
-- none there).
Debug.START_PRIORITY = 100
Debug.COLLISION_PRIORITY = 100

-- The phone's icon: a wrench, gold (ui/PhoneIcons.lua's format).
Debug.ICON = { colour = { 200, 148, 32 }, rows = {
  "................",
  "..........###...",
  ".........##.....",
  "........##..##..",
  "........##..##..",
  "........######..",
  ".......#####....",
  "......###.......",
  ".....###........",
  "....###.........",
  "...###..........",
  "..###...........",
  ".###............",
  ".##.............",
  "................",
  "................",
} }

-- The switches, off at every boot (decision 9).
Debug.switches = { noWild = false, walls = false, blind = false }

Debug.SWITCHES = {
  { key = "noWild", label = "No wild encounters" },
  { key = "walls", label = "Walk through walls" },
  { key = "blind", label = "Trainers do not see you" },
}

-- The root's rows from the later PRs: { label, value(game), action(list,
-- game), order }, sorted by order (the warp is 10, the party 20, the
-- battles 30, the world 40, the heal 90).
Debug.extraRows = {}

function Debug.addRow(row)
  Debug.extraRows[#Debug.extraRows + 1] = row
end

-- The menu's other modules (the plan's PRs 2 to 4), each in its own file
-- of debug/: Debug.apply requires the ones that are there and calls their
-- register(Debug), which adds their rows.  A file not there is skipped.
Debug.MODULES = { "PartyEdit", "BattleTest", "WorldEdit" }

function Debug.loadModules()
  local loaded = {}
  for _, name in ipairs(Debug.MODULES) do
    local full = BASE .. "debug." .. name
    local ok, mod = pcall(require, full)
    if ok and type(mod) == "table" then
      if mod.register then mod.register(Debug) end
      loaded[#loaded + 1] = name
    elseif not tostring(mod):find("module '" .. full .. "' not found", 1, true) then
      error(mod, 0)
    end
  end
  return loaded
end

-- ------------------------------------------------------------ the save

-- Copies `path` to path .. ".pre-debug" once: answers "copied", "kept"
-- (the copy was already there: never overwritten) or "none" (no file yet,
-- a game never saved).  `fs` answers getInfo, read and write, as
-- love.filesystem does.
function Debug.copyOnce(fs, path)
  if not (fs and path) then return "none" end
  local copy = path .. Debug.COPY_SUFFIX
  if fs.getInfo(copy) then return "kept" end
  if not fs.getInfo(path) then return "none" end
  local body = fs.read(path)
  if not body then return "none" end
  fs.write(copy, body)
  return "copied"
end

-- The slot's file and the filesystem it lives on, as the engine's own save
-- writes it (Save.filenames, SaveData.persistenceFs).
function Debug.saveFile(save)
  local okS, Save = pcall(require, "src.core.gen2.Save")
  local okD, SaveData = pcall(require, "src.core.SaveData")
  if not (okS and Save.filenames) then return nil end
  local main = Save.filenames(save and save.version)
  local fs = okD and SaveData.persistenceFs and SaveData.persistenceFs() or (rawget(_G, "love") and love.filesystem)
  return main, fs
end

-- Before a debug action changes the game: the copy (once) and the mark.
-- Answers what Debug.copyOnce did, or "marked" for a save already marked.
function Debug.protect(save, fs, path)
  if type(save) ~= "table" then return "none" end
  if save[Debug.KEY] == true then return "marked" end
  if not fs then path, fs = Debug.saveFile(save) end
  local done = Debug.copyOnce(fs, path)
  save[Debug.KEY] = true
  return done
end

local function protectGame(game)
  local done = Debug.protect(game and game.save)
  if Debug.log and done ~= "marked" then Debug.log("debug: save marked DEBUG (%s)", done) end
end

-- ------------------------------------------------------------ the pages

local function onOff(v) return v and "On" or "Off" end

local function placeName(game)
  local world = game and game.world
  local map = world and world.map
  if not map then return "" end
  local data = game.data or {}
  local landmarks = data.gen2Landmarks
  local index = map.def and map.def.landmark
  local order = landmarks and landmarks.order
  local name = type(index) == "number" and order and order[index + 1] or nil
  if name and name ~= "SPECIAL_MAP" then return Warp.landmarkName(landmarks, name) end
  return Warp.mapName(map.id)
end

-- A landmark's maps.
function Debug.openMaps(game, entry)
  local list = DebugList.new(game, {
    title = entry.name,
    hint = "A Go   B Back",
    rows = function()
      local rows = {}
      for _, id in ipairs(entry.maps) do
        local def = game.world and game.world.maps and game.world.maps[id]
        rows[#rows + 1] = {
          label = Warp.mapName(id),
          value = def and def.environment and def.environment:sub(1, 1) .. def.environment:sub(2):lower() or nil,
          action = function(l) Debug.warp(game, id, l) end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

-- The warp: the menus close, the player lands (debug/Warp.lua).
function Debug.warp(game, mapId, list)
  protectGame(game)
  local ok, why = Warp.go(game, mapId)
  if Debug.log then Debug.log("debug: warp to %s%s", tostring(mapId), ok and "" or (" failed: " .. tostring(why))) end
  if not ok and list then list:say("Cannot warp: " .. tostring(why), DebugList.COL.red) end
  return ok
end

Debug.state = { tab = 1 }

-- The warp's page: a tab a region.
function Debug.openWarp(game)
  local data = game.data or {}
  local groups = Warp.groups(game.world and game.world.maps or data.gen2Maps, data.gen2Landmarks)
  local list
  list = DebugList.new(game, {
    title = "Warp",
    tabs = Warp.TABS,
    tab = Debug.state.tab,
    hint = "A Go   SEL Region   B Back",
    onTab = function(i) Debug.state.tab = i end,
    rows = function(l)
      local rows = {}
      for _, entry in ipairs(groups[Warp.REGIONS[l.tab]] or {}) do
        local many = #entry.maps > 1
        rows[#rows + 1] = {
          label = entry.name,
          value = many and (#entry.maps .. " maps") or nil,
          action = function(me)
            if many then Debug.openMaps(game, entry) else Debug.warp(game, entry.maps[1], me) end
          end,
        }
      end
      return rows
    end,
  })
  game.stack:push(list)
  return list
end

-- Heals the party as a Pokemon Center does (World:healParty).
function Debug.heal(game)
  local world = game and game.world
  if not (world and world.healParty) then return false end
  protectGame(game)
  world:healParty()
  return true
end

-- The root's rows.
function Debug.rootRows(game)
  local rows = {
    { order = 10, label = "Warp to map", value = function() return placeName(game) end,
      action = function() Debug.openWarp(game) end },
    { order = 90, label = "Heal party",
      value = function() return #((game.save and game.save.party) or {}) .. " Pok\xc3\xa9mon" end,
      action = function(list) if Debug.heal(game) then list:say("Party healed") end end },
  }
  for _, row in ipairs(Debug.extraRows) do rows[#rows + 1] = row end
  table.sort(rows, function(a, b) return (a.order or 50) < (b.order or 50) end)
  local out = {}
  for _, row in ipairs(rows) do
    out[#out + 1] = {
      label = row.label,
      value = type(row.value) == "function" and row.value(game) or row.value,
      action = row.action and function(list) row.action(list, game) end,
    }
  end
  for _, s in ipairs(Debug.SWITCHES) do
    out[#out + 1] = {
      label = s.label, value = onOff(Debug.switches[s.key]),
      colour = Debug.switches[s.key] and DebugList.COL.green or nil,
      action = function() Debug.switches[s.key] = not Debug.switches[s.key] end,
    }
  end
  return out
end

function Debug.open(game)
  local list = DebugList.new(game, {
    title = nil,
    rows = function() return Debug.rootRows(game) end,
    onClose = function() end,
  })
  game.stack:push(list)
  return list
end

-- The START row.
function Debug.startRow()
  return {
    label = Debug.LABEL, desc = { "Dev build", "tools" }, icon = Debug.ICON, debugMenu = true,
    onSelect = function(g) Debug.open(g) end,
  }
end

-- ------------------------------------------------------------ the switches

-- The collision link: through walls and people, inside the map (the edge
-- still asks the connection).
function Debug.collision(nextFn, allowed, ctx)
  local out = nextFn(allowed, ctx)
  if not Debug.switches.walls or out then return out end
  local world = Debug.world and Debug.world()
  if not (ctx and world and ctx.mover ~= nil and ctx.mover == world.player) then return out end
  if ctx.reason == "bounds" then return out end
  local map = ctx.map
  if map and map.inBounds and not map:inBounds(ctx.toX, ctx.toY) then return out end
  ctx.reason = nil
  return true
end

-- The forced-movement link: with walk-through-walls on, nothing underfoot
-- moves the player.  World:stepBody reads the tile it stands on and lets a
-- current ($3x, a waterfall's top included), a whirlpool, an ice slide
-- (World.turningDirection latched on ice), Viridian's spin arrows (the cart's
-- SpinTiles, a layer of currentDirection under this one) or the Cycling
-- Road's downhill roll pick the step instead of the d-pad.  Doors still walk
-- the player out (doorForcedDirection is not touched).  Debug.stepping is the
-- world being stepped, so the currents and whirlpools still read true for
-- everything else (HM WATERFALL / WHIRLPOOL, the 3D, the placers).
function Debug.forcedOff()
  return Debug.switches.walls == true
end

function Debug.applyForced()
  local Permissions = require("src.world.gen2.Permissions")
  local World = require("src.world.gen2.World")
  local Bike = require("src.world.gen2.Bike")
  local Patch = require(BASE .. "runtime.Patch")
  local stepBody = Patch.original(World, "stepBody")
  World.stepBody = function(self, ...)
    if not Debug.forcedOff() then return stepBody(self, ...) end
    -- The ice latch and the spin slide end with the switch on, before the
    -- step reads them and after (acceptsMenuInput reads the latch too).
    self.turningDirection, self.cartSpinning = nil, nil
    local prev = Debug.stepping
    Debug.stepping = self
    local a, b, c = stepBody(self, ...)
    Debug.stepping = prev
    self.turningDirection, self.cartSpinning = nil, nil
    return a, b, c
  end
  local currentDirection = Patch.original(Permissions, "currentDirection")
  Permissions.currentDirection = function(coll, ...)
    if Debug.stepping and Debug.forcedOff() then return nil end
    return currentDirection(coll, ...)
  end
  local isWhirlpool = Patch.original(Permissions, "isWhirlpool")
  Permissions.isWhirlpool = function(coll, ...)
    if Debug.stepping and Debug.forcedOff() then return false end
    return isWhirlpool(coll, ...)
  end
  local forcedDirection = Patch.original(Bike, "forcedDirection")
  Bike.forcedDirection = function(dir, downhill, ...)
    if Debug.forcedOff() then return dir end
    return forcedDirection(dir, downhill, ...)
  end
end

function Debug.apply(mod, opts)
  opts = opts or {}
  local Patch = require(BASE .. "runtime.Patch")
  local Log = opts.Log
  Debug.log = Log and Log.say
  Debug.world = function() return mod.game and mod.game.world end
  Debug.switches.noWild, Debug.switches.walls, Debug.switches.blind = false, false, false
  Debug.extraRows = {}
  Debug.loadModules()
  mod.hooks:wrap("ui.start_menu.items", function(nextFn, game, items)
    local out = nextFn(game, items)
    if type(out) ~= "table" then return out end
    out[#out + 1] = Debug.startRow()
    return out
  end, Debug.START_PRIORITY)
  mod.hooks:wrap("movement.collision", Debug.collision, Debug.COLLISION_PRIORITY)
  -- The three switches' wraps.  Patch.original checks each target; the
  -- wrap itself is a plain assignment, so that Patch's registry, the seams
  -- index and the patch chain stay the release's (tools/patch_chain.lua
  -- looks through these to the cart's chain under them).  Each keeps the
  -- function under it in a local named after the field, as the chain tool
  -- reads it.
  local World = require("src.world.gen2.World")
  local tryWildEncounter = Patch.original(World, "tryWildEncounter")
  World.tryWildEncounter = function(self, ...)
    if Debug.switches.noWild then return false end
    return tryWildEncounter(self, ...)
  end
  local tryContestEncounter = Patch.original(World, "tryContestEncounter")
  World.tryContestEncounter = function(self, ...)
    if Debug.switches.noWild then return false end
    return tryContestEncounter(self, ...)
  end
  local checkTrainerBattle = Patch.original(World, "checkTrainerBattle")
  World.checkTrainerBattle = function(self, ...)
    if Debug.switches.blind then return false end
    return checkTrainerBattle(self, ...)
  end
  Debug.applyForced()
  if Debug.log then Debug.log("debug: the debug menu is on (a dev build); DEBUG in START") end
  return true
end

return Debug
