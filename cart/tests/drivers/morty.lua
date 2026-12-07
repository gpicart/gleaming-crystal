-- The Burned Tower and Morty (docs/dev/phase7-plan.md, PR 4).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/morty.lua
--
-- 1. The Burned Tower: Eusine's greeting on the way in, the rival's battle
--    at (9,9), the floor giving way and the fall to the basement.
-- 2. The beasts' scene: Raikou, Entei and Suicune run, InitRoamMons seeds
--    Polished's two (Raikou on Route 42, Entei on Route 37, level 40), and
--    Eusine says goodbye.
-- 3. A roamer met on Route 37 (the roll pinned to Entei's slot) and caught
--    with a Master Ball: ENGINE_PLAYER_CAUGHT_ENTEI is set and the beast is
--    off the roster.
-- 4. Morty's gym, open now: walked over the dark floor without a pit, the
--    trainers on the way, Morty, the Fog Badge and TM30 Shadow Ball.
-- 5. Bellchime Trail: the way there and the Bell Tower's sign.
--
-- Stand-ins, all logged: the party and the first three badges set by hand
-- (the story drivers stop at Goldenrod), the warps between the scenes, the
-- roam roll pinned, a Master Ball in the bag.
--
-- Chain mode (phase 31, tools/longrun.sh): from ecruteak.lua's save in
-- Ecruteak, walking to each scene with the party the story gave.  Part 3
-- is left to stand-in mode: it pins the roam roll and hands a Master Ball,
-- and the Entei it catches is not the story's.  So is part 5: the sages
-- keep the player out of Bellchime Trail this early.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "morty")
local Mon = require("src.battle.gen2.Mon")
local Roamers = require("src.core.gen2.Roamers")
local NamingScreen = require("src.ui.gen2.NamingScreen")

-- The cart's Beasts module, for Polished's engine flag order.
local function flagIndex(name)
  local Beasts
  for key, mod in pairs(package.loaded) do
    if type(key) == "string" and key:find("runtime%.Beasts$") then Beasts = mod end
  end
  for i, n in ipairs(Beasts and Beasts.order or {}) do
    if n == name then return i - 1 end
  end
end

