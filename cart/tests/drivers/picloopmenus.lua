-- PIC LOOP outside battles (docs/dev/classic-pic-loop-plan.md, PR 4;
-- battle/PicLoop.lua's View): the summary and the Pokédex, classic pics.
--
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/picloopmenus.lua
--
-- 1. The summary of a Zubat: the engine's "menu" pass on opening, then the
--    loop, still moving past frame 500; a shot mid-pass
--    (picloopmenus-summary.png).
-- 2. The Pokédex entry of a caught Zubat: still at first, then moving, and
--    moving again after a pause; a shot mid-pass (picloopmenus-dex.png).
-- 3. PIC LOOP off: the summary's one pass, the Pokédex still.
-- Stand-ins, all logged: the party (a level 20 Zubat), the dex (Zubat
-- caught).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

-- Runs of moving frames over `frames` frames (one pass can hold several),
-- the first and the last frame seen moving; `frameOf()` says whether the
-- pic shows a frame other than its base one.  Shoots the first frame of the
-- second run to `shotName`.
local function watch(game, frames, frameOf, shotName)
  local runs, last, firstMove, lastMove = 0, false, nil, nil
  for f = 1, frames do
    L.U.wait(1)
    local moving = frameOf() and true or false
    if moving then lastMove = f end
    if moving and not last then
      runs = runs + 1
      firstMove = firstMove or f
      if runs == 2 and shotName then L.U.shot(game, ("%s/%s"):format(L.out, shotName)) end
    end
    last = moving
  end
  return runs, firstMove, lastMove
end

return function(game)
  L.open("picloopmenus")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Options = cartModule(game, "Options")
  local Voxel = cartModule(game, "compat.Voxel")
  if Voxel.state.api then
    local Sprites = Voxel.state.exports.lib.require("BattleSprites")
    Sprites.setting:setValue("native", game)
    L.say("the voxel mod is in: BTL SPRITES set to the classic pics")
  end
  local saved = { party = save.party, loop = Options.get(save, "picLoop"), dex = save.pokedex }
  Options.set(save, "picLoop", true)
  local mon = Mon.new(data, "ZUBAT", 20)
  save.party = { mon }
  L.say("stand-in: a level 20 Zubat in the party")

  -- 1. The summary.
  local function summary()
    local screen = Screens.push(game, "Gen2SummaryMenu", {
      party = save.party, index = 1, onClose = function() game.stack:pop() end,
    })
    return screen
  end
  local screen = summary()
  L.check(screen.picAnim ~= nil, "the summary animates its pic on opening")
  local runs, _, lastMove = watch(game, 900, function() return screen.picAnim and screen.picAnim:frame() end,
    "picloopmenus-summary.png")
  L.check(lastMove and lastMove > 500, "summary: still moving after the menu pass (%d runs, last at frame %s)", runs,
    tostring(lastMove))
  L.check(screen.picAnim ~= nil, "summary: the loop is still there")
  game.stack:pop()
  L.U.wait(10)

  -- 2. The Pokédex entry.
  save.pokedex = { seen = { ZUBAT = true }, caught = { ZUBAT = true } }
  L.say("stand-in: Zubat seen and caught")
  local function dexEntry()
    local dex = Screens.push(game, "Gen2PokedexMenu", { onClose = function() game.stack:pop() end })
    L.check(dex.list ~= nil, "the Pokédex is the cart's")
    local DexList = cartModule(game, "ui.pokedex.DexList")
    for number, m in pairs(dex.list.mons) do
      if m and m.species == "ZUBAT" then
        dex.cursor.offset, dex.cursor.pos = math.floor((number - 1) / 5), (number - 1) % 5
        break
      end
    end
    L.U.wait(4)
    local cur = dex.list.mons[DexList.cursorNumber(dex.cursor)]
    L.check(cur and cur.species == "ZUBAT", "the cursor on Zubat (%s)", cur and cur.species or "none")
    L.U.tap(game, "a")
    L.U.wait(4)
    L.check(dex.page == "info", "A opens its entry")
    return dex
  end
  local dex = dexEntry()
  local dexRuns, first = watch(game, 900, function()
    local slot = dex.picLoop
    return slot and slot.view and slot.view:frame()
  end, "picloopmenus-dex.png")
  L.check(first and first > 20, "dex: still at first (first move at frame %s)", tostring(first))
  L.check(dexRuns >= 2, "dex: it moves and moves again (%d)", dexRuns)
  game.stack:pop()
  L.U.wait(10)

  -- 3. PIC LOOP off.
  Options.set(save, "picLoop", false)
  screen = summary()
  runs, _, lastMove = watch(game, 900, function() return screen.picAnim and screen.picAnim:frame() end)
  L.check(runs > 0 and lastMove < 500 and screen.picAnim == nil, "off: the summary's one pass (last move at frame %s)",
    tostring(lastMove))
  game.stack:pop()
  L.U.wait(10)
  dex = dexEntry()
  dexRuns = watch(game, 600, function()
    local slot = dex.picLoop
    return slot and slot.view and slot.view:frame()
  end)
  L.check(dexRuns == 0, "off: the Pokédex pic stays still (%d)", dexRuns)
  game.stack:pop()

  save.party, save.pokedex = saved.party, saved.dex
  Options.set(save, "picLoop", saved.loop)
  L.pass("pic loop outside battles: the summary loops after its pass, the Pokédex loops, off is Crystal's")
end
