-- A tall wall with no roof rows wears one texel of its drawing over its
-- whole top (voxel/big.lua's `lid`; the PokeCom Center office's windows,
-- playtest 2026-12-02), not its top row stretched back.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local VoxelHouses = dofile("cart/runtime/compat/VoxelHouses.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- A 2 x 3 tile wall, no roof rows, 3 tiles deep: the top is y = F = 24.
local function tops(lid)
  local _, cells = VoxelHouses.tower(2, 3, 0, 3, nil, false, true, lid)
  local out, n = {}, 0
  for _, c in ipairs(cells) do
    if c.y == 24 and not c.remove then
      n = n + 1
      out[c.i] = true
    end
  end
  return out, n
end

do
  local seen, n = tops({ 3, 1 })
  local W = 16
  eq(n, 16 * 24, "the whole top is covered")
  local count = 0
  for i in pairs(seen) do count = count + 1 end
  eq(count, 1, "every top cell wears the same texel")
  eq(seen[1 * W + 3], true, "the lid's texel")
end

do
  local seen = tops(nil)
  local count = 0
  for _ in pairs(seen) do count = count + 1 end
  eq(count, 16, "without a lid the top wears the drawing's top row")
end

do
  -- the front still wears the whole drawing
  local _, cells = VoxelHouses.tower(2, 3, 0, 3, nil, false, true, { 0, 0 })
  local front = {}
  for _, c in ipairs(cells) do if c.z == 23 and c.y < 24 then front[c.i] = true end end
  local count = 0
  for _ in pairs(front) do count = count + 1 end
  eq(count, 16 * 24, "the front wears every texel of the drawing")
end

print(("polished_cart_voxel_tower_lid_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
