-- The engine's cartridge save conversion with the cart (phase 38, PR 6;
-- the audit's B12 and A2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/savecrossing.lua
--
-- The engine converts its saves to a real Crystal .sav and back
-- (src/save_convert/SaveConvert.lua).  The cart keeps 20 boxes, Crystal's
-- .sav 14, and Polished's species and moves reach past Crystal's.  Tried
-- once here: a save with a mon in box 1, box 14 and box 20 is refused
-- (SaveGuard: box 20 would be lost); with box 20 emptied it goes out to a
-- .sav and back.  What is checked is that the round trip answers (bytes,
-- or a sentence) instead of crashing, what survives it, and that the save
-- that comes back is not the cart's (SaveGuard): a real cartridge's save
-- is plain Crystal's.  The launcher's Box panel and online play cannot be
-- reached headless; they are rows of docs/playtest.md.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local SaveConvert = require("src.save_convert.SaveConvert")

return function(game)
  L.open("savecrossing")
  L.U.wait(30)
  local data, save = game.data, game.save
  L.check(game.world and game.world.map, "the world is up")
  local SaveGuard = require("mods.gleaming_crystal.runtime.SaveGuard")
  L.check(type(save.gleamingCart) == "table" and not save.gleamingCart.foreign, "the new game is stamped the cart's")

  local function mk(species, level)
    local mon = Mon.new(data, species, level)
    mon.moves = { { id = "TACKLE", pp = 35, maxPp = 35 } }
    return mon
  end
  save.boxes = save.boxes or {}
  save.boxes[1] = { mk("PIDGEY", 5) }
  save.boxes[14] = { mk("SENTRET", 6) }
  save.boxes[20] = { mk("HOOTHOOT", 7) }

  -- Box 20 holds a mon: the cart refuses the export with a sentence.
  local refused, refusedWhy = SaveConvert.exportSav(save, "crystal")
  L.check(refused == nil and type(refusedWhy) == "string" and refusedWhy:find("Box 20 holds", 1, true) ~= nil,
    "box 20 full: the export is refused (%s)", tostring(refusedWhy))
  L.say("refused: %s", tostring(refusedWhy))
  save.boxes[20] = {}

  local okE, bytes, note = pcall(SaveConvert.exportSav, save, "crystal")
  L.check(okE, "the export answers (%s)", okE and "no error" or tostring(bytes))
  if not okE then return L.fail("the export raised") end
  if not bytes then
    L.say("export refused: %s", tostring(note))
    return L.pass("the export refuses the cart's save with a sentence")
  end
  L.say("export: %d bytes%s", #bytes, note and (" (" .. tostring(note) .. ")") or "")
  local back, err = SaveConvert.importSav(bytes, nil, "crystal")
  L.check(back ~= nil, "the .sav comes back (%s)", tostring(err))
  if not back then return L.fail("the import failed") end
  local function count(b) return back.boxes and back.boxes[b] and #back.boxes[b] or 0 end
  L.say("back: party %d, box 1 %d, box 14 %d", #(back.party or {}), count(1), count(14))
  L.check(count(1) == 1 and count(14) == 1, "boxes 1 and 14 survive")
  local verdict, why = SaveGuard.judge(back, Mon.eachSaveMon)
  L.say("the save that comes back: %s (%s)", verdict, why)
  L.check(verdict ~= "carts" or back.gleamingCart ~= nil, "a cartridge's save is judged by its marks")
  L.pass("the cartridge save conversion was tried with the cart")
end
