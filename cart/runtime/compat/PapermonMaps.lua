-- The cart beside Papermon's map in 3D (Nexhas28/papermon, the mod
-- `papermon`): Polished's maps with Papermon's own shapes
-- (docs/dev/papermon.md).
--
-- Papermon knows a map by Crystal's tilesets and tile numbers, and the cart
-- has its own.  It exports nothing for this, but it reads every module of its
-- own with mod:read, through one loader.  So the cart answers that read:
--
--   * its Crystal modules, with the lines of papermon/edits.lua changed as
--     they are read;
--   * the cart's own modules (papermon/gleaming*.lua) by their names.
--
-- Its files are never written, and nothing of it ships here but the lines the
-- edits look for.  All or nothing: with a line missing (another version) it
-- stays as it is, with one log line.
local ROOT = (debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. "."
local edits = require(ROOT .. "compat.papermon.edits")
local Patch = require(ROOT .. "Patch")
local PapermonMaps = {}

PapermonMaps.PIPELINE = "papermon:hd"
-- The version it was checked on.
PapermonMaps.TESTED = "1.15.2"
-- The cart's modules, by the name Papermon's loader asks for.
PapermonMaps.FOLDER = "runtime/compat/papermon/"
PapermonMaps.MODULES = { "gleaming", "gleaming_buildings", "gleaming_cliffs", "gleaming_facades",
  "gleaming_lab", "gleaming_ledges", "gleaming_machines", "gleaming_props", "gleaming_ramps",
  "gleaming_roofs", "gleaming_rooms", "gleaming_tall", "gleaming_terraces", "gleaming_things",
  "gleaming_tiles", "gleaming_works" }

local function upvalue(fn, wanted)
  if type(fn) ~= "function" then return nil end
  for i = 1, 200 do
    local name, value = debug.getupvalue(fn, i)
    if not name then return nil end
    if name == wanted then return value end
  end
end

-- Papermon's module loader, from the function that draws its map.
function PapermonMaps.loader(draw)
  return upvalue(upvalue(upvalue(draw, "crystal"), "johto"), "module")
end

-- `source` with every pair of `list` changed, or nil and the number of the
-- pair whose lines are not there exactly once after the one before.
function PapermonMaps.edited(source, list)
  local out, from = {}, 1
  for n, pair in ipairs(list) do
    local first, last = source:find(pair[1], from, true)
    if not first or source:find(pair[1], last + 1, true) then return nil, n end
    out[#out + 1] = source:sub(from, first - 1)
    out[#out + 1] = pair[2]
    from = last + 1
  end
  out[#out + 1] = source:sub(from)
  return table.concat(out)
end

-- What the loader reads, by file name: Papermon's edited modules (read with
-- `theirs`) and the cart's own (read with `ours`).  nil and why when one is
-- missing.
function PapermonMaps.sources(theirs, ours)
  local out = {}
  for name, list in pairs(edits) do
    local file = name .. ".lua"
    local source = theirs(file)
    if not source then return nil, "no " .. file end
    local text, n = PapermonMaps.edited((source:gsub("\r\n", "\n")), list)
    if not text then return nil, ("%s is another version's (edit %d)"):format(file, n) end
    out[file] = text
  end
  for _, name in ipairs(PapermonMaps.MODULES) do
    local file = name .. ".lua"
    local source = ours(PapermonMaps.FOLDER .. file)
    if not source then return nil, "no " .. file .. " in the cart" end
    out[file] = source
  end
  return out
end

-- Forgets what the loader read before the cart answered it: the next frame
-- reads it again.
function PapermonMaps.forget(imports)
  local function release(...)
    for _, object in pairs({ ... }) do
      if object then object:release() end
    end
  end
  for name, part in pairs(imports) do
    if type(part) == "table" and rawget(part, "disposeField") then part.disposeField(release) end
    imports[name] = nil
  end
end

-- Answers Papermon's reads.  true, or nil and why.
function PapermonMaps.attach(draw, mod)
  local loader = PapermonMaps.loader(draw)
  local owner, imports = upvalue(loader, "mod"), upvalue(loader, "imports")
  if type(owner) ~= "table" or type(imports) ~= "table" then return nil, "its loader is not where it was" end
  local read = owner.read
  local sources, why = PapermonMaps.sources(function(file) return read(owner, file) end,
    function(file) return mod:read(file) end)
  if not sources then return nil, why end
  owner.read = function(self, file) return sources[file] or read(self, file) end
  PapermonMaps.forget(imports)
  return true
end

-- Reads Crystal's maps for Papermon's catalogue one a frame, from the title
-- on, instead of all at the first map.  `on` says whether its 3D is on.
function PapermonMaps.warm(game, step, on)
  local update, left = game.update, true
  Patch.wrap(game, "update", function(self, ...)
    if left and on() then
      local ok, more = pcall(step)
      left = ok and more
    end
    return update(self, ...)
  end)
end

function PapermonMaps.apply(mod, Log)
  local tried = false
  mod.events:on("game.ready", function()
    local Pipelines = require("src.render.Pipelines")
    local record = not tried and Pipelines.get(PapermonMaps.PIPELINE)
    if not record then return end
    tried = true
    local ok, done, why = pcall(PapermonMaps.attach, record.drawWorld, mod)
    if ok and done then
      Log.say("papermon: Polished's maps in its 3D")
      local step
      ok, step = pcall(function() return PapermonMaps.loader(record.drawWorld)("gleaming").ahead() end)
      if ok then
        PapermonMaps.warm(mod.game, step, function() return Pipelines.level(PapermonMaps.PIPELINE) > 0 end)
      end
    else
      Log.say("papermon: its 3D map as it is (%s; checked with %s)", tostring(ok and why or done), PapermonMaps.TESTED)
    end
  end)
end

return PapermonMaps
