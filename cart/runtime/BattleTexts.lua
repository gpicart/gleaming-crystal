-- Polished's battle texts over the engine's own (phase 35,
-- PR 3).
--
-- gen1recomp v0.4.2 printed the battle's messages through
-- src/core/Strings.lua (`Strings("%s\nused %s!", user, move)`), and this
-- module overrode some 160 of those ids with Polished's lines from the
-- cache's rom_text.lua.  From v0.4.7 the engine prints them from the ROM's
-- text by label (Battle:romText), so Polished's wording comes through the
-- routing's rom_text merge and RomTextFixes.lua (the labels Polished names
-- differently, the code strings: menu labels, stat names, the "Foe" prefix).
--
-- What is left here:
--   * the few ids the engine still prints through `strings` (the menu's
--     labels, the stat names, Game2's move-learning questions), as LITERALS
--     and ENTRIES below;
--   * Polished's third stage ("rose drastically!", "severely fell!"), which
--     the engine's Effects.stageMessage cannot say.
--
-- Entry fields:
--   id       the engine's Strings source, exactly
--   label    the Polished label, or a list of labels printed one after the
--            other
--   args     one per slot of the label's text, in its order: a number is the
--            engine's argument of that position, a string is put in as it is
--            ("keep" leaves the slot for later: {PLAYER}, see apply)
--   user     the label starts on a new line after the user's name: "{USER}"
--            goes in front
--   suffix   the engine's id is the line without its leading name: the
--            label's first slot is dropped
--
-- tests/polished_cart_battle_texts_test.lua checks every id below is still
-- a Strings source of the pinned engine.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local BattleTexts = {}

-- Code strings (not ROM text).
BattleTexts.LITERALS = {
  -- engine/battle/menu.asm BattleMenuDataHeader.Strings.
  { "FIGHT", "Fight" }, { "RUN", "Run" },
  -- data/battle/stat_names.asm StatNames.
  { "ATTACK", "Attack" }, { "DEFENSE", "Defense" }, { "SPEED", "Speed" },
  { "ACCURACY", "Accuracy" }, { "EVASION", "Evasion" },
}

BattleTexts.ENTRIES = {
  -- src/core/Game2.lua, ForgetMove's questions.
  { id = "Which move should\nbe forgotten?", label = "_MoveAskForgetText" },
  { id = "HM moves can't be\nforgotten now.", label = "_MoveCantForgetHMText" },
  { id = "Stop learning\n%s?", label = "_StopLearningMoveText", args = { 1 } },
}

-- Polished's third stage, which the engine's stageMessage cannot say.
BattleTexts.THIRD_STAGE = { up = "StatRoseDrasticallyText", down = "StatSeverelyFellText" }

local ENDINGS = { ["{PROMPT}"] = true, ["{DONE}"] = true }

-- The engine source's format directives, in order: { "s", "d", "02d", ... }.
function BattleTexts.directives(source)
  local out, i = {}, 1
  while true do
    local at = source:find("%", i, true)
    if not at then break end
    if source:sub(at + 1, at + 1) == "%" then
      i = at + 2
    else
      local spec, stop = source:match("^([-+ #0]*%d*%.?%d*%a)()", at + 1)
      if not spec then break end
      out[#out + 1] = spec
      i = stop
    end
  end
  return out
end

-- The label's text as one string: the labels joined, the closing {PROMPT} or
-- {DONE} and the page break after the last line dropped, a leading space
-- trimmed (_MoveForgotText's " Poof!").  nil when a label is missing.
function BattleTexts.labelText(romText, label)
  local labels = type(label) == "table" and label or { label }
  local parts = {}
  for _, name in ipairs(labels) do
    local text = romText[name]
    if type(text) ~= "string" then return nil end
    parts[#parts + 1] = (text:gsub("{PROMPT}", ""):gsub("{DONE}", ""))
  end
  local text = table.concat(parts)
  text = text:gsub("^ +", ""):gsub("[\f\v\n ]+$", "")
  return text
end

-- The override for one entry: the format string, or nil and why.
function BattleTexts.render(entry, romText)
  local text = BattleTexts.labelText(romText, entry.label)
  if not text then return nil, "label not in the cache" end
  if entry.user then text = "{USER}" .. text end
  local specs = BattleTexts.directives(entry.id)
  local args = entry.args or {}
  if entry.suffix then
    local rest = text:match("^%b{}(.*)$")
    if not rest then return nil, "the label does not start with a name" end
    text = rest
  end
  -- Slots in the text's order; a % of Polished's own is doubled first.
  local slots = 0
  for token in text:gmatch("%b{}") do
    if not ENDINGS[token] then slots = slots + 1 end
  end
  if slots ~= #args then
    return nil, ("%d slots in the label, %d args"):format(slots, #args)
  end
  local ordered, used = true, 0
  for _, a in ipairs(args) do
    if type(a) == "number" then
      used = used + 1
      if a ~= used then ordered = false end
      if not specs[a] then return nil, "arg " .. a .. " is not in the engine's id" end
    end
  end
  if used < #specs then ordered = false end
  local k = 0
  local out = text:gsub("%%", "%%%%"):gsub("%b{}", function(token)
    k = k + 1
    local a = args[k]
    if a == "keep" then return token end
    if type(a) == "string" then return (a:gsub("%%", "%%%%")) end
    if ordered then return "%" .. specs[a] end
    return "%" .. a .. "$" .. specs[a]
  end)
  return out
end

-- Every override, as a list of { id, text }; `skipped` lists the entries
-- the cache could not give.
function BattleTexts.build(romText)
  local out, skipped = {}, {}
  for _, pair in ipairs(BattleTexts.LITERALS) do
    out[#out + 1] = { id = pair[1], text = pair[2] }
  end
  for _, entry in ipairs(BattleTexts.ENTRIES) do
    local text, why = BattleTexts.render(entry, romText or {})
    if text then
      out[#out + 1] = { id = entry.id, text = text, player = text:find("{PLAYER}", 1, true) ~= nil }
    else
      skipped[#skipped + 1] = { id = entry.id, why = why }
    end
  end
  return out, skipped
end

-- The third stage's line, from the ROM: "%s's\n%s rose\vdrastically!".
function BattleTexts.thirdStage(romText, up)
  return BattleTexts.render({ id = "%s's %s", args = { 1, 2 },
    label = up and BattleTexts.THIRD_STAGE.up or BattleTexts.THIRD_STAGE.down }, romText)
end

-- Effects.stageMessage with Polished's third stage: `applied` is the stages
-- the change really moved, so 3 or more is "drastically" / "severely".
function BattleTexts.patchStages(Effects, romText)
  local original = Effects.stageMessage
  local up, down = BattleTexts.thirdStage(romText, true), BattleTexts.thirdStage(romText, false)
  if not (original and up and down) then return false end
  -- gen1recomp v0.4.7: (data, name, stat, applied), the stat's name read
  -- from the ROM's StatNames (Effects.statName).
  Patch.replace(Effects, "stageMessage", function(data, name, stat, applied)
    if type(applied) == "number" and math.abs(applied) >= 3 then
      local ok, label = pcall(Effects.statName, data, stat)
      return string.format(applied > 0 and up or down, name, ok and label or tostring(stat))
    end
    return original(data, name, stat, applied)
  end)
  return true
end

function BattleTexts.apply(mod, cache, Log)
  local romText = cache:data("rom_text") or {}
  local overrides, skipped = BattleTexts.build(romText)
  local withPlayer = {}
  for _, o in ipairs(overrides) do
    mod.content.strings:override(o.id, o.text)
    if o.player then withPlayer[#withPlayer + 1] = o end
  end
  for _, s in ipairs(skipped) do
    Log.say("battle texts: %q stays the engine's: %s", s.id, s.why)
  end
  -- {PLAYER}: the box fills it in map text only, so the cart writes the
  -- player's name into the catalog when a battle starts.
  if #withPlayer > 0 then
    mod.events:on("battle.started", function(p)
      local game = (p and p.battle and p.battle.game) or mod.game
      local strings = game and game.data and game.data.strings
      local save = game and game.save
      local name = save and save.player and save.player.name
      if type(strings) ~= "table" or type(name) ~= "string" then return end
      name = name:gsub("%%", "%%%%")
      for _, o in ipairs(withPlayer) do
        strings[o.id] = (o.text:gsub("{PLAYER}", function() return name end))
      end
    end)
  end
  local Effects = require("src.battle.gen2.Effects")
  local staged = BattleTexts.patchStages(Effects, romText)
  Log.say("battle texts: %d overrides (%d from the ROM, %d kept as the engine's), third stage %s",
    #overrides, #overrides - #BattleTexts.LITERALS, #skipped, staged and "on" or "off")
  return { overrides = #overrides, skipped = skipped, staged = staged }
end

return BattleTexts
