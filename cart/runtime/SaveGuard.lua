-- Whether a save is the cart's (the audit's A2).
--
-- Installed without its cartridge, the cart shares the base game's save
-- folder, so CONTINUE can open a save that plain Crystal wrote.  The cart
-- used to convert every Pokemon of any save it loaded to Polished's stats
-- (battle/Identity.lua), which a save of plain Crystal does not want back.
--
-- Now a save the cart writes carries a stamp, save.gleamingCart.  On
-- `save.loaded`:
--   * a stamped save is the cart's, or was refused before (`foreign`);
--   * an unstamped save is the cart's when it carries what the cart writes
--     (save.gleamingOptions, save.polishedLuckyDay, or a Pokemon with
--     Polished's six DVs): the saves written before the stamp.  It is
--     stamped;
--   * an unstamped save with no Pokemon at all has nothing to convert, and
--     is taken as the cart's;
--   * anything else is not the cart's: it is stamped `foreign`, its
--     Pokemon are not converted (now or on a later load), and the player is
--     told once the world is settled.
--
-- The stamp's `v` is the line of Gleaming the save belongs to.  1.x played on
-- Polished 3.2.3, whose maps, events and flags are not 3.3.0's, so a 1.x save
-- cannot go on in 2.0: the main menu's CONTINUE says so and leaves the save
-- as it is (ui/TitleView.lua, SaveGuard.oldLine).
local Patch = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Patch")

local SaveGuard = {}

SaveGuard.KEY = "gleamingCart"
SaveGuard.LINE = 2
-- ui/Ask.lua wraps it: four lines of eighteen columns.
SaveGuard.OLD_LINE_TEXT = "This save is from Gleaming 1.x. This version needs a new game."
SaveGuard.FOREIGN_TEXT = "This save was not\nmade with Gleaming\fCrystal, so its\nPokémon keep their\vold stats."

-- A Crystal .sav has 14 boxes and the cart 20: the engine's export keeps
-- 1 to 14 and drops the rest without a word, so the cart refuses an export
-- that would lose a Pokemon (the audit's B12).
SaveGuard.SAV_BOXES = 14

-- The reason the launcher shows: "Box 17 holds" or "Boxes 15, 20 hold".
function SaveGuard.exportRefused(lost)
  local one = not lost:find(",", 1, true)
  return ("%s %s %s Pokémon, and a Crystal .sav has only 14 boxes. Move %s to boxes 1 to 14, then export again.")
    :format(one and "Box" or "Boxes", lost, one and "holds" or "hold", one and "it" or "them")
end

-- The boxes past 14 that hold a Pokemon, as "15, 17", or nil.
function SaveGuard.lostBoxes(save)
  local boxes = type(save) == "table" and save.boxes
  if type(boxes) ~= "table" then return nil end
  local full = {}
  for b, box in pairs(boxes) do
    if type(b) == "number" and b > SaveGuard.SAV_BOXES and type(box) == "table" and next(box) ~= nil then
      full[#full + 1] = b
    end
  end
  if #full == 0 then return nil end
  table.sort(full)
  return table.concat(full, ", ")
end

-- SaveConvert.exportSav, wrapped: the sentence instead of the bytes when
-- boxes past 14 hold Pokemon.  The launcher shows it as the reason.
function SaveGuard.applyExport(SaveConvert)
  local exportSav = Patch.original(SaveConvert, "exportSav")
  Patch.wrap(SaveConvert, "exportSav", function(saveTable, ...)
    local lost = SaveGuard.lostBoxes(saveTable)
    if lost then return nil, SaveGuard.exportRefused(lost) end
    return exportSav(saveTable, ...)
  end)
end

SaveGuard.state = { pending = false, showing = false, told = {}, settled = nil }

local function hasPolishedMon(save, eachMon)
  local found, any = false, false
  eachMon(save, function(mon)
    if type(mon) == "table" then
      any = true
      if type(mon.dvs) == "table" and mon.dvs.nature ~= nil then found = true end
    end
  end)
  return found, any
end

-- "carts", "foreign" or "empty" (no Pokemon, no mark), and why.
-- eachMon(save, fn) walks every Pokemon of the save (Mon.eachSaveMon).
function SaveGuard.judge(save, eachMon)
  if type(save) ~= "table" then return "empty", "no save" end
  local stamp = save[SaveGuard.KEY]
  if type(stamp) == "table" then
    if stamp.foreign then return "foreign", "stamped foreign" end
    return "carts", "stamped"
  end
  if type(save.gleamingOptions) == "table" then return "carts", "gleamingOptions" end
  if save.polishedLuckyDay ~= nil then return "carts", "polishedLuckyDay" end
  local polished, any = hasPolishedMon(save, eachMon)
  if polished then return "carts", "a Pokemon with six DVs" end
  if not any then return "empty", "no Pokemon" end
  return "foreign", "no mark of the cart"
end

-- Whether the save was made with an older line of Gleaming (1.x): one of
-- the cart's, stamped with a lower `v` or from before the stamp.
function SaveGuard.oldLine(save, eachMon)
  if SaveGuard.judge(save, eachMon) ~= "carts" then return false end
  local stamp = save[SaveGuard.KEY]
  return type(stamp) ~= "table" or (tonumber(stamp.v) or 1) < SaveGuard.LINE
end

-- Judges and stamps the save; true when the cart may convert its Pokemon.
function SaveGuard.check(save, eachMon)
  local verdict, why = SaveGuard.judge(save, eachMon)
  if type(save) ~= "table" then return false, verdict, why end
  if verdict == "foreign" then
    if type(save[SaveGuard.KEY]) ~= "table" then save[SaveGuard.KEY] = { foreign = true } end
    return false, verdict, why
  end
  if type(save[SaveGuard.KEY]) ~= "table" then
    -- A save with the cart's marks and no stamp is older than the stamp.
    save[SaveGuard.KEY] = { v = verdict == "empty" and SaveGuard.LINE or 1 }
  end
  return true, verdict, why
end

-- The step listener (Snapshot.onStep): the line, once, on a settled world.
function SaveGuard.step(game)
  local st = SaveGuard.state
  if not st.pending or st.showing then return end
  local world = game and game.world
  if not (world and world.showText) then return end
  if st.settled and not st.settled(game) then return end
  st.pending, st.showing = false, true
  world:showText(SaveGuard.FOREIGN_TEXT, function() st.showing = false end)
end

-- A new game's save is the cart's from the start.  Battle/Identity.lua
-- calls SaveGuard.check from its own `save.loaded` handler, before it
-- converts anything, and SaveGuard.foreign to have the player told.
-- The line waits for a settled world (Snapshot.settled).
function SaveGuard.apply(mod, Snapshot, Log)
  mod.events:on("save.created", function(p)
    local save = p and p.save
    if type(save) == "table" then save[SaveGuard.KEY] = { v = SaveGuard.LINE } end
    SaveGuard.state.pending = false
  end)
  SaveGuard.state.settled = Snapshot.settled
  Snapshot.onStep(SaveGuard.step)
  local _, SaveConvert = Patch.require("src.save_convert.SaveConvert")
  SaveGuard.applyExport(SaveConvert)
  if Log then
    Log.say("saves: the cart's saves are stamped; another game's save is not converted;"
      .. " an export to .sav that would lose boxes 15 to 20 is refused")
  end
end

-- Tells the player once per game per run: a retry or an autosave
-- reloads the same game, and is not told again.
function SaveGuard.foreign(save)
  local player = type(save) == "table" and type(save.player) == "table" and save.player or {}
  local key = tostring(player.name) .. ":" .. tostring(player.id or save and save.playerId)
  if SaveGuard.state.told[key] then return false end
  SaveGuard.state.told[key] = true
  SaveGuard.state.pending, SaveGuard.state.showing = true, false
  return true
end

return SaveGuard
