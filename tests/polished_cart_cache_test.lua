-- The cart's cache (cart/runtime/Cache.lua): older formats are removed
-- after a good import (phase 38, PR 7; the audit's B8).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

package.loaded["mods.test.polished.CacheFormat"] = { VERSION = 31, MARKER_FORMAT = "v31 " }
local Cache = require("cart.runtime.Cache")
local cache = Cache.new({ path = "mods/test", id = "gleaming_crystal", cache = {} })
eq(cache.dir, "polished-v31/", "the cache's directory")

-- A stand-in filesystem: paths to "directory" or "file".
local tree = {
  ["mod_cache/gleaming_crystal"] = "directory",
  ["mod_cache/gleaming_crystal/polished-v29"] = "directory",
  ["mod_cache/gleaming_crystal/polished-v29/data"] = "directory",
  ["mod_cache/gleaming_crystal/polished-v29/data/a.lua"] = "file",
  ["mod_cache/gleaming_crystal/polished-v30"] = "directory",
  ["mod_cache/gleaming_crystal/polished-v30/rom-cache.complete"] = "file",
  ["mod_cache/gleaming_crystal/polished-v31"] = "directory",
  ["mod_cache/gleaming_crystal/polished-v31/rom-cache.complete"] = "file",
  ["mod_cache/gleaming_crystal/notes"] = "directory",
}
local fs = {
  getInfo = function(path) return tree[path] and { type = tree[path] } or nil end,
  getDirectoryItems = function(path)
    local out = {}
    for p in pairs(tree) do
      local rest = p:sub(#path + 2)
      if p:sub(1, #path + 1) == path .. "/" and not rest:find("/") then out[#out + 1] = rest end
    end
    table.sort(out)
    return out
  end,
  remove = function(path)
    for p in pairs(tree) do
      if p ~= path and p:sub(1, #path + 1) == path .. "/" then return false end  -- not empty
    end
    tree[path] = nil
    return true
  end,
}
eq(cache:removeOlder(fs), 2, "two older formats removed")
check(tree["mod_cache/gleaming_crystal/polished-v29"] == nil
  and tree["mod_cache/gleaming_crystal/polished-v29/data/a.lua"] == nil, "v29 and everything in it")
check(tree["mod_cache/gleaming_crystal/polished-v30"] == nil, "v30")
check(tree["mod_cache/gleaming_crystal/polished-v31/rom-cache.complete"] == "file", "this format stays")
check(tree["mod_cache/gleaming_crystal/notes"] == "directory", "anything else stays")
eq(cache:removeOlder(fs), 0, "nothing more the second time")
eq(cache:removeOlder({}), 0, "no filesystem: nothing")

print(("polished cart cache: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
