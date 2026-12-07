-- The cheaper tree deep in the cart's woods
-- (cart/runtime/compat/VoxelWoodsLod.lua): a tree is far when no cell a
-- person can be on lies within two cells of it; past the map the mod's own
-- rule answers, so nothing there is called deep.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local W = dofile("cart/runtime/compat/VoxelWoodsLod.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A 20x20 cell wood with one path cell at 10,10.
local function open(cx, cy)
  if cx < 0 or cy < 0 or cx >= 20 or cy >= 20 then return nil end
  return cx == 10 and cy == 10
end
-- Trees are 4x4 tiles (2x2 cells).
eq(W.deep(8, 8, 4, 4, open), true, "a tree in the middle of the wood is deep")
eq(W.deep(20, 16, 4, 4, open), false, "a tree beside the path is near")
eq(W.deep(14, 22, 4, 4, open), false, "two cells from the path: near")
eq(W.deep(10, 26, 4, 4, open), true, "three cells from the path: deep")
eq(W.deep(0, 8, 4, 4, open), false, "by the map's edge: the mod's rule, not deep")
eq(W.deep(36, 36, 4, 4, open), false, "by the far edge: not deep")
eq(W.deep(20, 16, 4, 4, open, 0), true, "reach 0: only its own cells")
eq(W.deep(20, 20, 4, 4, open, 0), false, "reach 0: on the path cell")

-- install: the mod's two questions, wrapped.
local Lod = {
  eligible = function(t) return t.border and t.lodTree or false end,
  distant = function(tx) return tx < -4 end,
}
local built = {}
local Buildings = {
  build = function(_, _)
    built.wood = Lod.eligible({ border = true, lodTree = true, id = "gleaming_prop_x" }) and Lod.distant(8, 8, 4, 4)
    built.near = Lod.eligible({ border = true, lodTree = true, id = "gleaming_prop_x" }) and Lod.distant(20, 16, 4, 4)
    built.gmarc = Lod.eligible({ border = true, lodTree = true, id = "kanto_tree" }) and Lod.distant(8, 8, 4, 4)
    built.outside = Lod.eligible({ border = true, lodTree = true, id = "kanto_tree" }) and Lod.distant(-8, 8, 4, 4)
  end,
}
local V = { require = function(name) return name == "Buildings" and Buildings or Lod end }
eq(W.install(V), true, "installs")
eq(W.install(V), true, "installs once")
local map = {
  def = { width = 10, height = 10 },
  isWalkableCell = function(_, cx, cy) return cx == 10 and cy == 10 end,
  isWaterCell = function() return false end,
}
Buildings.build({}, map)
eq(built.wood, true, "a cart wood's deep tree takes the far model")
eq(built.near, false, "a cart wood's tree by the path keeps the full one")
eq(built.gmarc, false, "the mod's own trees keep its rule inside the map")
eq(built.outside, true, "and past the edge")
eq(Lod.eligible({ border = true, lodTree = true, id = "gleaming_prop_x" }) and Lod.distant(8, 8, 4, 4), false,
  "no map being built: the mod's rule")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
