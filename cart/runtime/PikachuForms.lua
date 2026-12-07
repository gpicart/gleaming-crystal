-- Pikachu learns Surf or Fly from the HMs, and becomes the surfing or the
-- flying Pikachu (gpicart, 2026-11-25).
--
-- Polished 3.2.3's Pikachu cannot learn either HM (its tmhm list has
-- neither), so the only surfers and fliers are Yellow Forest's wild ones
-- (UniqueWildMoves.lua).  Its LearnMove (engine/pokemon/learn.asm) already
-- turns a plain Pikachu that learns Fly or Surf into PIKACHU_FLY_FORM or
-- PIKACHU_SURF_FORM, on the assumption that one never learns both.  The
-- cart keeps that assumption as a rule:
--
--   * PIKACHU's tmhm list gains SURF and FLY, so HM03 and HM02 offer it;
--   * only a plain Pikachu or the matching form can learn them: the
--     surfer is NOT ABLE for Fly and the flier for Surf (the party's label,
--     Party.tmhmLabel, and Game2:learnMoveOn, which every teaching path
--     reaches, refuse it with the HM's "not compatible" line);
--   * a plain Pikachu that learns one takes its form (pokemon.move_learned,
--     raised by every learn), and keeps it if the move is forgotten, as in
--     Polished;
--   * RELEARN offers the surfer Surf and the flier Fly when they forgot it.
--
-- Red's, Yellow's and Spark's Pikachu (TrainerPikachu.lua,
-- docs/dev/trainer-pikachu-plan.md) have signature moves of their own:
-- Red's and Spark's Surf, Yellow's Surf and Fly.  The HMs teach them again
-- and RELEARN offers them, so Yellow's is the one Pikachu that knows both.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.PikachuForms"):gsub("PikachuForms$", "")
local PikachuForms = {}

PikachuForms.FORM_OF = { SURF = "PIKACHU_SURF_FORM", FLY = "PIKACHU_FLY_FORM" }
-- Each named form's own moves, in the order RELEARN lists them.  A form not
-- here learns neither HM.
PikachuForms.MOVES_OF = {
  PIKACHU_SURF_FORM = { "SURF" },
  PIKACHU_FLY_FORM = { "FLY" },
  PIKACHU_RED_FORM = { "SURF" },
  PIKACHU_SPARK_FORM = { "SURF" },
  PIKACHU_YELLOW_FORM = { "SURF", "FLY" },
}

local function has(list, id)
  for _, v in ipairs(list or {}) do if v == id then return true end end
  return false
end

local function isPikachu(mon)
  return type(mon) == "table" and mon.species == "PIKACHU" and not mon.isEgg
end

-- Whether `mon` may learn `move` (Surf or Fly): a plain Pikachu either, a
-- named form only its own moves (the surfer never Fly, the flier never
-- Surf, Yellow's both).
function PikachuForms.allowed(mon, move)
  if not (isPikachu(mon) and PikachuForms.FORM_OF[move]) then return true end
  return mon.form == nil or has(PikachuForms.MOVES_OF[mon.form], move)
end

-- The form a learned move gives `mon`, set on it.  Answers the form or nil.
function PikachuForms.learned(mon, move)
  if not (isPikachu(mon) and mon.form == nil and PikachuForms.FORM_OF[move]) then return nil end
  local form = PikachuForms.FORM_OF[move]
  mon.form = form
  if type(mon.dvs) == "table" then mon.dvs.form = form end
  return form
end

-- SURF and FLY on the species' machine list (once).
function PikachuForms.patchSpecies(pokemon)
  local def = type(pokemon) == "table" and pokemon.PIKACHU
  if type(def) ~= "table" then return 0 end
  def.tmhm = def.tmhm or {}
  local have, n = {}, 0
  for _, id in ipairs(def.tmhm) do have[id] = true end
  for _, id in ipairs({ "SURF", "FLY" }) do
    if not have[id] then def.tmhm[#def.tmhm + 1] = id; n = n + 1 end
  end
  return n
end

-- The form's own moves at the end of RELEARN's list, those the mon lacks.
function PikachuForms.relearnMoves(mon, list)
  local own = isPikachu(mon) and PikachuForms.MOVES_OF[mon.form]
  if not own then return list end
  local out
  for _, move in ipairs(own) do
    local known = has(list, move) or (out ~= nil and has(out, move))
    for _, entry in ipairs(mon.moves or {}) do
      if type(entry) == "table" and entry.id == move then known = true end
    end
    if not known then
      if not out then
        out = {}
        for i, id in ipairs(list or {}) do out[i] = id end
      end
      out[#out + 1] = move
    end
  end
  return out or list
end

function PikachuForms.apply(mod, Log)
  local data = mod.game and mod.game.data
  local added = PikachuForms.patchSpecies(data and data.pokemon)
  -- The game's data is built again when the game starts: the species
  -- record the boot patched is not the one the bag reads (Pikachu could not
  -- learn either HM, found 2026-12-02).  Patched again on every load.
  local function again()
    local d = mod.game and mod.game.data
    PikachuForms.patchSpecies(d and d.pokemon)
  end
  mod.events:on("save.loaded", again)
  mod.events:on("save.created", again)
  mod.events:on("game.ready", again)

  local Party = require(ROOT .. "ui.Party")
  local label = Patch.original(Party, "tmhmLabel")
  Patch.wrap(Party, "tmhmLabel", function(menu, mon, ...)
    local out = label(menu, mon, ...)
    local move = menu and menu.tmhm and menu.tmhm.move
    if out == Party.TMHM.able and not PikachuForms.allowed(mon, move) then return Party.TMHM.notAble end
    return out
  end)

  local Game2 = require("src.core.Game2")
  local learnOn = Patch.original(Game2, "learnMoveOn")
  Patch.wrap(Game2, "learnMoveOn", function(self, mon, moveId, onDone, ...)
    if not PikachuForms.allowed(mon, moveId) then
      local Mon = require("src.battle.gen2.Mon")
      local moveDef = (self.data and self.data.moves or {})[moveId]
      local name = (moveDef and moveDef.name) or moveId
      local ok, line = pcall(function()
        return require("src.core.gen2.CommonText").plain(require("src.core.RomText")(self.data,
          "_TMHMNotCompatibleText", nil, name, Mon.displayName(mon), name))
      end)
      if not ok then line = nil end
      local function done() if onDone then onDone(false) end end
      if line and self.say then return self:say(line, done) end
      return done()
    end
    return learnOn(self, mon, moveId, onDone, ...)
  end)

  mod.events:on("pokemon.move_learned", function(p)
    if p then PikachuForms.learned(p.mon, p.moveId) end
  end)

  local Relearn = require(ROOT .. "Relearn")
  local movesFor = Patch.original(Relearn, "movesFor")
  Patch.wrap(Relearn, "movesFor", function(d, mon, ...)
    return PikachuForms.relearnMoves(mon, movesFor(d, mon, ...))
  end)

  if Log then Log.say("pikachu forms: %d machines added", added) end
end

return PikachuForms
