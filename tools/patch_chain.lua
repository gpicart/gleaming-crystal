-- Writes the cart's patch chain: one line per engine symbol the cart has
-- replaced, with the cart's functions that now stand in front of the
-- engine's own, outermost first.
--
--   PATCH_CHAIN_OUT=<file> tools/cart_run.sh tools/patch_chain.lua
--   tools/patch_chain.sh <file>          the same, with the usual ROMs
--
-- It runs as a driver, after the cart has loaded: it walks every engine
-- module in package.loaded (and the tables one level down), and for every
-- function field that a cart file defined it follows the function's
-- upvalues (the one named after the field first, as the cart's wraps name
-- it), through other cart functions, to the engine function at the bottom.  The cart files on that path, outermost first, are the chain:
--
--   src.battle.Battle.dealDamage = Evolutions > HouseDummy > Berries > ...
--
-- A cart function with no engine function under it is a replacement, or
-- a field the cart added ("= Foo (replaces)"); "(?)" marks a chain where a
-- step had no upvalue named after the field and the shortest path to an
-- engine function was taken instead.  Line numbers are left out on purpose, so that an edit that only
-- moves code does not change the file.  The output is sorted, so two runs
-- of the same tree write the same bytes.
--
-- This is the first of phase 38's two nets (docs/dev/phase38-plan.md,
-- PR 1): every refactor PR compares its chain with the golden one.
-- Patches the cart makes later than load (inside a hook, on a map) are not
-- seen here; tools/upstream_diff.py's static count is the cross-check.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local OUT = os.getenv("PATCH_CHAIN_OUT") or "/tmp/patch_chain.txt"

-- "@mods/gleaming_crystal/runtime/battle/Moves.lua" -> "battle/Moves";
-- nil for anything that is not the cart's.
local function cartFile(fn)
  local src = debug.getinfo(fn, "S").source or ""
  local rel = src:match("gleaming_crystal[/\\]runtime[/\\](.-)%.lua$")
    or src:match("gleaming_crystal[/\\](main)%.lua$")
    or src:match("gleaming_crystal[/\\](polished[/\\].-)%.lua$")
  return rel and rel:gsub("\\", "/") or nil
end

-- The debug menu's wraps (cart/debug/, a dev build only): looked through,
-- so the chain is the release's in a dev build too.
local function debugFile(fn)
  local src = debug.getinfo(fn, "S").source or ""
  return src:match("gleaming_crystal[/\\]debug[/\\].-%.lua$") ~= nil
end

local function isEngineName(name)
  return type(name) == "string" and not name:find("gleaming_crystal", 1, true)
    and not name:find("^tests%.") and name ~= "_G"
end

