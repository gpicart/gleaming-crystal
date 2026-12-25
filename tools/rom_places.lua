-- Writes the values of cart/runtime/RomPlaces.lua from Polished Crystal's
-- .sym, the cart's cache of the ROM and the manifest.
--
--   luajit tools/rom_places.lua <sym> <cache> <manifest> [--check]
--
-- <cache> is a cache folder of that version (the one with data/generated).
-- --check writes nothing and fails when a value is off.  Every label has to
-- be a text, a script or a movement of the cache: one that Polished renamed
-- or moved into another script is reported, and nothing is written.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local RomLabels = require("tools.rom_labels")

local Tool = { TABLE = "cart/runtime/RomPlaces.lua" }

-- `values.keys` and `values.flags`: name -> value.  Answers the table's
-- source with its values, and the names that have none.
function Tool.rewrite(source, values)
  local missing = {}
  local function row(value, name, old)
    if value == nil then missing[#missing + 1] = name end
    return value == nil and old or value
  end
  local out = source:gsub('(\n  %["([^"\n]+)"%] = )"([^"\n]*)"', function(head, label, old)
    return head .. ('"%s"'):format(row(values.keys[label], label, old))
  end)
  out = out:gsub("(\n  (ENGINE_[%w_]+) = )(%d+)", function(head, flag, old)
    return head .. tostring(row(values.flags[flag], flag, old))
  end)
  return out, missing
end

-- The labels whose key the cache holds.
function Tool.keys(labels, text, scripts)
  local out = {}
  local movements = scripts.movements or {}
  for label, key in pairs(labels.keyOf) do
    if text[key] or scripts[key] or movements[key] then out[label] = key end
  end
  return out
end

function Tool.flags(order)
  local out = {}
  for i, name in ipairs(order) do out[name] = i - 1 end
  return out
end

function Tool.values(sym, cache, manifest)
  local text = dofile(cache .. "/data/generated/text.lua")
  local scripts = dofile(cache .. "/data/generated/scripts.lua")
  local file = assert(io.open(manifest))
  local constants = require("src.link.Json").decode(file:read("*a")).constants
  file:close()
  return {
    keys = Tool.keys(RomLabels.read(sym, text), text, scripts),
    flags = Tool.flags(constants.engineFlagOrder),
  }
end

local function read(path)
  local file = assert(io.open(path))
  local source = file:read("*a")
  file:close()
  return source
end

local function main(sym, cache, manifest, mode)
  if not manifest then
    io.stderr:write("usage: luajit tools/rom_places.lua <sym> <cache> <manifest> [--check]\n")
    return 2
  end
  local old = read(Tool.TABLE)
  local new, missing = Tool.rewrite(old, Tool.values(sym, cache, manifest))
  for _, name in ipairs(missing) do io.stderr:write("not in this version: ", name, "\n") end
  if #missing > 0 then return 1 end
  if mode == "--check" then
    print(Tool.TABLE .. (new == old and ": up to date" or ": out of date"))
    return new == old and 0 or 1
  end
  local file = assert(io.open(Tool.TABLE, "w"))
  file:write(new)
  file:close()
  print(Tool.TABLE .. (new == old and ": nothing to change" or ": written"))
  return 0
end

if not pcall(debug.getlocal, 4, 1) then os.exit(main(...)) end

return Tool
