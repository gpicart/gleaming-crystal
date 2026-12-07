-- The engine the cart was written for, checked at the top of cart/main.lua
-- (the audit's A1).
--
-- The cart patches gen1recomp's internals, so it runs on the one engine it
-- was tested on.  A release build reports a bare version ("0.4.7") and the
-- engine's own gate refuses a mod whose manifest `game_version` it does not
-- satisfy; a run from source reports "0.0.0-dev+<commit>" and skips that
-- gate.  This check covers both: a release outside the range, or a source
-- run at another commit, stops the load with a sentence that names the
-- engine found and the one the cart needs.  A source run with no commit
-- (a source tree without .git) cannot be told apart and only warns.
--
-- GLEAMING_ANY_ENGINE=1 turns the stop into a warning, for trying the cart
-- on another engine (tools/cart_run.sh sets it with CART_UPSTREAM).
--
-- Moving the pin: tools/upstream.sh's UPSTREAM_COMMIT, this file's COMMIT
-- and RELEASE, and the manifest's game_version, in the same PR
-- (tests/polished_cart_engine_check_test.lua checks they agree).
--
-- ALSO lists later releases the cart accepts without being tested on them,
-- each because its diff from RELEASE leaves the game's code alone: v0.4.8
-- only adds the launcher's --rom option and recomplauncher.json (main.lua's
-- launch request, LaunchOptions, RomImporter), none of which the cart
-- touches.  The drivers and tools/upstream.sh stay on COMMIT.
local EngineCheck = {}

EngineCheck.RELEASE = "0.4.7"
EngineCheck.RANGE = ">=0.4.7 <0.4.9"
EngineCheck.COMMIT = "b4bb2876c2579dc1f659584d251406cc7e8fb2f4"
EngineCheck.ALSO = {
  { release = "0.4.8", commit = "e98a043faab958fc48b8e13294ac8af6263c015c" },
}

-- The engine's version string, as its Version module reports it.
function EngineCheck.engine()
  local ok, Version = pcall(require, "src.core.Version")
  if not ok or type(Version) ~= "table" then return nil end
  return tostring(Version.engine)
end

local function needs()
  local also = {}
  for _, other in ipairs(EngineCheck.ALSO) do
    also[#also + 1] = (" or v%s (commit %s)"):format(other.release, other.commit:sub(1, 12))
  end
  return ("Gleaming Crystal needs gen1recomp v%s (commit %s)%s")
    :format(EngineCheck.RELEASE, EngineCheck.COMMIT:sub(1, 12), table.concat(also))
end

local function sameCommit(full, short)
  return full:sub(1, #short):lower() == short:lower()
end

local function inRange(engine)
  local ok, Semver = pcall(require, "src.mods.Semver")
  if ok and type(Semver) == "table" and Semver.satisfies then
    return Semver.satisfies(engine, EngineCheck.RANGE) == true
  end
  if engine == EngineCheck.RELEASE then return true end
  for _, other in ipairs(EngineCheck.ALSO) do
    if engine == other.release then return true end
  end
  return false
end

-- "ok", "unknown" or "wrong", and a sentence for the last two.
function EngineCheck.verdict(engine)
  if type(engine) ~= "string" or engine == "" then
    return "unknown", needs() .. "; the engine's version could not be read, so it was not checked."
  end
  if not engine:find("%-dev") then
    if inRange(engine) then return "ok" end
    return "wrong", needs() .. "; this is gen1recomp v" .. engine .. ". Install v" .. EngineCheck.RELEASE
      .. " (docs/install.md)."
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
  return "wrong", needs() .. "; this is gen1recomp from source at commit " .. commit
    .. ". Check out v" .. EngineCheck.RELEASE .. " (docs/install.md)."
end

-- Runs the check: stops the load on "wrong" (unless anyEngine), and
-- returns the sentence to log otherwise (nil when the engine is the pin).
function EngineCheck.run(engine, anyEngine)
  local verdict, why = EngineCheck.verdict(engine)
  if verdict == "wrong" and not anyEngine then error(why, 0) end
  return why
end

return EngineCheck