local function upvalueFunctions(fn)
  local out, i = {}, 1
  while true do
    local name, value = debug.getupvalue(fn, i)
    if not name then break end
    if type(value) == "function" then out[#out + 1] = { name = name, fn = value } end
    i = i + 1
  end
  return out
end

local function isEngineFn(fn)
  local src = debug.getinfo(fn, "S").source or ""
  return not cartFile(fn) and src:sub(1, 1) == "@" and src:find("src[/\\]") ~= nil
end

-- Does an upvalue's name say it holds the previous `key`?  The cart's wraps
-- keep it in a local named after the field (`local dealDamage =
-- Battle.dealDamage`), sometimes with a prefix (`origDraw`, `baseNew`).
local PREFIXES = { "", "orig", "original", "base", "old", "prev", "real", "engine", "inner", "wrapped", "super" }
local function namesKey(name, key)
  local n, k = name:lower():gsub("_", ""), key:lower():gsub("_", "")
  for _, p in ipairs(PREFIXES) do
    if n == p .. k then return true end
  end
  return n == "original" or n == "orig"
end

-- Shortest path, through cart functions only, from fn down to a function
-- the engine defined: the fallback when no upvalue is named after the key.
local function shortestPath(fn)
  local seen = { [fn] = true }
  local queue = { { fn = fn, path = {} } }
  local head = 1
  while head <= #queue do
    local item = queue[head]; head = head + 1
    for _, up in ipairs(upvalueFunctions(item.fn)) do
      local v = up.fn
      if not seen[v] then
        seen[v] = true
        if isEngineFn(v) then return item.path, true end
        local file = cartFile(v)
        if file and #item.path < 12 then
          local path = { unpack(item.path) }
          path[#path + 1] = file
          queue[#queue + 1] = { fn = v, path = path }
        end
      end
    end
  end
  return {}, false
end

-- The chain under fn, the function now at `key`: the cart files on it,
-- outermost first; whether it ends on an engine function; and whether a
-- step had to be guessed (no upvalue named after the key).
local function chainOf(fn, key)
  local path, fns, cur, seen = { cartFile(fn) }, { fn }, fn, { [fn] = true }
  while true do
    local nextFn
    for _, up in ipairs(upvalueFunctions(cur)) do
      if namesKey(up.name, key) and not seen[up.fn] then nextFn = up.fn; break end
    end
    if not nextFn then
      local rest, reached = shortestPath(cur)
      for _, f in ipairs(rest) do path[#path + 1] = f end
      return path, reached, true, fns
    end
    seen[nextFn] = true
    if isEngineFn(nextFn) then return path, true, false, fns end
    local file = cartFile(nextFn)
    if not file then return path, true, false, fns end
    path[#path + 1] = file
    fns[#fns + 1] = nextFn
    cur = nextFn
  end
end

-- Collapse runs of the same file (a module's wrapper calling a local
-- helper of its own is one link, not two) and the Patch helper's frames.
local function tidy(path)
  local out = {}
  for _, f in ipairs(path) do
    if f ~= "Patch" and f ~= out[#out] then out[#out + 1] = f end
  end
  return out
end

return function(game)
  L.open("patch_chain")
  L.U.wait(2)
  local cart = L.cart(game)
  L.check(cart and cart.state == "loaded", "the cart loaded")

  local Patch
  for name, v in pairs(package.loaded) do
    if type(name) == "string" and name:match("gleaming_crystal%.runtime%.Patch$") then Patch = v end
  end
  local lines, visited, unrecorded = {}, {}, {}
  local function scan(prefix, t, depth)
    if visited[t] then return end
    visited[t] = true
    local keys = {}
    for k in pairs(t) do if type(k) == "string" then keys[#keys + 1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local v = rawget(t, k)
      -- Through the debug menu's wraps to the function under them.
      while type(v) == "function" and debugFile(v) do
        local under
        for _, up in ipairs(upvalueFunctions(v)) do
          if namesKey(up.name, k) then under = up.fn break end
        end
        v = under
      end
      if type(v) == "function" then
        if cartFile(v) then
          local path, reached, guessed, fns = chainOf(v, k)
          local s = table.concat(tidy(path), " > ")
          if not reached then s = s .. " (replaces)"
          elseif guessed then s = s .. " (?)" end
          lines[#lines + 1] = ("%s.%s = %s"):format(prefix, k, s)
          if Patch then
            -- The links of the chain that no Patch call put there (the
            -- named ones; a guessed tail is not checked).
            local plain = {}
            for _, f in ipairs(fns) do
              if not Patch.installed(f) then plain[#plain + 1] = cartFile(f) end
            end
            if #plain > 0 then
              unrecorded[#unrecorded + 1] = ("%s.%s = %s [plain: %s]"):format(prefix, k, s, table.concat(plain, ", "))
            end
          end
        end
      elseif type(v) == "table" and depth < 1 and k ~= "__index" then
        scan(prefix .. "." .. k, v, depth + 1)
      end
    end
  end

  local names = {}
  for name, v in pairs(package.loaded) do
    if isEngineName(name) and type(v) == "table" then names[#names + 1] = name end
  end
  table.sort(names)
  for _, name in ipairs(names) do scan(name, package.loaded[name], 0) end
  table.sort(lines)

  local f = assert(io.open(OUT, "w"))
  f:write(table.concat(lines, "\n"), "\n")
  f:close()
  L.say("patch chain: %d symbols -> %s", #lines, OUT)
  -- The symbols whose front function is the cart's but that no Patch call
  -- recorded (a plain assignment), and the seams index from the registry.
  if Patch then
    table.sort(unrecorded)
    local u = assert(io.open(OUT .. ".unrecorded", "w"))
    u:write(table.concat(unrecorded, "\n"), #unrecorded > 0 and "\n" or "")
    u:close()
    L.say("patch chain: %d symbols changed outside Patch -> %s.unrecorded", #unrecorded, OUT)
    local index = os.getenv("SEAMS_INDEX_OUT")
    if index and index ~= "" then
      local rows = Patch.bySymbol()
      local out = {
        "# Seams index",
        "",
        "Generated by `tools/patch_chain.sh --index` from the cart's patch registry",
        "(`cart/runtime/Patch.lua`): every engine symbol the cart patches at load, and",
        "the cart modules that patch it, in the order they do (the first one is the",
        "innermost wrapper; the last one runs first).  Patches of objects made while",
        "playing (a battle, a menu) are not listed.  The story of each seam is in",
        "[cart-seams.md](cart-seams.md).",
        "",
        "| Engine symbol | Patched by (in order) | How |",
        "| --- | --- | --- |",
      }
      for _, r in ipairs(rows) do
        out[#out + 1] = ("| `%s` | %s | %s |"):format(r.symbol, table.concat(r.by, ", "), table.concat(r.kinds, ", "))
      end
      local fi = assert(io.open(index, "w"))
      fi:write(table.concat(out, "\n"), "\n")
      fi:close()
      L.say("seams index: %d symbols -> %s", #rows, index)
    end
  end
  L.check(#lines > 100, "the chain has %d symbols", #lines)
  L.pass("the patch chain is written")
end
