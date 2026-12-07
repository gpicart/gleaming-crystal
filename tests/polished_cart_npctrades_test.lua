-- Polished's in-game trades (cart/runtime/NpcTrades.lua) without the ROM:
-- the rows replace Crystal's, the received mon gets the row's three DV bytes,
-- personality, gender, form and ball, the form check, and Polished's lines.
-- The real run is cart/tests/drivers/npctrades.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local NpcTrade = require("src.core.gen2.NpcTrade")
local Mon = require("src.battle.gen2.Mon")
local Stats = require("cart.runtime.battle.Stats")
local NT = require("cart.runtime.NpcTrades")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a),
    tostring(b))) end
end

-- Mon.new as a record of what it was asked for.
Mon.new = function(_data, species, level, opts)
  return { species = species, level = level, dvs = opts.dvs, nickname = opts.nickname, item = opts.item }
end

-- Forms: the pending form, and the mon's.
local pending
local Forms = {
  pend = function(species, form) pending = { species = species, form = form } end,
  take = function(species)
    if pending and pending.species == species then pending = nil end
  end,
  set = function(mon, name) mon.form = name or nil; if mon.dvs then mon.dvs.form = name or nil end end,
  of = function(mon) return mon.form end,
}

-- Two of the cache's rows, as src/polished/Events.lua writes them.
local MIKE = {
  id = 0, dialog = "TRADE_DIALOGSET_COLLECTOR", give = "ABRA", get = "MACHOP", female = true,
  nickname = "Muscle", dvs = { 0xee, 0xee, 0xee },
  personality = { nature = "ADAMANT", abilitySlot = 3, raw = 0x63 },
  ball = "LEVEL_BALL", item = "SITRUS_BERRY", otId = 37460, otName = "Mike", gender = "TRADE_GENDER_EITHER",
}
local JEEVES = {
  id = 8, dialog = "TRADE_DIALOGSET_COLLECTOR", give = "PONYTA", get = "WEEZING", getForm = "GALARIAN_FORM",
  female = false, nickname = "Batty", dvs = { 0xee, 0xee, 0xee },
  personality = { nature = "BOLD", abilitySlot = 3, raw = 0x6f },
  ball = "DREAM_BALL", item = "CHARCOAL", otId = 8922, otName = "Jeeves", gender = "TRADE_GENDER_EITHER",
}
local rows = { MIKE }
for i = 2, 8 do rows[i] = { id = i - 1, personality = {}, give = "X", get = "Y", dvs = {} } end
rows[9] = JEEVES

local romText = {
  _NPCTradeIntroText1 = "I collect Pokémon.", _NPCTradeIntroText2 = "Hi, I'm looking",
  _NPCTradeIntroText3 = "cute", _NPCTradeCompleteText4 = "Uh? What happened?",
}
local species = {
  MACHOP = { gender = "GENDER_F25" }, WEEZING = { gender = "GENDER_F50" }, CHANSEY = { gender = "GENDER_F100" },
}
local TradeMenu = { tradeText = function(_, label,
  set) return "crystal:" .. tostring(label) .. ":" .. tostring(set) end }
NT.install(NpcTrade, TradeMenu, {
  rows = rows, romText = romText, Stats = Stats, Forms = Forms,
  species = function(id) return species[id] end,
})

-- The rows.
eq(NpcTrade.NUM_NPC_TRADES, 9, "nine trades")
eq(NpcTrade.row({ trades = { { give = "CRYSTAL" } } }, 0), MIKE, "row 0 is Polished's Mike, not Crystal's")
eq(NpcTrade.row({}, 8), JEEVES, "row 8, Jeeves, which Crystal lacks")
eq(NpcTrade.row({}, 7) ~= nil, true, "Hari's row exists: TradeMenu opens")
eq(NpcTrade.row({ trades = {} }, 9), nil, "past the table: nothing")

-- The DVs and the personality.
local d = NpcTrade.dvs(MIKE)
eq(d.hp .. "/" .. d.attack .. "/" .. d.defense .. "/" .. d.speed .. "/" .. d.specialAttack .. "/" .. d.specialDefense,
  "14/14/14/14/14/14", "$EE $EE $EE: all six DVs 14")
