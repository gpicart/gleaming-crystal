-- Playtest (2026-11-17): in 3D two big green "Snorlax" stood behind
-- Ecruteak's torii.  Polished draws the leaves that hang over the torii's
-- ends with two objects (SPRITE_BIG_SNORLAX in the trees' green,
-- SPRITEMOVEDATA_ARCH_TREE_LEFT / _RIGHT): a 2D trick.  In 3D the trees
-- there are models already, and the mod stood each object up as a card,
-- so the Snorlax picture showed.
--
-- The cart leaves such decoration objects out of the mod's frame (its
-- VoxelScene.render, wrapped at run time: the world's entity list without
-- them for the frame, put back after).  The 2D game still draws them.
local VoxelDecor = {}

-- Polished movements of objects that only decorate the 2D map.
VoxelDecor.HIDDEN = {
  SPRITEMOVEDATA_ARCH_TREE_LEFT = true,
  SPRITEMOVEDATA_ARCH_TREE_RIGHT = true,
}

function VoxelDecor.hidden(e)
  local def = type(e) == "table" and e.def
  return type(def) == "table" and VoxelDecor.HIDDEN[def.polishedMovement] == true
end

-- `entities` without the hidden ones; the same table when none is hidden.
function VoxelDecor.filter(entities)
  if type(entities) ~= "table" then return entities end
  local out
  for i, e in ipairs(entities) do
    if VoxelDecor.hidden(e) then
      if not out then
        out = {}
        for j = 1, i - 1 do out[j] = entities[j] end
      end
    elseif out then
      out[#out + 1] = e
    end
  end
  return out or entities
end

-- Wraps the mod's VoxelScene.render (V: the mod's exported lib).
function VoxelDecor.install(V)
  local ok, Scene = pcall(V.require, "VoxelScene")
  if not (ok and type(Scene) == "table" and type(Scene.render) == "function") then return false end
  if Scene.cartDecorWrapped then return true end
  local original = Scene.render
  Scene.render = function(state, ...)
    local all = type(state) == "table" and state.entities
    local shown = VoxelDecor.filter(all)
    if shown == all then return original(state, ...) end
    state.entities = shown
    local function done(okRender, ...)
      state.entities = all
      if not okRender then error((...), 0) end
      return ...
    end
    return done(pcall(original, state, ...))
  end
  Scene.cartDecorWrapped = true
  return true
end

return VoxelDecor
