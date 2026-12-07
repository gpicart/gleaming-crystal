-- Amelia and Super Fly (docs/dev/super-fly-plan.md, PR 2) in the running
-- game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/amelia.lua
--
--   1. Her Route 16 house: Amelia at (6, 3), the Lady's new line.
--   2. A weak party loses to her: no white-out, no money lost, the party
--      healed, no Super Fly.
--   3. Talked to again with a strong party: "again", her six flyers (Pidgeot
--      the ace), a win, Super Fly learned and said.
--   4. Afterwards: only her last line.
--   5. Lyra's call: not at other Kanto cities, queued at Celadon, dropped
--      once Super Fly is learned.
--
-- Stand-ins, all logged: the warps, the parties, the foe weakened for the
-- win, the flypoint marks.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "amelia")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
local Mon = require("src.battle.gen2.Mon")
local FieldMoves = require("src.world.gen2.FieldMoves")

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

local function mv(id) return { id = id, pp = 15, maxPp = 15 } end

return function(game)
  L.open("amelia")
  L.game = game
  L.U.wait(30)
  local save, data = game.save, game.data
  local A = module("runtime.Amelia", "scene")
  local PG = module("ui.Pokegear", "nextFlyRegion")
  local Announce = module("runtime.Announce", "reached")
  L.check(A and PG and Announce, "the cart's modules are loaded")
  P.input = function() if game.world.choicebox then return "a" end end
  P.smartMoves = true
  local function enter()
    game.world:warpToMapId(A.MAP, 3, 6, "up")
    P.settle(game)
    L.check(game.world.map.id == A.MAP, "in her house (%s)", game.world.map.id)
  end

  -- ------------------------------------------------ 1: the house
  save[A.KEY], save[A.LOST] = nil, nil
  enter()
  L.check(P.npcAt(game.world, A.X, A.Y), "Amelia at (%d,%d)", A.X, A.Y)
  P.shot(game, "house")
  local lady = P.joined(P.talkAt(game, 5, 4, "the Lady"))
  L.check(lady:find("came back", 1, true), "the Lady: %s", lady)

  local seen, sure = nil, false
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      seen = { classId = b.trainer.classId, name = b.trainer.name, party = {} }
      for _, m in ipairs(b.enemyParty or {}) do
        seen.party[#seen.party + 1] = { species = m.species, level = m.level, item = m.item }
      end
      if sure then
        for _, m in ipairs(b.enemyParty or {}) do
          m.hp, m.item, m.moves = 1, nil, { { id = "SPLASH", pp = 40, maxPp = 40 } }
        end
        L.say("stand-in: her Pokemon at 1 HP, no item, only Splash (the win is made sure)")
      end
    end
    return b
  end
  local function talk(label)
    K.heal(game)
    seen = nil
    local money = save.player.money or 0
    local text = P.joined(P.talkAt(game, A.X, A.Y, label))
    P.settle(game)
    for _ = 1, 20 do
      local done = text:find("SUPER FLY", 1, true) or text:find("more wind", 1, true)
      if done or text:find("fly free", 1, true) then break end
      L.U.wait(30)
      local more = P.joined(P.through(game, label))
      if more ~= "" then text = text .. " / " .. more end
    end
    L.say("%s: %s", label, text:sub(1, 240))
    return text, (save.player.money or 0) - money
  end

  -- ------------------------------------------------ 2: a loss
  save.party = { Mon.new(data, "PIDGEY", 3) }
  L.say("stand-in: a party of one Pidgey at L3")
  local text, gained = talk("the loss")
  L.check(seen ~= nil, "a battle")
  L.check(game.world.map.id == A.MAP, "no white-out (%s)", game.world.map.id)
  L.check(gained == 0, "no money lost (%d)", gained)
  L.check(save.party[1].hp == save.party[1].maxHp, "the party healed")
  L.check(not PG.hasSuperFly(save), "no Super Fly after a loss")
  L.check(text:find("Three years ago", 1, true), "her first line")
  L.check(P.npcAt(game.world, A.X, A.Y), "she stays")

  -- ------------------------------------------------ 3: the win
  local party = {}
  for i, sp in ipairs({ "TYPHLOSION", "FERALIGATR", "TYRANITAR" }) do
    local m = Mon.new(data, sp, 90)
    m.moves = { mv("EARTHQUAKE"), mv("CRUNCH"), mv("STONE_EDGE"), mv("FLY") }
    party[i] = m
  end
  save.party = party
  sure = true
  L.say("stand-in: three Pokemon at L90")
  text = talk("the win")
  L.check(text:find("Back for more wind", 1, true), "her line again")
  if seen then
    local names = {}
    for _, m in ipairs(seen.party) do names[#names + 1] = ("%s L%d %s"):format(m.species, m.level, tostring(m.item)) end
    L.say("her team: %s", table.concat(names, ", "))
    L.check(#seen.party == 6, "six Pokemon (%d)", #seen.party)
    L.check(seen.party[6] and seen.party[6].species == "PIDGEOT", "Pidgeot the ace")
    L.check(seen.classId == A.CLASS, "her class (%s)", tostring(seen.classId))
  end
  L.check(PG.hasSuperFly(save), "Super Fly learned")
  L.check(text:find("SUPER FLY", 1, true), "Super Fly said")
  P.shot(game, "taught")

  -- ------------------------------------------------ 4: afterwards
  Battle.new = newBattle
  seen = nil
  text = talk("afterwards")
  L.check(seen == nil and text:find("fly free", 1, true), "only her last line")

  -- ------------------------------------------------ 5: Lyra's call
  save[A.KEY] = nil
  local function mark(spawn, on)
    for _, row in ipairs(FieldMoves.FLYPOINTS) do
      if row.spawn == spawn then save.engineFlags[row.flag] = on or nil end
    end
  end
  for _, spawn in ipairs({ "SPAWN_VERMILION", "SPAWN_SAFFRON", "SPAWN_CERULEAN" }) do mark(spawn, true) end
  mark("SPAWN_CELADON", false)
  L.say("stand-in: Vermilion, Saffron and Cerulean visited, not Celadon, Super Fly forgotten")
  L.check(not Announce.reached("superfly", Announce.progress(game)), "three cities without Celadon: no call")
  mark("SPAWN_CELADON", true)
  L.say("stand-in: Celadon visited")
  local p = Announce.progress(game)
  L.check(p.celadon, "Celadon visited")
  L.check(Announce.reached("superfly", p), "Lyra's call reached")
  save[A.KEY] = true
  L.check(not Announce.reached("superfly", Announce.progress(game)), "with Super Fly: no call")

  L.pass("Amelia: a loss without a white-out, a win that teaches Super Fly, Lyra's call")
end
