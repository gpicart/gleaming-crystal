-- The egg lists of MOVESETS GLEAMING (docs/dev/tm-tutor-egg-plan.md, PR 5;
-- cart/runtime/teachables/Eggs.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/eggmoves.lua
--
--   1. Under GLEAMING every stage of Azumarill's line carries the same egg
--      list: the ROM's Belly Drum kept, Play Rough (ours) and Aqua Jet
--      added.  Pidgey's line, which gains nothing, keeps the ROM's list.
--   2. Under POLISHED the lists are the ROM's again; back under GLEAMING
--      they are the cart's once more.
--   3. The Day-Care couple's daughter offers Play Rough to an Azumarill
--      that does not know it; a hatched Azurill whose father knows Play
--      Rough inherits it.
--
-- Stand-ins, all logged: the MOVESETS option, the party.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end
local function has(list, id)
  for _, x in ipairs(list or {}) do if x == id then return true end end
  return false
end
local function text(list) return table.concat(list or {}, ",") end

return function(game)
  L.open("eggmoves")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local Options = module("runtime.Options", "CHANGED")
  local EggTutor = require("mods.gleaming_crystal.runtime.EggTutor")
  local DayCare = require("mods.gleaming_crystal.runtime.DayCare")
  L.check(Options and EggTutor and DayCare, "the cart's modules are loaded")
  local P = data.pokemon

  -- ------------------------------------------------ 1: GLEAMING
  Options.set(save, "movesets", "gleaming")
  L.say("stand-in: MOVESETS GLEAMING")
  local romPidgey = text(P.PIDGEY.eggMoves)
  for _, id in ipairs({ "AZURILL", "MARILL", "AZUMARILL" }) do
    local list = P[id].eggMoves
    L.check(has(list, "BELLY_DRUM") and has(list, "PLAY_ROUGH") and has(list, "AQUA_JET"),
      "%s: Belly Drum kept, Play Rough and Aqua Jet added (%s)", id, text(list))
  end
  L.check(text(P.AZURILL.eggMoves) == text(P.AZUMARILL.eggMoves), "the line shares one list")
  L.check(not has(P.PIDGEY.eggMoves, "PLAY_ROUGH") and #P.PIDGEY.eggMoves > 0, "Pidgey keeps its own (%s)", romPidgey)
  local gleaming = #P.AZUMARILL.eggMoves

  -- ------------------------------------------------ 2: POLISHED and back
  Options.set(save, "movesets", "polished")
  L.say("stand-in: MOVESETS POLISHED")
  L.check(not has(P.AZUMARILL.eggMoves, "PLAY_ROUGH") and has(P.AZUMARILL.eggMoves, "BELLY_DRUM"),
    "POLISHED: the ROM's list (%s)", text(P.AZUMARILL.eggMoves))
  L.check(text(P.PIDGEY.eggMoves) == romPidgey, "Pidgey's is the same in both")
  Options.set(save, "movesets", "gleaming")
  L.say("stand-in: MOVESETS GLEAMING again")
  L.check(#P.AZUMARILL.eggMoves == gleaming and has(P.AZUMARILL.eggMoves, "PLAY_ROUGH"),
    "GLEAMING again: the cart's list (%d)", #P.AZUMARILL.eggMoves)

  -- ------------------------------------------------ 3: who reads it
  local azumarill = Mon.new(data, "AZUMARILL", 30)
  save.party = { azumarill }
  L.say("stand-in: an Azumarill, level 30")
  local offer = EggTutor.offer(data, azumarill)
  L.check(has(offer, "PLAY_ROUGH"), "the egg tutor offers Play Rough (%s)", text(offer))
  local father = { species = "AZUMARILL", moves = { { id = "PLAY_ROUGH" }, { id = "TACKLE" } } }
  local mother = { species = "MARILL", moves = { { id = "TACKLE" } } }
  local ctx = { species = function(id) return P[id] end }
  local ok, moves = pcall(DayCare.eggMoves, ctx, "AZURILL", mother, father, father, mother)
  L.check(ok, "the Day-Care works the egg's moves out (%s)", tostring(ok or moves))
  local learned = {}
  for _, m in ipairs(ok and moves or {}) do learned[#learned + 1] = type(m) == "table" and m.id or m end
  L.check(has(learned, "PLAY_ROUGH"), "the hatched Azurill inherits Play Rough (%s)", text(learned))

  L.pass("egg lists: the line's alternate kit under GLEAMING, the ROM's under POLISHED, read by the egg tutor "
    .. "and the Day-Care")
end
