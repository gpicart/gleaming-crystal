-- Runs the Polished extractor over the ROM the launcher validated, into the
-- cart's cache, unless a complete cache for this ROM and format is there.
-- Returns ok, and whether the cache was written just now; or false and a
-- sentence for the player (cart/main.lua stops the load with it, and the
-- launcher shows it).
--
-- Mechanism: the `required_imports` registry (the launcher copies and checks
-- the ROM) and `mod.cache`.  The extractor is src/polished/ as it is in the
-- repository; it needs `engine_internals` to require the engine's import
-- primitives (RomExtractorGen2, Rom, ImageWriter, LuaWriter, CrystalMovie).
local Log = require((...):match("^(.-)[^%.]+$") .. "Log")

local Import = {}

function Import.ensure(mod, cache)
  local manifest = assert(load(assert(mod:read("polished/manifest.lua"),
    "no polished/manifest.lua in the mod (run cart/build.sh)"), "=manifest"))()
  if cache:isComplete(manifest.romSha1) then
    Log.say("cache present (%s)", cache:markerFor(manifest.romSha1))
    return true
  end

  local started = love.timer.getTime()
  local LuaWriter = require("src.import.LuaWriter")
  local Extractor = require(cache.package .. "Extractor")
  local info = mod.imports:info("polished_rom")
  if not info then
    Log.say("no Polished ROM imported")
    return false, "no Polished Crystal 3.2.3 ROM was given to the mod. Give it in the mod's import panel"
      .. " (docs/install.md)."
  end
  local rom = assert(mod.imports:read("polished_rom", 0, info.size or 2097152))

  local files, bytes = 0, 0
  local function put(path, data)
    cache:write(path, data)
    files, bytes = files + 1, bytes + #data
  end
  local writer = {
    lua = function(path, value) put(path, LuaWriter.encode(value)) end,
    png = function(image, path) put(path, image:encode("png"):getString()) end,
    bin = function(path, data) put(path, data) end,
  }
  local extractor = Extractor.new(rom, manifest, nil, manifest.romSha1, writer)
  local ok, err = pcall(extractor.run, extractor)
  local elapsed = love.timer.getTime() - started
  if not ok then
    Log.say("import FAILED after %.2f s: %s", elapsed, tostring(err))
    return false, "reading the Polished ROM failed: " .. tostring(err)
  end
  if extractor.partial then
    Log.say("import stopped partway after %.2f s", elapsed)
    return false, "reading the Polished ROM stopped partway. Start the game again to retry."
  end
  put(cache.markerPath, cache:markerFor(manifest.romSha1))
  Log.say("imported: %d files, %d bytes, %.2f s", files, bytes, elapsed)
  return true, true
end

return Import
