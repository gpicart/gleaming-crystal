-- Where the cart's copy of the Polished cache lives, and how to read it.
--
-- The extractor (src/polished/, copied into the mod by cart/build.sh) writes
-- the same files on every run, under a directory named after
-- the cache format version, inside the engine-owned `mod.cache` namespace.
-- `root` is the same directory as a LOVE filesystem path, which is what the
-- engine needs for images (sprite sheets, tilesets) the cache points at.
local Cache = {}
Cache.__index = Cache

function Cache.new(mod)
  local package = mod.path:gsub("[/\\]", ".") .. ".polished."
  local CacheFormat = require(package .. "CacheFormat")
  local self = setmetatable({}, Cache)
  self.mod = mod
  self.package = package
  self.format = CacheFormat
  self.dir = ("polished-v%d/"):format(CacheFormat.VERSION)
  self.root = "mod_cache/" .. mod.id .. "/" .. self.dir
  self.markerPath = "rom-cache.complete"
  self.loaded = {}
  return self
end

function Cache:write(path, bytes)
  local ok, err = self.mod.cache:write(self.dir .. path, bytes)
  if not ok then error("mod.cache:write " .. path .. ": " .. tostring(err), 2) end
end

function Cache:read(path)
  return self.mod.cache:read(self.dir .. path)
end

function Cache:has(path)
  return self.mod.cache:info(self.dir .. path) ~= nil
end

-- The marker text a complete cache for this ROM carries.
function Cache:markerFor(sha1)
  return self.format.MARKER_FORMAT .. (sha1 or "")
end

function Cache:isComplete(sha1)
  local text = self:read(self.markerPath)
  return text ~= nil and text:gsub("%s+$", "") == self:markerFor(sha1)
end

-- A generated data module (`data/generated/<name>.lua`), loaded once.
function Cache:data(name)
  local value = self.loaded[name]
  if value == nil then
    local path = "data/generated/" .. name .. ".lua"
    local text = assert(self:read(path), "no " .. path .. " in the cart's cache")
    value = assert(load(text, "=" .. name))()
    self.loaded[name] = value
  end
  return value
end

-- Removes the caches of older formats (polished-v<N> with N below this
-- one's), after a good import into this one: each format change left the
-- old directory behind, some 20 MB each (the audit's B8).  `fs` is
-- love.filesystem (or a stand-in with getDirectoryItems, getInfo, remove).
-- Returns the number of directories removed.
function Cache:removeOlder(fs)
  fs = fs or (rawget(_G, "love") and love.filesystem)
  if not (fs and fs.getDirectoryItems and fs.remove) then return 0 end
  local base = "mod_cache/" .. self.mod.id
  local function removeTree(path)
    local info = fs.getInfo and fs.getInfo(path)
    if info and info.type == "directory" then
      for _, name in ipairs(fs.getDirectoryItems(path) or {}) do removeTree(path .. "/" .. name) end
    end
    fs.remove(path)
  end
  local removed = 0
  for _, name in ipairs(fs.getDirectoryItems(base) or {}) do
    local v = tonumber(name:match("^polished%-v(%d+)$"))
    if v and v < self.format.VERSION then
      removeTree(base .. "/" .. name)
      removed = removed + 1
    end
  end
  return removed
end

-- A cache path as the engine's renderer opens it.
function Cache:assetPath(path)
  return self.root .. path
end

return Cache
