-- Cart spike, world probe: run a Gen 2 script cache through upstream's
-- unmodified Gen 2 VM, headless, and count what happens to each command.
--
-- Run from the root of a gen1recomp checkout:
--   CACHE=<cache>/data/generated [OPS=<sizes.lua>] [ONLY=<map ids>] \
--     luajit <this file>
--
-- CACHE is a data/generated directory (Polished's from the mod cache, or
-- Crystal's for the baseline).  OPS, optional, is a Lua file returning
-- { [op] = operand bytes } for the cache's own command set; each op whose
-- operand bytes differ from Crystal's and whose raw `args` the VM reads is
-- reported.  ONLY limits the run to the scripts a list of maps reaches
-- (comma separated map ids from maps.lua); without it every script runs.
-- LINK, optional, is the cart's cart/runtime/ScriptLink.lua: the probe then
-- runs the cart's own link on the hook instead of REWRITE's table, with
-- CRYSTAL_ITEMS (Crystal's data/generated/items.lua) for the key items
-- (phase 2, PR 5).
--
-- Every script key runs on its own, from its first row, with every world
-- hook stubbed (callbacks fire at once, yes/no answers yes, queries answer
-- 0).  The `script.command` hook (the one a mod would wrap) sees each
-- command.  A command counts as:
--   ran       the VM has a case for it and it returned without a Lua error
--   unknown   the VM fell through to its "unimplemented opcode" arm
--   error     the VM raised (the rest of that script is not run)
-- and, among the ones that ran, the probe notes every field the VM read that
-- the row does not have, and which ops read the raw operand bytes.

package.path = "./?.lua;./?/init.lua;" .. package.path
love = require("tests.love_stub")

local cacheDir = assert(os.getenv("CACHE"), "set CACHE to a data/generated directory")
local Runtime = require("src.mods.Runtime")
local Logger = require("src.core.Logger")
Logger.warn = function() end
Logger.error = function() end
Logger.info = function() end
local Vm = require("src.script.gen2.Vm")
local Events = require("src.world.gen2.Events")
local CrystalOps = require("src.script.gen2.Opcodes").forEdition("crystal")

local function load(name)
  local chunk = assert(loadfile(cacheDir .. "/" .. name .. ".lua"))
  return chunk()
end
local scripts = load("scripts")
local text = load("text")
local ok, eventTables = pcall(load, "events")
if not ok then eventTables = {} end

local crystalSize = {}
for _, row in pairs(CrystalOps) do
  if type(row) == "table" and row.name then crystalSize[row.name] = row.size end
end
local ownSize = os.getenv("OPS") and dofile(os.getenv("OPS")) or nil

-- ---- which script keys to run ------------------------------------------------

local function scriptKeys()
  local keys = {}
  local only = os.getenv("ONLY")
  if not only then
    for key, list in pairs(scripts) do
      if type(list) == "table" and list[1] then keys[#keys + 1] = key end
    end
    table.sort(keys)
    return keys
  end
  local maps = load("maps")
  maps = maps.maps or maps
  local seen = {}
  local function add(key)
    if key and not seen[key] and type(scripts[key]) == "table" then
      seen[key] = true
      keys[#keys + 1] = key
      -- follow every branch target, so both arms of each test are covered
      for _, cmd in ipairs(scripts[key]) do
        if type(cmd) == "table" then add(cmd.script) end
      end
    end
  end
  local function walk(t, depth)
    if depth > 4 or type(t) ~= "table" then return end
    for k, v in pairs(t) do
      if (k == "scriptKey" or k == "script") and type(v) == "string" then add(v) end
      walk(v, depth + 1)
    end
  end
  for id in only:gmatch("[^,]+") do
    local map = assert(maps[id], "no map " .. id)
    walk(map, 0)
  end
  return keys
end

-- ---- stubbed world -----------------------------------------------------------

local hookCalls = {}
local function stub(name)
  return function(...)
    hookCalls[name] = (hookCalls[name] or 0) + 1
    local args = { ... }
    for i = 1, select("#", ...) do
      if type(args[i]) == "function" then args[i](true) end
    end
    return 0
  end
end
local hooks = setmetatable({}, {
  __index = function(t, name)
    if name == "commands" or name == "eventTables" or name == "movements" then return nil end
    if name == "specials" then
      local sub = setmetatable({}, { __index = function(s, k)
        local fn = stub("specials." .. k); rawset(s, k, fn); return fn
      end })
      rawset(t, name, sub)
      return sub
    end
    local fn = stub(name)
    rawset(t, name, fn)
    return fn
  end,
})
hooks.eventTables = eventTables
-- the few hooks whose answer the VM indexes
local okConst, constants = pcall(load, "constants")
hooks.specialOrder = okConst and type(constants) == "table" and constants.specialOrder or {}
hooks.givePoke = function(species) hookCalls.givePoke = (hookCalls.givePoke or 0) + 1; return { species = species } end

-- ---- per-row instrumentation -------------------------------------------------

local stats = {
  ran = {}, unknown = {}, err = {}, errText = {}, missing = {}, argsRead = {},
}
local function bump(t, k, n) t[k] = (t[k] or 0) + (n or 1) end

local current -- the op being dispatched
local wrapped = setmetatable({}, { __mode = "k" })
local function wrapRow(row)
  if wrapped[row] or type(row) ~= "table" or not row.op then return end
  wrapped[row] = true
  local args = rawget(row, "args")
  if args then
    -- an empty proxy, so every index read is seen; `#` on it answers 0
    row.args = setmetatable({}, { __index = function(_, i)
      if current then bump(stats.argsRead, current) end
      return args[i]
    end })
  end
  setmetatable(row, { __index = function(_, k)
    if current and k ~= "op" then
      stats.missing[current] = stats.missing[current] or {}
      bump(stats.missing[current], k)
    end
    return nil
  end })
end
for _, list in pairs(scripts) do
  if type(list) == "table" then
    for _, row in ipairs(list) do wrapRow(row) end
  end
end

-- REWRITE=1: what a cart mod's `script.command` link would do with
-- Polished's shorthands -- hand each one to the VM as the commands it stands
-- for, through the same `next` the hook receives.  No VM code copied.
local function seq(...)
  local names = { ... }
  return function(next, ctx, args, cmd)
    for _, name in ipairs(names) do
      if name == "end" then return "end" end
      local jump = next(ctx, name, args, cmd)
      if jump == "end" then return "end" end
    end
  end
end
local function when(test, body)
  return function(next, ctx, args, cmd)
    if test(ctx.vm.scriptVar or 0) then return body(next, ctx, args, cmd) or "end" end
  end
end
local isTrue = function(v) return v ~= 0 end
local isFalse = function(v) return v == 0 end
local OPENED = seq("writetext", "waitbutton", "closetext", "end")
local REWRITES = {
  -- forward jumps: the cache already split the list at the target and named it
  iftruefwd = seq("iftrue"), iffalsefwd = seq("iffalse"),
  ifequalfwd = seq("ifequal"), ifnotequalfwd = seq("ifnotequal"),
  sjumpfwd = seq("sjump"), continue = seq("sjump"),
  -- text with the pointer inline (the cache resolved it to a key)
  writethistext = seq("writetext"), jumpthistext = seq("jumptext"),
  jumpthistextfaceplayer = seq("jumptextfaceplayer"),
  -- macro-like text forms
  showtext = seq("opentext", "writetext", "waitbutton", "closetext"),
  showtextfaceplayer = seq("faceplayer", "opentext", "writetext", "waitbutton", "closetext"),
  jumpopenedtext = OPENED, jumpthisopenedtext = OPENED,
  endtext = seq("closetext", "end"), waitendtext = seq("waitbutton", "closetext", "end"),
  -- fused test-and-text
  iftrue_jumptext = when(isTrue, seq("jumptext")),
  iffalse_jumptext = when(isFalse, seq("jumptext")),
  iftrue_jumptextfaceplayer = when(isTrue, seq("jumptextfaceplayer")),
  iffalse_jumptextfaceplayer = when(isFalse, seq("jumptextfaceplayer")),
  iftrue_jumpopenedtext = when(isTrue, OPENED),
  iffalse_jumpopenedtext = when(isFalse, OPENED),
  iftrue_endtext = when(isTrue, seq("closetext", "end")),
  iffalse_endtext = when(isFalse, seq("closetext", "end")),
  -- one step: a movement list made on the spot (same step bytes as Crystal)
  applyonemovement = function(next, ctx, _args, cmd)
    local key = "probe:one:" .. table.concat(cmd.steps or {}, ",")
    local bytes = {}
    for i, b in ipairs(cmd.steps or {}) do bytes[i] = b end
    if bytes[#bytes] ~= 0x47 then bytes[#bytes + 1] = 0x47 end
    ctx.vm.movements[key] = bytes
    local row = setmetatable({ op = "applymovement", object = cmd.object, movement = key }, {})
    return next(ctx, "applymovement", nil, row)
  end,
}
local rewrite = os.getenv("REWRITE") == "1"
stats.rewritten = {}

local link
if os.getenv("LINK") then
  local ScriptLink = dofile(os.getenv("LINK"))
  local okNames, names = pcall(load, "names")
  local okRom, romText = pcall(load, "rom_text")
  local items = os.getenv("CRYSTAL_ITEMS") and dofile(os.getenv("CRYSTAL_ITEMS")) or nil
  local notes = {}
  link = ScriptLink.new({
    period = function() return "DAY" end,
    world = function() return nil end,
    names = okNames and names or nil,
    romText = okRom and romText or nil,
    items = items,
    note = function(fmt, ...)
      local line = fmt:format(...)
      if not notes[line] then notes[line] = true; print("link: " .. line) end
    end,
  })
  local lists, bytes = ScriptLink.translateMovements(scripts.movements)
  print(("link: %d movement lists translated (%d steps)"):format(lists, bytes))
end

local CAP = 400
local steps = 0
Runtime.wantsHook = function(name) return name == "script.command" end
Runtime.call = function(_name, vanilla, ctx, op, args, cmd)
  steps = steps + 1
  if steps > CAP then error("probe: step cap") end
  local before = current
  current = op
  local unknownBefore = 0
  local vm = ctx and ctx.vm
  if vm and vm.unknownOps then unknownBefore = vm.unknownOps[op] or 0 end
  local fn = vanilla
  if link then
    fn = function(c, o, a, row)
      return link.call(function(c2, o2, a2, r2) return vanilla(c2, o2, a2, r2) end, c, o, a, row)
    end
  elseif rewrite and REWRITES[op] then
    bump(stats.rewritten, op)
    local body = REWRITES[op]
    fn = function(c, _, a, row) return body(vanilla, c, a, row) end
  end
  local okCall, result = pcall(fn, ctx, op, args, cmd)
  current = before
  if not okCall then
    -- a yield inside pcall comes back through here unharmed on LuaJIT; only
    -- real errors land in this arm.  A jump that ran the failing list is
    -- not the one to blame, so only the innermost failure is counted.
    if not tostring(result):find("probe: ", 1, true) then
      bump(stats.err, op)
      stats.errText[op] = stats.errText[op] or tostring(result)
    end
    error(tostring(result):find("probe: ", 1, true) and result or "probe: stop", 0)
  end
  if vm and vm.unknownOps and (vm.unknownOps[op] or 0) > unknownBefore then
    bump(stats.unknown, op)
  else
    bump(stats.ran, op)
  end
  return result
end

-- ---- run ---------------------------------------------------------------------

local keys = scriptKeys()
local stopped, capped = 0, 0
for _, key in ipairs(keys) do
  local vm = Vm.new(scripts, text, Events.new(), hooks)
  vm.unknownOps = vm.unknownOps or {}
  steps = 0
  local okRun, err = pcall(function()
    vm:start(key)
    for _ = 1, 200 do
      if not vm:running() then break end
      vm:update()
      if vm.pending and vm.pending.kind then vm:resume(true) end
    end
  end)
  if not okRun then
    if tostring(err):find("step cap", 1, true) then capped = capped + 1 else stopped = stopped + 1 end
  end
end

-- ---- report ------------------------------------------------------------------

local function total(t) local n = 0 for _, v in pairs(t) do n = n + v end return n end
local function sortedKeys(t, byValue)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out, function(a, b)
    if byValue and t[a] ~= t[b] then return t[a] > t[b] end
    return a < b
  end)
  return out
end

print(("scripts run: %d (stopped on an error: %d, step cap: %d)"):format(#keys, stopped, capped))
print(("commands: ran %d, unknown %d, error %d"):format(total(stats.ran), total(stats.unknown), total(stats.err)))
if link then
  local n, ops = 0, 0
  for _, v in pairs(link.counts) do n, ops = n + v, ops + 1 end
  print(("handled by the cart's link: %d commands, %d ops"):format(n, ops))
end
if rewrite then
  print(("rewritten by the link: %d commands, %d ops"):format(total(stats.rewritten), #sortedKeys(stats.rewritten)))
end
print("unknown ops:")
for _, op in ipairs(sortedKeys(stats.unknown, true)) do print(("  %-28s %d"):format(op, stats.unknown[op])) end
print("ops that raised:")
for _, op in ipairs(sortedKeys(stats.err, true)) do
  print(("  %-28s %d  %s"):format(op, stats.err[op], stats.errText[op]:sub(1, 110)))
end
print("fields the VM read that the row lacks (op: field=reads):")
for _, op in ipairs(sortedKeys(stats.missing)) do
  local parts = {}
  for _, k in ipairs(sortedKeys(stats.missing[op])) do parts[#parts + 1] = k .. "=" .. stats.missing[op][k] end
  print(("  %-28s %s"):format(op, table.concat(parts, " ")))
end
print("ops whose raw operand bytes the VM read:")
local risky = {}
for _, op in ipairs(sortedKeys(stats.argsRead)) do
  local mark = ""
  if ownSize and ownSize[op] and crystalSize[op] and ownSize[op] ~= crystalSize[op] then
    mark = ("  operand bytes %d here, %d in Crystal"):format(ownSize[op], crystalSize[op])
    risky[#risky + 1] = op
  end
  print(("  %-28s ran %d%s"):format(op, stats.ran[op] or 0, mark))
end
if ownSize then
  local n = 0
  for _, op in ipairs(risky) do n = n + (stats.ran[op] or 0) end
  print(("raw-operand ops with other operand sizes: %d ops, %d commands"):format(#risky, n))
end
print("world hooks called:")
local hk = {}
for _, k in ipairs(sortedKeys(hookCalls, true)) do hk[#hk + 1] = k .. "=" .. hookCalls[k] end
print("  " .. table.concat(hk, " "))