return function(game)
  L.open("morty")
  L.U.wait(30)
  L.check(game.world and game.world.map, "the world is up")
  local chained = L.start(game, "morty", {
    badges = { "ZEPHYR", "HIVE", "PLAIN" }, party = 1, level = 40, partyLevel = 32, settle = W.settle,
    set = function()
      local lead = Mon.new(game.data, "TYPHLOSION", 50)
      lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 }, { id = "CRUNCH", pp = 15, maxPp = 15 } }
      local second = Mon.new(game.data, "FERALIGATR", 50)
      second.moves = { { id = "CRUNCH", pp = 15, maxPp = 15 } }
      game.save.party = { lead, second }
      game.save.roamers = nil
      L.say("stand-in: a Typhlosion L50 and a Feraligatr L50, no roamers")
    end,
  })
  local world, data, save = game.world, game.data, game.save
  if chained then
    save.repelSteps = 99999
    L.check(Roamers.list(save) == nil or #(Roamers.list(save) or {}) == 0, "no beasts roam before the Burned Tower")
  end

  -- 1. The Burned Tower.
  P.reach(game, "BURNED_TOWER_1F", 7, 15, "up", "the Burned Tower's door")
  local greet = P.joined(P.since(0))
  L.say("on the way in: %s", greet:sub(1, 160))
  P.shot(game, "tower-1f")
  P.walkTo(game, 9, 9)
  P.settle(game)
  L.check(#P.log > 0 and P.log[#P.log].outcome == "win", "the rival's battle in the Burned Tower (%s)",
    tostring(#P.log > 0 and P.log[#P.log].party))
  for _ = 1, 20 do
    if game.world.map.id == "BURNED_TOWER_B1F" then break end
    P.settle(game)
  end
  L.check(game.world.map.id == "BURNED_TOWER_B1F", "the floor gives way to the basement (%s)", game.world.map.id)
  P.shot(game, "tower-b1f")

  -- 2. The beasts.
  P.walkTo(game, 10, 6)
  P.settle(game)
  local list = Roamers.list(save) or {}
  L.check(#list == 2, "InitRoamMons seeds Polished's two beasts (%d)", #list)
  L.check(list[1] and list[1].species == "RAIKOU" and list[1].map == "ROUTE_42" and list[1].level == 40,
    "Raikou L40 on Route 42 (%s)", list[1] and (list[1].species .. " " .. tostring(list[1].map)) or "none")
  L.check(list[2] and list[2].species == "ENTEI" and list[2].map == "ROUTE_37" and list[2].level == 40,
    "Entei L40 on Route 37 (%s)", list[2] and (list[2].species .. " " .. tostring(list[2].map)) or "none")
  P.shot(game, "beasts")
  local eusine = P.talkAt(game, 10, 12, "Eusine")
  P.settle(game)
  L.check(P.joined(eusine):find("Suicune", 1, true) ~= nil, "Eusine's goodbye (%s)", P.joined(eusine):sub(1, 120))

  -- 3. A roamer on Route 37.
  if not chained then
  L.say("stand-in: warped onto Route 37's grass, the roll pinned to Entei's slot, a Master Ball")
  game.world:warpToMapId("ROUTE_37", 7, 4, "down"); P.settle(game)
  list = Roamers.list(save) or {}
  if list[2] then list[2].map = "ROUTE_37" end
  save.inventory.MASTER_BALL = (save.inventory.MASTER_BALL or 0) + 1
  game.world.roamerRandom = function() return 2 end
  local met = game.world:sweetScentEncounter()
  game.world.roamerRandom = nil
  L.check(met, "a wild encounter on Route 37")
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then screen = top return true end
  end, 600)
  L.check(screen.battle.enemy.species == "ENTEI" and screen.battle.enemy.level == 40,
    "the roamer is Entei L40 (%s L%s)", tostring(screen.battle.enemy.species), tostring(screen.battle.enemy.level))
  L.waitFor("the battle menu", function()
    if screen.phase == "menu" then return true end
    L.U.tap(game, "a")
    return false
  end, 2500)
  P.shot(game, "entei")
  screen:useItem("MASTER_BALL")
  -- On through the catch, the nickname (B: none) and the exit fade, until
  -- the battle screen is off the stack.
  for _ = 1, 3000 do
    if not game.world.battleActive then break end
    local top = game.stack:top()
    if top and getmetatable(top) == NamingScreen then
      -- The nickname: START jumps to END, A takes the name as it is.
      L.U.tap(game, "start"); L.U.wait(4); L.U.tap(game, "a")
    elseif top ~= screen then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(not game.world.battleActive, "the battle is over")
  P.settle(game)
  local got = save.party[#save.party]
  L.check(got and got.species == "ENTEI", "Entei joined the party")
  local flag = flagIndex("ENGINE_PLAYER_CAUGHT_ENTEI")
  L.check(flag and game.world:engineFlag(flag), "ENGINE_PLAYER_CAUGHT_ENTEI is set (%s)", tostring(flag))
  L.check(not Roamers.active((Roamers.list(save) or {})[2]), "and Entei is off the roster")
  save.party[#save.party] = nil
  end

  -- 4. Morty.
  P.reach(game, "ECRUTEAK_GYM", 4, 16, "up", "Ecruteak's gym")
  L.check(game.world.map.id == "ECRUTEAK_GYM", "the gym is open after the tower (%s)", game.world.map.id)
  P.shot(game, "gym")
  -- Chain mode: the party healed before the leader, as a player would at
  -- the Pokemon Center (Morty's Gengar puts a tired lead to sleep).
  -- A lead whose moves are all Normal or Fighting cannot touch his ghosts
  -- (the run's Machamp): a party Pokemon that can goes first, as a player
  -- would order the party (a logged assist).
  if chained then
    local function hitsGhost(mon)
      for _, mv in ipairs(mon.moves or {}) do
        local def = game.data.moves[type(mv) == "table" and mv.id or mv]
        if def and (tonumber(def.power) or 0) > 1 and def.type ~= "NORMAL" and def.type ~= "FIGHTING" then return true end
      end
      return false
    end
    local party = save.party
    if party[1] and not hitsGhost(party[1]) then
      for i = 2, #party do
        if not (party[i].isEgg or party[i].egg) and hitsGhost(party[i]) then
          table.insert(party, 1, table.remove(party, i))
          L.say("assist: %s leads against Morty (the lead's moves cannot touch a Ghost)", tostring(party[1].species))
          break
        end
      end
    end
    L.assist(game, 40)
  end
  local mortyPages = P.talkAt(game, 5, 1, "Morty")
  local last = P.log[#P.log]
  L.check(not (last and last.outcome == "lose"), "Morty's battle won (%s)", tostring(last and last.party))
  L.check(game.world.map.id == "ECRUTEAK_GYM", "the dark floor walked without a pit")
  P.settle(game)
  local badges = save.player.badges or {}
  L.check(badges.FOG or badges[4], "the Fog Badge (%s)", P.joined(mortyPages):sub(1, 160))
  local tm = false
  for id, n in pairs(save.inventory or {}) do
    if tostring(id):find("SHADOW_BALL") and n > 0 then tm = true end
  end
  L.check(tm, "TM30 Shadow Ball")
  P.shot(game, "morty")

  -- 5. Bellchime Trail.  Left to stand-in mode: the sages in the Tin
  -- Tower's gate house keep a player out this early.
  if not chained then
  P.reach(game, "BELLCHIME_TRAIL", 21, 13, "up", "Bellchime Trail")
  L.check(game.world.map.id == "BELLCHIME_TRAIL", "Bellchime Trail")
  local sign = P.talkFacing(game, 22, 12, "up", "the Bell Tower's sign") or {}
  L.check(P.joined(sign):find("Bell Tower", 1, true) ~= nil, "the Bell Tower's sign (%s)", P.joined(sign):sub(1, 80))
  P.shot(game, "bellchime")
  end

  if #P.standIns > 0 then L.say("stand-ins on the way: %s", table.concat(P.standIns, "; ")) end
  L.pass(chained and "chain: the Burned Tower and Morty: the rival, the beasts, the dark floor, the Fog Badge"
    or "The Burned Tower and Morty: the rival, the beasts, a roamer caught, the dark floor, the Fog Badge, Bellchime Trail")
end
