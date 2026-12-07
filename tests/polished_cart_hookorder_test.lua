-- The order of the cart's hook links (phase 34, PR 1; cart/runtime/HookOrder.lua).
--
-- 1. Every mod.hooks:wrap call under cart/runtime passes
--    HookOrder.of(<its chain>, <key>) as its priority, each key is used
--    once, and the table has no key that no call uses.
-- 2. The table is sound: distinct values inside a chain, no 0 on a chain of
--    more than one link.
-- 3. The three pairs the reading found in the wrong order, on the engine's
--    own Hooks: Runs' Solo outside Experience, Forms outside the abilities,
--    and Inver reading the battle type BattleTypes left.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local HookOrder = require("cart.runtime.HookOrder")

local checks = require("tests.polished_harness").new()
local check = checks.check
local function eq(a, b, label)
  check(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ 1. the calls

-- Index of the ')' closing the '(' at `i`, skipping strings and comments.
local function closing(src, i)
  local depth, n = 0, #src
  while i <= n do
    local c = src:sub(i, i)
    if src:sub(i, i + 1) == "--" then
      local eqs = src:match("^%-%-%[(=*)%[", i)
      if eqs then
        local _, e = src:find("]" .. eqs .. "]", i, true)
        i = e + 1
      else
        local e = src:find("\n", i, true)
        i = e and e + 1 or n + 1
      end
    elseif c == '"' or c == "'" then
      local j = i + 1
      while src:sub(j, j) ~= c do
        if src:sub(j, j) == "\\" then j = j + 2 else j = j + 1 end
      end
      i = j + 1
    elseif src:match("^%[=*%[", i) then
      local eqs = src:match("^%[(=*)%[", i)
      local _, e = src:find("]" .. eqs .. "]", i, true)
      i = e + 1
    else
      if c == "(" then depth = depth + 1
      elseif c == ")" then
        depth = depth - 1
        if depth == 0 then return i end
      end
      i = i + 1
    end
  end
  error("unbalanced call")
end

local files = {}
local p = io.popen('find cart/runtime -name "*.lua" | sort')
for line in p:lines() do files[#files + 1] = line end
p:close()
check(#files > 100, "the runtime's files are found (" .. #files .. ")")

local used, calls = {}, 0
for _, path in ipairs(files) do
  local f = assert(io.open(path, "rb"))
  local src = f:read("*a")
  f:close()
  local from = 1
  while true do
    local s, e, chain = src:find('mod%.hooks:wrap%(%s*"([^"]+)"', from)
    if not s then break end
    calls = calls + 1
    local close = closing(src, src:find("(", s, true))
    local call = src:sub(s, close)
    local ofChain, key = call:match('HookOrder%.of%(%s*"([^"]+)"%s*,%s*"([^"]+)"%s*%)%s*%)$')
    local where = ("%s:%d"):format(path, select(2, src:sub(1, s):gsub("\n", "")) + 1)
    if not ofChain then
      check(false, where .. ": " .. chain .. " is wrapped without HookOrder.of as its priority")
    else
      eq(ofChain, chain, where .. ": HookOrder.of names the wrapped chain")
      local id = chain .. " " .. key
      check(HookOrder.CHAINS[chain] and HookOrder.CHAINS[chain][key] ~= nil,
        where .. ": " .. id .. " has a place in HookOrder.lua")
      check(not used[id], where .. ": " .. id .. " is used by one call only")
      used[id] = where
    end
    from = close + 1
  end
end
check(calls >= 50, "the cart's wrap calls are found (" .. calls .. ")")
for chain, links in pairs(HookOrder.CHAINS) do
  for key in pairs(links) do
    check(used[chain .. " " .. key] ~= nil, chain .. " " .. key .. " is in HookOrder.lua but no call uses it")
  end
end

-- ------------------------------------------------------------ 2. the table

local problems = HookOrder.problems()
eq(#problems, 0, "the table is sound" .. (#problems > 0 and (": " .. table.concat(problems, "; ")) or ""))
eq(#HookOrder.problems({ x = { A = 1, B = 1 } }), 1, "two links at one value are a problem")
eq(#HookOrder.problems({ x = { A = 0, B = 1 } }), 1, "0 on a chain of two is a problem")
eq(#HookOrder.problems({ x = { A = 0 } }), 0, "0 alone is not")
check(not pcall(HookOrder.of, "script.command", "Nobody"), "a key without a place throws")
check(not pcall(HookOrder.of, "no.chain", "Inver"), "and so does a chain the table lacks")
eq(table.concat(HookOrder.order("script.command"), " "),
  "CandyJar TextBuffers BattleTypes Forms BugContest Grottoes ScriptLink Scaling WildAi Inver ItemIcon SpeakerTab",
  "script.command's order is the one the cart had at boot on 57bb7c9, with the text box plan's SpeakerTab innermost and WILD SCALING's scripted battles inside ScriptLink")
eq(table.concat(HookOrder.order("trainer.party"), " "),
  "Wanderer Heist Challenger HouseVisitors Shinies Nicknames Identity", "trainer.party's order is the one at boot")

-- ------------------------------------------------------------ 3. the pairs

local Hooks = require("src.mods.Hooks")

-- Runs' Solo and Experience's award, on the engine's chain in both
-- registration orders: Solo hands the award on with the solo alone.
local Experience = require("cart.runtime.battle.Experience")
local Runs = require("cart.runtime.challenge.Runs")
Runs.state.options = { get = function(save, key) return key == "challenge" and save.challenge or nil end }
local function soloAward(first)
  local hooks = Hooks.new()
  local save = { challenge = "solo" }
  local env = { pending = {}, newBase = function() return 50 end, restText = function() return Experience.REST_TEXT end }
  local paid = {}
  local function runs(nextFn, ctx) return Runs.expAward(nextFn, ctx, save) end
  local function exp(_, ctx)
    Experience.award(ctx.battle, ctx, { exp = "old", expShare = "gen6" }, env)
  end
  local links = {
    { runs, HookOrder.of("battle.exp_award", "Runs") },
    { exp, HookOrder.of("battle.exp_award", "Experience") },
  }
  if first == "Experience" then links[1], links[2] = links[2], links[1] end
  for _, l in ipairs(links) do hooks:wrap("battle.exp_award", l[1], l[2]) end
  local A = { name = "A", hp = 10, level = 10 }
  local S = { name = "S", hp = 10, level = 10, gleamingSolo = true }
  local C = { name = "C", hp = 10, level = 10, item = "EXP_SHARE" }
  local b = { party = { A, S, C }, enemy = { species = "PIDGEY", level = 7 }, msgs = {} }
  function b:speciesDef() return { baseExp = 78 } end
  function b:isOutsider() return false end
  function b:emit(e) self.msgs[#self.msgs + 1] = e.text end
  hooks:call("battle.exp_award", function() paid[#paid + 1] = "vanilla" end, {
    battle = b, participants = 1, recipients = { 2 }, loser = b.enemy,
    applyShare = function(mon) paid[#paid + 1] = mon.name .. (env.pending[mon] or "?") end,
  })
  return table.concat(paid, " "), #b.msgs
end
check(Runs.on({ challenge = "solo" }, "solo"), "the test's save is a Solo run")
for _, first in ipairs({ "Runs", "Experience" }) do
  local paid, msgs = soloAward(first)
  eq(paid, "S78", "Solo with EXP SHARE Gen 6 pays the solo alone, whole (" .. first .. " wrapped first)")
  eq(msgs, 0, "and says no line for the rest (" .. first .. " wrapped first)")
end
local rows, parts, holders = Experience.onlyRow({ { index = 1 }, { index = 3, mon = "m", rest = true, share = 0.5 } }, 3)
eq(#rows .. parts .. holders .. tostring(rows[1].participant) .. tostring(rows[1].share), "110truenil",
  "onlyRow: the one mon, as the participant, whole")
eq(#Experience.onlyRow({ { index = 1 } }, 2), 0, "onlyRow: nobody when the solo is not on the rows")

-- Forms and the abilities: a roll the abilities refuse pends no form.
local function formsAfterRefusal(first)
  local hooks = Hooks.new()
  local pended = {}
  local function forms(nextFn, tables, ctx)
    local enc = nextFn(tables, ctx)
    if enc then pended[#pended + 1] = enc.species end
    return enc
  end
  local function abilities(nextFn, tables, ctx)
    local enc = nextFn(tables, ctx)
    if enc and enc.level < 5 then return nil end -- Keen Eye, Intimidate
    return enc
  end
  local links = {
    { forms, HookOrder.of("encounter.roll", "Forms") },
    { abilities, HookOrder.of("encounter.roll", "FieldAbilities") },
  }
  if first == "FieldAbilities" then links[1], links[2] = links[2], links[1] end
  for _, l in ipairs(links) do hooks:wrap("encounter.roll", l[1], l[2]) end
  local enc = hooks:call("encounter.roll", function() return { species = "WOOPER", level = 3 } end, {}, {})
  return enc, #pended
end
for _, first in ipairs({ "Forms", "FieldAbilities" }) do
  local enc, n = formsAfterRefusal(first)
  eq(enc, nil, "the refused roll answers nothing (" .. first .. " wrapped first)")
  eq(n, 0, "and Forms pends no form for it (" .. first .. " wrapped first)")
end

-- Inver's score goes back to 0 at an inverse battle's loadvar, which
-- reaches his link with the engine's NORMAL in it (BattleTypes and
-- ScriptLink are outside).
local BattleTypes = require("cart.runtime.BattleTypes")
local Inver = require("cart.runtime.Inver")
local wrapped = {}
local okApply, errApply = pcall(Inver.apply, {
  hooks = { wrap = function(_, name, fn, prio) wrapped[name] = { fn = fn, prio = prio } end },
  events = { on = function() end },
}, { data = function() return nil end }, nil)
check(okApply, "Inver applies on stubs" .. (okApply and "" or (": " .. tostring(errApply))))
local link = wrapped["script.command"]
check(link ~= nil, "Inver wraps script.command")
if link then
  eq(link.prio, HookOrder.of("script.command", "Inver"), "at its place")
  check(link.prio < HookOrder.of("script.command", "BattleTypes") and link.prio < HookOrder.of("script.command",
    "ScriptLink"),
    "inside BattleTypes and ScriptLink")
  local row = { op = "loadvar", var = BattleTypes.VAR_BATTLETYPE, value = BattleTypes.toEngine(BattleTypes.POLISHED.INVERSE),
    args = { BattleTypes.VAR_BATTLETYPE, 0 } }
  Inver.state.score = 7
  BattleTypes.current = "INVERSE"
  link.fn(function() end, {}, "loadvar", row.args, row)
  eq(Inver.state.score, 0, "an inverse battle's loadvar puts the score back to 0")
  Inver.state.score = 7
  BattleTypes.current = "NORMAL"
  link.fn(function() end, {}, "loadvar", row.args, row)
  eq(Inver.state.score, 7, "another battle's leaves it")
  BattleTypes.current = nil
end

print(("polished cart hook order: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
