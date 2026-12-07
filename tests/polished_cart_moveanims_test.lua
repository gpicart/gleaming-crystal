-- battle/MoveAnims.lua: Polished's moves without a Crystal animation borrow
-- one (gpicart's playtest: Aqua Jet played none).
local MoveAnims = require("cart.runtime.battle.MoveAnims")
local passed, total = 0, 0
local function check(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end

local anims = { moves = { WATERFALL = "k_waterfall", BUBBLEBEAM = "k_bubblebeam", TACKLE = "k_tackle" } }
local added = MoveAnims.apply(anims)
check(anims.moves.AQUA_JET == "k_waterfall", "Aqua Jet borrows Waterfall's")
check(anims.moves.BUBBLE_BEAM == "k_bubblebeam", "a renamed move gets its Crystal animation")
check(anims.moves.TACKLE == "k_tackle", "a move with its own is left alone")
check(added >= 2, "the count")
local own = { moves = { AQUA_JET = "mine", WATERFALL = "k" } }
MoveAnims.apply(own)
check(own.moves.AQUA_JET == "mine", "a move that has one keeps it")
local _, missing = MoveAnims.apply({ moves = {} })
check(#missing == 0 or type(missing[1]) == "string", "missing targets are listed")
check(select(1, MoveAnims.apply(nil)) == 0, "no table: nothing")

-- Against the real caches when there (POKEPORT_CRYSTAL_ANIMS, POKEPORT_POLISHED_CACHE).
local crystal = os.getenv("POKEPORT_CRYSTAL_ANIMS")
local cache = os.getenv("POKEPORT_POLISHED_CACHE")
if crystal and cache then
  local A = dofile(crystal)
  local _, miss = MoveAnims.apply(A)
  check(#miss == 0, "every alias names a Crystal animation (" .. table.concat(miss, ", ") .. ")")
  local M = dofile(cache .. "/data/generated/moves.lua")
  local none = {}
  for id, def in pairs(M.moves or M) do if type(def) == "table" and not A.moves[id] then none[#none + 1] = id end end
  check(#none == 0, "every Polished move has an animation (" .. table.concat(none, ", ") .. ")")
else
  print("(no POKEPORT_CRYSTAL_ANIMS / POKEPORT_POLISHED_CACHE: the real tables are not checked)")
end

print(("polished_cart_moveanims_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