eq(d.special, 14, "special is the special attack DV")
eq(d.nature, "ADAMANT", "the nature")
eq(d.abilitySlot, 3, "the hidden ability")
eq(d.shiny, false, "not shiny")
eq(d.female, true, "FEMALE in the dp")
eq(NpcTrade.dvs(JEEVES).female, false, "MALE")
eq(NT.dvs(Stats, { dvs = {}, female = true }, "GENDER_F0").female, false, "a male-only species stays male")
eq(NpcTrade.dvs({ dvs = { 0xab, 0xcd } }).attack, 10, "Crystal's rows keep the engine's two bytes")

-- The check: species, then the form unless NO_FORM.
eq(NpcTrade.check(MIKE, { species = "ABRA" }), nil, "an Abra")
eq(NpcTrade.check(MIKE, { species = "KADABRA" }), NpcTrade.DIALOG_WRONG, "not an Abra")
local galarOnly = { give = "PONYTA", giveForm = "GALARIAN_FORM", personality = {} }
eq(NpcTrade.check(galarOnly, { species = "PONYTA" }), NpcTrade.DIALOG_WRONG, "a named form must match")
eq(NpcTrade.check(galarOnly, { species = "PONYTA", form = "GALARIAN_FORM" }), nil, "and does")
eq(NpcTrade.check(JEEVES, { species = "PONYTA", form = "GALARIAN_FORM" }), nil, "NO_FORM takes any form")

-- The trade.
local abra = { species = "ABRA", level = 12 }
local pidgey = { species = "PIDGEY", level = 5 }
local save = { party = { abra, pidgey }, version = "crystal" }
local given, received = NpcTrade.perform({}, save, MIKE, 1)
eq(given, abra, "the Abra leaves")
eq(received.species, "MACHOP", "a Machop arrives")
eq(received.level, 12, "at the Abra's level")
eq(save.party[2], received, "on the end of the party")
eq(received.nickname, "Muscle", "nicknamed")
eq(received.item, "SITRUS_BERRY", "holding its item")
eq(received.otName, "Mike", "Mike's")
eq(received.otId, 37460, "and his ID")
eq(received.caught and received.caught.ball, "LEVEL_BALL", "in the row's ball")
eq(received.dvs.nature, "ADAMANT", "with the row's nature")
eq(received.form, nil, "the plain form")

save = { party = { { species = "PONYTA", level = 30 } }, version = "crystal" }
pending = nil
local seen
local new = Mon.new
Mon.new = function(...)
  seen = pending and pending.form
  return new(...)
end
given, received = NpcTrade.perform({}, save, JEEVES, 1)
Mon.new = new
eq(seen, "GALARIAN_FORM", "the form is named before Mon.new, not rolled")
eq(pending, nil, "and taken after")
eq(received.form, "GALARIAN_FORM", "a Galarian Weezing")
eq(received.dvs.form, "GALARIAN_FORM", "its stats read the form")
eq(received.caught.ball, "DREAM_BALL", "in a Dream Ball")

-- Polished's lines, by set; Crystal's rows and the set-less lines keep theirs.
local menu = { row = MIKE }
eq(TradeMenu.tradeText(menu, "TRADE_DIALOG_INTRO", "TRADE_DIALOGSET_COLLECTOR"), "I collect Pokémon.",
  "Polished's intro")
eq(TradeMenu.tradeText(menu, "TRADE_DIALOG_INTRO", "TRADE_DIALOGSET_NEWBIE"), "Hi, I'm looking",
  "NEWBIE shares HAPPY's intro")
eq(TradeMenu.tradeText(menu, "TRADE_DIALOG_COMPLETE", "TRADE_DIALOGSET_NEWBIE"), "Uh? What happened?",
  "and has its own ending")
eq(TradeMenu.tradeText(menu, "TRADE_DIALOG_INTRO", "TRADE_DIALOGSET_GIRL"), "cute", "GIRL is set 3")
eq(TradeMenu.tradeText(menu, "NPCTradeCableText"), "crystal:NPCTradeCableText:nil", "a set-less line: the engine's")
eq(TradeMenu.tradeText(menu, "TRADE_DIALOG_AFTER", "TRADE_DIALOGSET_GIRL"),
  "crystal:TRADE_DIALOG_AFTER:TRADE_DIALOGSET_GIRL", "a label rom_text lacks: the engine's")
eq(TradeMenu.tradeText({ row = { give = "X" } }, "TRADE_DIALOG_INTRO", "TRADE_DIALOGSET_COLLECTOR"),
  "crystal:TRADE_DIALOG_INTRO:TRADE_DIALOGSET_COLLECTOR", "a Crystal row: the engine's")

print(("polished_cart_npctrades_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
