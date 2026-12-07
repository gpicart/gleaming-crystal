-- Phase 15, PR 3: the four Orange Island gyms (docs/dev/phase15-plan.md;
-- cart/runtime/OrangeGyms.lua, cart/runtime/orange/Gyms.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/orangegyms.lua
--
-- 1. The leaders' classes off the engine's data (index, picture, theme).
-- 2. Cissy on Lightning Island's roof turns a player with no Orange badge
--    away (her trainers fought on the way).
-- 3. Rudy's gym, a new map behind Shamouti's empty Merchant door: walked in
--    through the door, the guide, the statue before and after, the three
--    trainers, Rudy, the Spike Shell Badge and TM Thunder Wave, walked out.
-- 4. Luana's gym, a new map behind Valencia's locked door (opened): the
--    same, the Jade Star Badge and TM Toxic.
-- 5. Danny on Fire Island's roof: his trainers, the Sea Ruby Badge and TM
--    Volt Switch.
-- 6. Cissy again, with three badges: the Coral-Eye Badge and TM Earthquake.
-- 7. Drake on Ice Island's roof (docs/dev/orange-treasures-plan.md, PR 2):
--    with three badges (before Cissy) he names how many; with four, the
--    Skier and the Boarder, Drake, the trophy (RECORDS 2) and three Max
--    Revives.
--
-- Stand-ins, all logged: the party (healed before each leader), the warps
-- to each island (the Seagallop and the sea are shamouti.lua's), the
-- badges.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "orangegyms")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)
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
    for j, id in ipairs(t[2]) do m.moves[j] = mv(id) end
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
  L.open("orangegyms")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local G = module("runtime.OrangeGyms", "leaderScene")
  L.check(G ~= nil, "the cart's OrangeGyms is loaded")
  local D = G.data()
  local function at(id) return game.world.map.id == id end
  local function event(n) return game.world.events:get(n) end
  P.input = function() if game.world.choicebox then return "a" end end

  -- 1. The classes.
  local classes = (data.gen2Trainers or data.trainers).classes
  for i, g in ipairs(D.gyms) do
    local c = classes[g.leader.class]
    L.check(c and c.index == D.FIRST_INDEX + i - 1, "%s's class at $%02X (%s)", g.leader.name,
      D.FIRST_INDEX + i - 1, c and tostring(c.index))
    L.check(c.battleTheme == G.BATTLE_SONG, "%s: the gym battle song (%s)", g.leader.name, tostring(c.battleTheme))
    L.check(c.pic and c.pic:lower():find(g.leader.pic:lower(), 1, true), "%s: %s's picture (%s)",
      g.leader.name, g.leader.pic, tostring(c.pic))
    local pals = data.gen2Palettes or data.palettes
    local pal = pals and pals.trainers
    local function flat(p)
      local out = {}
      for _, c2 in ipairs(p or {}) do out[#out + 1] = type(c2) == "table" and table.concat(c2, ",") or tostring(c2) end
      return table.concat(out, ";")
    end
    local mine, his = pal and pal[g.leader.class], pal and pal[g.leader.pic]
    L.check(mine and his and flat(mine) == flat(his), "%s: %s's battle palette (%s / %s)", g.leader.name,
      g.leader.pic, flat(mine), flat(his))
  end
  local dc = classes[D.champion.leader.class]
  L.check(dc and dc.index == D.champion.index, "Drake's class at $%02X (%s, %s, %s)",
    D.champion.index, dc and tostring(dc.index), dc and tostring(dc.boss), dc and tostring(dc.name))
  L.check(dc and dc.pic and dc.pic:lower():find("pi", 1, true), "Drake: Pi's picture (%s)", dc and tostring(dc.pic))

  -- Chain mode (phase 32, the long run's extras): the run's own party and
  -- badges, after shamouti.lua's crossing.  The islands are still reached
  -- by the warps below: the walk does not reach Shamouti Coast from Warm
  -- Beach (shamouti.lua logs the same stand-in).
  local chained = L.start(game, "orangegyms", {
    badges = K.JOHTO, party = 1, settle = W.settle,
    set = function()
      save.player.badges = save.player.badges or {}
      for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG", "STORM", "MINERAL", "GLACIER", "RISING",
        "BOULDER", "CASCADE", "THUNDER", "RAINBOW", "SOUL", "MARSH", "VOLCANO", "EARTH" }) do
        save.player.badges[b] = true
      end
      save.gleamingOrangeBadges = {}
      game.save.party = strong(data, 90)
      L.say("stand-in: sixteen badges, the team at L90")
    end,
  })
  world, save = game.world, game.save
  L.check(G.badgeCount(save) == 0, "no Orange badge yet (%d)", G.badgeCount(save))
  P.smartMoves = true

  local function gymOf(key)
    for gi, g in ipairs(G.all()) do if g.key == key then return g, gi end end
  end
  -- The roof's landing cell: where its first warp puts the player.
  local function toRoof(id)
    local def = game.data.gen2Maps[id]
    local w = def.warps[1]
    game.world:warpToMapId(id, w.x, w.y + 1, "up"); P.settle(game)
    L.say("stand-in: warped onto %s", id)
    L.check(at(id), "on %s (%s)", id, game.world.map.id)
  end

  local function trainers(key)
    local g, gi = gymOf(key)
    for t, tr in ipairs(g.trainers) do
      local n = D.FIRST_EVENT + (gi - 1) * 3 + t - 1
      if not event(n) then
        -- Through the boss helper (phase 35, PR 1): a loss is tried again,
        -- healed (Lani won on Hard, seed 2, in phase 34's close).
        P.boss(game, tr.name, {
          fight = function()
            local m = P.mark()
            P.talkAt(game, tr.at[1], tr.at[2], tr.name)
            P.settle(game)
            L.say("%s: %s", tr.name, P.joined(P.since(m)):sub(1, 200))
          end,
          won = function() return event(n) end,
        })
      end
      L.check(event(n), "%s: %s beaten (event %d)", key, tr.name, n)
    end
  end

  -- A leader who battles goes through the boss helper (phase 35, PR 1):
  -- a loss is tried again, healed (Cissy won on Hard, seed 1, in phase
  -- 34's close).  The words are read from every try's lines together (the
  -- name is in the first try's, the badge in the one that won).  A leader
  -- who only talks (Cissy before three badges) is talked to once.
  local function leader(key, words, battles)
    local g = gymOf(key)
    local x, y = g.leader.at[1], g.leader.at[2]
    L.check(P.npcAt(game.world, x, y), "%s waits at (%d,%d)", g.leader.name, x, y)
    K.heal(game)
    L.say("stand-in: the party healed before %s (the island's Pokemon Center)", g.leader.name)
    P.shot(game, key .. "-gym")
    local text = ""
    local function talk()
      local m = P.mark()
      P.talkAt(game, x, y, g.leader.name)
      P.settle(game)
      local said = P.joined(P.since(m))
      L.say("%s: %s", g.leader.name, said:sub(1, 400))
      text = text .. " / " .. said
    end
    if battles then
      P.boss(game, g.leader.name, { fight = talk, won = function() return G.hasBadge(save, key) end })
    else
      talk()
    end
    for _, w in ipairs(words) do L.check(text:find(w, 1, true), "%s: the line has %q", g.leader.name, w) end
    return text
  end

  local function won(key, tm, badgeName)
    local g = gymOf(key)
    L.check(G.hasBadge(save, key), "%s: the %s Badge", g.leader.name, badgeName)
    L.check(P.has(game, tm), "%s: %s in the bag", g.leader.name, tm)
    P.shot(game, key .. "-won")
    local m = P.mark()
    P.talkAt(game, g.leader.at[1], g.leader.at[2], g.leader.name .. " after")
    P.settle(game)
    L.say("%s after: %s", g.leader.name, P.joined(P.since(m)):sub(1, 200))
  end

  -- 2. Cissy turns the player away.
  toRoof("LIGHTNING_ISLAND_ROOF")
  local cissy = gymOf("cissy")
  L.check(P.npcAt(game.world, cissy.leader.at[1], cissy.leader.at[2]), "Cissy waits on Lightning Island's roof")
  local refused = leader("cissy", { "Only 0 Orange" })
  L.check(not G.hasBadge(save, "cissy"), "no badge from Cissy yet")
  L.check(not refused:find("Coral", 1, true), "and no battle")

  -- 3. Rudy's gym, through Shamouti's Merchant door.
  game.world:warpToMapId("SHAMOUTI_ISLAND", 10, 14, "up"); P.settle(game)
  L.say("stand-in: warped onto Shamouti Island")
  local sm = P.mark()
  P.talkFacing(game, 10, 13, "up", "the gym sign")
  L.check(P.joined(P.since(sm)):find("SHAMOUTI", 1, true), "Shamouti's gym sign (%s)", P.joined(P.since(sm)))
  P.goTo(game, "SHAMOUTI_GYM")
  L.check(at("SHAMOUTI_GYM"), "walked into Shamouti Gym (%s)", game.world.map.id)
  P.shot(game, "rudy-door")
  local rudyMap = gymOf("rudy").map
  local gm = P.mark()
  P.talkAt(game, rudyMap.guide[1], rudyMap.guide[2], "the guide")
  L.check(P.joined(P.since(gm)):find("Rudy", 1, true), "the guide speaks of Rudy")
  local st = P.mark()
  P.talkFacing(game, rudyMap.statues[1][1], rudyMap.statues[1][2], "up", "the statue")
  local before = P.joined(P.since(st))
  L.check(before:find("RUDY", 1, true) and not before:find("WINNING", 1, true), "the statue before (%s)", before)
  trainers("rudy")
  leader("rudy", { "Rudy", "Spike", "Thunder Wave" }, true)
  won("rudy", "TM_THUNDER_WAVE", "Spike Shell")
  st = P.mark()
  P.talkFacing(game, rudyMap.statues[1][1], rudyMap.statues[1][2], "up", "the statue")
  L.check(P.joined(P.since(st)):find("WINNING", 1, true), "the statue after")
  P.goTo(game, "SHAMOUTI_ISLAND")
  L.check(at("SHAMOUTI_ISLAND"), "walked out onto Shamouti Island (%s)", game.world.map.id)

  -- 4. Luana's gym, behind Valencia's opened door.
  game.world:warpToMapId("VALENCIA_ISLAND", 13, 7, "up"); P.settle(game)
  L.say("stand-in: warped onto Valencia Island")
  P.goTo(game, "VALENCIA_GYM")
  L.check(at("VALENCIA_GYM"), "walked into Valencia Gym (%s)", game.world.map.id)
  P.shot(game, "luana-door")
  trainers("luana")
  leader("luana", { "Luana", "Jade Star", "Toxic" }, true)
  won("luana", "TM_TOXIC", "Jade Star")
  P.goTo(game, "VALENCIA_ISLAND")
  L.check(at("VALENCIA_ISLAND"), "walked out onto Valencia Island (%s)", game.world.map.id)

  -- 5. Danny on Fire Island's roof.
  toRoof("FIRE_ISLAND_ROOF")
  trainers("danny")
  leader("danny", { "Danny", "Sea Ruby", "Volt Switch" }, true)
  won("danny", "TM_VOLT_SWITCH", "Sea Ruby")

  -- 7a. Drake with three badges: how many, no battle.
  toRoof("ICE_ISLAND_ROOF")
  local drake = gymOf("drake")
  L.check(P.npcAt(game.world, drake.leader.at[1], drake.leader.at[2]), "Drake waits on Ice Island's roof")
  local notYet = leader("drake", { "You have 3" })
  L.check(not G.isChampion(save) and not notYet:find("trophy", 1, true), "no battle with three badges")

  -- 6. Cissy, with three badges.
  toRoof("LIGHTNING_ISLAND_ROOF")
  trainers("cissy")
  leader("cissy", { "Cissy", "Coral-Eye", "Earthquake" }, true)
  won("cissy", "TM_EARTHQUAKE", "Coral-Eye")
  L.check(G.badgeCount(save) == 4, "four Orange badges (%d)", G.badgeCount(save))

  -- 7b. Drake with four: his two trainers, then him.
  toRoof("ICE_ISLAND_ROOF")
  trainers("drake")
  local m7 = P.mark()
  K.heal(game)
  P.shot(game, "drake-roof")
  P.boss(game, "Drake", {
    fight = function()
      P.talkAt(game, drake.leader.at[1], drake.leader.at[2], "Drake")
      P.settle(game)
    end,
    won = function() return G.isChampion(save) end,
  })
  local said = P.joined(P.since(m7))
  L.say("Drake: %s", said:sub(1, 400))
  L.check(G.isChampion(save), "Drake beaten: the champion's mark")
  L.check(said:find("trophy", 1, true), "the trophy's line")
  L.check(P.has(game, "MAX_REVIVE"), "Max Revives in the bag")
  local Records = module("runtime.Records", "compute2")
  L.check(Records and Records.compute2(save).drake, "RECORDS 2's DRAKE")
  L.check(G.badgeCount(save) == 4, "still four badges (%d)", G.badgeCount(save))
  P.shot(game, "drake-won")

  L.pass((chained and "chain: " or "") .. "Orange gyms: Rudy, Luana, Danny and Cissy (who waited for the other three), and Drake")
end
