-- PIC LOOP (docs/dev/classic-pic-loop-plan.md, PR 2; battle/PicLoop.lua),
-- in the running game, 2D, classic pics.
--
--   POLISHED_ROM=<rom> CRYSTAL_ROM=<rom> tools/cart_run.sh cart/tests/drivers/picloop.lua
--
-- 1. A wild Zubat: the engine's pass when it cries, then the loop, while
--    the battle sits on its menu.  Every frame the foe's pic shows is
--    logged; the check wants the engine's pass and two more passes of the
--    cart's in 1200 frames (20 s), with the battle menu up all along.
-- 2. A wild armored Mewtwo (a form with its own pic): the form's own
--    frames (the sheet is mewtwo_armored's).
-- 3. PIC LOOP off: the engine's pass only.
-- Shots of the first battle (picloop-zubat-<frame>.png): before the loop,
-- and 6 and 20 frames into its first pass.
--
-- Stand-ins, all logged: the party (a level 50 Typhlosion with Splash
-- only), the wild mons' moves (Splash).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function battleScreen(game, previous)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle and top ~= previous then screen = top return true end
  end, 600)
  return screen
end

-- Ends a wild battle: RUN, pressed until the screen is gone.
local function leave(game, screen)
  for _ = 1, 3000 do
    if game.stack:top() ~= screen then break end
    if screen.phase == "menu" then
      screen.menuIndex = 4
      L.U.tap(game, "a")
    elseif screen.phase == "moves" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
end

-- The frame index the foe's pic shows this frame (0: the base picture).
local function shownFrame(screen, mon)
  local sheet, quad, size = screen:frontAnimFrame(mon)
  if not (sheet and quad) then return 0, nil end
  local _, y = quad:getViewport()
  return math.floor(y / size + 0.5), sheet
end

-- A wild battle with `wild`; watches `frames` frames from the cry on and
-- returns the passes seen (runs of non-base frames), the frames' log and
-- whether the menu was up when the second pass ran.
local function watch(game, wild, frames, shots, label, previous)
  L.check(game.world:startBattle({ wild = wild }), "%s: a wild battle starts", label)
  local screen = battleScreen(game, previous)
  local mon = screen.battle.enemy
  L.waitFor("the cry's pass", function()
    if screen.frontAnim then return true end
    L.U.tap(game, "a")
    return false
  end, 900)
  -- A pass: the engine's runner, then each new runner of the cart's entry.
  local passes, last, log, menuDuringLoop, sheets, moved = 0, nil, {}, false, {}, {}
  for f = 1, frames do
    local frame, sheet = shownFrame(screen, mon)
    if sheet then sheets[tostring(sheet)] = true end
    local entry = screen.cartPicLoop and screen.cartPicLoop.enemy
    local runner = (screen.frontAnim and screen.frontAnim.runner) or (entry and entry.runner)
    if runner and runner ~= last then
      passes = passes + 1
      log[#log + 1] = ("f%d:pass%d"):format(f, passes)
      if passes >= 2 and screen.phase == "menu" then menuDuringLoop = true end
    end
    last = runner or last
    if frame > 0 then moved[frame] = true end
    -- Shots: before the loop, and 6 and 20 frames into its first pass.
    if shots and passes == 2 and not shots.second then shots.second = f end
    if shots and (f == 20 or (shots.second and (f == shots.second + 6 or f == shots.second + 20))) then
      L.U.shot(game, ("%s/picloop-%s-%04d.png"):format(L.out, label, f))
    end
    -- Up to the menu, then leave it there.
    if screen.phase ~= "menu" and not screen.frontAnim and f % 8 == 0 then L.U.tap(game, "a") end
    L.U.wait(1)
  end
  local seen = {}
  for k in pairs(moved) do seen[#seen + 1] = k end
  table.sort(seen)
  L.say("%s: %s; frames seen moving: %s", label, table.concat(log, " "), table.concat(seen, ","))
  local n = 0
  for _ in pairs(sheets) do n = n + 1 end
  return screen, passes, menuDuringLoop, n
end

return function(game)
  L.open("picloop")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Options = cartModule(game, "Options")
  local Forms = cartModule(game, "Forms")
  local saved = { party = save.party, loop = Options.get(save, "picLoop") }
  L.check(Options.get(save, "picLoop") == true, "PIC LOOP is on by default")
  local lead = Mon.new(data, "TYPHLOSION", 50)
  lead.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  lead.item = nil
  save.party = { lead }
  L.say("stand-in: a level 50 Typhlosion with Splash")
  L.check(data.pokemon.ZUBAT and data.pokemon.ZUBAT.anim ~= nil, "Zubat has its anim row")
  world:warpToMapId("ROUTE_30", 8, 40, "left")
  L.U.wait(60)

  local function wildMon(species, level, form)
    local wild = Mon.new(data, species, level, { wild = true })
    if form then Forms.set(wild, form) end
    wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
    wild.item = nil
    return wild
  end

  -- 1. Zubat.
  local frames = 1200
  local shots = {}
  local screen, passes, menuUp = watch(game, wildMon("ZUBAT", 5), frames, shots, "zubat")
  L.check(passes >= 3, "Zubat: the engine's pass and two of the loop's in %d frames (%d passes)", frames, passes)
  L.check(menuUp, "the battle menu was up while it looped")
  L.check(screen.frontAnim == nil, "the loop never holds the engine's frontAnim")
  leave(game, screen)

  -- 2. The armored Mewtwo: the form's own sheet.
  local armored = Forms.def(data, "MEWTWO", "MEWTWO_ARMORED_FORM")
  L.check(armored and rawget(armored, "animRow") ~= nil, "armored Mewtwo has its own frames")
  local screen2, passes2 = watch(game, wildMon("MEWTWO", 50, "MEWTWO_ARMORED_FORM"), 900, nil, "mewtwo", screen)
  local entry = screen2.cartPicLoop and screen2.cartPicLoop.enemy
  local count = entry and entry.data and entry.data.count
  L.check(passes2 >= 2, "armored Mewtwo loops (%d passes)", passes2)
  L.check(count == armored.animRow.count, "on the form's frames (%s of %s)", tostring(count),
    tostring(armored.animRow.count))
  leave(game, screen2)

  -- 3. PIC LOOP off.
  Options.set(save, "picLoop", false)
  local screen3, passes3 = watch(game, wildMon("ZUBAT", 5), frames, nil, "off", screen2)
  L.check(passes3 == 1, "PIC LOOP off: the engine's pass only (%d)", passes3)
  leave(game, screen3)

  save.party = saved.party
  Options.set(save, "picLoop", saved.loop)
  L.pass("pic loop: the foe loops in 2D with the menu up, a form on its own frames, off is one pass")
end
