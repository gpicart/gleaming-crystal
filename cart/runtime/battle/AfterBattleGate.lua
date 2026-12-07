-- GivePokerusAndConvertBerries without Crystal's Goldenrod gate.
--
-- pokecrystal gates both halves (the Shuckle's BERRY -> BERRY_JUICE and the
-- de novo Pokerus roll) on ENGINE_REACHED_GOLDENROD.  Polished's routine
-- (engine/events/pokerus.asm, 0b:5e30 in polishedcrystal-3.2.3.sym) opens on
-- `ld a, [wPartyCount] / and a / ret z` and goes straight to the rolls, and
-- its engine flag table has no ENGINE_REACHED_GOLDENROD at all, so
-- gen1recomp v0.4.7's call sites (EngineFlags.id) stop with
-- "engineFlagOrder has no ENGINE_REACHED_GOLDENROD" after every won battle.
-- The two save-facing wrappers are replaced by ones that pass the gate as
-- open, which is what Polished does.  Phase 35, PR 2.

local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local AfterBattleGate = {}

function AfterBattleGate.apply(Log)
  local BerryJuice = require("src.battle.gen2.BerryJuice")
  local Pokerus = require("src.core.gen2.Pokerus")
  Patch.replace(BerryJuice, "convertAfterBattle", function(save, party, opts)
    if type(save) ~= "table" then return nil end
    opts = opts or {}
    return BerryJuice.convert(party or save.party or {}, {
      random = opts.random, reachedGoldenrod = true,
    })
  end)
  Patch.replace(Pokerus, "giveAfterBattle", function(save, party, opts)
    if type(save) ~= "table" then return nil end
    opts = opts or {}
    return Pokerus.give(party or save.party or {}, {
      random = opts.random, reachedGoldenrod = true,
    })
  end)
  if Log then Log.say("after battle: berry juice and Pokerus without the Goldenrod gate") end
  return true
end

return AfterBattleGate
