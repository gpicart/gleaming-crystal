-- The cart's one way to patch the engine (cart/runtime/Patch.lua, phase 38,
-- PR 2): what it checks, what it records, what it refuses; and every
-- symbol of docs/dev/seams-index.md still defined by the pinned engine
-- (.upstream), so that a pin move that drops one fails here, not at load.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Patch = require("cart.runtime.Patch")

local checks = require("tests.polished_harness").new()
local check = checks.check
local function fails(fn, needle, label)
  local ok, err = pcall(fn)
  check(not ok and tostring(err):find(needle, 1, true) ~= nil,
    label .. " (" .. (ok and "no error" or tostring(err)) .. ")")
end

-- A stand-in engine module, as package.loaded holds one.
local Mod = { run = function(x) return "engine " .. x end, count = 3, ROWS = { 1 } }
package.loaded["src.test.FakeModule"] = Mod

-- original: the function, checked.
check(Patch.original(Mod, "run") == Mod.run, "original returns the engine's function")
fails(function() Patch.original(Mod, "missing") end, "src.test.FakeModule.missing: it is not there",
  "a missing function names the module and the field")
fails(function() Patch.original(Mod, "count") end, "it is a number, not a function", "a number is not a function")
fails(function() Patch.original(nil, "run") end, "on a nil", "no owner")
fails(function() Patch.original(Mod, "missing") end, "gen1recomp ", "the engine's version is in the message")

