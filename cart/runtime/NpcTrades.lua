-- Polished's in-game trades (auto-audits plan, PR 4).
--
-- The engine's NpcTrade (src/core/gen2/NpcTrade.lua) reads Crystal's seven
-- rows from events.lua.  Polished changed every mon of them and added two:
-- Hari in Ecruteak's Destiny Knot house (NPC_TRADE_HARI, 7) and Jeeves
-- (NPC_TRADE_JEEVES, 8, a Galarian Weezing).  With Crystal's rows Kyle, Tim,
-- Emy, Chris, Kim and Jacques traded the wrong mons, and Hari's `trade 7`
-- found no row: TradeMenu closed before it opened and the script hung.
--
-- The cache's npc_trades.lua (src/polished/Events.lua) holds Polished's
-- nine rows.  DoNPCTrade (engine/events/npc_trade.asm) gives the received
-- mon, past what Crystal's did:
--
--   * all three DV bytes and the personality byte (nature, the hidden
--     ability, the shiny bit);
--   * the gender bit of the `dp` it is given as, and its form (Jeeves's
--     Weezing is Galarian);
--   * the row's ball as its caught ball (SetGiftPartyMonCaughtData);
--   * NPCTrade checks the species and, unless the row says NO_FORM, the
--     form of the mon handed over.  It never checks the gender.
--
-- The lines are Polished's (TradeTexts), looked up in rom_text: set 2 is
-- NEWBIE and 3 GIRL there, and NEWBIE shares HAPPY's first three lines.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
-- The gender bit, but a one-gender or genderless species keeps its own.
local female = require((MODULE or "cart.runtime.NpcTrades"):gsub("NpcTrades$", "WonderTrade")).female

local NpcTrades = {}

-- TradeTexts: dialog -> dialog set -> rom_text label.
NpcTrades.TEXTS = {
  TRADE_DIALOG_INTRO = {
    TRADE_DIALOGSET_COLLECTOR = "_NPCTradeIntroText1", TRADE_DIALOGSET_HAPPY = "_NPCTradeIntroText2",
    TRADE_DIALOGSET_NEWBIE = "_NPCTradeIntroText2", TRADE_DIALOGSET_GIRL = "_NPCTradeIntroText3",
  },
  TRADE_DIALOG_CANCEL = {
    TRADE_DIALOGSET_COLLECTOR = "_NPCTradeCancelText1", TRADE_DIALOGSET_HAPPY = "_NPCTradeCancelText2",
    TRADE_DIALOGSET_NEWBIE = "_NPCTradeCancelText2", TRADE_DIALOGSET_GIRL = "_NPCTradeCancelText3",
  },
  TRADE_DIALOG_WRONG = {
    TRADE_DIALOGSET_COLLECTOR = "_NPCTradeWrongText1", TRADE_DIALOGSET_HAPPY = "_NPCTradeWrongText2",
    TRADE_DIALOGSET_NEWBIE = "_NPCTradeWrongText2", TRADE_DIALOGSET_GIRL = "_NPCTradeWrongText3",
  },
  TRADE_DIALOG_COMPLETE = {
    TRADE_DIALOGSET_COLLECTOR = "_NPCTradeCompleteText1", TRADE_DIALOGSET_HAPPY = "_NPCTradeCompleteText2",
    TRADE_DIALOGSET_NEWBIE = "_NPCTradeCompleteText4", TRADE_DIALOGSET_GIRL = "_NPCTradeCompleteText3",
  },
  TRADE_DIALOG_AFTER = {
    TRADE_DIALOGSET_COLLECTOR = "_NPCTradeAfterText1", TRADE_DIALOGSET_HAPPY = "_NPCTradeAfterText2",
    TRADE_DIALOGSET_NEWBIE = "_NPCTradeAfterText4", TRADE_DIALOGSET_GIRL = "_NPCTradeAfterText3",
  },
}

-- Polished's line for (dialog, set), or nil.
function NpcTrades.text(romText, dialog, set)
  local label = NpcTrades.TEXTS[dialog] and NpcTrades.TEXTS[dialog][set]
  local body = label and romText and romText[label]
  return type(body) == "string" and body or nil
end

-- A row of the cache's npc_trades.lua (it has the personality Crystal's
-- rows lack).
function NpcTrades.isPolished(row)
  return type(row) == "table" and type(row.personality) == "table"
