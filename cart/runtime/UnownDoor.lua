-- The Elite Four opens the Unown door: the Ruins of Alph's small chamber
-- (the way to Cynthia) and the Embedded Tower on Route 47 (Steven).
--
-- In Polished one event opens both, EVENT_DOOR_OPENED_IN_RUINS_OF_ALPH:
-- the Research Center's scientist sets it once all 28 Unown are caught
-- (RuinsOfAlphResearchCenterScientist3Script, the earthquake), and the
-- maps' tile callbacks (RuinsofAlphOutsideTileScript, Route47TileScript)
-- open the two doors from it.  Nothing else sets it.
--
-- Here the League does it too: on every arrival with the Elite Four beaten
-- (EVENT_BEAT_ELITE_FOUR) and EXTRAS on, the cart sets the event, before
-- the map's callbacks so the door is open on the first look.  Lyra (or
-- Elm) calls about the quake (Announce.lua, key `doors`).  With EXTRAS
-- Off it stays Polished's: the Unown only.
--
-- The Unown still work as before.  When the door is already open the
-- scientist gives the Unown Doll and stops there: no second earthquake and
-- no "another chamber" scene outside; the cart marks the climax done
-- (EVENT_RUINS_OF_ALPH_CLIMAX_DONE), as the ROM's scene would have.
--
-- Mechanisms: a wrap of World:setMap, and a branch spliced into the
-- scientist's script in data.gen2Scripts (a ROM `checkevent` and
-- `iftruefwd` to a script of the cart's).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.UnownDoor"):gsub("UnownDoor$", "")

local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local Door = {}

-- Polished's flags (constants/event_flags.asm, counted from 0).
Door.EVENT_BEAT_ELITE_FOUR = 73
Door.EVENT_DOOR_OPENED = 702 -- EVENT_DOOR_OPENED_IN_RUINS_OF_ALPH
Door.EVENT_UNOWN_DOLL = 590 -- EVENT_DECO_UNOWN_DOLL
Door.EVENT_CLIMAX_DONE = 2190 -- EVENT_RUINS_OF_ALPH_CLIMAX_DONE

-- The scientist's .PrinterAvailable and the line the quake cuts ("You
-- can--"): the branch goes right before it.
Door.SCRIPT = PLACE["RuinsOfAlphResearchCenterScientist3Script.PrinterAvailable"]
Door.CUT_TEXT = PLACE["RuinsofAlphResearchCenterScientistInterruptedText"]
Door.OPEN = "cart:unowndoor_open"

local function lohi(n) return { n % 256, math.floor(n / 256) } end

-- Whether the League opens the door now.  `events` is the VM's table.
function Door.due(events, extras)
  if not events or extras == false then return false end
  return events:get(Door.EVENT_BEAT_ELITE_FOUR) and not events:get(Door.EVENT_DOOR_OPENED) and true or false
end

Door.state = {}

-- On arrival anywhere: the event.  Answers true when set.
function Door.arrive(world, save)
  if not (world and world.events) then return false end
  local extras = true
  if save then extras = require(ROOT .. "Options").extrasOn(save) end
  if not Door.due(world.events, extras) then return false end
  world.events:set(Door.EVENT_DOOR_OPENED, true)
  Door.state.opened = (Door.state.opened or 0) + 1
  return true
end

-- The scientist's branch: with the door already open, close the text, mark
-- the climax done and end.  Answers true when placed (false on a second
-- call or when the script is not Polished's).
function Door.patchScript(scripts)
  local list = type(scripts) == "table" and scripts[Door.SCRIPT]
  if type(list) ~= "table" then return false end
  for _, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "iftruefwd" and cmd.script == Door.OPEN then return false end
  end
  for i, cmd in ipairs(list) do
    if type(cmd) == "table" and cmd.op == "writetext" and cmd.text == Door.CUT_TEXT then
      table.insert(list, i, { op = "iftruefwd", script = Door.OPEN, args = { 0 } })
      table.insert(list, i, { op = "checkevent", event = Door.EVENT_DOOR_OPENED, args = lohi(Door.EVENT_DOOR_OPENED) })
      scripts[Door.OPEN] = {
        { op = "closetext" },
        { op = "setevent", event = Door.EVENT_CLIMAX_DONE, args = lohi(Door.EVENT_CLIMAX_DONE) },
        { op = "end" },
      }
      return true
    end
  end
  return false
end

Door.hooked = false
function Door.hook(mod)
  if Door.hooked then return end
  Door.hooked = true
  local World = require("src.world.gen2.World")
  local setMap = Patch.original(World, "setMap")
  Patch.wrap(World, "setMap", function(self, mapId, ...)
    pcall(Door.arrive, self, mod and mod.game and mod.game.save)
    return setMap(self, mapId, ...)
  end)
end

function Door.apply(mod, Log)
  local data = mod and mod.game and mod.game.data
  local placed = Door.patchScript(data and data.gen2Scripts)
  Door.hook(mod)
  if Log then
    Log.say("unowndoor: the League opens the Unown door (scientist %s)", placed and "patched" or "not patched")
  end
  return true
end

return Door
