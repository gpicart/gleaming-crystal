-- The cart's engine check (cart/runtime/EngineCheck.lua, phase 38, PR 6):
-- the pin it holds agrees with tools/upstream.sh and the manifest, and each
-- kind of engine gets the verdict and the sentence it should.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local EngineCheck = require("cart.runtime.EngineCheck")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function read(path)
  local f = io.open(path)
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- One pin in three places.
local upstream = read("tools/upstream.sh") or ""
eq(upstream:match('UPSTREAM_COMMIT="(%x+)"'), EngineCheck.COMMIT, "the commit is tools/upstream.sh's")
local manifest = read("cart/manifest.json") or ""
eq(manifest:match('"game_version"%s*:%s*"([^"]+)"'), EngineCheck.RANGE, "the manifest's game_version is the range")
check(EngineCheck.RANGE:find(EngineCheck.RELEASE, 1, true) ~= nil, "the range starts at the release")
check((read("docs/install.md") or ""):find("v" .. EngineCheck.RELEASE, 1, true) ~= nil,
  "install.md names the release")

-- The verdicts.
local pin = EngineCheck.COMMIT:sub(1, 12)
eq(EngineCheck.verdict("0.4.7"), "ok", "the release")
-- v0.4.8 changed only the launcher, so it is accepted too.
eq(EngineCheck.verdict("0.4.8"), "ok", "the launcher-only release after it")
for _, other in ipairs(EngineCheck.ALSO) do
  eq(EngineCheck.verdict(other.release), "ok", "v" .. other.release .. " is inside the range")
  eq(EngineCheck.verdict("0.0.0-dev+" .. other.commit:sub(1, 12)), "ok",
    "a source run at v" .. other.release)
end
eq(EngineCheck.verdict("0.0.0-dev+" .. pin), "ok", "a source run at the pin")
eq(EngineCheck.verdict("0.0.0-dev+" .. pin:upper()), "ok", "the commit's case does not matter")
eq(EngineCheck.verdict("0.4.9"), "ok", "v0.4.9, checked for 1.0.1")
eq(EngineCheck.verdict("0.4.10"), "ok", "v0.4.10 (semver, not string order)")
-- No upper bound (1.0.1): a newer release loads, with a line that says so.
local v, why = EngineCheck.verdict("0.5.0")
check(v == "untested" and why:find("v0.5.0", 1, true) and why:find("v0.4.7", 1, true),
  "a newer release loads untested, naming both (" .. tostring(why) .. ")")
eq(EngineCheck.run("0.5.0"), why, "run logs it instead of stopping")
v, why = EngineCheck.verdict("0.4.6")
check(v == "wrong" and why:find("v0.4.6", 1, true) and why:find("v0.4.7 or newer", 1, true),
  "an older release is refused, naming both (" .. tostring(why) .. ")")
v, why = EngineCheck.verdict("0.0.0-dev+0123456789ab")
check(v == "untested" and why:find("0123456789ab", 1, true) and why:find(pin, 1, true),
  "a source run at another commit loads untested, naming both (" .. tostring(why) .. ")")
v = EngineCheck.verdict("0.0.0-dev")
eq(v, "unknown", "a source run with no commit is not checked")
eq(EngineCheck.verdict(nil), "unknown", "no version")

-- run: stops on wrong, unless told to try any engine.
local ok, err = pcall(EngineCheck.run, "0.4.6")
check(not ok and tostring(err):find("^Gleaming Crystal needs gen1recomp v0.4.7") ~= nil,
  "run stops with the sentence, no file prefix (" .. tostring(err) .. ")")
ok, err = pcall(EngineCheck.run, "0.4.6", true)
check(ok and type(err) == "string", "GLEAMING_ANY_ENGINE turns it into a warning")
eq(EngineCheck.run("0.4.7"), nil, "the pinned engine says nothing")

-- The engine in .upstream is the pin.
if read(".upstream/src/core/Version.lua") then
  local engine = EngineCheck.engine()
  check(engine ~= nil, "the engine's version is read (" .. tostring(engine) .. ")")
end

print(("polished cart engine check: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
