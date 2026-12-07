-- Red's, Yellow's and Spark's Pikachu, PR 1 (docs/dev/trainer-pikachu-plan.md,
-- cart/runtime/TrainerPikachu.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/trainerpikachu.lua
--
-- 1. Yellow in the Yellow Forest, battled and beaten: the Light Ball, then
--    her Pikachu (her form, level 10, female, Hasty, Static, Surf and Fly)
--    into the party, the received line and the nickname question.
--    Talked to again: her goodbye, no second Pikachu.
-- 2. Spark in the Rocket Hideout B4F, beaten on an older save, with a full
--    party: his line, then his Pikachu to the PC.
-- 3. Red in Mt. Silver, battled and beaten: the Mystic Ticket, then his
--    Pikachu (hidden Lightning Rod, Naive, Surf).
-- 4. Their rules: a Thunder Stone NOT ABLE, RELEARN offers Surf and Fly to
--    Yellow's when she forgot them, HM02 teaches Fly to Yellow's and not to
--    Red's.
-- 5. Yellow Forest's grass (PR 2): with only Yellow's gift received, 800
--    rolls of a grass Pikachu through the cart's `encounter.roll` chain
--    give about one in eight of her form and none of the others; one built
--    as the battle builds it has her form, Surf and Fly.  The water's
--    surfing Pikachu and another map's Pikachu draw none.
--
-- 6 (in 1). Yellow fought with LEVEL SCALING All on Hard behind a level 100
--    lead: her team is raised, her Chuchu stays a Pikachu in her form
--    (gpicart's playtest, 2026-12-03: it came out a Raichu).
--
-- Stand-ins, all logged: the party (a Mewtwo L100), the trainers' Pokemon
-- at 1 HP with Splash only (the win is made sure), Spark beaten and the
-- clock at night (he is there in the evening and at night), the party
-- filled with Rattata, Red's event cleared, the warps.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "trainerpikachu")
local Mon = require("src.battle.gen2.Mon")
local Runtime = require("src.mods.Runtime")

-- Polished 3.2.3's event flags (constants/event_flags.asm, counted from 0).
local EV = {
  BEAT_YELLOW = 1488, GOT_LIGHT_BALL_FROM_YELLOW = 2194, BEAT_SPARK = 1476,
  BEAT_RED = 761, GOT_MYSTICTICKET_FROM_RED = 351,
}

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

return function(game)
  L.open("trainerpikachu")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local TP = runtimeModule("runtime.TrainerPikachu")
  local Options = runtimeModule("runtime.Options")
  local Relearn = runtimeModule("runtime.Relearn")
  local PikachuForms = runtimeModule("runtime.PikachuForms")
  L.check(TP and Options and Relearn and PikachuForms, "the cart's modules are loaded")
  Options.set(save, "extras", true)
  save[TP.KEY] = nil
  local events = world.events
  local function ev(name) return events:get(EV[name]) and true or false end
  local function short(s) return (s:gsub("\n", " ")):sub(1, 600) end

  local lead = Mon.new(data, "MEWTWO", 100)
  lead.moves = {
    { id = "PSYCHIC_M", pp = 10, maxPp = 10 }, { id = "ICE_BEAM", pp = 10, maxPp = 10 },
    { id = "THUNDERBOLT", pp = 15, maxPp = 15 }, { id = "AURA_SPHERE", pp = 20, maxPp = 20 },
  }
  save.party = { lead }
  L.say("stand-in: a Mewtwo L100")
  P.smartMoves = true

  local enemyTeams = {}
  -- The trainers' Pokemon at 1 HP with Splash only.
  local Battle = require("src.battle.gen2.Battle")
  local newBattle = Battle.new
  Battle.new = function(...)
    local b = newBattle(...)
    if type(b) == "table" and b.trainer then
      local seen = {}
      for _, mon in ipairs(b.enemyParty or {}) do
        seen[#seen + 1] = ("%s/%s L%s"):format(tostring(mon.species),
          tostring(mon.form or (mon.dvs and mon.dvs.form)), tostring(mon.level))
      end
      L.say("enemy team: %s", table.concat(seen, ", "))
      enemyTeams[#enemyTeams + 1] = b.enemyParty
      for _, mon in ipairs(b.enemyParty or {}) do
        mon.hp = math.min(mon.hp or 1, 1)
        mon.item = nil
        mon.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
      end
      L.say("stand-in: %s's Pokemon at 1 HP with Splash only", tostring(b.trainer.classId))
    end
    return b
  end
  -- The nickname question: No.
  P.input = function() if game.world.choicebox then return "b" end end

  local function npcBySprite(sprite)
    for _, n in ipairs(game.world.npcs or {}) do
      if n.def and n.def.sprite == sprite then return n end
    end
  end
  local function talkTo(sprite, label)
    local npc = npcBySprite(sprite)
    L.check(npc ~= nil, "%s is on the map", label)
    if not npc then return "" end
    npc.timer = 100000
    local m = P.mark()
    P.talkAt(game, npc.cellX, npc.cellY, label)
    P.settle(game)
    return P.joined(P.since(m))
  end
  local function pikachuIn(list, form)
    for _, mon in ipairs(list or {}) do
      if mon.species == "PIKACHU" and mon.form == form then return mon end
    end
  end
  local function moveIds(mon)
    local out = {}
    for _, m in ipairs(mon.moves or {}) do out[#out + 1] = m.id end
    return table.concat(out, ",")
  end
  local function describe(mon)
    return ("L%s %s %s slot %s %s [%s] OT %s"):format(tostring(mon.level), tostring(mon.form),
      tostring(mon.gender), tostring(mon.dvs and mon.dvs.abilitySlot), tostring(mon.dvs and mon.dvs.nature),
      moveIds(mon), tostring(mon.ot or mon.otName))
  end

  -- 1. Yellow, with LEVEL SCALING All on Hard (6).
  Options.set(save, "difficulty", "hard")
  Options.set(save, "levelScaling", "all")
  L.say("stand-in: DIFFICULTY Hard, LEVEL SCALING All")
  events:set(EV.BEAT_YELLOW, false)
  events:set(EV.GOT_LIGHT_BALL_FROM_YELLOW, false)
  game.world:warpToMapId("YELLOW_FOREST", 9, 28, "left"); P.settle(game)
  L.say("stand-in: warped beside Yellow at Walker's stairs (9,28)")
  local said = talkTo("SPRITE_YELLOW", "Yellow")
  L.say("Yellow: %s", short(said))
  L.check(ev("BEAT_YELLOW"), "Yellow beaten")
  do
    local team = enemyTeams[#enemyTeams] or {}
    local chuchu, raichu, raised
    for _, mon in ipairs(team) do
      local form = mon.form or (mon.dvs and mon.dvs.form)
      if mon.species == "PIKACHU" and form == "PIKACHU_YELLOW_FORM" then chuchu = mon end
      if mon.species == "RAICHU" then raichu = mon end
      if (mon.level or 0) > 30 then raised = true end
    end
    L.check(raised, "6: Yellow's team raised past 30")
    L.check(chuchu ~= nil, "6: her Chuchu is a Pikachu in her form")
    L.check(raichu == nil, "6: no Raichu in her team")
  end
  Options.set(save, "difficulty", "normal")
  Options.set(save, "levelScaling", "off")
  L.check(P.has(game, "LIGHT_BALL"), "the Light Ball")
  local yellow = pikachuIn(save.party, "PIKACHU_YELLOW_FORM")
  L.check(yellow ~= nil, "Yellow's Pikachu in the party")
  if yellow then
    L.say("Yellow's Pikachu: %s", describe(yellow))
    L.check(yellow.level == 10, "level 10")
    L.check(yellow.gender == "female", "female (%s)", tostring(yellow.gender))
    L.check(yellow.dvs.nature == "HASTY" and yellow.dvs.abilitySlot == 1, "Hasty, Static")
    local m = moveIds(yellow)
    L.check(m:find("SURF") and m:find("FLY"), "Surf and Fly (%s)", m)
    L.check(yellow.item == nil, "no held item")
  end
  L.check(said:find("received", 1, true) ~= nil, "the received line")
  L.check(TP.given(save, "YELLOW"), "Yellow's gift recorded")
  P.shot(game, "yellow")
  local before = #save.party
  said = talkTo("SPRITE_YELLOW", "Yellow again")
  L.say("Yellow again: %s", short(said))
  L.check(#save.party == before, "no second Pikachu")

  -- 2. Spark, beaten on an older save, with a full party.
  events:set(EV.BEAT_SPARK, true)
  game.world.clockHour = 22
  L.say("stand-in: Spark beaten, the clock at 22:00")
  while #save.party < 6 do
    save.party[#save.party + 1] = Mon.new(data, "RATTATA", 5)
  end
  L.say("stand-in: the party filled with Rattata")
  game.world:warpToMapId("ROCKET_HIDEOUT_B4F", 16, 8, "up"); P.settle(game)
  L.say("stand-in: warped below Spark (16,8)")
  said = talkTo("SPRITE_SPARK", "Spark")
  L.say("Spark: %s", short(said))
  local Boxes = require("src.core.gen2.Boxes")
  local boxed
  for b = 1, Boxes.NUM_BOXES do
    boxed = boxed or pikachuIn(Boxes.box(save, b), "PIKACHU_SPARK_FORM")
  end
  L.check(boxed ~= nil, "Spark's Pikachu in the PC")
  if boxed then
    L.say("Spark's Pikachu: %s", describe(boxed))
    L.check(boxed.dvs.nature == "HARDY" and boxed.gender == "male", "male, the neutral nature")
    L.check(moveIds(boxed):find("SURF"), "Surf")
  end
  L.check(said:gsub("\n", " "):find("sent to Box 1", 1, true) ~= nil, "the line names the box")
  L.check(TP.given(save, "SPARK"), "Spark's gift recorded")
  while #save.party > 2 do table.remove(save.party) end

  -- 3. Red.
  events:set(EV.BEAT_RED, false)
  events:set(EV.GOT_MYSTICTICKET_FROM_RED, false)
  game.world.clockHour = 14
  game.world:warpToMapId("SILVER_CAVE_ROOM_3", 9, 28, "up"); P.settle(game)
  L.say("stand-in: Red not beaten, warped into Mt. Silver's last room")
  said = talkTo("SPRITE_RED", "Red")
  L.say("Red: %s", short(said))
  L.check(ev("BEAT_RED"), "Red beaten")
  local red = pikachuIn(save.party, "PIKACHU_RED_FORM")
  L.check(red ~= nil, "Red's Pikachu in the party")
  if red then
    L.say("Red's Pikachu: %s", describe(red))
    L.check(red.dvs.abilitySlot == 3 and red.dvs.nature == "NAIVE", "Lightning Rod, Naive")
    L.check(moveIds(red):find("SURF"), "Surf")
  end
  L.check(TP.given(save, "RED"), "Red's gift recorded")
  Battle.new = newBattle

  -- 4. The rules on the real mons.
  local Evolution = require("src.core.gen2.Evolution")
  if yellow then
    local stone = Evolution.checkMon(data, yellow, { force = true, item = "THUNDERSTONE" })
    L.check(stone == nil, "a Thunder Stone does nothing to Yellow's Pikachu")
    local plain = Mon.new(data, "PIKACHU", 10)
    L.check(Evolution.checkMon(data, plain, { force = true, item = "THUNDERSTONE" }) ~= nil,
      "a plain Pikachu evolves with it")
    yellow.moves = { { id = "THUNDERSHOCK", pp = 30, maxPp = 30 } }
    local list = Relearn.movesFor(data, yellow)
    local joined = table.concat(list or {}, ",")
    L.say("RELEARN for Yellow's after forgetting: %s", joined)
    L.check(joined:find("SURF") and joined:find("FLY"), "RELEARN offers Surf and Fly")
    L.check(PikachuForms.allowed(yellow, "FLY"), "HM02 teaches Fly to Yellow's")
  end
  if red then L.check(not PikachuForms.allowed(red, "FLY"), "and not to Red's") end

  -- 5. Yellow Forest's grass, Yellow's form only.
  save[TP.KEY] = { YELLOW = true }
  L.say("stand-in: only Yellow's gift received")
  local Forms = runtimeModule("runtime.Forms")
  local function roll(mapId, terrain)
    local ctx = { mapId = mapId, terrain = terrain, daytime = "DAY", kind = "wild", tables = {} }
    return Runtime.call("encounter.roll", function()
      return { species = "PIKACHU", level = 20, slot = 1 }
    end, ctx.tables, ctx)
  end
  local counts, n = {}, 800
  for _ = 1, n do
    local e = roll("YELLOW_FOREST", "grass")
    local f = e and e.form or "plain"
    counts[f] = (counts[f] or 0) + 1
  end
  Forms.pend(nil)
  local got = counts.PIKACHU_YELLOW_FORM or 0
  L.say("800 grass rolls: Yellow's %d, Red's %d, Spark's %d, plain %d", got, counts.PIKACHU_RED_FORM or 0,
    counts.PIKACHU_SPARK_FORM or 0, counts.plain or 0)
  L.check(got >= 60 and got <= 140, "about one in eight are Yellow's (%d of 800)", got)
  L.check(not counts.PIKACHU_RED_FORM and not counts.PIKACHU_SPARK_FORM, "none of the forms not received")
  local function anyForm(mapId, terrain)
    for _ = 1, 200 do
      local e = roll(mapId, terrain)
      if e and e.form and TP.BY_FORM[e.form] then return true end
    end
    Forms.pend(nil)
    return false
  end
  L.check(not anyForm("YELLOW_FOREST", "water"), "the water draws none")
  L.check(not anyForm("VIRIDIAN_FOREST", "grass"), "Viridian Forest draws none")
  local e
  for _ = 1, 400 do
    e = roll("YELLOW_FOREST", "grass")
    if e and e.form == "PIKACHU_YELLOW_FORM" then break end
  end
  local wild = Mon.new(data, "PIKACHU", e.level, { wild = true })
  L.say("a wild one: %s", describe(wild))
  L.check(wild.form == "PIKACHU_YELLOW_FORM", "built in Yellow's form")
  local wm = moveIds(wild)
  L.check(wm:find("SURF") and wm:find("FLY"), "with Surf and Fly (%s)", wm)
  Options.set(save, "extras", false)
  L.check(not anyForm("YELLOW_FOREST", "grass"), "EXTRAS Off: none")
  Options.set(save, "extras", true)

  L.pass("Red's, Yellow's and Spark's Pikachu: the three gifts, the PC, once, no Thunder Stone, RELEARN, Yellow Forest")
end
