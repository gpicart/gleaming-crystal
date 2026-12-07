-- Polished's wording for the lines gen1recomp prints from the ROM's text.
--
-- gen1recomp v0.4.7 prints its lines through the `rom_text` registry by
-- their pokecrystal label (Battle:romText, RomText, CommonText) instead of
-- English literals through `strings`, which is what v0.4.2 did and what the
-- cart overrode one id at a time (BattleTexts, MenuStrings, RadioTexts,
-- FieldMoveRules, Specials).  The routing merges Polished's rom_text.lua over
-- Crystal's (DataRouting.MERGED), so a label both ROMs share already reads as
-- Polished's.  This module covers the rest:
--
--   fit       a shared label whose slots differ.  The engine fills a label by
--             name ({USER}, {TARGET}, {STRBUF}, {NUM}) or by position, and a
--             positional call stops when the count is off, so Polished's line
--             is only taken when its slots are Crystal's, after the renames
--             in FIT.  Otherwise Crystal's line stays (DataRouting asks here
--             before merging).  {PLURAL} (Polished's TextCommand_PLURAL) is
--             left out of the stored line, which then reads singular; the
--             callers that know the count pluralize the name they pass
--             (RomTextFixes.patchPlurals).
--   aliases   a Crystal label Polished prints under another name: the
--             generated pairs in RomTextAliases.lua (tools/rom_text_aliases.py)
--             and the hand pairs in HAND, each taken only when its slots fit.
--   CODE      the code strings (menu labels, stat names, the "Foe" prefix),
--             which are not ROM text in Polished's cache: Polished's words
--             from its asm, as BattleTexts.LITERALS spelled them for v0.4.2.
--
-- Phase 35, PR 3.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HERE = ((...) or "cart.runtime.RomTextFixes"):match("^(.-)RomTextFixes$") or "cart.runtime."
local RomTextFixes = {}

local ENDINGS = { ["{DONE}"] = true, ["{PROMPT}"] = true }

-- A line's slots in order, endings left out: "{USER},{STRBUF}".
function RomTextFixes.slots(text)
  local out = {}
  if type(text) ~= "string" then return "" end
  for token in text:gmatch("%b{}") do
    if not ENDINGS[token] then out[#out + 1] = token end
  end
  return table.concat(out, ",")
end

-- Per label: slot renames (old -> new) or a whole line of the cart's.
RomTextFixes.FIT = {
  -- Polished prints these from the other battler's side.
  RecoveredUsingText = { rename = { ["{USER}"] = "{TARGET}" } },
  WontDropAnymoreText = { rename = { ["{USER}"] = "{TARGET}" } },
  -- Polished's {STRBUF} is "Your" / "The foe's" side word; the engine
  -- passes the battler.
  BattleText_SafeguardFaded = { text = "{USER}'s\nSafeguard faded!{PROMPT}" },
  -- The two dex counts, which the engine passes as the two buffers.
  _OakPCText3 = { rename = { ["{NUM}"] = "{STRBUF}" } },
  -- The lines only Polished's own callers print, with
  -- Polished's slots.  `take`: the engine never prints the label (the
  -- guard test checks its sources), so Polished's line goes in as it is.
  --   Leppa Berry: battle/Berries.lua passes the mon, the move and the item.
  --   The engine's one caller (Crystal's Mystery Berry tick) is replaced by
  --   the cart (`replaces`, which the guard test finds in cart/runtime).
  BattleText_UserRecoveredPPUsing = { take = true, replaces = "Battle.tickMysteryBerry" },
  --   Polished's scripts print these from their own text (by address); the
  --   registry's copy only has to agree with them.
  GymStatue_CityGymText = { take = true },
  GymStatue_WinningTrainersText = { take = true },
  ContestResults_ConsolationPrizeText = { take = true },
  --   LuckyNumber.lua reads it with the box's name.
  _LuckyNumberMatchPCText = { take = true },
  -- `pick`: the engine passes Crystal's values (the mon, the move, the mon,
  -- the move) and the cart's wrap of the one call that prints it keeps
  -- these, in Polished's order (RomTextFixes.patchPicks).
  _AskForgetMoveText = { pick = { 1, 2, 4 } },
}

