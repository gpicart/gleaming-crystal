-- Phase 15, PR 6: Trial Isle, second part (docs/dev/phase15-plan.md,
-- criterion 8; cart/runtime/Rogue.lua, cart/runtime/rogue/Rules.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/rogue2.lua
--
-- 1. A run with the bag through the five ??? rooms: the BP vendor's mart,
--    the hard trainer (4 BP), the strong wild mon (2 BP), the trainee nurse
--    who heals one mon, the empty room.
-- 2. Floor 10 won with a full party: the prize of three at L10, chosen, to
--    the PC.
-- 3. Another win with every box full too: the prize kept; a box emptied,
--    the receptionist hands it over; with room in the party, into it.
-- 4. The records.
--
-- Stand-ins, all logged: the party, each floor's doors, what each ??? door
-- holds, the floor (10 straight after the ??? rooms), half HP before the
-- trainee, the boxes filled, the bosses 15 levels down.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "rogue2")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function strong(data, level)
  local team = {
    { "TYPHLOSION", { "FLAMETHROWER", "EARTHQUAKE", "CRUNCH", "THUNDERPUNCH" } },
    { "FERALIGATR", { "SURF", "CRUNCH", "EARTHQUAKE", "ICE_PUNCH" } },
    { "TYRANITAR", { "CRUNCH", "EARTHQUAKE", "STONE_EDGE", "FIRE_PUNCH" } },
    { "MACHAMP", { "CLOSE_COMBAT", "STONE_EDGE", "KNOCK_OFF", "BULLET_PUNCH" } },
    { "GENGAR", { "SHADOW_BALL", "SLUDGE_BOMB", "THUNDERBOLT", "FOCUS_BLAST" } },
    { "STARMIE", { "SURF", "THUNDERBOLT", "ICE_BEAM", "PSYCHIC_M" } },
  }
  local party = {}
  for i, t in ipairs(team) do
    local m = Mon.new(data, t[1], level)
    m.moves = {}
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id, 40) end
    party[i] = m
  end
  return party
end

local function module(suffix, field)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#suffix) == suffix and type(value) == "table" and value[field] then
      return value
    end
  end
end

