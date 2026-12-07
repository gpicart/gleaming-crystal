-- The one way the cart patches gen1recomp's code (the
-- audit's C1, C2 and C7).
--
-- Every engine function the cart wraps or replaces, and every engine table
-- it swaps, goes through this module:
--
--   local draw = Patch.original(PackMenu, "draw")      -- check, then keep it
--   Patch.wrap(PackMenu, "draw", function(self, ...)   -- put the wrapper on
--     ... draw(self, ...) ...
--   end)
--
--   Patch.replace(Battle, "aiRandomFail", function() return false end)
--   Patch.add(Battle, "cartHelper", function(...) end)  -- a field it adds
--   Patch.swap(MartMenu, "MART_TYPES", types)           -- a table
--
-- What it adds over a plain assignment:
--   * The target is checked when the patch is made: a missing function, or
--     a value of another type, stops the load with the symbol's name and
--     the engine's version, instead of a nil that fails much later (or
--     never, behind an `x and x.y` guard).
--   * Each patch of an engine module is recorded (symbol, the cart module
--     that made it, in order): Patch.registry, which tools/patch_chain.lua
--     writes to docs/dev/seams-index.md.
--   * The same patch made twice on an engine module (the same wrapper
--     function, from the same line of the same file) is refused: an
--     `apply` run twice no longer stacks a second wrapper silently.
--
--   * A load that fails partway can undo what it patched: Patch.rollback
--     puts every recorded field back as it was, last patch first.
--
-- Patches of an object (a battle, a menu's instance) are checked the same
-- way but not recorded: there is one per object, made while playing.
local Patch = {}

-- { symbol = "src.battle.gen2.Battle.dealDamage", kind = "wrap", by = "battle/Moves" }
Patch.registry = {}
local applied = {}  -- symbol .. "\0" .. where -> true
local recorded = setmetatable({}, { __mode = "k" })  -- owner -> { name = true }
local installed = setmetatable({}, { __mode = "k" })  -- function -> true
local undo = {}  -- { owner, name, old (the raw field before), key }, in order

-- The engine's own modules, by table, for names in messages and the
-- registry.  Built lazily and refreshed when a table is not found (the
-- engine loads some modules late).
-- A module's own name wins over a name as another module's field
-- (Battle.Mon is src.battle.gen2.Mon), and the walk is sorted, so a table
-- gets the same name in every run.
local names = setmetatable({}, { __mode = "k" })
local isModule = setmetatable({}, { __mode = "k" })
local function refreshNames()
  local mods = {}
  for name, value in pairs(package.loaded) do
    if type(name) == "string" and type(value) == "table" and name:find("^src%.") then
      mods[#mods + 1] = name
    end
  end
  table.sort(mods)
  for _, name in ipairs(mods) do
    local value = package.loaded[name]
    if not isModule[value] then
      names[value], isModule[value] = name, true
    end
  end
  for _, name in ipairs(mods) do
    local keys = {}
    for k, sub in pairs(package.loaded[name]) do
      if type(k) == "string" and type(sub) == "table" and k:match("^%u") then keys[#keys + 1] = k end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local sub = package.loaded[name][k]
      if names[sub] == nil then names[sub] = name .. "." .. k end
    end
  end
end
local function moduleName(owner)
  local name = names[owner]
  if name == nil then
    refreshNames()
    name = names[owner]
    -- An object, not a module: remembered, so that the patches made on
    -- every battle or menu do not walk package.loaded each time.
    if name == nil then names[owner] = false end
  end
  return name or nil
end
Patch.moduleName = moduleName

local function engineVersion()
  local ok, Version = pcall(require, "src.core.Version")
  if not ok or type(Version) ~= "table" then return "unknown" end
  local v = tostring(Version.engine)
  local okC, commit = pcall(function() return Version.commit and Version.commit() end)
  if okC and type(commit) == "string" and commit ~= "" then v = v .. " (" .. commit:sub(1, 10) .. ")" end
  return v
end
Patch.engineVersion = engineVersion

-- The cart file that called into Patch: "battle/Moves".
local function caller()
  for level = 3, 8 do
    local info = debug.getinfo(level, "S")
    if not info then break end
    local src = info.source or ""
    if not src:find("Patch%.lua$") then
      local rel = src:match("runtime[/\\](.-)%.lua$") or src:match("([^/\\]+)%.lua$") or src
      return (rel:gsub("\\", "/")), src, info.linedefined
    end
  end
  return "?", "?", 0
end

local function label(owner, name)
  local m = moduleName(owner)
  return (m or "an engine object") .. "." .. tostring(name)
end

local function fail(owner, name, what)
  error(("the cart cannot patch %s: %s (gen1recomp %s; the cart was written for v0.4.7)")
    :format(label(owner, name), what, engineVersion()), 0)
end

local function callable(v)
  if type(v) == "function" then return true end
  local mt = type(v) == "table" and getmetatable(v)
  return mt and type(mt.__call) == "function" or false
end

local function checkOwner(owner, name)
  if type(owner) ~= "table" then
    error(("the cart cannot patch %s on a %s (gen1recomp %s)")
      :format(tostring(name), type(owner), engineVersion()), 0)
  end
end

local function record(owner, name, kind, fn)
  local m = moduleName(owner)
  if not m then return end
  local by, src = caller()
  local symbol = m .. "." .. name
  local key
  if type(fn) == "function" then
    key = symbol .. "\0" .. tostring(fn and debug.getinfo(fn, "S").linedefined) .. "\0" .. src
    if applied[key] then
      error(("the cart patched %s twice from %s (an apply ran twice?)"):format(symbol, by), 0)
    end
    applied[key] = true
  end
  undo[#undo + 1] = { owner = owner, name = name, old = rawget(owner, name), key = key }
  Patch.registry[#Patch.registry + 1] = { symbol = symbol, kind = kind, by = by }
  if type(fn) == "function" then installed[fn] = true end
  local fields = recorded[owner] or {}
  recorded[owner] = fields
  fields[name] = true
end

-- Whether owner[name] went through Patch (tools/patch_chain.lua lists the
-- engine symbols the cart changed without it).
function Patch.isRecorded(owner, name)
  return recorded[owner] ~= nil and recorded[owner][name] == true
end

-- Whether fn was put on an engine module by Patch.
function Patch.installed(fn)
  return installed[fn] == true
end

-- The engine function at owner[name], checked: the value a wrapper calls.
function Patch.original(owner, name)
  checkOwner(owner, name)
  local v = owner[name]
  if v == nil then fail(owner, name, "it is not there") end
  if not callable(v) then fail(owner, name, "it is a " .. type(v) .. ", not a function") end
  return v
end

-- Puts fn in front of owner[name], which must be a function (the one the
-- caller kept with Patch.original).  Returns fn.
function Patch.wrap(owner, name, fn)
  Patch.original(owner, name)
  if type(fn) ~= "function" then fail(owner, name, "the wrapper is a " .. type(fn)) end
  record(owner, name, "wrap", fn)
  owner[name] = fn
  return fn
end

-- Replaces the function at owner[name], which must be there.  Returns the
-- one it replaced.
function Patch.replace(owner, name, fn)
  local old = Patch.original(owner, name)
  if not callable(fn) then fail(owner, name, "the replacement is a " .. type(fn)) end
  record(owner, name, "replace", fn)
  owner[name] = fn
  return old
end

-- Adds a field the engine does not have (a function or a value).
function Patch.add(owner, name, value)
  checkOwner(owner, name)
  if rawget(owner, name) ~= nil then fail(owner, name, "the engine has it already") end
  record(owner, name, "add", value)
  owner[name] = value
  return value
end

-- Swaps the table at owner[name], which must be a table.  Returns the old one.
function Patch.swap(owner, name, tbl)
  checkOwner(owner, name)
  local old = owner[name]
  if type(old) ~= "table" then
    fail(owner, name, old == nil and "it is not there" or ("it is a " .. type(old) .. ", not a table"))
  end
  record(owner, name, "swap", nil)
  owner[name] = tbl
  return old
end

-- The table an engine function keeps as an upvalue named `upvalue` (the
-- engine's local tables the cart has to reach: Relearn's HM list).  A miss
-- stops the load, as a missing function does.
function Patch.upvalue(fn, upvalue, symbol)
  if type(fn) ~= "function" then
    error(("the cart cannot reach %s's %s: %s is a %s (gen1recomp %s)")
      :format(tostring(symbol), upvalue, tostring(symbol), type(fn), engineVersion()), 0)
  end
  local i = 1
  while true do
    local n, v = debug.getupvalue(fn, i)
    if not n then break end
    if n == upvalue then return v end
    i = i + 1
  end
  error(("the cart cannot reach %s's local %s (gen1recomp %s; the cart was written for v0.4.7)")
    :format(tostring(symbol), upvalue, engineVersion()), 0)
end

-- An engine module the cart cannot work without, at load: returns true
-- and the module, as the `pcall(require, ...)` it replaces did, but a
-- missing or broken module stops the load with its name and the engine's
-- version instead of leaving a feature silently off.
function Patch.require(name)
  local ok, module = pcall(require, name)
  if not ok then
    error(("the cart needs the engine's %s, which did not load (gen1recomp %s; the cart was written for v0.4.7): %s")
      :format(name, engineVersion(), tostring(module)), 0)
  end
  return true, module
end

-- debug.traceback, for cart/main.lua, which runs in the mod sandbox.
Patch.traceback = debug.traceback

-- Undoes every recorded patch, last first, so that a load that stopped
-- partway leaves the engine's modules as it found them (the engine's own
-- rollback undoes registries, events and hooks, not fields).  Data the cart
-- wrote into the engine's tables, and plain assignments made outside
-- Patch, are not undone.  Returns the number of fields put back.
function Patch.rollback()
  local n = #undo
  for i = n, 1, -1 do
    local u = undo[i]
    rawset(u.owner, u.name, u.old)
    if u.key then applied[u.key] = nil end
    if recorded[u.owner] then recorded[u.owner][u.name] = nil end
    undo[i] = nil
  end
  for i = #Patch.registry, 1, -1 do Patch.registry[i] = nil end
  return n
end

-- The registry by symbol, in order: { { symbol = ..., by = { "A", "B" }, kinds = {...} }, ... }.
function Patch.bySymbol()
  local rows, at = {}, {}
  for _, r in ipairs(Patch.registry) do
    local row = at[r.symbol]
    if not row then
      row = { symbol = r.symbol, by = {}, kinds = {} }
      at[r.symbol] = row
      rows[#rows + 1] = row
    end
    row.by[#row.by + 1] = r.by
    row.kinds[#row.kinds + 1] = r.kind
  end
  table.sort(rows, function(a, b) return a.symbol < b.symbol end)
  return rows
end

return Patch