-- The shared labels whose Crystal line stays, and why.
-- The guard test fails on a refused label that is not here.
RomTextFixes.KEPT = {
  -- The engine never prints the label: Battle:usedMoveText builds the line
  -- from _ActorNameText, _UsedMove1Text, _MoveNameText and
  -- _EndUsedMove1Text, which read "{USER}\nused MOVE!", Polished's words.
  UsedMoveText = "never printed; the engine's pieces read as Polished's line",
  -- Polished's lines lost their day: its extractor does not follow the
  -- day's text command, and with the day back they are Crystal's lines.
  _BenFernText1 = "Polished's line is Crystal's once the dropped day is back",
  _GearTodayText = "Polished's line is Crystal's once the dropped day is back",
}

-- Polished's line for a shared label, fitted to Crystal's slots, or nil
-- when it cannot be (Crystal's stays).
function RomTextFixes.fit(label, polished, crystal)
  if type(polished) ~= "string" then return nil end
  if type(crystal) ~= "string" then return polished end
  local want = RomTextFixes.slots(crystal)
  if RomTextFixes.slots(polished) == want then return polished end
  local fix = RomTextFixes.FIT[label]
  if fix and fix.take then return polished end
  if fix and fix.pick then
    local n = select(2, RomTextFixes.slots(polished):gsub("[^,]+", ""))
    return n == #fix.pick and polished or nil
  end
  local text = fix and fix.text or polished
  text = text:gsub("{PLURAL}", "")
  if fix and fix.rename then
    text = text:gsub("%b{}", function(token) return fix.rename[token] end)
  end
  if RomTextFixes.slots(text) == want then return text end
  return nil
end

-- Crystal label -> Polished label, by hand: lower text ratios than the
-- generator takes, or slots it renames.
RomTextFixes.HAND = {
  { "BattleText_EnemyMonFainted", "BattleText_EnemyPkmnFainted" },
  { "BattleText_TargetRecoveredWithItem", "BattleText_UserRecoveredWithItem", rename = { ["{USER}"] = "{TARGET}" } },
  { "BattleText_TargetsEncoreEnded", "BattleText_UserEncoreEnded", rename = { ["{USER}"] = "{TARGET}" } },
  { "DefrostedOpponentText", "WasDefrostedText", rename = { ["{USER}"] = "{TARGET}" } },
  { "_BallBoxFullText", "_BallStorageFullText" },
  { "_MailPackFullText", "MailPackFullText" },
  { "_WhitedOutText", "WhiteoutText" },
  { "BenIntroText2", "_BenIntroText2" },
  { "_ItemsThrowAwayText", "_AskQuantityThrowAwayText" },
  -- The experience line's tail: "Exp.Points!" (Text_StringBuffer2ExpPoints).
  { "ExpPointsText", "Text_StringBuffer2ExpPoints" },
  -- The radio: lines too short for the generator, or ending another way.
  { "OPT_OakText1", "_OPT_OakText1" },
  { "OPT_OakText3", "_OPT_OakText3" },
  { "FernIntroText2", "_FernIntroText2" },
  { "LC_Text7", "_LC_Text7" },
  { "PnP_Text4", "_PnP_Text4" },
}

-- Code strings: Crystal label -> Polished's words.
RomTextFixes.CODE = {
  -- engine/battle/menu.asm BattleMenuHeader / ContestBattleMenuHeader.
  ["BattleMenuHeader.Text#1"] = "Fight", ["BattleMenuHeader.Text#3"] = "Bag",
  ["BattleMenuHeader.Text#4"] = "Run",
  ["ContestBattleMenuHeader.Text#1"] = "Fight", ["ContestBattleMenuHeader.Text#3"] = "Ball\xc3\x97  ",
  ["ContestBattleMenuHeader.Text#4"] = "Run",
  -- home/text.asm _PlaceBattleNickname's .EnemyText, endturn.asm's side word.
  EnemyText = "Foe ",
  ["HandleScreens.Enemy"] = "Foe",
  -- data/battle/stat_names.asm StatNames.
  ["StatNames#1"] = "Attack", ["StatNames#2"] = "Defense", ["StatNames#3"] = "Speed",
  ["StatNames#4"] = "Sp.Atk", ["StatNames#5"] = "Sp.Def", ["StatNames#6"] = "Accuracy",
  ["StatNames#7"] = "Evasion",
  -- The Pokemon Channel's jingle (engine/pokegear/radio.asm strings).
  ["OaksPKMNTalk11.pokemon_string"] = "Pok\xc3\xa9mon",
  ["OaksPKMNTalk12.pokemon_channel_string"] = "Pok\xc3\xa9mon Channel",
  -- TextCommand_DAY's .Days and its "day" (the radio's "Today's Sunday,").
  ["TextCommand_DAY.Sun"] = "Sun", ["TextCommand_DAY.Mon"] = "Mon", ["TextCommand_DAY.Tues"] = "Tues",
  ["TextCommand_DAY.Wednes"] = "Wednes", ["TextCommand_DAY.Thurs"] = "Thurs", ["TextCommand_DAY.Fri"] = "Fri",
  ["TextCommand_DAY.Satur"] = "Satur", ["TextCommand_DAY.Day"] = "day",
  -- Effects.stageMessage's tails after "{USER}'s\n{STRBUF}": Polished's
  -- StatRoseText, StatRoseSharplyText, StatFellText and StatHarshlyFellText
  -- cut at the same place (the third stage is BattleTexts.patchStages').
  _BattleStatWentUpText = " rose!{PROMPT}", _BattleStatWentWayUpText = " rose\vsharply!{PROMPT}",
  _BattleStatFellText = " fell!{PROMPT}", _BattleStatSharplyFellText = " harshly\vfell!{PROMPT}",
  -- The stats page's column (engine/pokemon/mon_stats.asm).
  ["PrintTempMonStats.StatNames"] = "Attack\nDefense\nSp.Atk\nSp.Def\nSpeed\n",
  -- The PC's menus, which the engine printed in Crystal's capitals
  -- (gpicart, 2026-11-18).  The whose-PC menu (engine/events/pokecenter_pc.asm
  -- PokemonCenterPC's strings) and <PLAYER>'s PC (PlayersPCMenuData).
  ["PokemonCenterPC.String_PlayersPC"] = "{PLAYER}'s PC",
  ["PokemonCenterPC.String_BillsPC"] = "Bill's PC",
  ["PokemonCenterPC.String_OaksPC"] = "Prof.Oak's PC",
  ["PokemonCenterPC.String_HallOfFame"] = "Hall of Fame",
  ["PokemonCenterPC.String_TurnOff"] = "Turn Off",
  ["PlayersPCMenuData.WithdrawItem"] = "Withdraw Item",
  ["PlayersPCMenuData.DepositItem"] = "Deposit Item",
  ["PlayersPCMenuData.TossItem"] = "Toss Item",
  ["PlayersPCMenuData.MailBox"] = "Mail Box",
  ["PlayersPCMenuData.Decoration"] = "Decoration",
  ["PlayersPCMenuData.TurnOff"] = "Turn Off",
  ["PlayersPCMenuData.LogOff"] = "Log Off",
  -- engine/pc/mail.asm MailboxPC.SubMenuData2 and engine/pokemon/mail.asm
  -- MonMailAction.MenuData2.
  ["MailboxPC.SubMenuData#1"] = "Read Mail", ["MailboxPC.SubMenuData#2"] = "Put in Bag",
  ["MailboxPC.SubMenuData#3"] = "Attach Mail", ["MailboxPC.SubMenuData#4"] = "Cancel",
  ["MonMailAction.MenuData#1"] = "Read", ["MonMailAction.MenuData#2"] = "Take",
  ["MonMailAction.MenuData#3"] = "Quit",
  -- home/menu.asm YesNoMenuDataHeader and the scrolling menus' last row, as
  -- MenuStrings gives the engine's literals.
  ["YesNoMenuHeader.MenuData#1"] = "Yes", ["YesNoMenuHeader.MenuData#2"] = "No",
  ["ScrollingMenu_UpdateDisplay.CancelString"] = "Cancel",
  -- Two screens the engine still draws, found by tools/coverage.lua's text
  -- section: the Card Flip's coin count (engine/games/card_flip.asm .CoinStr),
  -- the diploma's name row (engine/events/diploma.asm .PlayerString) and the
  -- party's held item submenu (engine/pokemon/mon_menu.asm .GiveTakeItemMenuData).
  ["CardFlip_PrintCoinBalance.CoinStr"] = "Coin",
  ["PlaceDiplomaOnScreen.Player"] = "Player",
  ["GiveTakeItemMenuData.Items#1"] = "Give", ["GiveTakeItemMenuData.Items#2"] = "Take",
}

-- Every alias pair, generated first, then the hand ones.
function RomTextFixes.aliases()
  local ok, generated = pcall(require, HERE .. "RomTextAliases")
  local out = {}
  for _, pair in ipairs(ok and generated or {}) do out[#out + 1] = { pair[1], pair[2] } end
  for _, pair in ipairs(RomTextFixes.HAND) do out[#out + 1] = pair end
  return out
end

-- The line for one alias: Polished's text under Crystal's slots, or nil.
function RomTextFixes.aliasText(pair, polished, crystal)
  local text = polished[pair[2]]
  if type(text) ~= "string" or type(crystal) ~= "string" then return nil end
  if pair.rename then
    text = text:gsub("%b{}", function(token) return pair.rename[token] end)
  end
  if RomTextFixes.slots(text) == RomTextFixes.slots(crystal) then return text end
  text = text:gsub("{PLURAL}", "")
  if RomTextFixes.slots(text) == RomTextFixes.slots(crystal) then return text end
  return nil
end

-- The field's copy of a `pick` line.  Game2's learn-move
-- flow (Rare Candy, TMs) prints the same question from an English literal
-- through `strings`, with the same four values; the override is Polished's
-- line from the cache with the picked values numbered (%1$s, %2$s, %4$s).
RomTextFixes.STRINGS = {
  { id = "%s is\ntrying to learn\v%s.\fBut %s\ncan't learn more\vthan four moves.\fDelete an older\nmove to make room\vfor %s?",
    label = "_AskForgetMoveText" },
}

-- Polished's line as a `strings` format, or nil.
function RomTextFixes.stringsText(label, polished)
  local fix = RomTextFixes.FIT[label]
  if type(polished) ~= "string" or not (fix and fix.pick) then return nil end
  local i = 0
  local text = polished:gsub("%%", "%%%%"):gsub("{DONE}", ""):gsub("{PROMPT}", "")
  text = text:gsub("{STRBUF}", function()
    i = i + 1
    return fix.pick[i] and ("%" .. fix.pick[i] .. "$s") or nil
  end)
  if i ~= #fix.pick or text:find("{", 1, true) then return nil end
  return text
end

-- The engine call that prints a `pick` label keeps the picked values.
function RomTextFixes.picked(label, ...)
  local fix = RomTextFixes.FIT[label]
  local n = select("#", ...)
  if not (fix and fix.pick) or n <= #fix.pick then return nil end
  local args, out = { ... }, {}
  for i, index in ipairs(fix.pick) do out[i] = args[index] end
  return out
end

function RomTextFixes.patchPicks(BattleState)
  if not BattleState or BattleState.cartPicks then return end
  BattleState.cartPicks = true
  local rom = Patch.original(BattleState, "rom")
  Patch.wrap(BattleState, "rom", function(self, label, ...)
    local data = self.romData and self:romData()
    local line = data and data.text and data.text[label]
    local picked = line and RomTextFixes.picked(label, ...)
    -- Only when the registry holds Polished's line (its slots are the
    -- picked ones); Crystal's still takes all four.
    if picked and select(2, RomTextFixes.slots(line):gsub("[^,]+", "")) == #picked then
      return rom(self, label, (table.unpack or unpack)(picked, 1, #picked))
    end
    return rom(self, label, ...)
  end)
end

-- TextCommand_PLURAL.  Polished pluralizes the word printed
-- just before <PLURAL> (data/text/plural_table.asm) unless the quantity
-- (wItemQuantityChangeBuffer) is 1.  The stored lines read singular (fit
-- drops the marker); these callers pass the name already pluralized.
--   name   the argument that is the item's name
--   count  the argument that is the quantity; without one, the quantity of
--          the last line of the same menu (the toss, then "Threw away"),
--          or `plural` when the menu has not asked yet.
RomTextFixes.PLURALS = {
  _AskQuantityThrowAwayText = { name = 2, count = 1 },  -- the pack's toss
  _ThrewAwayText = { name = 1 },
  _ItemsThrowAwayText = { name = 2, count = 1 },        -- the item PC's toss
  _ItemsDiscardedText = { name = 1 },
  _PlayersPCWithdrewItemsText = { name = 2, count = 1 },
  _PlayersPCDepositItemsText = { name = 2, count = 1 },
  -- Asked before the quantity: "how many" reads plural.
  _ItemsTossOutHowManyText = { name = 1, plural = true },
}

local function pluralOf(name, count)
  return require(HERE .. "ApricornBox").plural(name, count)
end
RomTextFixes.pluralOf = pluralOf

-- A filled line's {PLURAL}s, each on the word just before it.
function RomTextFixes.resolvePlural(text, count)
  if type(text) ~= "string" then return text end
  return (text:gsub("([^%s{}]*){PLURAL}", function(word) return pluralOf(word, count) end))
end

-- The arguments for a PLURALS label, the name pluralized; `holder` keeps
-- the last quantity.  nil when the label is not one, or the stored line is
-- Crystal's (which spells "(S)" itself).
function RomTextFixes.pluralArgs(holder, line, label, ...)
  local rule = RomTextFixes.PLURALS[label]
  if not rule or type(line) ~= "string" or line:find("(S)", 1, true) then return nil end
  local args, n = { ... }, select("#", ...)
  local count
  if rule.count then
    count = tonumber(args[rule.count])
    if holder then holder.cartPluralCount = count end
  elseif rule.plural then
    count = 2
  else
    count = holder and holder.cartPluralCount or 1
  end
  if type(args[rule.name]) == "string" and count then args[rule.name] = pluralOf(args[rule.name], count) end
  return args, n
end

function RomTextFixes.patchPlurals(PackMenu, ItemPcMenu, Battle, RomText, TextBox)
  local function wrap(class, key, dataOf)
    if not class or class["cartPlural_" .. key] or type(class[key]) ~= "function" then return end
    class["cartPlural_" .. key] = true
    local original = Patch.original(class, key)
    Patch.wrap(class, key, function(self, label, ...)
      local data = dataOf(self)
      local line = data and data.text and data.text[label]
      local args, n = RomTextFixes.pluralArgs(self, line, label, ...)
      if args then return original(self, label, (table.unpack or unpack)(args, 1, n)) end
      return original(self, label, ...)
    end)
  end
  wrap(PackMenu, "romText", function(self) return self.game and self.game.data end)
  -- romPages calls romLines.
  wrap(ItemPcMenu, "romLines", function(self) return self.data end)
  -- "Hit 1 time!": Polished's HitNTimesText with the hits as the quantity
  -- (Crystal's Player/EnemyHitTimesText read "Hit 1 times!").
  if Battle and not Battle.cartPluralHits and RomText and TextBox then
    Battle.cartPluralHits = true
    local hitTimesText = Patch.original(Battle, "hitTimesText")
    Patch.wrap(Battle, "hitTimesText", function(self, attacker, landed)
      local line = self.data and self.data.text and self.data.text.HitNTimesText
      if type(line) ~= "string" or not line:find("{PLURAL}", 1, true) then
        return hitTimesText(self, attacker, landed)
      end
      local text = RomText(self.data, "HitNTimesText", nil, { NUM = landed })
      return TextBox.strip(RomTextFixes.resolvePlural(text, tonumber(landed) or 2))
    end)
  end
end

-- After the routing's merge: the aliases and the code strings.  `engineText`
-- is game.data.text (Crystal's lines plus Polished's merged ones), `polished`
-- the cache's rom_text.lua.
function RomTextFixes.apply(mod, cache, Log)
  local registry = mod.content and mod.content.rom_text
  local data = mod.game and mod.game.data
  local engineText = data and data.text or {}
  local polished = cache:data("rom_text") or {}
  if not registry then return false end
  local aliased, refused = 0, {}
  for _, pair in ipairs(RomTextFixes.aliases()) do
    if polished[pair[1]] == nil then
      local text = RomTextFixes.aliasText(pair, polished, engineText[pair[1]])
      if text then
        registry:override(pair[1], text)
        aliased = aliased + 1
      elseif engineText[pair[1]] ~= nil then
        refused[#refused + 1] = pair[1]
      end
    end
  end
  local code = 0
  for label, text in pairs(RomTextFixes.CODE) do
    if engineText[label] ~= nil then
      registry:override(label, text)
      code = code + 1
    end
  end
  local strings = 0
  if mod.content.strings then
    for _, row in ipairs(RomTextFixes.STRINGS) do
      local text = RomTextFixes.stringsText(row.label, polished[row.label])
      if text then
        mod.content.strings:override(row.id, text)
        strings = strings + 1
      end
    end
  end
  local okB, BattleState = Patch.require("src.ui.gen2.BattleState")
  if okB then RomTextFixes.patchPicks(BattleState) end
  local function load(name)
    local ok, M = pcall(require, name)
    return ok and M or nil
  end
  RomTextFixes.patchPlurals(load("src.ui.gen2.PackMenu"), load("src.ui.gen2.ItemPcMenu"),
    load("src.battle.gen2.Battle"), load("src.core.RomText"), load("src.render.TextBox"))
  RomTextFixes.state = { aliased = aliased, refused = refused, code = code, strings = strings }
  if Log then
    Log.say("rom text: %d Crystal labels in Polished's words, %d code strings, %d field strings%s", aliased, code,
      strings,
      #refused > 0 and (", slots differ: " .. table.concat(refused, ", ")) or "")
  end
  return true
end

return RomTextFixes
