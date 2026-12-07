-- Phase 8, PR 1: phase 7's debts (docs/dev/phase8-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts8.lua
--
-- 1. The TM/HM pocket: each TM's row shows its move's description from
--    Polished's MoveDescriptions, not "?", and no count (Polished's TMs
--    are not used up); the list ends in "Cancel".
-- 2. The map name sign: a warp to Route 29 slides Polished's banner in
--    (SIGN_ROUTE's frame, "Route 29" centred), it stands at WY 120 and
--    slides out; Cherrygrove City's is SIGN_CITY's; a house in the same
--    landmark shows none; a text box takes the sign down.
-- 3. The Park Ball's icon: the Route 35 gate's officer gives the twenty
--    Park Balls with the icon in the text box (callasm ShowParkBallIcon).
--
-- Stand-ins, all logged: the bag's TMs, the warps, the day (a Tuesday).
-- Screenshots go beside the ROM's (tools/mgba/pyboy_emu.py) for the PR.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts8")
local PackMenu = require("src.ui.gen2.PackMenu")
local Strings = require("src.core.Strings")
local Mon = require("src.battle.gen2.Mon")

local function loaded(pattern)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find(pattern) then return mod end
  end
end

return function(game)
  L.open("debts8")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")

  -- 1. The TM/HM pocket.
  save.inventory = save.inventory or {}
  save.inventory.TM_DIG, save.inventory.TM_DYNAMICPUNCH = 1, 1
  L.say("stand-in: TM Dig and TM DynamicPunch in the bag")
  local pack = PackMenu.new(game, { pocket = "TM_HM" })
  pack:rebuild()
  local described = 0
  for i, row in ipairs(pack.rows) do
    pack.index = i
    local move = pack:moveOf(row.id)
    if move then
      local text = pack:description() or ""
      L.say("  %s (%s): %s", tostring(row.id), move, (text:gsub("\n", " / ")))
      L.check(text ~= "?" and text ~= "" and text == (data.moves[move] or {}).description,
        "%s shows %s's description", tostring(row.id), move)
      described = described + 1
    end
  end
  L.check(described == 2, "both TMs have a description (%d)", described)
  local counted = 0
  for _, row in ipairs(pack.rows) do if row.showCount then counted = counted + 1 end end
  L.check(counted == 0, "no TM row shows a count (%d do)", counted)
  pack.index = 1
  game.stack:push(pack); L.U.wait(20)
  P.shot(game, "tm-pocket")
  game.stack:pop(); L.U.wait(5)
  L.check(Strings("CANCEL") == "Cancel", "the menus' CANCEL reads %q", Strings("CANCEL"))

  -- 2. The map sign.
  local Banner = loaded("runtime%.ui%.MapSignBanner$")
  L.check(Banner and Banner.active, "the cart's banner is on")
  -- The day's weather adds its own line to a route's sign ("Raining"), so
  -- the checks below read the place's name on a dry day whatever the seed.
  local DailyWeather = loaded("runtime%.DailyWeather$")
  local weatherOf = DailyWeather and DailyWeather.of
  if DailyWeather then DailyWeather.of = function() return nil end end
  L.say("stand-in: no weather today (the sign shows the place's name only)")
  local function watch(label, frames)
    local s, standing, seenWys = nil, 0, {}
    for _ = 1, frames do
      L.U.wait(1)
      s = game.world.cartMapSign
      local wy = s and s.wy
      if wy then seenWys[wy] = true end
      if wy == 120 then
        standing = standing + 1
        if standing == 20 then P.shot(game, label) end
      end
    end
    return s, standing, seenWys
  end
  L.say("stand-in: warped to Route 29")
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  local s, standing, wys = watch("sign-route29", 140)
  L.check(s and s.current and s.current.name == "Route 29", "Route 29's sign (%s)",
    tostring(s and s.current and s.current.name))
  L.check(s.current.sign == "SIGN_ROUTE", "with SIGN_ROUTE's frame (%s)", tostring(s.current.sign))
  L.check(wys[142] and wys[134] and wys[126], "it slid in (WY 142, 134, 126)")
  L.check(standing >= 70 and standing <= 80, "it stood at WY 120 for %d frames (the ROM: 77)", standing)
  L.check(wys[128] and wys[136] and (s.timer or 0) == 0, "and slid out")

  L.say("stand-in: warped to Cherrygrove City")
  game.world:warpToMapId("CHERRYGROVE_CITY", 17, 7, "down")
  s = watch("sign-cherrygrove", 60)
  L.check(s and s.current and s.current.name == "Cherrygrove City", "Cherrygrove's sign (%s)",
    tostring(s and s.current and s.current.name))
  L.check(s.current.sign == "SIGN_CITY", "with SIGN_CITY's frame (%s)", tostring(s.current.sign))
  W.settle(game.world)
  L.U.wait(120)

  -- Into the Mart: the same landmark, no sign.
  L.say("stand-in: warped into Cherrygrove's Mart")
  game.world:warpToMapId("CHERRYGROVE_MART", 3, 7, "up")
  L.U.wait(40)
  s = game.world.cartMapSign
  L.check(not (s and s.wy and s.wy < 144), "no sign inside the same landmark")

  -- A text box takes the sign down at once.
  L.say("stand-in: warped to Route 30")
  game.world:warpToMapId("ROUTE_30", 7, 26, "up")
  for _ = 1, 50 do L.U.wait(1) end
  s = game.world.cartMapSign
  L.check(s and s.wy == 120, "Route 30's sign is up (WY %s)", tostring(s and s.wy))
  game.world:showText("A text box.")
  L.U.wait(2)
  L.check((s.timer or 0) == 0 and not s.wy, "a text box takes it down (timer %s)", tostring(s.timer))
  L.U.tap(game, "a"); L.U.wait(20)

  if DailyWeather then DailyWeather.of = weatherOf end
  -- 3. The Park Ball's icon.
  local Engine = require("src.core.gen2.BugContest")
  local lead = Mon.new(data, "TYPHLOSION", 30)
  lead.moves = { { id = "LEER", pp = 30, maxPp = 30 } }
  save.party = { lead }
  game.world.clockDay, game.world.clockHour = Engine.TUESDAY, 10
  L.say("stand-in: Tuesday, 10 in the morning; warped into the Route 35 gate")
  game.world:warpToMapId("ROUTE_35_NATIONAL_PARK_GATE", 15, 6, "up"); P.settle(game)
  -- The icon as the text box draws it (ItemIcon.draw runs once the line is
  -- typed out).
  local ItemIcon = loaded("runtime%.ui%.ItemIcon$")
  local icon, drawn = nil, 0
  local draw = ItemIcon.draw
  ItemIcon.draw = function(ctx, box)
    local armed = box and box.cartItemIcon
    if armed and armed.label == "ParkBallIcon" and (box.done or box.waiting) then
      drawn = drawn + 1
      if not icon then
        icon = armed
        -- The frame this draw belongs to, once LOVE presents it.
        love.graphics.captureScreenshot(function(img)
          local f = io.open(L.out .. "/debts8-park-ball-icon.png", "wb")
          if f then f:write(img:encode("png"):getString()); f:close() end
        end)
      end
    end
    return draw(ctx, box)
  end
  P.input = function(_top)
    local w = game.world
    local text = w.lastText or ""
    if w.choicebox and text:lower():find("nickname", 1, true) then return "b" end
  end
  -- Drawn frames only: at the driver's speed a page can come and go between
  -- two of them, so this talk runs one step per frame.
  game.driverSpeed = 1
  local entry = P.talkAt(game, 14, 1, "the contest officer")
  game.driverSpeed = nil
  L.say("the entry: %s", P.joined(entry):sub(1, 300))
  P.input = nil
  ItemIcon.draw = draw
  L.check(icon ~= nil, "the Park Balls' line draws an icon (%d frames)", drawn)
  L.check(icon.label == "ParkBallIcon", "it is ParkBallIcon (%s)", tostring(icon.label))
  L.pass("phase 7's debts: the TM descriptions, Cancel, the map sign's banner and the Park Ball icon")
end
