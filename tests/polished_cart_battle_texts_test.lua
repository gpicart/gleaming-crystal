-- Polished's battle texts (cart/runtime/BattleTexts.lua, phase 5, PR 1;
-- the ids pruned to v0.4.7's, phase 35, PR 3).
--
-- Without a ROM: every engine id the cart overrides is a literal in the
-- engine's sources (so an upstream edit that renames one is caught here, not
-- as a line that silently stays Crystal's), and the rendering rules on
-- synthetic ROM text (slot order, positional directives, literals, the
-- player's slot, the suffix and user forms, joined labels, a % of the text's
-- own, a missing label).  With POKEPORT_POLISHED_CACHE pointing at a cache,
-- every entry renders from the real rom_text.lua and formats through the
-- engine's Strings with the engine's own argument count.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local BattleTexts = require("cart.runtime.BattleTexts")

local checks = require("tests.polished_harness").new()
local check = checks.check
local function eq(a, b, label)
  check(a == b, label .. " (got " .. string.format("%q", tostring(a)) .. ", want "
    .. string.format("%q", tostring(b)) .. ")")
end

-- 1. Every id is a literal in the engine.
local ENGINE = os.getenv("ENGINE") or ".upstream"
-- The whole engine but the importers: the ids left are printed from all
-- over it (the menu's labels, Game2's move-learning questions).
local sources = {}
local list = io.popen("find " .. ENGINE .. "/src -name '*.lua' -not -path '*/import/*'")
local count = 0
for path in list:lines() do
  local f = io.open(path, "rb")
  if f then sources[#sources + 1] = f:read("*a"); f:close(); count = count + 1 end
end
list:close()
check(count > 100, "the engine's sources are there (" .. count .. ")")
local all = table.concat(sources, "\n")
-- The id as the engine's sources spell it: \n, \v and \f escaped, and any
-- byte past ASCII either as itself or as \xNN.
local function spellings(id)
  local base = id:gsub("\n", "\\n"):gsub("\v", "\\v"):gsub("\f", "\\f")
  local hex = base:gsub("[\128-\255]", function(c) return ("\\x%02x"):format(c:byte()) end)
  return { '"' .. base .. '"', '"' .. hex .. '"' }
end
local function inEngine(id)
  for _, s in ipairs(spellings(id)) do
    if all:find(s, 1, true) then return true end
  end
  -- Two literals the engine joins with `..` (none today) would need more.
  return false
end
local ids = {}
for _, pair in ipairs(BattleTexts.LITERALS) do
  check(inEngine(pair[1]), "literal id in the engine: " .. pair[1])
  check(pair[2] ~= "", "no empty override: " .. pair[1])
  check(not ids[pair[1]], "no id twice: " .. pair[1])
  ids[pair[1]] = true
end
for _, entry in ipairs(BattleTexts.ENTRIES) do
  check(inEngine(entry.id), "entry id in the engine: " .. entry.id)
  check(not ids[entry.id], "no id twice: " .. entry.id)
  ids[entry.id] = true
  check(type(entry.label) == "string" or type(entry.label) == "table", "a label: " .. entry.id)
end

-- 2. The rules, on synthetic ROM text.
local rom = {
  UsedMoveText = "{USER}\nused {STRBUF}!{DONE}",
  WrappedByText = "{TARGET}\nwas wrapped by\v{USER}!{PROMPT}",
  WontRiseAnymoreText = "{USER}'s\n{STRBUF} won't go\vany higher!{PROMPT}",
  GotMoneyForWinningText = "{PLAYER} got ¥{NUM}\nfor winning!{PROMPT}",
  _ItemUsedText = "{PLAYER} used the\n{STRBUF}.{DONE}",
  HurtByPoisonText = "{USER} is\nhurt by poison!{PROMPT}",
  _BattleDugText = "\ndug a hole!{PROMPT}",
  Text_Gained = "{STRBUF} gained",
  Text_StringBuffer2ExpPoints = "\n{NUM} Exp.Points!{PROMPT}",
  _MoveAskForgetText = "Which move should\nbe forgotten?\f{DONE}",
  _MoveForgotText = " Poof!\f{STRBUF} forgot\n{STRBUF}.\fAnd…{PROMPT}",
  PercentText = "100% {USER}!{PROMPT}",
  MagnitudeText = "Magnitude {NUM}!{PROMPT}",
}
local function render(entry) return BattleTexts.render(entry, rom) end
eq(render({ id = "%s\nused %s!", label = "UsedMoveText", args = { 1, 2 } }), "%s\nused %s!",
  "slots in the engine's order stay plain")
eq(render({ id = "%s used BIND on %s!", label = "WrappedByText", args = { 2, 1 } }),
  "%2$s\nwas wrapped by\v%1$s!", "slots in another order are numbered")
eq(render({ id = "%s's ATTACK won't rise anymore!", label = "WontRiseAnymoreText", args = { 1, "Attack" } }),
  "%s's\nAttack won't go\vany higher!", "a string arg goes in as it is")
eq(render({ id = "%s got %s%d for winning!", label = "GotMoneyForWinningText", args = { 1, 3 } }),
  "%1$s got ¥%3$d\nfor winning!", "an engine arg left out numbers the rest, with the engine's directive")
eq(render({ id = "Used the %s.", label = "_ItemUsedText", args = { "keep", 1 } }),
  "{PLAYER} used the\n%s.", "keep leaves the slot")
eq(render({ id = " is hurt by poison!", label = "HurtByPoisonText", suffix = true }), " is\nhurt by poison!",
  "suffix drops the leading name")
eq(render({ id = "%s dug a hole!", label = "_BattleDugText", user = true, args = { 1 } }), "%s\ndug a hole!",
  "user puts the name in front")
eq(render({ id = "%s gained %d EXP. Points!", label = { "Text_Gained", "Text_StringBuffer2ExpPoints" },
  args = { 1, 2 } }), "%s gained\n%d Exp.Points!", "joined labels")
eq(render({ id = "Which move should\nbe forgotten?", label = "_MoveAskForgetText" }),
  "Which move should\nbe forgotten?", "the closing page break goes")
eq(render({ id = "Poof! %s forgot %s!", label = "_MoveForgotText", args = { 1, 2 } }),
  "Poof!\f%s forgot\n%s.\fAnd…", "the leading space goes")
eq(render({ id = "%s!", label = "PercentText", args = { 1 } }), "100%% %s!", "a % of the text's own is doubled")
eq(render({ id = "Magnitude %d!", label = "MagnitudeText", args = { 1 } }), "Magnitude %d!", "%d stays %d")
local text, why = render({ id = "%s", label = "NotThere", args = { 1 } })
check(text == nil and why ~= nil, "a missing label is skipped")
text, why = render({ id = "%s\nused %s!", label = "UsedMoveText", args = { 1 } })
check(text == nil and why:find("slots"), "a slot count that does not fit is skipped")
text, why = render({ id = "%s", label = "UsedMoveText", args = { 1, 2 } })
check(text == nil, "an arg the engine does not pass is skipped")

-- Through the engine's Strings, positional and all.
local Strings = require("src.core.Strings")
Strings.load({ strings = {
  ["%s used BIND on %s!"] = "%2$s\nwas wrapped by\v%1$s!",
  ["%s got %s%d for winning!"] = "%1$s got ¥%3$d\nfor winning!",
} })
eq(Strings("%s used BIND on %s!", "ONIX", "PIDGEY"), "PIDGEY\nwas wrapped by\vONIX!", "Strings numbers them")
eq(Strings("%s got %s%d for winning!", "GOLD", "$", 120), "GOLD got ¥120\nfor winning!",
  "Strings leaves the currency out")
Strings.load({})

-- The third stage.
local Effects = {
  statName = function(_data, stat) return ({ attack = "Attack" })[stat] end,
  stageMessage = function(_data_, name, _stat, applied) return "engine " .. name .. " " .. applied end,
}
rom.StatRoseDrasticallyText = "{USER}'s\n{STRBUF} rose\vdrastically!{PROMPT}"
rom.StatSeverelyFellText = "{USER}'s\n{STRBUF} severely\vfell!{PROMPT}"
check(BattleTexts.patchStages(Effects, rom), "the stage patch goes in")
eq(Effects.stageMessage({}, "CYNDAQUIL", "attack", 3), "CYNDAQUIL's\nAttack rose\vdrastically!", "three up")
eq(Effects.stageMessage({}, "CYNDAQUIL", "attack", -4), "CYNDAQUIL's\nAttack severely\vfell!", "four down")
eq(Effects.stageMessage({}, "CYNDAQUIL", "attack", 2), "engine CYNDAQUIL 2", "two stay the engine's")
check(not BattleTexts.patchStages({ stageMessage = function() end }, {}), "no patch without the ROM lines")

-- 3. With a cache: every entry from the real ROM text.
local cacheDir = os.getenv("POKEPORT_POLISHED_CACHE")
if cacheDir then
  local f = io.open(cacheDir .. "/data/generated/rom_text.lua", "rb")
  check(f ~= nil, "the cache has rom_text.lua")
  if f then
    local romText = assert(loadstring(f:read("*a")))()
    f:close()
    local overrides, skipped = BattleTexts.build(romText)
    eq(#skipped, 0, "no entry stays the engine's")
    for _, s in ipairs(skipped) do print("  skipped: " .. s.id .. ": " .. s.why) end
    local catalog = {}
    for _, o in ipairs(overrides) do catalog[o.id] = o.text end
    Strings.load({ strings = catalog })
    for _, o in ipairs(overrides) do
      local specs = BattleTexts.directives(o.id)
      local args = {}
      for i, spec in ipairs(specs) do args[i] = spec:find("d") and i or ("ARG" .. i) end
      local out = Strings(o.id, unpack(args, 1, #specs))
      check(out ~= o.id or o.text == o.id, "renders: " .. o.id)
      check(not out:find("{USER}", 1, true) and not out:find("{STRBUF}", 1, true)
        and not out:find("{NUM}", 1, true), "no slot left: " .. o.id)
    end
    Strings.load({})
    check(BattleTexts.thirdStage(romText, true):find("drastically", 1, true) ~= nil, "the ROM's third stage up")
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the real ROM text is not checked)")
end

print(("%d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
