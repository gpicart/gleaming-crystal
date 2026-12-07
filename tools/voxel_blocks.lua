-- Dumps one Polished tileset's blocks and their colours as JSON, for
-- tools/voxel_sheet.py --blocks (phase 23).
--   luajit tools/voxel_blocks.lua <cache data/generated> <TILESET_ID> <environment>
local dir, id, env = arg[1], arg[2], arg[3] or "TOWN"
local tilesets = dofile(dir .. "/tilesets.lua")
local palettes = dofile(dir .. "/palettes.lua")
local def = assert(tilesets[id], "no tileset " .. tostring(id))
local slots = palettes.environments[env].DAY
local out = {}
local function list(t) local o = {} for i, v in ipairs(t) do o[i] = tostring(v) end return "[" .. table.concat(o, ",") .. "]" end
local blocks, attrs = {}, {}
for b, block in ipairs(def.blocks) do
  blocks[b] = list(block)
  attrs[b] = list(def.attributes and def.attributes[b] or {})
end
local pals = {}
for slot = 1, 8 do
  local bg = palettes.bg[slots[slot] or slots[1]] or palettes.bg[1]
  local cols = {}
  for c = 1, 4 do cols[c] = list(bg[c]) end
  pals[slot] = "[" .. table.concat(cols, ",") .. "]"
end
io.write('{"blocks":[' .. table.concat(blocks, ",") .. '],"attributes":[' .. table.concat(attrs, ",")
  .. '],"palettes":[' .. table.concat(pals, ",") .. ']}')
