-- The fruit on a fruit tree in 3D (cart/runtime/compat/VoxelFruit.lua): the
-- cells holding a fruit object answer a low ground, so the card's fruit sits
-- on the crown instead of over the tree class's full height.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelFruit = dofile("cart/runtime/compat/VoxelFruit.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local def = { objects = {
  { x = 11, y = 5, cartFruitTree = 9, cartFruitSprite = "SPRITE_CART_FRUIT_BERRY" },
  { x = 10, y = 39, cartFruitTree = 3, cartFruitSprite = "SPRITE_CART_FRUIT_APRICORN" },
  { x = 4, y = 4, sprite = "SPRITE_YOUNGSTER" },
} }
local map = { def = def }
eq(VoxelFruit.heightAt(map, 11, 5), 10, "a berry's card stands 10 px up: the fruit on the crown's front")
eq(VoxelFruit.heightAt(map, 10, 39), 8, "an apricorn sits on the crown's top, 8 rows up its card")
eq(VoxelFruit.heightAt(map, 4, 4), nil, "other objects keep the mod's ground")
eq(VoxelFruit.heightAt({ def = { objects = {} } }, 1, 1), nil, "a map without fruit trees")

-- the wrap
local calls = 0
local Gen2 = { groundHeightAt = function() calls = calls + 1 return 32 end }
local V = { require = function(name) assert(name == "Gen2") return Gen2 end }
eq(VoxelFruit.install(V), true, "installs")
eq(Gen2.groundHeightAt(map, {}, 11, 5), 10, "the fruit cell answers low")
eq(Gen2.groundHeightAt(map, {}, 4, 4), 32, "any other cell asks the mod")
eq(calls, 1, "only the other cell reached the mod")
VoxelFruit.install(V)
eq(Gen2.groundHeightAt(map, {}, 4, 4), 32, "installing twice wraps once")
eq(calls, 2, "one call per question")


-- on a mountain floor (compat/VoxelLevels.lua): over the floor under the tree
package.loaded["cart.runtime.compat.VoxelLevels"] = {
  forMap = function(m) return m.raised and {} or nil end,
  heightAt = function(_, tx, ty) return "beside", (tx == 22 and ty == 10) and 96 or 0 end,
}
eq(Gen2.groundHeightAt({ def = def, raised = true }, {}, 11, 5), 106, "on a floor 96 up: 96 + 10")
eq(Gen2.groundHeightAt(map, {}, 11, 5), 10, "an unlisted map: 10 as before")

print(("polished_cart_voxel_fruit_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
