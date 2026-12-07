-- A variant form in the DexNav and in the Pokedex after a catch.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/dexnavforms.lua
--
-- 1. Ice Path 1F by day: the DexNav's Alolan Vulpix row draws Alolan
--    Vulpix's mini, and its card the Alolan front picture and Ice
--    (screenshots of both).
-- 2. With a plain Vulpix caught, A on the card calls the Alolan one; a
--    Master Ball holds it and the Pokedex opens on its new entry, as
--    Polished's CheckCosmeticCaughtMon does for a form not caught yet.
--
-- Stand-ins, all logged: the party, the Pokedex, the clock, the warp, the
-- Nav Antenna and Booster, the Master Ball.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "dexnavforms")
local Mon = require("src.battle.gen2.Mon")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("dexnavforms")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local DexNavMenu = runtimeModule("runtime.ui.DexNavMenu")
  local Pokedex = runtimeModule("runtime.ui.Pokedex")
  local DexForms = runtimeModule("runtime.DexForms")
  L.check(DexNavMenu and Pokedex and DexForms, "the cart's DexNav, Pokedex and DexForms are loaded")
  local StartMenu = require("src.ui.gen2.StartMenu")

  local lead = Mon.new(data, "QUILAVA", 40)
  lead.moves = { { id = "GROWL", pp = 40, maxPp = 40 } }
  lead.item = nil
  save.party = { lead }
  save.pokedexReceived = true
  save.pokedex = save.pokedex or { seen = {}, caught = {} }
  save.pokedex.caught = save.pokedex.caught or {}
  save.pokedex.seen = save.pokedex.seen or {}
  save.pokedex.caught.VULPIX, save.pokedex.seen.VULPIX = true, true
  DexForms.fill(save)
  DexForms.mark(save, "VULPIX", DexForms.PLAIN, "caught")
  save.inventory = save.inventory or {}
  save.inventory.NAV_ANTENNA, save.inventory.NAV_BOOSTER = 1, 1
  save.inventory.MASTER_BALL = 3
  L.say("stand-in: a level 40 Quilava, the Pokedex with plain Vulpix caught, the Nav Antenna and Booster, Master Balls")

  local world = game.world
  world.clockHour = 12
  world:applyPalettes()
  world:warpToMapId("ICE_PATH_1F", 4, 18, "up")
  P.settle(game)
  L.say("stand-in: the clock at 12:00, the warp into Ice Path 1F")

  local function top() return game.stack:top() end
  local function isMenu(t, mt)
    if mt == StartMenu then return L.isStartMenu(t) end
    return t and getmetatable(t) == mt
  end
  local function openDexNav()
    local menu = L.startMenu(game, 3)
    if not menu then return nil end
    local at = L.startRow(menu, "DexNav")
    if not at then return nil end
    L.startMoveTo(game, menu, at)
    L.U.tap(game, "a")
    L.U.wait(10)
    return isMenu(top(), DexNavMenu) and top() or nil
  end

  -- 1. The row and the card.
  local nav = openDexNav()
  L.check(nav ~= nil, "DEXNAV opens in Ice Path 1F")
  if not nav then return end
  local page = nav:currentPage()
  local row = page and nav:select(page.id, function(r) return r.species == "VULPIX" and r.form == "ALOLAN_FORM" end)
  L.check(row ~= nil, "an Alolan Vulpix row")
  L.U.wait(6)
  local ctx = nav.ctx
  if ctx then
    local alolan = Pokedex.miniPath(ctx, "VULPIX", "ALOLAN_FORM")
    local plain = Pokedex.miniPath(ctx, "VULPIX", nil)
    L.check(alolan and alolan ~= plain, "its mini is Alolan Vulpix's (%s, plain %s)", tostring(alolan), tostring(plain))
    local t1, t2 = Pokedex.types(ctx, "VULPIX", "ALOLAN_FORM")
    L.check(t1 == "ICE", "its type is Ice (%s/%s)", tostring(t1), tostring(t2))
  end
  L.U.still(game, L.out .. "/dexnavforms-area.png")
  L.U.tap(game, "a") L.U.wait(6)
  L.check(isMenu(top(), DexNavMenu) and top().card, "A opens the card")
  L.U.still(game, L.out .. "/dexnavforms-card.png")

  -- 2. The call, the catch, the new entry.
  L.U.tap(game, "a")
  for _ = 1, 600 do
    if P.inBattle(game) then break end
    if world.textbox or world.choicebox then L.U.tap(game, "a") end
    L.U.wait(2)
  end
  local state = P.inBattle(game)
  L.check(state ~= nil, "A calls a battle")
  if not state then return end
  local screen
  L.waitFor("the battle menu", function()
    local t = top()
    if t and t.battle and t.phase == "menu" then screen = t return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  local wild = screen and screen.battle.enemy
  L.check(wild and wild.species == "VULPIX" and DexForms.formOf(wild) ~= DexForms.PLAIN,
    "a wild Alolan Vulpix (%s, form %s)", tostring(wild and wild.species), tostring(wild and DexForms.formOf(wild)))
  if not screen then return end
  screen:useItem("MASTER_BALL")
  local sawEntry = false
  for _ = 1, 3000 do
    local t = top()
    if t and t.newEntry then
      sawEntry = true
      L.U.wait(40)
      L.U.still(game, L.out .. "/dexnavforms-new-entry.png")
      L.check(t.newEntry.species == "VULPIX" and t.newEntry.form ~= DexForms.PLAIN,
        "the entry is the Alolan form (%s)", tostring(t.newEntry.form))
      break
    end
    if not P.inBattle(game) and t ~= screen then break end
    if t == screen and screen.phase == "naming" then L.U.tap(game, "b") else L.U.tap(game, "a") end
    L.U.wait(2)
  end
  L.check(sawEntry, "the Pokedex opens on the new form's entry")
  L.check(DexForms.status(save, "VULPIX", DexForms.formOf(wild)) == "caught", "the form is caught in the record")
  L.pass("a variant form: its DexNav mini, its card, its new Pokedex entry")
end
