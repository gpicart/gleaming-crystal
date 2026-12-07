-- The garden pen's sign in the running game (docs/dev/garden-pen-plan.md,
-- PR 2; GardenPen.signScene, ui/PenList.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gardensign.lua
--
--   1. Early (two badges, a few seen): the sign by the gate; read, its line
--      and the list: the common ones, the first stage, the rest "???".
--   2. Late (every stage, most seen): the list down to the summit.
--
-- Stand-ins, all logged: the house owned, the badges and the flags, the
-- Pokédex's seen marks.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "gardensign")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("gardensign")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local House = module("runtime.House", "makeMaps")
  local Pen = module("runtime.GardenPen", "periodIndex")
  local DexForms = module("runtime.DexForms", "mark")
  L.check(House and Pen, "the cart's modules are loaded")
  save.gleamingHouse = { owned = true, plots = {} }
  save.pokedex = { seen = {}, caught = {} }
  local function see(list)
    for _, e in ipairs(list) do
      if type(e) == "table" then
        if DexForms then DexForms.mark(save, e[1], e[2], "seen") end
      else
        save.pokedex.seen[e] = true
      end
    end
  end

  local function readSign(tag, pages)
    local shots, rows = 0, nil
    P.input = function(top)
      local id = top and top.screenId
      if id == "GleamingPenList" then
        rows = top.rows
        if shots < pages then
          -- A page down: the cursor on the page's first row, a Pokemon in.
          top.offset = math.min(shots * 4, math.max(0, #top.rows - 4))
          top.row, top.col = top.offset + 1 + (shots == 0 and 0 or 1), 2
          L.U.wait(10)
          shots = shots + 1
          L.U.still(game, ("%s/gardensign-%s-%d.png"):format(L.out, tag, shots))
          return nil
        end
        return "b"
      end
    end
    P.talkAt(game, Pen.SIGN[1], Pen.SIGN[2], "the sign")
    P.settle(game)
    P.input = nil
    return rows
  end

  -- ------------------------------------------------ 1: early
  save.player.badges = { ZEPHYRBADGE = true, HIVEBADGE = true }
  save.player.kantoBadges = {}
  see({ "SPEAROW", "HOOTHOOT", "LEDYBA", "TOGEPI", "PICHU" })
  L.say("stand-in: the house owned, two badges, five seen")
  game.world:warpToMapId(House.YARD, 13, 9, "down")
  P.settle(game)
  L.U.wait(20)
  P.shot(game, "map")
  local okP, Pipelines = pcall(require, "src.render.Pipelines")
  if okP and Pipelines.get and Pipelines.get("voxel") then
    Pipelines.setLevel("voxel", 1)
    game.world:warpToMapId(House.YARD, 12, 12, "up")
    P.settle(game)
    for _ = 1, 3 do game:zoomStep(-1) end
    L.U.wait(240)
    P.shot(game, "map-3d")
    for _ = 1, 3 do game:zoomStep(1) end
    Pipelines.setLevel("voxel", 0)
    game.world:warpToMapId(House.YARD, 13, 9, "down")
    P.settle(game)
  end
  local rows = readSign("early", 1)
  L.check(rows ~= nil, "the list opened")
  if rows then
    L.check(rows[1].mons[1].seen and not rows[1].mons[2].seen, "Spearow seen, Aipom a silhouette")
    L.check(not rows[3].locked and rows[4].locked, "the first stage open, the next locked")
  end

  -- ------------------------------------------------ 2: late
  local johto = { "ZEPHYRBADGE", "HIVEBADGE", "PLAINBADGE", "FOGBADGE", "STORMBADGE", "MINERALBADGE",
    "GLACIERBADGE", "RISINGBADGE" }
  for _, b in ipairs(johto) do save.player.badges[b] = true end
  for i = 1, 8 do save.player.kantoBadges["K" .. i] = true end
  save.hallOfFame = { count = 1, teams = {} }
  save.gleamingRedBeaten = true
  save.gleamingFinale = { won = true }
  for _, list in pairs(Pen.COMMON) do see(list) end
  for _, st in ipairs(Pen.STAGES) do
    for i, e in ipairs(st.list or {}) do if i % 3 ~= 0 then see({ e }) end end
  end
  see({ "CHIKORITA", "TOTODILE" })
  L.say("stand-in: every badge, the Hall of Fame, Red and the summit; most seen")
  rows = readSign("late", 3)
  L.check(rows and not rows[#rows].locked, "the summit open")
  L.pass("the pen's sign and its list")
end