return function(game)
  L.open("rogue2")
  L.U.wait(30)
  local save, data = game.save, game.data
  L.check(game.world and game.world.map, "the world is up")
  local Rogue = module("runtime.Rogue", "doorScene")
  L.check(Rogue and Rogue.prizeScene, "the cart's Rogue, with the prize")
  local R = Rogue.R
  local Boxes = require("src.core.gen2.Boxes")
  local MartMenu = require("src.ui.gen2.MartMenu")
  local function at(id) return game.world.map.id == id end
  local function rogue() return save.gleamingRogue or {} end
  save.party = strong(data, 60)
  save.gleamingRogue = nil
  save.cartBattlePoints = 30
  P.smartMoves = true
  L.say("stand-in: the team at L60, no Trial Isle records, 30 BP")
  local env = Rogue.state.env
  local bossMember = env.bossMember
  env.bossMember = function(class, target)
    L.say("stand-in: %s at L%d instead of L%d", class, target - 15, target)
    return bossMember(class, target - 15)
  end

  -- The mart: its type seen, then left with B.
  local marts = {}
  local martNew = MartMenu.new
  MartMenu.new = function(g, opts, ...)
    local self = martNew(g, opts, ...)
    marts[#marts + 1] = self.martType
    return self
  end
  P.input = function(top)
    if top and getmetatable(top) == MartMenu then return "b" end
    if game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("nickname", 1, true) then return "b" end
      return "a"
    end
  end

  local function into(map, x, y)
    game.world:warpToMapId(map, x, y, "up"); P.settle(game)
    L.check(at(map), "on %s (%s)", map, game.world.map.id)
  end
  local function talk(x, y, label)
    local m = P.mark()
    P.talkAt(game, x, y, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local mysteryKind = R.mysteryKind
  local function door(kind, label)
    local s = rogue()
    s.doors = { "mystery", "heal", "heal" }
    R.mysteryKind = function() return kind end
    L.say("stand-in: floor %d's doors ???, HEAL, HEAL; the ??? holds %s", s.floor or 0, kind)
    local bp, floor = save.cartBattlePoints or 0, s.floor
    local text = talk(5, 0, label)
    R.mysteryKind = mysteryKind
    return text, (save.cartBattlePoints or 0) - bp, floor
  end

  into(Rogue.LOBBY, 10, 8)
  L.say("stand-in: into Trial Isle's lobby")
  local text = talk(10, 7, "the receptionist")
  L.check(at(Rogue.HALL) and rogue().active and rogue().bag, "a run with the bag")

  -- 1. The ??? rooms.
  local gained
  text = door("vendor", "the vendor")
  L.check(text:find("merchant", 1, true), "the vendor's line")
  L.check(marts[#marts] == "BP", "his mart is a BP mart (%s)", tostring(marts[#marts]))
  L.check(rogue().floor == 2 and at(Rogue.HALL), "on to floor 2")
  text, gained = door("hard", "the hard trainer")
  L.check(text:find("seasoned", 1, true), "the hard trainer's line")
  L.check(gained == 4 and rogue().floor == 3, "the hard trainer: 4 BP (%d)", gained)
  text, gained = door("strong", "the strong wild mon")
  L.check(text:find("strong", 1, true), "the strong wild's line")
  L.check(gained == 2 and rogue().floor == 4, "the strong wild mon: 2 BP (%d)", gained)
  for _, mon in ipairs(save.party) do mon.hp = math.floor((mon.maxHp or 2) / 2) end
  L.say("stand-in: the team at half HP")
  text = door("trainee", "the trainee nurse")
  local first, others = save.party[1], true
  for i = 2, #save.party do if save.party[i].hp == save.party[i].maxHp then others = false end end
  L.check(text:find("trainee", 1, true) and first.hp == first.maxHp and others,
    "the trainee: the first healed, the rest not")
  L.check(rogue().floor == 5, "floor 5")
  rogue().floor = 9
  L.say("stand-in: floor 9")
  text = door("empty", "the empty room")
  L.check(text:find("empty", 1, true) and rogue().floor == 10, "the empty room, on to floor 10")

  -- 2. Floor 10 with a full party: the prize to the PC.
  for _, mon in ipairs(save.party) do mon.hp = mon.maxHp end
  local boxed = Boxes.count(save, 1)
  text = talk(9, 0, "floor 10, the boss")
  L.check(at(Rogue.LOBBY) and rogue().wins == 1, "won (%s)", game.world.map.id)
  L.check(text:find("prize", 1, true), "the prize offered (%s)", text:sub(-160))
  local box = Boxes.box(save, math.max(1, math.floor(tonumber(save.currentBox) or 1)))
  local prize = box[1]
  L.check(prize and prize.level == 10 and not rogue().prize, "a L10 %s in the box", prize and prize.species or "?")
  L.check(text:gsub("\n", " "):find("sent to Box 1.", 1, true), "\"was sent to Box 1.\"")
  P.shot(game, "prize")

  -- 3. Every box full: kept, then handed over.
  local fills = {}
  for i = 1, Boxes.NUM_BOXES do
    local b = Boxes.box(save, i)
    fills[i] = #b
    while not Boxes.isFull(save, i) do b[#b + 1] = Mon.new(data, "RATTATA", 2) end
  end
  L.say("stand-in: every box filled")
  talk(10, 7, "the receptionist again")
  L.check(rogue().active, "another run")
  rogue().floor, rogue().doors = 10, { "boss" }
  L.say("stand-in: floor 10")
  text = talk(9, 0, "floor 10 again")
  L.check(rogue().wins == 2 and rogue().prize and #(rogue().prizeChoices or {}) == 3, "won, the prize kept")
  L.check(text:find("keep", 1, true), "\"I'll keep it for you\"")
  -- The third of the three is a starter the Pokedex lacks; moved first so the
  -- menu's first row takes it.
  local three = rogue().prizeChoices
  local caught = (save.pokedex or {}).caught or {}
  L.check(R.STARTER[three[3]] and not caught[three[3]], "the third prize: a starter not caught (%s)",
    tostring(three[3]))
  three[1], three[3] = three[3], three[1]
  L.say("stand-in: the starter first")
  local kept = table.concat(rogue().prizeChoices, ",")
  table.remove(save.party)
  L.say("stand-in: one of the party let go")
  P.input = function(_top)
    if game.world.choicebox then
      local last = tostring(game.world.lastText or "")
      if last:find("nickname", 1, true) then return "b" end
      -- The challenge after the prize: no.
      if last:find("challenge", 1, true) then return "b" end
      return "a"
    end
  end
  text = talk(10, 7, "the receptionist, the prize")
  L.check(text:find("waiting", 1, true), "\"Your prize is waiting\" (%s)", text:sub(1, 80))
  local last = save.party[#save.party]
  L.check(#save.party == 6 and last.level == 10 and not rogue().prize, "into the party: a L10 %s", last.species)
  L.check(kept:find(last.species, 1, true), "one of the three kept (%s)", kept)
  L.check(R.STARTER[last.species] and (last.dvs or {}).abilitySlot == 3,
    "the starter with its hidden ability (slot %s)", tostring((last.dvs or {}).abilitySlot))

  -- 4. The records.
  text = talk(9, 7, "the records")
  L.check(text:find("Wins: 2", 1, true) and text:find("Best floor: 10", 1, true), "the records (%s)", text:sub(1, 120))

  for i = 1, Boxes.NUM_BOXES do
    local b = Boxes.box(save, i)
    while #b > fills[i] + (i == 1 and 1 or 0) do table.remove(b) end
  end
  MartMenu.new = martNew
  L.pass("Trial Isle's second part: the ??? rooms, the prize to the PC, kept and handed over")
end