end

-- The received mon's DVs and personality, in the cart's DV table.
function NpcTrades.dvs(Stats, row, ratio)
  local raw = row.dvs or {}
  local d = Stats.fromBytes(raw[1] or 0, raw[2] or 0, raw[3] or 0)
  d.special = d.specialAttack
  local p = row.personality or {}
  d.nature, d.abilitySlot, d.shiny = p.nature, p.abilitySlot, p.shiny == true
  d.female = female(row.female, ratio)
  d.form = row.getForm or nil
  return d
end

-- NPCTrade's form check: NO_FORM (no giveForm) takes any form.
function NpcTrades.formOk(row, mon, Forms)
  if not (NpcTrades.isPolished(row) and row.giveForm) then return true end
  return Forms.of(mon) == row.giveForm
end

-- `env`: rows (the cache's trades), romText, Stats, Forms, species(id) (the
-- cache's pokemon record).  `NpcTrade` and `TradeMenu` are the engine's
-- modules (tests pass their own).
function NpcTrades.install(NpcTrade, TradeMenu, env)
  local rows = env.rows
  NpcTrade.NUM_NPC_TRADES = #rows

  local row = Patch.original(NpcTrade, "row")
  Patch.wrap(NpcTrade, "row", function(eventTables, id, ...)
    local hit = rows[(tonumber(id) or -1) + 1]
    if hit then return hit end
    return row(eventTables, id, ...)
  end)

  local dvs = Patch.original(NpcTrade, "dvs")
  Patch.wrap(NpcTrade, "dvs", function(r, ...)
    if not NpcTrades.isPolished(r) then return dvs(r, ...) end
    local record = env.species(r.get) or {}
    return NpcTrades.dvs(env.Stats, r, record.gender)
  end)

  local check = Patch.original(NpcTrade, "check")
  Patch.wrap(NpcTrade, "check", function(r, mon, ...)
    local refusal = check(r, mon, ...)
    if refusal then return refusal end
    if not NpcTrades.formOk(r, mon, env.Forms) then return NpcTrade.DIALOG_WRONG end
    return nil
  end)

  local perform = Patch.original(NpcTrade, "perform")
  Patch.wrap(NpcTrade, "perform", function(data, save, r, index, ...)
    if not NpcTrades.isPolished(r) then return perform(data, save, r, index, ...) end
    -- The row's form, not a roll (false: the plain form).
    env.Forms.pend(r.get, r.getForm or false)
    local given, received = perform(data, save, r, index, ...)
    env.Forms.take(r.get)
    if received then
      env.Forms.set(received, r.getForm)
      if type(received.caught) ~= "table" then
        received.caught = { time = 0, level = 0, location = 0 }
      end
      received.caught.ball = r.ball or "POKE_BALL"
      received.caughtBall = nil
    end
    return given, received
  end)

  if TradeMenu then
    local tradeText = Patch.original(TradeMenu, "tradeText")
    Patch.wrap(TradeMenu, "tradeText", function(self, label, set, ...)
      if set ~= nil and NpcTrades.isPolished(self.row) then
        local body = NpcTrades.text(env.romText, label, set)
        if body then return body end
      end
      return tradeText(self, label, set, ...)
    end)
  end
end

function NpcTrades.apply(_mod, cache, Log)
  local ok, file = pcall(cache.data, cache, "npc_trades")
  local rows = ok and type(file) == "table" and file.trades
  if not (type(rows) == "table" and #rows > 0) then
    if Log then Log.say("npc trades: Crystal's (no npc_trades in the cache)") end
    return false
  end
  local root = (MODULE or ""):gsub("NpcTrades$", "")
  local NpcTrade = require("src.core.gen2.NpcTrade")
  local okMenu, TradeMenu = Patch.require("src.ui.gen2.TradeMenu")
  local mons = (select(2, pcall(cache.data, cache, "pokemon"))) or {}
  NpcTrades.install(NpcTrade, okMenu and TradeMenu or nil, {
    rows = rows,
    romText = (select(2, pcall(cache.data, cache, "rom_text"))) or {},
    Stats = require(root .. "battle.Stats"),
    Forms = require(root .. "Forms"),
    species = function(id) return mons[id] end,
  })
  if Log then Log.say("npc trades: Polished's %d rows", #rows) end
  return true
end

return NpcTrades
