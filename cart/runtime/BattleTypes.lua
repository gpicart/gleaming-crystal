-- Polished's battle types on the engine.
--
-- `loadvar VAR_BATTLETYPE, BATTLETYPE_*` writes wBattleType, and the two
-- games number the types differently (constants/battle_constants.asm):
--
--   Polished   NORMAL 0, CANLOSE 1, TUTORIAL 2, FISH 3, TREE 4, ROAMING 5,
--              CONTEST 6, SAFARI 7, GHOST 8, GROTTO 9, INVERSE 10, and the
--              unfleeable ones TRAP 11, FORCEITEM 12, NEVER_SHINY 13,
--              LEGENDARY 14
--   Crystal    NORMAL 0, CANLOSE 1, DEBUG 2, TUTORIAL 3, FISH 4, ROAMING 5,
--              CONTEST 6, FORCESHINY 7, TREE 8, TRAP 9, FORCEITEM 10,
--              CELEBI 11, SUICUNE 12
--
-- The engine read the value raw, so Sudowoodo's TRAP (11) ran as Crystal's
-- CELEBI and could be fled, the Lake's NEVER_SHINY (13) as nothing, and a
-- FORCEITEM (12) as SUICUNE.  The cart gives the engine Crystal's number for
-- each, and keeps Polished's for what Crystal has no type for:
--
--   * NEVER_SHINY and LEGENDARY cannot be fled (`cp BATTLETYPE_TRAP ; or
--     ..`), so they run as the engine's TRAP;
--   * NEVER_SHINY's mon is never shiny and gets three perfect DVs
--     (ApplyLegendaryDVs, `cp BATTLETYPE_NEVER_SHINY / jr z, .okay`); a
--     LEGENDARY battle's mon gets them by species, as every wild mon does
--     (Stats.roll's LEGENDARIES);
--   * both open with "<MON> appeared!" (LegendaryAppearedText) instead of
--     "Wild <MON> appeared!", as a ROAMING battle does;
--   * GROTTO is Grottoes.lua's; SAFARI, GHOST and INVERSE have no battle
--     in Johto and run as NORMAL until a stretch needs them.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local BattleTypes = {}

BattleTypes.VAR_BATTLETYPE = 0x03 -- VAR_BATTLETYPE in both games

BattleTypes.POLISHED = {
  NORMAL = 0, CANLOSE = 1, TUTORIAL = 2, FISH = 3, TREE = 4, ROAMING = 5,
  CONTEST = 6, SAFARI = 7, GHOST = 8, GROTTO = 9, INVERSE = 10, TRAP = 11,
  FORCEITEM = 12, NEVER_SHINY = 13, LEGENDARY = 14,
}
BattleTypes.CRYSTAL = {
  NORMAL = 0, CANLOSE = 1, TUTORIAL = 3, FISH = 4, ROAMING = 5, CONTEST = 6,
  TREE = 8, TRAP = 9, FORCEITEM = 10,
}

-- Polished's number -> the engine's.
BattleTypes.TO_ENGINE = {
  [0] = 0, [1] = 1, [2] = 3, [3] = 4, [4] = 8, [5] = 5, [6] = 6,
  [7] = 0, [8] = 0, [9] = 0, [10] = 0,
  [11] = 9, [12] = 10, [13] = 9, [14] = 9,
}

-- Polished's battle type for the battle about to start (the last loadvar),
-- by name; nil when the script set none.
BattleTypes.current = nil

function BattleTypes.nameOf(value)
  for name, v in pairs(BattleTypes.POLISHED) do if v == value then return name end end
  return nil
end

function BattleTypes.toEngine(value)
  return BattleTypes.TO_ENGINE[value] or value
end

-- "<MON> appeared!" for these (engine/battle/core.asm .NotFishing).
function BattleTypes.legendaryOpening(name)
  return name == "ROAMING" or name == "NEVER_SHINY" or name == "LEGENDARY"
end

function BattleTypes.apply(mod, cache, Log)
  -- LegendaryAppearedText, from the ROM ("{STRBUF}\nappeared!").
  local okT, romText = pcall(cache.data, cache, "rom_text")
  local opening = okT and romText and romText.LegendaryAppearedText
  if type(opening) == "string" then
    BattleTypes.opening = (opening:gsub("{PROMPT}", ""):gsub("{DONE}", ""))
  end
  local Identity = require(MODULE:match("^(.-)[^%.]+$") .. "battle.Identity")
  mod.hooks:wrap("script.command", function(nextFn, ctx, op, args, cmd)
    if op == "loadvar" and type(cmd) == "table" then
      local a = cmd.args or args or {}
      local var = cmd.var or a[1]
      local value = cmd.value or a[2]
      if var == BattleTypes.VAR_BATTLETYPE and type(value) == "number" then
        BattleTypes.current = BattleTypes.nameOf(value)
        local engine = BattleTypes.toEngine(value)
        if engine ~= value then
          local row = {}
          for k, v in pairs(cmd) do row[k] = v end
          row.value, row.args = engine, { var, engine }
          return nextFn(ctx, op, row.args, row)
        end
      end
    end
    return nextFn(ctx, op, args, cmd)
  end, HookOrder.of("script.command", "BattleTypes"))
  mod.events:on("battle.ended", function() BattleTypes.current = nil end)
  mod.events:on("map.entered", function() BattleTypes.current = nil end)

  -- The wild mon's roll: NEVER_SHINY's three perfect DVs and no shiny.
  local rollContext = Patch.original(Identity, "rollContext")
  Patch.wrap(Identity, "rollContext", function(species, opts, ...)
    local ctx = rollContext(species, opts, ...)
    if type(ctx) == "table" and opts and opts.wild and BattleTypes.current == "NEVER_SHINY"
        and ctx.battleType == nil then
      ctx.battleType = "never_shiny"
    end
    return ctx
  end)

  local okBS, BattleState = Patch.require("src.ui.gen2.BattleState")
  if okBS and BattleState and BattleState.battleStartText then
    local startText = Patch.original(BattleState, "battleStartText")
    -- The engine's signature is (data, name, battleType); an older one was
    -- (name, battleType).  The name is the first string argument, so the
    -- ROM data table never ends up in the text ("table: 0x... appeared!").
    Patch.wrap(BattleState, "battleStartText", function(...)
      if BattleTypes.legendaryOpening(BattleTypes.current) then
        local name
        for i = 1, select("#", ...) do
          local v = select(i, ...)
          if type(v) == "string" then name = v; break end
        end
        local text = BattleTypes.opening or "{STRBUF}\nappeared!"
        return (text:gsub("{STRBUF}", function() return name or "" end))
      end
      return startText(...)
    end)
  end
  if Log then Log.say("battle types: Polished's 15 on the engine's numbers") end
  return true
end

return BattleTypes
