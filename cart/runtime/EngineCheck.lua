-- The engine the cart was written for, checked at the top of cart/main.lua
-- (the audit's A1).
--
-- The cart patches gen1recomp's internals.  A release build reports a bare
-- version ("0.4.7") and the engine's own gate refuses a mod whose manifest
-- `game_version` it does not satisfy; a run from source reports
-- "0.0.0-dev+<commit>" and skips that gate.  The range has no upper bound
-- (1.0.1): a release older than RELEASE stops the load with a sentence that
-- names the engine found and the one the cart needs; a newer release than
-- the ones it was tested on (RELEASE and ALSO) loads, with a log line that
-- says so.  A source run at a commit that is not one of those cannot be
-- placed before or after them, so it loads with the same kind of line.
--
-- GLEAMING_ANY_ENGINE=1 turns the stop into a warning, for trying the cart
-- on another engine (tools/cart_run.sh sets it with CART_UPSTREAM).
--
-- Moving the pin: tools/upstream.sh's UPSTREAM_COMMIT, this file's COMMIT
-- and RELEASE, and the manifest's game_version, in the same PR
-- (tests/polished_cart_engine_check_test.lua checks they agree).
--
-- ALSO lists later releases the cart was checked on: v0.4.8 only adds the
-- launcher's --rom option and recomplauncher.json; v0.4.9 changes none of
-- the engine symbols the cart patches (tools/upstream_diff.sh), and the
-- unit suites and drivers pass on it; v0.4.10 differs from v0.4.9, for
-- Gen 2, only in the wording of one RomText error; v0.4.11 and v0.4.12
-- change none of the patched symbols either (Gen 3, speed, the void fade
-- shared with Gen 1).  v0.4.13 to v0.4.20 change two of them, both
-- harmless to the cart: MapNameSign.draw (Crystal's sign in a TTF font;
-- the cart draws its own banner) and Sound.playCry (Yellow's partner
-- cry; only the pokedex driver wraps it); the rest is Gen 3, Yellow,
-- Switch/iOS, mod threads and fenced draw hooks.  v0.4.21 to v0.4.31
-- are mostly the DS games; they change four symbols (OptionsMenu.new,
-- World.bgEventAt, stepBody and tryLedgeJump, for TAP TO MOVE), and the
-- cart's wrappers still fit; suites and drivers ran on v0.4.31.  The
-- drivers and tools/upstream.sh stay on COMMIT.
local EngineCheck = {}

EngineCheck.RELEASE = "0.4.7"
EngineCheck.RANGE = ">=0.4.7"
EngineCheck.COMMIT = "b4bb2876c2579dc1f659584d251406cc7e8fb2f4"
EngineCheck.ALSO = {
  { release = "0.4.8", commit = "e98a043faab958fc48b8e13294ac8af6263c015c" },
  { release = "0.4.9", commit = "cd7e10b6fe0432a897120dd899f80d2f0225cac3" },
  { release = "0.4.10", commit = "f857204bd27537436f973b6affb2d573d4d7dc3c" },
  { release = "0.4.11", commit = "ec09fe9093d70b550b88447e01f3412d584be0c0" },
  { release = "0.4.12", commit = "da3c4414e27c54733e702f6b453fec96b0e31661" },
  { release = "0.4.13", commit = "200f264b97dbb3e372338fbeeff7e5ea0d8c9421" },
  { release = "0.4.14", commit = "3fd8dd3f202745debeb082b59a31d3f7bd75dbc8" },
  { release = "0.4.15", commit = "9d2873dc7ba0e5faeb017b4cf85712bef0c6c004" },
  { release = "0.4.16", commit = "cbe45b15cb7d66fbed7e5c2c0bfd1bfc7fd9027a" },
  { release = "0.4.17", commit = "bea669c39b62fff0c3f8163c3885200d9225b548" },
  { release = "0.4.18", commit = "ef5998e416fdba9b3c2dd0e881c074df22596ca7" },
  { release = "0.4.19", commit = "a8123881f51123e182965594268b7735914b4c48" },
  { release = "0.4.20", commit = "ed201a9c35ca04aea5cc5cbd255173ede3058e1c" },
  { release = "0.4.21", commit = "771e78ace83c56de49dad7b1cf83ac0a7b48d9b0" },
  { release = "0.4.22", commit = "a41713b657a45e57a777ff7f21f9732e31cae2bd" },
  { release = "0.4.23", commit = "5310ef3e7014e1ab5063e16e46bc919f599f435c" },
  { release = "0.4.24", commit = "1c2f7b1c17af802ce37d51e10f789d7f26ee4c3d" },
  { release = "0.4.25", commit = "4563dd4609bb15ca00f5e48345bd16227d45be8f" },
  { release = "0.4.26", commit = "82a1fdfc39206cb93d0c5e37783bca037eccbe98" },
  { release = "0.4.27", commit = "cc8a29a7a310dac7dc06b1c88b7c8d0d1bf7094d" },
  { release = "0.4.28", commit = "6b66a1789c76f192572cf881987f65a509be4fd1" },
  { release = "0.4.29", commit = "1cdddd7db12e73c421d0fa1813a8f62f531f31ac" },
  { release = "0.4.30", commit = "7fcd438f0986172b22fe671be95a7b7e03b0acf5" },
  { release = "0.4.31", commit = "c6327b282af467b4ea405975cbc51d4e9bf36441" },
}

-- The engine's version string, as its Version module reports it.
function EngineCheck.engine()
  local ok, Version = pcall(require, "src.core.Version")
  if not ok or type(Version) ~= "table" then return nil end
  return tostring(Version.engine)
end

local function testedOn()
  local names = { ("v%s (commit %s)"):format(EngineCheck.RELEASE, EngineCheck.COMMIT:sub(1, 12)) }
  for _, other in ipairs(EngineCheck.ALSO) do
    names[#names + 1] = ("v%s (commit %s)"):format(other.release, other.commit:sub(1, 12))
  end
  return table.concat(names, ", ")
end

local function needs()
  return ("Gleaming Crystal needs gen1recomp v%s or newer (tested on %s)")
    :format(EngineCheck.RELEASE, testedOn())
end

local function sameCommit(full, short)
  return full:sub(1, #short):lower() == short:lower()
end

local function inRange(engine)
  local ok, Semver = pcall(require, "src.mods.Semver")
  if ok and type(Semver) == "table" and Semver.satisfies then
    return Semver.satisfies(engine, EngineCheck.RANGE) == true
  end
  return true
end

local function tested(engine)
  if engine == EngineCheck.RELEASE then return true end
  for _, other in ipairs(EngineCheck.ALSO) do
    if engine == other.release then return true end
  end
  return false
end

-- "ok", "untested", "unknown" or "wrong", and a sentence for the last three.
-- Only "wrong" stops the load.
function EngineCheck.verdict(engine)
  if type(engine) ~= "string" or engine == "" then
    return "unknown", needs() .. "; the engine's version could not be read, so it was not checked."
  end
  if not engine:find("%-dev") then
    if not inRange(engine) then
      return "wrong", needs() .. "; this is gen1recomp v" .. engine .. ". Install v" .. EngineCheck.RELEASE
        .. " or newer (docs/install.md)."
    end
    if tested(engine) then return "ok" end
    return "untested", "Gleaming Crystal was tested on gen1recomp " .. testedOn() .. "; this is v" .. engine
      .. ", newer, so it loads untested."
  end
  local commit = engine:match("%+(%x+)$")
  if not commit or #commit < 7 then
    return "unknown", needs() .. "; this is a run from source with no commit (" .. engine
      .. "), so it was not checked."
  end
  if sameCommit(EngineCheck.COMMIT, commit) then return "ok" end
  for _, other in ipairs(EngineCheck.ALSO) do
    if sameCommit(other.commit, commit) then return "ok" end
  end
  return "untested", "Gleaming Crystal was tested on gen1recomp " .. testedOn()
    .. "; this is gen1recomp from source at commit " .. commit
    .. ", which it was not tested on, so it loads untested."
end

-- Runs the check: stops the load on "wrong" (unless anyEngine), and
-- returns the sentence to log otherwise (nil when the engine is the pin).
function EngineCheck.run(engine, anyEngine)
  local verdict, why = EngineCheck.verdict(engine)
  if verdict == "wrong" and not anyEngine then error(why, 0) end
  return why
end

return EngineCheck
