-- People the flat game does not draw, left out of the 3D frame too.
--
-- World:drawPeople skips the player while `playerHidden` (a `hide_object`
-- in the player's own movement) or `playerMasked` is set, and every NPC
-- whose own movement hid it (`hiddenByMovement`).  The mod's VoxelScene
-- poses every entry of world.entities and checks neither, so a hidden
-- player stayed on screen.  Goldenrod's Radio Tower door is where it shows:
-- GoldenrodCityPanUpScript (maps/GoldenrodCity.asm) hides the player and
-- walks it seven steps up to pan the camera over the tower before the
-- warp, and in 3D the player was seen walking up past the door.
--
-- The cart wraps VoxelScene.render so it reads a copy of the list without
-- them for that one frame; world.entities itself is put back untouched.
local VoxelHidden = {}

-- Whether the flat game leaves `e` out (World:drawPeople's own tests).
function VoxelHidden.isHidden(world, e)
  if e == world.player then
    return (world.playerHidden or world.playerMasked) and true or false
  end
  return e.hiddenByMovement and true or false
end

-- The entities to draw, or nil when nothing is hidden (the list is used as is).
function VoxelHidden.visible(world)
  local list = type(world) == "table" and world.entities
  if type(list) ~= "table" then return nil end
  local out, dropped = {}, false
  for _, e in ipairs(list) do
    if VoxelHidden.isHidden(world, e) then dropped = true else out[#out + 1] = e end
  end
  return dropped and out or nil
end

function VoxelHidden.install(V)
  local ok, Scene = pcall(V.require, "VoxelScene")
  if not (ok and type(Scene) == "table" and type(Scene.render) == "function") then return false end
  if Scene.cartHiddenWrapped then return true end
  local render = Scene.render
  Scene.render = function(state, ...)
    local visible = VoxelHidden.visible(state)
    if not visible then return render(state, ...) end
    local all = state.entities
    state.entities = visible
    local results = { pcall(render, state, ...) }
    state.entities = all
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2, table.maxn(results))
  end
  Scene.cartHiddenWrapped = true
  return true
end

return VoxelHidden