-- wrap: put in front, recorded once.
local run = Patch.original(Mod, "run")
local wrapper = function(x) return "cart " .. run(x) end
Patch.wrap(Mod, "run", wrapper)
check(Mod.run("a") == "cart engine a", "the wrapper runs in front of the engine's function")
check(Patch.isRecorded(Mod, "run"), "the wrap is recorded")
check(Patch.installed(wrapper), "and the wrapper is known")
local last = Patch.registry[#Patch.registry]
check(last.symbol == "src.test.FakeModule.run" and last.kind == "wrap", "the registry names the symbol and the kind")
check(last.by == "polished_cart_patch_test", "and the file that made it (" .. tostring(last.by) .. ")")
fails(function() Patch.wrap(Mod, "run", wrapper) end, "twice", "the same wrapper twice is refused")
fails(function() Patch.wrap(Mod, "nothing", wrapper) end, "it is not there", "a wrap of nothing is refused")
fails(function() Patch.wrap(Mod, "run", "text") end, "the wrapper is a string", "a wrapper must be a function")

-- A second module's wrapper on the same symbol is the next link.
local run2 = Patch.original(Mod, "run")
Patch.wrap(Mod, "run", function(x) return "outer " .. run2(x) end)
check(Mod.run("b") == "outer cart engine b", "two wrappers stack")
local rows = Patch.bySymbol()
local row
for _, r in ipairs(rows) do if r.symbol == "src.test.FakeModule.run" then row = r end end
check(row and #row.by == 2, "bySymbol lists both patches of the symbol in order")

-- replace, add, swap.
local old = Patch.replace(Mod, "run", function() return "new" end)
check(Mod.run() == "new" and type(old) == "function", "replace returns the old function")
fails(function() Patch.replace(Mod, "gone", function() end) end, "it is not there", "replace needs the target")
Patch.add(Mod, "extra", 7)
check(Mod.extra == 7, "add puts a new field")
fails(function() Patch.add(Mod, "count", 1) end, "the engine has it already", "add refuses a field the engine has")
local before = Patch.swap(Mod, "ROWS", { 2 })
check(before[1] == 1 and Mod.ROWS[1] == 2, "swap returns the old table")
fails(function() Patch.swap(Mod, "count", {}) end, "not a table", "swap needs a table there")

-- An object's patch is checked, not recorded.
local obj = { draw = function() return 1 end }
local draw = Patch.original(obj, "draw")
Patch.wrap(obj, "draw", function() return draw() + 1 end)
check(obj.draw() == 2 and not Patch.isRecorded(obj, "draw"), "an object's wrap works and is not recorded")
Patch.wrap(obj, "draw", obj.draw)
check(true, "an object can be patched again (a new battle, a new menu)")

-- upvalue: the engine's local tables.
local HM = { CUT = true }
local function holder() return HM end
check(Patch.upvalue(holder, "HM", "holder") == HM, "upvalue finds the local")
fails(function() Patch.upvalue(holder, "NOPE", "holder") end, "holder's local NOPE", "a missing local is named")

-- rollback: every recorded field back as it was, last patch first.
-- (in a function of its own, to keep the main chunk's complexity down)
local function rollbackChecks()
  local Undo = { f = function() return "engine" end, T = { 1 } }
  package.loaded["src.test.UndoModule"] = Undo
  local engineF, engineT = Undo.f, Undo.T
  local f1 = Patch.original(Undo, "f")
  Patch.wrap(Undo, "f", function() return "a " .. f1() end)
  local f2 = Patch.original(Undo, "f")
  Patch.wrap(Undo, "f", function() return "b " .. f2() end)
  Patch.add(Undo, "extra", 1)
  Patch.swap(Undo, "T", { 2 })
  check(Undo.f() == "b a engine", "two wraps before the rollback")
  local undone = Patch.rollback()
  check(undone >= 4, "the rollback counts what it put back (" .. undone .. ")")
  check(Undo.f == engineF and Undo.T == engineT and Undo.extra == nil, "the module is as the engine left it")
  check(Mod.extra == nil and Mod.ROWS[1] == 1, "and so is the other module")
  check(#Patch.registry == 0 and not Patch.isRecorded(Undo, "f"), "the registry is empty")
  local again = Patch.original(Undo, "f")
  Patch.wrap(Undo, "f", function() return "c " .. again() end)
  check(Undo.f() == "c engine", "a new load can patch the same symbols again")
  Patch.rollback()
end
rollbackChecks()

-- Every symbol of the seams index is defined in the pinned engine.
local index = io.open("docs/dev/seams-index.md")
local missing, seen, allSource = {}, 0, nil
local sources = {}
local function sourceOf(mod)
  if sources[mod] == nil then
    local f = io.open(".upstream/" .. mod:gsub("%.", "/") .. ".lua")
    sources[mod] = f and f:read("*a") or false
    if f then f:close() end
  end
  return sources[mod]
end
if index and io.open(".upstream/src/core/Version.lua") then
  for line in index:lines() do
    local symbol, kinds = line:match("^| `([%w_%.]+)` | [^|]+ | ([%w, ]+) |$")
    if symbol and not kinds:match("^add") then
      seen = seen + 1
      local parts = {}
      for p in symbol:gmatch("[^.]+") do parts[#parts + 1] = p end
      local field, found = parts[#parts], false
      for k = #parts - 1, 1, -1 do
        local src = sourceOf(table.concat(parts, ".", 1, k))
        if src then
          found = src:find("[%.:]" .. field .. "%s*[=(]") ~= nil or src:find("\n%s*" .. field .. "%s*=") ~= nil
            or src:find("[{,]%s*" .. field .. "%s*=") ~= nil
          break
        end
      end
      -- Some modules are split over several files (Battle): any definition
      -- of the field in the engine's sources counts.
      if not found then
        if allSource == nil then
          local pipe = io.popen("cat $(find .upstream/src -name '*.lua')")
          allSource = pipe and pipe:read("*a") or ""
          if pipe then pipe:close() end
        end
        found = allSource:find("[%.:]" .. field .. "%s*[=(]") ~= nil
      end
      if not found then missing[#missing + 1] = symbol end
    end
  end
  index:close()
  check(seen > 200, "the seams index lists the cart's patches (" .. seen .. ")")
  check(#missing == 0, "every patched symbol is in the pinned engine (missing: " .. table.concat(missing, ", ") .. ")")
else
  print("  (no seams index or no .upstream: the engine check is skipped)")
end

print(("polished cart patch: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
