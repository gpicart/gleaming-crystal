-- Polished 3.3.0's script commands that Crystal's engine lacks, and the
-- `callasm` routines that came with them.
--
--   nooryes            a yes/no box whose cursor starts on NO.  At load the
--                      row becomes a `yesorno` with `defaultNo` (translate):
--                      the engine keeps the question's box on screen only
--                      when the next command is `yesorno` (Vm:textStays).
--   toggleevent e      flips an event flag; hScriptVar = TRUE when it is now
--                      set.
--   digmod w, MAP      where Dig and an Escape Rope come out from now on
--                      (wDigWarpNumber, wDigMapGroup, wDigMapNumber).
--   memcall addr       runs the script whose bank and address the scripts
--                      left at addr with three `loadmem`: how the fossils'
--                      two scientists share one conversation.
--
-- ScriptLink.lua installs them with its own handlers (`install`).
local PREFIX = ((...) or "cart.runtime."):match("^(.-runtime%.)")
local Addresses = require(PREFIX .. "Addresses")
local Players = require(PREFIX .. "Players")
local PaletteSwaps = require(PREFIX .. "PaletteSwaps")
local TextBuffers = require(PREFIX .. "TextBuffers")
local NewCommands = {}

-- The words of DayCare_MeetGrandma.GetPlayerPronouns, for wStringBuffer3
-- and wStringBuffer4.
NewCommands.PRONOUNS = { girl = { "girl", "she" }, boy = { "boy", "he" } }

-- The shrine's front door is reached through this warp of the Dragon's Den.
NewCommands.SHRINE_FRONT_WARP = 2

-- Rewrites every `nooryes` row in place; returns how many.
function NewCommands.translate(scripts)
  local n = 0
  for _, list in pairs(scripts or {}) do
    for _, row in ipairs(type(list) == "table" and list or {}) do
      if type(row) == "table" and row.op == "nooryes" then
        row.op, row.defaultNo = "yesorno", true
        n = n + 1
      end
    end
  end
  return n
end

-- A copy of an event command's row as another command on the same flag.
local function eventRow(cmd, op)
  return { op = op, event = cmd.event, args = cmd.args }
end

function NewCommands.toggleevent(next, ctx, _op, args, cmd)
  next(ctx, "checkevent", args, eventRow(cmd, "checkevent"))
  local wasSet = ctx.vm.scriptVar ~= 0
  local op = wasSet and "clearevent" or "setevent"
  next(ctx, op, args, eventRow(cmd, op))
  ctx.vm.scriptVar = wasSet and 0 or 1
end

-- The engine's Dig reads World.lastOutdoor before the banked warp
-- (World:escapeRopeTarget), so that is the one to write.
function NewCommands.digmod(world, cmd)
  local def = world and world.maps and world.maps[cmd.mapName]
  local warp = def and def.warps and def.warps[cmd.warp]
  if not warp then return false end
  world:rememberOutdoor(cmd.mapName, warp.x, warp.y)
  return true
end

-- The scripts table's key for the pointer at `addr` (bank, low, high), or
-- nil while no script wrote one there.
function NewCommands.pointerKey(mem, addr)
  local bank, lo, hi = mem[addr], mem[addr + 1], mem[addr + 2]
  if not (bank and lo and hi) then return nil end
  return ("%02x:%02x%02x"):format(bank, hi, lo)
end

function NewCommands.memcall(next, ctx, op, args, cmd)
  local key = args and args[2] and NewCommands.pointerKey(ctx.vm.mem or {}, args[1] + args[2] * 256)
  if key and (ctx.vm.scripts or {})[key] then
    return next(ctx, "scall", {}, { op = "scall", script = key })
  end
  return next(ctx, op, args, cmd)
end

function NewCommands.pronouns(vm, gender)
  local words = Players.isGirl(gender) and NewCommands.PRONOUNS.girl or NewCommands.PRONOUNS.boy
  TextBuffers.put(vm, Addresses.ram.wStringBuffer3, words[1])
  TextBuffers.put(vm, Addresses.ram.wStringBuffer4, words[2])
end

-- wPrevWarp: the number, in the map just left, of the warp the player took.
function NewCommands.warpNumber(maps, ev)
  local def = maps and ev and maps[ev.fromMap]
  for i, warp in ipairs(def and def.warps or {}) do
    if warp == ev.warp or (ev.warp and warp.x == ev.warp.x and warp.y == ev.warp.y) then return i end
  end
  return nil
end

local function installCommands(K)
  local env, OWN = K.env, K.OWN
  OWN.toggleevent = NewCommands.toggleevent
  OWN.memcall = NewCommands.memcall
  PaletteSwaps.installCommand(OWN)
  function OWN.digmod(_next, _ctx, _op, _args, cmd)
    if not NewCommands.digmod(env.world and env.world(), cmd) then
      env.note("digmod: no warp %s in %s", tostring(cmd.warp), tostring(cmd.mapName))
    end
  end
  function OWN.yesorno(next, ctx, op, args, cmd)
    local world = env.world and env.world()
    local question = cmd.defaultNo and world and world.stayedTextBox
    if question then question.defaultNo = true end
    return next(ctx, op, args, cmd)
  end
end

local function installRoutines(K)
  local env, ASM, answer = K.env, K.ASM, K.answer
  local function world() return env.world and env.world() end
  -- Walking up to Route 24's bridge from Cerulean sets that route's scene:
  -- 0 under the bridge, 1 on it.
  local function route24(scene)
    return function()
      local w = world()
      if w and w.mapScenes then w.mapScenes.ROUTE_24 = scene end
    end
  end
  ASM["CeruleanCityPrepareRoute24BridgeOverhead.thisasm"] = route24(0)
  ASM["CeruleanCityPrepareRoute24BridgeUnderfoot.thisasm"] = route24(1)
  ASM["DayCare_MeetGrandma.GetPlayerPronouns"] = function(ctx)
    local w = world()
    local player = ((w and w.game and w.game.save) or {}).player or {}
    NewCommands.pronouns(ctx.vm, player.gender)
  end
  -- FALSE by the front door, where the Elder's test starts.
  ASM["DragonShrineTakeTestScene.CheckUsedBackDoor"] = function(ctx)
    answer(ctx, (env.prevWarp and env.prevWarp() or 0) - NewCommands.SHRINE_FRONT_WARP)
  end
end

function NewCommands.install(K)
  installCommands(K)
  installRoutines(K)
end

return NewCommands
