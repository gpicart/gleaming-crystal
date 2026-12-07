-- The Hall of Fame machine's Poké Balls (gpicart's playtest, 2026-11-30):
-- in 3D they never showed (cart/runtime/compat/VoxelHeal.lua).
--
--   tools/voxel_mod.sh            (for the 3D half; without it, 2D only)
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/voxelhof.lua
--
-- The Hall of Fame entered by warp with a party of six (stand-ins, logged);
-- Lance's scene runs on A until HealMachineAnim has every ball down, then
-- shots in 2D and, with the mod, in 3D at each camera angle.  In 3D the
-- mod's HealingMachine.draw must have drawn the six balls on the cart's
-- slots.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Pipelines = require("src.render.Pipelines")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("voxelhof")
  L.U.wait(30)
  local Voxel = cartModule(game, "compat.Voxel")
  local in3d = Voxel.state.api ~= nil
  L.say(in3d and "3D on (Gmarc's mod)" or ("no voxel mod (%s): 2D only"):format(tostring(Voxel.state.reason)))
  Pipelines.setLevel("voxel", 0)
  local save = game.save
  save.party = {}
  for _, s in ipairs({ "FERALIGATR", "PIKACHU", "TOGEKISS", "AMPHAROS", "UMBREON", "HERACROSS" }) do
    save.party[#save.party + 1] = Mon.new(game.data, s, 50)
  end
  game.world:warpToMapId("HALL_OF_FAME", 4, 4, "up")
  L.say("stand-in: a party of six, warped into the Hall of Fame")
  L.U.wait(120)
  local w = game.world

  -- Count the balls his draw puts on the cart's slots.
  local drawn = 0
  local F
  if in3d then
    F = Voxel.state.exports.lib.require("HealingMachine")
    local slots = F.slots
    F.slots = function(map)
      local got = slots(map)
      if got and w.healAnim and w.healAnim.hof == nil and w.map.id == "HALL_OF_FAME" then
        drawn = math.max(drawn, math.min(w.healAnim.lit or 0, #got))
      end
      return got
    end
    F.cartTestSlots = slots
  end

  local down = false
  for i = 1, 4000 do
    local ha = w.healAnim
    if ha and ha.phase == "balls" and ha.lit == ha.balls and ha.timer >= 10 then down = true break end
    if not ha and i % 8 == 0 then L.U.tap(game, "a") else L.U.wait(1) end
  end
  L.check(down, "Lance's scene runs the machine (HEALMACHINE_HALL_OF_FAME)")
  L.check(w.healAnim and w.healAnim.hof == true and w.healAnim.balls == 6, "the Hall of Fame arm, six balls")
  local function hold() if w.healAnim then w.healAnim.timer = 0 end end
  hold(); L.U.wait(2); hold()
  L.U.shot(game, L.out .. "/voxelhof-2d.png")
  if in3d then
    for level = 1, 4 do
      Pipelines.setLevel("voxel", level)
      hold(); L.U.wait(2); hold()
      L.U.shot(game, L.out .. "/voxelhof-3d-" .. level .. ".png")
    end
    L.check(drawn == 6, "3D: the six balls drawn on the machine (%d)", drawn)
    L.check(w.healAnim and w.healAnim.hof == true, "3D: the Hall of Fame flag put back")
    F.slots = F.cartTestSlots
    F.cartTestSlots = nil
  end
  L.waitFor("the machine stops", function() return w.healAnim == nil end, 300)
  L.pass("the Hall of Fame machine's balls in %s", in3d and "2D and 3D" or "2D")
end
