-- Some trainers carry a shiny Pokemon (docs/dev/trainer-shinies-plan.md,
-- cart/runtime/battle/Shinies.lua), in the running game.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/shinies.lua
--
-- 1. The teams, built as a battle builds them (Battle.new: the engine's
--    Trainers.party, then the cart's trainer.party chain): the rivals' line
--    (Cap, Laser, Silver, Lyra), the bosses' (Morty, and Bugsy on Hard with
--    his added slots), a drawn ordinary trainer (Picnicker Sharon), one not
--    drawn (Youngster Joey), Polished's own (Lance's Dragonite), and
--    EXTRAS Off (Sharon's none, Lance's kept).
-- 2. Sharon's battle and Cap's first: the first Pokemon knocked out, the
--    shiny sent out with the send-out's sparkle, a screenshot of each
--    (shinies-sharon.png, shinies-cap.png).
--
-- Stand-ins, all logged: the party (a level 100 Typhlosion with
-- Earthquake), the badges, DIFFICULTY and EXTRAS.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Trainers = require("src.world.gen2.Trainers")
local BattleState = require("src.ui.gen2.BattleState")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("shinies")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Options = cartModule(game, "Options")
  local saved = { party = save.party, badges = save.player.badges, difficulty = Options.get(save, "difficulty"),
    extras = Options.get(save, "extras") }
  local lead = Mon.new(data, "TYPHLOSION", 100)
  lead.moves = { { id = "EARTHQUAKE", pp = 10, maxPp = 10 } }
  lead.item = nil
  save.party = { lead }
  L.say("stand-in: a level 100 Typhlosion with Earthquake")

  local function record(classId, memberId)
    local class = data.trainers.classes[classId]
    local member
    for m, tr in pairs(class.trainers) do if tr.id == memberId then member = m end end
    local rec = Trainers.lookup(data.trainers, class.index, member)
    return { class = rec.class, classId = rec.classId, memberId = rec.id, name = rec.name,
      party = Trainers.party(data, rec), baseMoney = rec.baseMoney, items = rec.items,
      attributes = rec.attributes }
  end
  local function team(classId, memberId)
    local battle = Battle.new({ data = data, party = save.party, save = save, trainer = record(classId, memberId) })
    return battle.enemyParty
  end
  local function shinies(p)
    local out = {}
    for i, m in ipairs(p) do if m.shiny then out[#out + 1] = ("%d:%s"):format(i, m.species) end end
    return table.concat(out, " ")
  end
  local function names(p)
    local out = {}
    for _, m in ipairs(p) do out[#out + 1] = m.species .. (m.shiny and "*" or "") end
    return table.concat(out, " ")
  end
  local function expect(classId, memberId, want, label)
    local p = team(classId, memberId)
    L.say("%s %s: %s", classId, memberId, names(p))
    L.check(shinies(p) == want, "%s (%s; want %s)", label, shinies(p), want == "" and "none" or want)
    return p
  end
  local function badges(n)
    local order = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING" }
    local b = {}
    for i = 1, n do b[order[i]] = true end
    save.player.badges = b
  end

  -- ------------------------------------------------------- 1: the teams
  Options.set(save, "difficulty", "normal")
  Options.set(save, "extras", true)
  L.say("stand-in: DIFFICULTY Normal, EXTRAS On")
  expect("CAP", "CAP_1", "2:SQUIRTLE", "Cap's first battle: his Squirtle")
  expect("CAP", "CAP_6", "6:BLASTOISE", "Cap's last: the Blastoise")
  expect("LASER", "LASER_1", "1:CHARMANDER", "Laser's first: the Charmander")
  expect("RIVAL1", "RIVAL1_5", "4:QUILAVA", "Silver with Cyndaquil's line")
  expect("LYRA1", "LYRA1_4", "4:BAYLEEF", "Lyra with Chikorita's line")
  expect("MORTY", "MORTY1", "4:GENGAR", "Morty: the Gengar, not the Haunter")
  expect("PICNICKER", "SHARON", "2:RAPIDASH", "a drawn trainer: Sharon's last Pokemon")
  expect("YOUNGSTER", "JOEY1", "", "Joey is not drawn")
  expect("CHAMPION", "LANCE", "6:DRAGONITE", "Lance keeps Polished's Dragonite, no second")
  Options.set(save, "difficulty", "hard")
  badges(1)
  L.say("stand-in: DIFFICULTY Hard, one badge")
  local b = expect("BUGSY", "BUGSY1", "5:SCYTHER", "Bugsy on Hard: the Scyther, last after the added two")
  L.check(#b == 5, "with his five (%d)", #b)
  Options.set(save, "difficulty", "normal")
  Options.set(save, "extras", false)
  L.say("stand-in: EXTRAS Off")
  expect("PICNICKER", "SHARON", "", "EXTRAS Off: Sharon's Rapidash is plain")
  expect("MORTY", "MORTY1", "", "and Morty's Gengar")
  expect("CHAMPION", "LANCE", "6:DRAGONITE", "Lance's Dragonite is Polished's own")
  Options.set(save, "extras", true)
  badges(8)

  -- ------------------------------------------------------- 2: the battles
  world:warpToMapId("ROUTE_30", 8, 40, "left")
  L.U.wait(60)
  local sparkles = {}
  local animForId = BattleState.animForId
  BattleState.animForId = function(self, id, side, param, ...)
    if id == "ANIM_SEND_OUT_MON" and param == 1 then sparkles[#sparkles + 1] = side end
    return animForId(self, id, side, param, ...)
  end
  local function fight(classId, memberId, shot)
    for k in pairs(sparkles) do sparkles[k] = nil end
    lead.hp = lead.maxHp or lead.stats.hp
    lead.moves[1].pp = 10
    L.check(world:startBattle({ trainer = record(classId, memberId) }), "%s's battle starts", memberId)
    local screen
    L.waitFor("the battle screen", function()
      local top = game.stack:top()
      if top and top.battle and top.battle.trainer and top.battle.trainer.memberId == memberId then
        screen = top
        return true
      end
    end, 600)
    local battle = screen.battle
    local shotTaken, step = false, 0
    L.waitFor("the shiny out", function()
      step = step + 1
      local enemy = battle.enemy
      if enemy and enemy.shiny and screen.phase == "menu" then
        L.U.wait(30)
        L.U.shot(game, ("%s/%s"):format(L.out, shot))
        shotTaken = true
        return true
      end
      if screen.phase == "menu" or screen.phase == "moves" then L.U.tap(game, "a")
      elseif not screen.anim and step % 6 == 0 then L.U.tap(game, "a") end
      L.U.wait(1)
      return false
    end, 6000)
    L.check(shotTaken, "%s: the shiny on screen (%s)", memberId, shot)
    L.check(#sparkles > 0, "%s: the send-out's shiny sparkle played (%d)", memberId, #sparkles)
    L.say("%s: shiny %s out", memberId, battle.enemy and battle.enemy.species or "?")
    -- Leave the battle: knock the rest out.
    L.waitFor("the battle over", function()
      if game.stack:top() ~= screen and not world.battleActive then return true end
      if game.stack:top() == screen and not screen.anim then L.U.tap(game, "a")
      elseif game.stack:top() ~= screen then L.U.tap(game, "a") end
      L.U.wait(2)
      return false
    end, 8000)
  end
  fight("PICNICKER", "SHARON", "shinies-sharon.png")
  L.U.wait(60)
  fight("CAP", "CAP_1", "shinies-cap.png")
  BattleState.animForId = animForId

  save.party, save.player.badges = saved.party, saved.badges
  Options.set(save, "difficulty", saved.difficulty)
  Options.set(save, "extras", saved.extras)
  L.pass("shiny trainers: the rivals' line, the bosses', the draw, Polished's own, EXTRAS Off; two send-outs")
end
