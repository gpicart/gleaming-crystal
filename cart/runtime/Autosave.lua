-- The autosave.
--
-- Not Polished's.  With AUTOSAVE on (the default), the game is snapshotted
-- after every map change and every battle, once the world is settled
-- (Snapshot.settled: the next frame with no screen, script, text box, warp
-- or step under way; it waits up to WAIT frames, then gives that moment
-- up).  The snapshot goes to the mod's own storage (mod.storage:write, under
-- mod_storage/<game>/<playthrough>/gleaming_crystal/), in two rotating
-- copies, autosave-a and autosave-b.  It never touches the slot's save
-- file: that is written only by SAVE (gpicart: the autosave only if it is kept
-- apart from the save).
--
-- On the title's CONTINUE, when the newer of the two copies is newer than
-- the save (its stamp's time against the save's meta.savedAt) and belongs to
-- the same game (the player's name and ID), the cart asks "An autosave is
-- newer than your save. Load the autosave?".  YES continues from it, NO
-- from the save.  With no newer autosave nothing is asked.
--
-- Not taken: in the facilities and Trial Isle (Snapshot.excludedMap), during
-- the Bug-Catching Contest.
--
-- What it costs (the audit's M8): a snapshot is 11 to 15 ms of CPU and a
-- write.  So a map change within GAP steps of the last autosave waits
-- until GAP has passed (the moment stays armed, and the autosave then takes
-- the world as it is); a battle's end does not wait.  And a snapshot equal
-- to the last one written, play time aside, is not written.
--
-- Closing a menu (START, the bag, the party, the PC...) back to the
-- overworld does not autosave (gpicart, 2026-11-24): it made the menu's
-- close hitch.  What was done in a menu is kept by the next map change or
-- battle.
--
-- Mechanisms: map.entered and battle.ended (events), the per-step listener
-- of Snapshot.lua, mod.storage (read and write).  The CONTINUE question is
-- asked by the main menu's one press (ui/TitleView.lua, Autosave.continueOffer).
local PREFIX = (...):match("^(.-)[^%.]+$")
local Snapshot = require(PREFIX .. "Snapshot")
local Ask = require(PREFIX .. "ui.Ask")

local Autosave = {}

Autosave.KEYS = { "autosave-a", "autosave-b" }
Autosave.WAIT = 300
Autosave.GAP = 600  -- steps (60 a second): ten seconds of play

Autosave.state = { options = nil, mod = nil, armed = nil, next = 1, log = nil, writes = 0, skipped = 0,
  tick = 0, lastTick = nil, lastText = nil }

-- The snapshot's text without what changes by itself (the play time, the
-- meta's stamps), to tell an unchanged game from a changed one.
function Autosave.fingerprint(save)
  if type(save) ~= "table" then return nil end
  local copy = {}
  for k, v in pairs(save) do copy[k] = v end
  copy.playTime, copy.meta, copy.savedAt = nil, nil, nil
  local ok, text = pcall(function() return require("src.core.SaveSerializer").encode(copy) end)
  return ok and text or nil
end

function Autosave.enabled(save)
  local Options = Autosave.state.options
  if not Options then return true end
  return Options.get(save, "autosave") ~= false
end

-- Whether a moment may be saved at all (the option, the place, the contest).
function Autosave.allowed(game)
  local save = game and game.save
  if not (save and Autosave.enabled(save)) then return false end
  local world = game.world
  local mapId = world and world.map and world.map.id
  if Snapshot.excludedMap(mapId) then return false end
  local okC, BugContest = pcall(require, "src.core.gen2.BugContest")
  if okC and BugContest.isActive and BugContest.isActive(save) then return false end
  return true
end

-- The newer of two stored autosaves (each { stamp, save } or nil).
function Autosave.newest(a, b)
  local ta = type(a) == "table" and type(a.stamp) == "table" and tonumber(a.stamp.time) or nil
  local tb = type(b) == "table" and type(b.stamp) == "table" and tonumber(b.stamp.time) or nil
  if ta and (not tb or ta >= tb) then return a end
  if tb then return b end
  return nil
end

-- Whether `entry` is to be offered over the slot's save `save`.
function Autosave.offer(entry, save)
  if type(entry) ~= "table" or type(entry.save) ~= "table" then return false end
  if not Snapshot.sameGame(entry.stamp, save) then return false end
  return (tonumber(entry.stamp.time) or 0) > Autosave.savedAt(save)
end

-- When the slot was last written: Save.save stamps `save.savedAt` on every
-- write (the Hall of Fame's too), Game2:writeSave also `meta.savedAt`; the
-- later of the two.
function Autosave.savedAt(save)
  if type(save) ~= "table" then return 0 end
  local a = tonumber(save.savedAt) or 0
  local b = type(save.meta) == "table" and tonumber(save.meta.savedAt) or 0
  return math.max(a, b)
end

-- The question's text: four lines of the text box at most, the place and
-- the play time on their own.
function Autosave.question(stamp)
  local lines = { "An autosave is newer. Load it?" }
  if stamp and stamp.place then lines[#lines + 1] = stamp.place end
  if stamp then lines[#lines + 1] = ("Time %d:%02d"):format(stamp.hours or 0, stamp.minutes or 0) end
  return table.concat(lines, "\n")
end

-- Writes one snapshot now.  Returns true when it was written.
function Autosave.write(game)
  local mod = Autosave.state.mod
  local storage = mod and mod.storage
  if not storage then return false end
  local save = game:snapshotSave()
  local text = Autosave.fingerprint(save)
  if text and text == Autosave.state.lastText then
    Autosave.state.skipped = Autosave.state.skipped + 1
    Autosave.state.lastTick = Autosave.state.tick
    return false
  end
  local entry = { stamp = Snapshot.stamp(game, save), save = save }
  local key = Autosave.KEYS[Autosave.state.next]
  local ok, code = storage:write(game, key, entry)
  if ok then
    Autosave.state.next = Autosave.state.next % #Autosave.KEYS + 1
    Autosave.state.writes = Autosave.state.writes + 1
    Autosave.state.last = entry.stamp
    Autosave.state.lastText = text
    Autosave.state.lastTick = Autosave.state.tick
  elseif Autosave.state.log then
    Autosave.state.log.say("autosave: not written (%s)", tostring(code))
  end
  return ok and true or false
end

-- The step listener: an armed moment is saved on its first settled frame.
function Autosave.step(game)
  Autosave.state.tick = Autosave.state.tick + 1
  local armed = Autosave.state.armed
  if not armed then return end
  if armed.reason ~= "battle" and Autosave.waiting() then return end
  armed.frames = armed.frames + 1
  if armed.frames > Autosave.WAIT then
    Autosave.state.armed = nil
    return
  end
  if not Snapshot.settled(game) then return end
  Autosave.state.armed = nil
  if Autosave.allowed(game) then Autosave.write(game) end
end

-- Whether the last autosave is younger than GAP steps.
function Autosave.waiting()
  local last = Autosave.state.lastTick
  return last ~= nil and Autosave.state.tick - last < Autosave.GAP
end

-- A battle's end wins over a moment already armed for a map.
function Autosave.arm(reason)
  local armed = Autosave.state.armed
  if armed and armed.reason == "battle" then return end
  Autosave.state.armed = { frames = 0, reason = reason }
end

-- The stored autosaves for the save `save` read at the title (no game in
-- play yet): the storage is addressed by the save's own playthrough.
function Autosave.stored(save)
  local mod = Autosave.state.mod
  local storage = mod and mod.storage
  if not (storage and type(save) == "table") then return nil end
  local id = type(save.meta) == "table" and save.meta.playthroughId or nil
  if type(id) ~= "string" or id == "" then
    local okS, SaveData = pcall(require, "src.core.SaveData")
    if okS and SaveData.selectedPlaythroughId then id = SaveData.selectedPlaythroughId(save) end
  end
  if type(id) ~= "string" or id == "" then return nil end
  local proxy = { save = { version = save.version, meta = { playthroughId = id } } }
  local found = {}
  for i, key in ipairs(Autosave.KEYS) do
    local ok, value = pcall(storage.read, storage, proxy, key)
    found[i] = ok and type(value) == "table" and value or nil
  end
  return Autosave.newest(found[1], found[2])
end

-- The newer autosave CONTINUE offers for `save`, or nil.
function Autosave.newerFor(save)
  local ok, entry = pcall(Autosave.stored, save)
  if ok and entry and Autosave.offer(entry, save) then return entry end
  return nil
end

-- CONTINUE on the main menu (ui/TitleView.lua): when a newer autosave
-- exists, asks which one to load and answers true (the question continues
-- the game); otherwise false, and the menu continues from the save.
function Autosave.continueOffer(menu, ask)
  local entry = Autosave.newerFor(menu.save)
  if not (entry and menu.onContinue) then return false end
  local onContinue, normal = menu.onContinue, menu.save
  ;(ask or Ask).push(menu.game, Autosave.question(entry.stamp), function(yes)
    if yes then
      Snapshot.load(menu.game, entry.save)
    else
      onContinue(normal)
    end
  end)
  return true
end

function Autosave.apply(mod, Options, Log)
  Autosave.state.options = Options
  Autosave.state.mod = mod
  Autosave.state.log = Log
  mod.events:on("map.entered", function() Autosave.arm("map") end)
  mod.events:on("battle.ended", function() Autosave.arm("battle") end)
  mod.events:on("save.loaded", function()
    Autosave.state.armed = nil
    Autosave.state.lastText, Autosave.state.lastTick = nil, nil
  end)
  Snapshot.onStep(Autosave.step)
  Log.say("autosave: on map changes and after battles, apart from the save (AUTOSAVE)")
end

return Autosave
