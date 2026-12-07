-- The garden pen in the running game (docs/dev/garden-pen-plan.md, PR 1;
-- cart/runtime/GardenPen.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/gardenpen.lua
--
--   1. The house owned: the yard's pen, fenced with its gate on the west
--      side; the first look brings one visitor, three parts of the day
--      later three stand in the pen, each on its home cell, as the
--      species' own icon; the AGENDA's "Wild Pokémon: 3 in your garden".
--   2. A rare one of Red's stage (Alolan Vulpix, shiny): its icon in the
--      form's shiny colours; A on it: the line, a wild battle with the form,
--      three perfect DVs, the shininess and the hidden ability; knocked out,
--      it leaves the pen.
--   3. A common one fought and knocked out leaves too; the AGENDA counts one.
--   4. The honey: spread on the tree, used up by the next arrival.
--   5. EXTRAS Off: no pen visitors.
--
-- Stand-ins, all logged: the house owned, the party, the warps, the pen's
-- clock moved back, one visitor set to Alolan Vulpix, the visitors kept
-- still while they are talked to.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "gardenpen")
local Mon = require("src.battle.gen2.Mon")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

return function(game)
  L.open("gardenpen")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local House = module("runtime.House", "makeMaps")
  local Pen = module("runtime.GardenPen", "periodIndex")
  local Honey = module("runtime.HoneyTree", "spread")
  local Options = module("runtime.Options", "extrasOn")
  local Items = module("runtime.Items", "engineId")
  L.check(House and Pen and Honey and Options and Items, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true

  save.gleamingHouse = { owned = true, plots = {} }
  local strong = {
    { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
    { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
  }
  save.party = {}
  for i, t in ipairs(strong) do
    local m = Mon.new(data, t[1], 70)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
    save.party[i] = m
  end
  L.say("stand-in: the house owned, a party at L70")

  local function enterYard(x, y, face)
    game.world:warpToMapId(House.YARD, x or 13, y or 9, face or "right")
    P.settle(game)
  end
  local function penNpcs()
    local out = {}
    for _, npc in ipairs(game.world.npcs or {}) do
      if npc.def and npc.def.cartDaily == Pen.TAG and not npc.hidden then out[#out + 1] = npc end
    end
    return out
  end
  local function hold()
    for _, npc in ipairs(penNpcs()) do
      npc.radiusX, npc.radiusY = 0, 0
      npc.homeX, npc.homeY = npc.cellX, npc.cellY
    end
  end

  -- ------------------------------------------------ 1: the pen and its visitors
  enterYard()
  L.check(game.world.map.id == House.YARD, "in the yard (%s)", tostring(game.world.map.id))
  local map = game.world.map
  local gx, gy = Pen.GATE[1], Pen.GATE[2]
  L.check(map:isWalkableCell(gx, gy), "the gate (%d,%d) is open", gx, gy)
  L.check(not map:isWalkableCell(gx, gy - 1) and not map:isWalkableCell(gx, gy + 1), "the west fence round it")
  L.check(not map:isWalkableCell(17, 11), "the south fence")
  local pen = Pen.record(save)
  L.check(#pen.visitors == 1, "the first look: one visitor (%d)", #pen.visitors)
  local okC, BugContest = pcall(require, "src.core.gen2.BugContest")
  local now = BugContest.now()
  local index = Pen.periodIndex(now.day, now.hour)
  pen.last = (index - 2) % (Pen.DAY_WRAP * 3)
  L.say("stand-in: the pen's clock moved back two parts of the day")
  enterYard()
  L.check(#pen.visitors == 3, "three visitors (%d)", #pen.visitors)
  local npcs = penNpcs()
  L.check(#npcs == 3, "three icons in the pen (%d)", #npcs)
  for _, v in ipairs(pen.visitors) do
    L.say("visitor %d: %s%s L%d%s", v.cell, v.species, v.form and (" " .. v.form) or "", v.level,
      v.shiny and " shiny" or "")
  end
  for _, npc in ipairs(npcs) do
    local x, y = npc.cellX, npc.cellY
    L.check(x >= Pen.INSIDE.x1 and x <= Pen.INSIDE.x2 and y >= Pen.INSIDE.y1 and y <= Pen.INSIDE.y2,
      "an icon inside the pen at (%d,%d)", x, y)
  end
  L.check(L.agendaText(Pen.agendaRow(save)) == "Wild Pokémon: 3 in your garden", "the AGENDA (%s)",
    L.agendaText(Pen.agendaRow(save)))
  enterYard(13, 9, "right")
  L.U.wait(30)
  P.shot(game, "pen")
  -- In 3D when Gmarc's mod is installed (tools/voxel_mod.sh).
  local okP, Pipelines = pcall(require, "src.render.Pipelines")
  if okP and Pipelines.get and Pipelines.get("voxel") then
    Pipelines.setLevel("voxel", 1)
    enterYard(13, 13, "up")
    L.U.wait(20)
    for _ = 1, 3 do game:zoomStep(-1) end
    L.U.wait(240)
    P.shot(game, "pen-3d")
    for _ = 1, 3 do game:zoomStep(1) end
    Pipelines.setLevel("voxel", 0)
    L.say("the pen in 3D: gardenpen-pen-3d.png")
  else
    L.say("no voxel mod: the 3D shot skipped")
  end

  -- ------------------------------------------------ 2: a rare one of Red's stage
  local v2 = Pen.visitorAt(save, 2)
  v2.species, v2.form, v2.shiny, v2.hidden, v2.rare, v2.level = "VULPIX", "ALOLAN_FORM", true, true, true, 30
  L.say("stand-in: visitor 2 is a shiny Alolan Vulpix of Red's stage, L30")
  enterYard(13, 9, "right")
  local vulpix
  for _, npc in ipairs(penNpcs()) do
    if npc.def and npc.def.cartMon and npc.def.cartMon.species == "VULPIX" then vulpix = npc end
  end
  L.check(vulpix ~= nil, "the Vulpix stands in the pen")
  L.check(vulpix and vulpix.def.cartMon.form == "ALOLAN_FORM" and vulpix.def.cartMon.shiny,
    "its icon: the form's, in shiny colours")
  P.shot(game, "vulpix")
  hold()
  local enemy
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.wild and b.enemy and b.enemy.species == "VULPIX" then enemy = b.enemy end
    return b
  end
  local pages = P.talkAt(game, vulpix.cellX, vulpix.cellY, "the Vulpix")
  P.settle(game)
  Battle.new = newBattle
  local text = P.joined(pages)
  L.check(text:find("wants to battle", 1, true), "the line (%s)", text:sub(1, 80))
  L.check(enemy ~= nil, "a wild battle with the Vulpix")
  if enemy then
    local dvs = enemy.dvs or {}
    local perfect = 0
    for _, k in ipairs({ "hp", "attack", "defense", "speed", "specialAttack", "specialDefense" }) do
      if dvs[k] == 15 then perfect = perfect + 1 end
    end
    L.check(perfect >= Pen.LEVELS[1].perfect, "at least %d perfect DVs (%d)", Pen.LEVELS[1].perfect, perfect)
    L.check(enemy.form == "ALOLAN_FORM" or dvs.form == "ALOLAN_FORM", "the Alolan form (%s)",
      tostring(enemy.form or dvs.form))
    L.check(dvs.shiny == true, "shiny, as its icon")
    L.check(dvs.abilitySlot == 3, "the hidden ability (slot %s)", tostring(dvs.abilitySlot))
    L.check(enemy.level >= 30, "its level (L%d)", enemy.level)
  end
  L.check(Pen.visitorAt(save, 2) == nil, "knocked out: it left the pen")
  L.check(#pen.visitors == 2, "two left")

  -- ------------------------------------------------ 3: a common one
  -- A Munchlax (a species past Crystal's 251: gpicart 2026-12-04, the pen's
  -- Munchlax fought as a Happiny).
  local v1 = Pen.visitorAt(save, 1)
  v1.species, v1.form, v1.shiny, v1.hidden, v1.rare = "MUNCHLAX", nil, false, nil, true
  L.say("stand-in: visitor 1 is a Munchlax")
  enterYard(13, 9, "right")
  hold()
  local first
  for _, npc in ipairs(penNpcs()) do
    if npc.def.scriptKey == Pen.SCRIPT .. "1" then first = npc end
  end
  L.check(first ~= nil, "visitor 1 stands in the pen")
  L.check(first and first.def.cartMon and first.def.cartMon.species == "MUNCHLAX", "its icon: the Munchlax")
  local fought
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.wild and b.enemy then fought = b.enemy.species end
    return b
  end
  if first then
    P.talkAt(game, first.cellX, first.cellY, "visitor 1")
    P.settle(game)
  end
  Battle.new = newBattle
  L.check(fought == "MUNCHLAX", "the battle is with the Munchlax (%s)", tostring(fought))
  L.check(Pen.visitorAt(save, 1) == nil, "visitor 1 (%s) fought and gone", tostring(v1 and v1.species))
  L.check(L.agendaText(Pen.agendaRow(save)) == "Wild Pokémon: 1 in your garden", "the AGENDA (%s)",
    L.agendaText(Pen.agendaRow(save)))

  -- ------------------------------------------------ 4: the honey
  -- garden-honey-plan.md: three arrivals, and a group honey's rare ones.
  Pen.spreadHoney(save, "sweet")
  L.check(Honey.status(save) == "honey", "the honey on the tree")
  pen.last = (index - 1) % (Pen.DAY_WRAP * 3)
  L.say("stand-in: the pen's clock moved back one part of the day")
  enterYard()
  L.check(Honey.status(save) == "honey" and Pen.honey(save).left == 2, "one arrival: two left")
  L.check(#pen.visitors == 2, "the arrival in the free cell (%d)", #pen.visitors)
  pen.last = (index - 2) % (Pen.DAY_WRAP * 3)
  L.say("stand-in: the pen's clock moved back two parts of the day")
  enterYard()
  L.check(Honey.status(save) == "plain", "used up by the third arrival")
  -- The Baby Honey with every arrival rare: babies only.
  local levels, rareMax = Pen.LEVELS, Pen.RARE_MAX
  Pen.LEVELS, Pen.RARE_MAX = { { key = "base", rare = 100, perfect = 3, shiny = 512 } }, 100
  Pen.spreadHoney(save, "baby")
  pen.last = (index - 3) % (Pen.DAY_WRAP * 3)
  L.say("stand-in: every arrival rare, three parts of the day back")
  enterYard()
  Pen.LEVELS, Pen.RARE_MAX = levels, rareMax
  local babies = {}
  for _, e in ipairs(Pen.STAGES[1].list) do babies[e] = true end
  local all = true
  for _, v in ipairs(pen.visitors) do
    if not (v.rare and babies[v.species]) then all = false end
  end
  L.check(all and #pen.visitors == 3, "the Baby Honey: three babies")
  L.check(Honey.status(save) == "plain", "and the Baby Honey used up")

  -- ------------------------------------------------ 5: EXTRAS Off
  Options.set(save, "extras", false)
  enterYard()
  L.check(#penNpcs() == 0, "EXTRAS Off: nobody in the pen")
  Options.set(save, "extras", true)

  L.pass("the garden pen: fenced, three visitors, a shiny Alolan Vulpix with its form, DVs and hidden ability, "
    .. "a Munchlax fought as itself, "
    .. "the honey for three arrivals, the Baby Honey's babies")
end
