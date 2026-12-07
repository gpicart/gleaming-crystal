-- Polished's two-level bridges (Route 47, the Yellow Forest; Route 24, the
-- Rugged Road and Cerulean Cave later).
--
-- A bridge is drawn two ways: overhead (the player walks under it) and
-- underfoot (on it).  The map's MAPCALLBACK_TILES picks one by the scene,
-- and a coord_event at each end swaps the blocks and sets the scene.  Both
-- are asm (`changebridgeblock`, macros/code.asm, and `callthisasm`), which
-- the engine's callasm cannot run, so the extractor follows the routine and
-- the cache carries what it does on the callasm row (src/polished/
-- Scripts.lua, Walker:bridge): `bridge = { blocks = {{offset, block}, ...},
-- scene = n or nil }`, the offset counted over wOverworldMapBlocks, which
-- has a three-block border around the map.
--
-- Mechanism: ScriptLink's callasm row calls Bridges.run; the blocks go
-- through World:changeBlock (Script_changeblock's own buffer edit, undone by
-- the next map load as on the cartridge), the scene through the VM's
-- setscene.  No patch.
local Bridges = {}

Bridges.BORDER = 3

-- The blocks a bridge routine writes, as {x, y, block} on a map `width`
-- blocks wide.
function Bridges.cells(width, bridge)
  local out = {}
  local stride = width + 2 * Bridges.BORDER
  for _, row in ipairs(bridge and bridge.blocks or {}) do
    local offset, block = row[1], row[2]
    local y = math.floor(offset / stride) - Bridges.BORDER
    local x = offset % stride - Bridges.BORDER
    out[#out + 1] = { x, y, block }
  end
  return out
end

-- Runs a bridge routine on the world's current map.
function Bridges.run(world, vm, bridge)
  local map = world and world.map
  if not (map and bridge) then return false end
  local width = map.width or (map.def and map.def.width)
  for _, cell in ipairs(Bridges.cells(width, bridge)) do
    world:changeBlock(cell[1], cell[2], cell[3])
  end
  if bridge.scene ~= nil and vm and vm.setSceneFn then vm.setSceneFn(bridge.scene) end
  return true
end

return Bridges
