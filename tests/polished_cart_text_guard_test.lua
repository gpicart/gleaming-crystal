-- The text guard (phase 35, PR 3): what the cart says over the engine's
-- lines still reaches the screen after an engine update.
--
--   1. Every id the cart overrides through `strings` (tools/upstream_diff_ids.lua
--      lists them) is a literal of the pinned engine: an id upstream moved to
--      the ROM's text would otherwise stay silently Crystal's.
--   2. Every module that calls strings:override is one of those sources.
--   3. RomTextFixes: the slot rules, and the alias and code tables' shape.
--   4. With POKEPORT_CRYSTAL_CACHE and POKEPORT_POLISHED_CACHE (the two
--      caches' roots), every alias names a Crystal label and a Polished one,
--      and the share whose slots fit is reported.
--   5. Phase 36, PR 1: no fitted line or alias holds "(s)" or {PLURAL}; a
--      `take` label is one the engine never names; with the caches, every
--      shared label fit refuses has its reason in RomTextFixes.KEPT.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check = checks.check
local function eq(a, b, label)
  check(a == b, label .. " (got " .. string.format("%q", tostring(a)) .. ", want "
    .. string.format("%q", tostring(b)) .. ")")
end

-- The engine's sources, importers left out.
local ENGINE = os.getenv("ENGINE") or ".upstream"
local parts = {}
local list = io.popen("find " .. ENGINE .. "/src -name '*.lua' -not -path '*/import/*'")
for path in list:lines() do
  local f = io.open(path, "rb")
  if f then parts[#parts + 1] = f:read("*a"); f:close() end
end
list:close()
local engine = table.concat(parts, "\n")
check(#parts > 100, "the engine's sources are there")

local function spellings(id)
  local base = id:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\v", "\\v"):gsub("\f", "\\f"):gsub('"', '\\"')
  local hex = base:gsub("[\128-\255]", function(c) return ("\\x%02x"):format(c:byte()) end)
  return { '"' .. base .. '"', '"' .. hex .. '"' }
end
local function literal(id)
  for _, s in ipairs(spellings(id)) do
    if engine:find(s, 1, true) then return true end
  end
  return false
end

-- 1. The `strings` ids.
local Ids = require("tools.upstream_diff_ids")
local modules = {}
for _, source in ipairs(Ids.SOURCES) do
  local name, read = source[1], source[2]
  modules[name] = true
  local M = require("cart.runtime." .. name)
  local ids = read(M)
  check(#ids > 0, name .. " lists its ids")
  for _, id in ipairs(ids) do
    check(literal(id), name .. ": the engine still has " .. string.format("%q", id))
  end
end

-- 2. Every caller of strings:override is listed.
local callers = io.popen("grep -rl 'strings:override' cart/runtime")
for path in callers:lines() do
  local name = path:match("cart/runtime/(.-)%.lua$"):gsub("/", ".")
  check(modules[name], "strings:override in " .. path .. " is in tools/upstream_diff_ids.lua")
end
callers:close()

-- 3. RomTextFixes.
local F = require("cart.runtime.RomTextFixes")
eq(F.slots("{USER}'s\n{STRBUF} fell!{PROMPT}"), "{USER},{STRBUF}", "slots leave the endings out")
eq(F.fit("X", "{USER} rose!", "{USER} went up!"), "{USER} rose!", "same slots: Polished's")
eq(F.fit("X", "{NUM} {STRBUF}{PLURAL}?", "{NUM} {STRBUF}(S)?"), "{NUM} {STRBUF}?", "{PLURAL} is left out")
eq(F.fit("X", "{STRBUF} wants\n{STRBUF}!", "{STRBUF} {STRBUF} {STRBUF}"), nil, "other slots: Crystal's stays")
eq(F.fit("RecoveredUsingText", "{USER}\nrecovered using a\v{STRBUF}!{PROMPT}",
  "{TARGET}\nrecovered using a\v{STRBUF}!{PROMPT}"),
  "{TARGET}\nrecovered using a\v{STRBUF}!{PROMPT}", "a FIT rename")
eq(F.fit("BattleText_SafeguardFaded", "{STRBUF} Pokémon's\nSafeguard faded!{PROMPT}",
  "{USER}'s\nSAFEGUARD faded!{PROMPT}"), "{USER}'s\nSafeguard faded!{PROMPT}", "a FIT line")
eq(F.aliasText({ "C", "P", rename = { ["{USER}"] = "{TARGET}" } }, { P = "{USER} thawed!" }, "{TARGET} thawed!"),
  "{TARGET} thawed!", "an alias with a rename")
eq(F.aliasText({ "C", "P" }, { P = "{USER} thawed!" }, "{TARGET} thawed!"), nil,
  "an alias whose slots differ is refused")
local seen = {}
for _, pair in ipairs(F.aliases()) do
  check(type(pair[1]) == "string" and type(pair[2]) == "string" and pair[1] ~= pair[2],
    "an alias pair: " .. tostring(pair[1]))
  check(not seen[pair[1]], "no Crystal label twice: " .. tostring(pair[1]))
  seen[pair[1]] = true
end
for label in pairs(F.CODE) do
  check(literal(label) or label:match("#%d+$") ~= nil or label:match("%.") ~= nil,
    "a code label the engine names: " .. label)
end
for _, label in ipairs({ "EnemyText", "StatNames#1", "BattleMenuHeader.Text#1",
  "PokemonCenterPC.String_BillsPC", "PlayersPCMenuData.WithdrawItem", "MailboxPC.SubMenuData#1" }) do
  check(F.CODE[label] ~= nil, "the code strings include " .. label)
end

-- 5. Phase 36: the plural, `take` and `pick`.
for label, fix in pairs(F.FIT) do
  if fix.take and fix.replaces then
    -- Through Patch (phase 38, PR 2), or the plain assignment of before.
    local owner, name = fix.replaces:match("^(.+)%.([%w_]+)$")
    local grep = io.popen("grep -rlF -e '" .. fix.replaces .. " = function' -e 'Patch.replace("
      .. owner .. ', "' .. name .. "\"' cart/runtime")
    local hit = grep:read("*l")
    grep:close()
    check(hit ~= nil, "the cart replaces the engine's caller of " .. label .. ": " .. fix.replaces)
  elseif fix.take then
    check(not literal(label), "a `take` label the engine never names: " .. label)
  end
  if fix.pick then
    check(literal(label), "a `pick` label the engine prints: " .. label)
  end
end
eq(F.fit("_AskForgetMoveText", "{STRBUF}\nwants\v{STRBUF}!\f{STRBUF}?{DONE}",
  "{STRBUF} {STRBUF} {STRBUF} {STRBUF}{DONE}"), "{STRBUF}\nwants\v{STRBUF}!\f{STRBUF}?{DONE}", "a `pick` line")
eq(F.fit("GymStatue_CityGymText", "{STRBUF}\nGym\fLeader: {STRBUF}{DONE}", "{STRBUF}\nGYM{DONE}"),
  "{STRBUF}\nGym\fLeader: {STRBUF}{DONE}", "a `take` line")
eq(F.stringsText("_AskForgetMoveText", "{STRBUF}\nwants\v{STRBUF}!\f100% {STRBUF}?{DONE}"),
  "%1$s\nwants\v%2$s!\f100%% %4$s?", "the field's `strings` copy")
local p = F.picked("_AskForgetMoveText", "Pidgey", "Gust", "Pidgey", "Tackle")
eq(p and table.concat(p, ","), "Pidgey,Gust,Tackle", "the picked values")
eq(F.picked("_AskForgetMoveText", "a", "b", "c"), nil, "nothing to pick from Polished's own three")
eq(F.resolvePlural("Hit 1 time{PLURAL}!", 1), "Hit 1 time!", "one hit")
eq(F.resolvePlural("Hit 3 time{PLURAL}!", 3), "Hit 3 times!", "three hits")
eq(F.pluralOf("Berry", 2), "Berries", "the plural table")
eq(F.pluralOf("Potion", 1), "Potion", "one stays singular")
local holder = {}
local args = F.pluralArgs(holder, "Throw away {NUM}\n{STRBUF}?", "_AskQuantityThrowAwayText", 3, "Potion")
eq(args and args[2], "Potions", "the toss names the quantity")
args = F.pluralArgs(holder, "Threw away\n{STRBUF}.", "_ThrewAwayText", "Potion")
eq(args and args[1], "Potions", "the line after it keeps the quantity")
args = F.pluralArgs({}, "Toss out how many\n{STRBUF}?", "_ItemsTossOutHowManyText", "Super Potion")
eq(args and args[1], "Super Potions", "asked before the quantity: plural")
eq(F.pluralArgs({}, "Throw away {NUM}\n{STRBUF}(S)?", "_AskQuantityThrowAwayText", 3, "Potion"), nil,
  "Crystal's line spells its own (S)")
for _, row in ipairs(F.STRINGS) do
  check(literal(row.id), "the field literal is the engine's: " .. row.label)
end

-- 4. With both caches.
local crystalDir, polishedDir = os.getenv("POKEPORT_CRYSTAL_CACHE"), os.getenv("POKEPORT_POLISHED_CACHE")
if crystalDir and polishedDir then
  local crystal = dofile(crystalDir .. "/data/generated/rom_text.lua")
  local polished = dofile(polishedDir .. "/data/generated/rom_text.lua")
  local fits, refused = 0, {}
  for _, pair in ipairs(F.aliases()) do
    check(crystal[pair[1]] ~= nil, "Crystal has " .. pair[1])
    check(polished[pair[2]] ~= nil, "Polished has " .. pair[2])
    check(polished[pair[1]] == nil, "Polished has no " .. pair[1] .. " of its own")
    if F.aliasText(pair, polished, crystal[pair[1]]) then fits = fits + 1 else refused[#refused + 1] = pair[1] end
  end
  print(("aliases: %d fit, %d refused %s"):format(fits, #refused, table.concat(refused, " ")))
  eq(#refused, 0, "every alias fits its slots")
  -- 5. Every shared label: fitted, or kept with a reason; no "(s)".
  local kept = {}
  for label, text in pairs(polished) do
    local c = crystal[label]
    if type(text) == "string" and type(c) == "string" then
      local fitted = F.fit(label, text, c)
      if fitted == nil then
        kept[#kept + 1] = label
        check(F.KEPT[label] ~= nil, "a refused label has its reason in KEPT: " .. label)
      else
        check(not fitted:find("(s)", 1, true) and not fitted:find("{PLURAL}", 1, true),
          "no (s) or {PLURAL} in a fitted line: " .. label)
      end
    end
  end
  table.sort(kept)
  print(("shared labels kept Crystal's: %d %s"):format(#kept, table.concat(kept, " ")))
  for label in pairs(F.KEPT) do
    check(crystal[label] ~= nil and polished[label] ~= nil, "a KEPT label both share: " .. label)
  end
  for _, pair in ipairs(F.aliases()) do
    local text = F.aliasText(pair, polished, crystal[pair[1]])
    check(not text or (not text:find("(s)", 1, true) and not text:find("{PLURAL}", 1, true)),
      "no (s) or {PLURAL} in an alias: " .. pair[1])
  end
  for _, row in ipairs(F.STRINGS) do
    check(F.stringsText(row.label, polished[row.label]) ~= nil, "the field copy of " .. row.label .. " builds")
  end
  for label in pairs(F.PLURALS) do
    check(crystal[label] ~= nil, "Crystal has the plural label " .. label)
  end
else
  print("(set POKEPORT_CRYSTAL_CACHE and POKEPORT_POLISHED_CACHE to check the aliases against the caches)")
end

print(("polished_cart_text_guard_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
