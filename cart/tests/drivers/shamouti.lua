-- Phase 14, PR 2: the Seagallop and Shamouti (docs/dev/phase14-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/shamouti.lua
--
-- 1. Vermilion's Seagallop gate: the sailor sails to Shamouti with the
--    Orange Ticket (the departure and arrival scenes).
-- 2. Shamouti Island: the Pokemon Center, the hotel and its artist's
--    trendy phrase, the Tourist Center, the house, the merchant.
-- 3. The beaches: Beautiful Beach and its villa, Rocky Beach and its
--    house, Shamouti Tunnel to Warm Beach and its shack and house.
-- 4. Shamouti Coast by Surf to the three islands and their roofs.
-- 5. Noisy Forest's lost Pikablu and the way to the Shrine Ruins.
-- 6. The Pokegear's third map, and back to Vermilion by the ferry.
--
-- Stand-ins, all logged: the party, the League beaten, the badges, the
-- flight to Vermilion, the clock.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "shamouti")
local K = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/kanto.lua")(L)

local EV = {
  GOT_ORANGE_TICKET = 350,
}

return function(game)
  L.open("shamouti")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local function text(m) return P.joined(P.since(m)) end
  local function short(s, n) return (s:gsub("\n", " ")):sub(1, n or 300) end
  local function at(id) return game.world.map.id == id end
  P.input = function() if game.world.choicebox then return "a" end end
  local S = K.sea(game, W, P)
  local okItems, Items = pcall(require, "mods.gleaming_crystal.runtime.Items")
  local function itemId(id) return okItems and Items.engineId and Items.engineId(id) or id end

  -- The islands' mazes: warps (and holes) back into the same map.  A plan
  -- first, over the cells each warp lands on (the walk's BFS from each), then
  -- the warps taken.  True once on `to`.
  local function mazeOnce(to)
    local world = game.world
    local here, def, p = world.map.id, world.map.def, world.player
    local sx, sy = p.cellX, p.cellY
    local key = function(x, y) return x .. "," .. y end
    local prev, queue, head, goal = { [key(sx, sy)] = false }, { { sx, sy } }, 1, nil
    while queue[head] and not goal do
      local node = queue[head]; head = head + 1
      p.cellX, p.cellY = node[1], node[2]
      for _, w in ipairs(def.warps or {}) do
        local dest = w.map or w.destMap
        -- A hole's landing is a warp of no warp tile: one way only.
        if not (w.x == node[1] and w.y == node[2]) and world.map:isWarpTileCell(w.x, w.y)
            and P.reachable(world, w) then
          if dest == to then
            goal = { w = w, from = node }
            break
          elseif dest == here then
            local a = def.warps[w.destWarp]
            if a and prev[key(a.x, a.y)] == nil then
              prev[key(a.x, a.y)] = { w = w, from = node }
              queue[#queue + 1] = { a.x, a.y }
            end
          end
        end
      end
    end
    p.cellX, p.cellY = sx, sy
    if not goal then return false end
    local path, step = { goal.w }, prev[key(goal.from[1], goal.from[2])]
    while step do
      table.insert(path, 1, step.w)
      step = prev[key(step.from[1], step.from[2])]
    end
    L.say("the maze of %s to %s: %d warps", here, to, #path)
    for i, w in ipairs(path) do
      P.takeWarp(game, w, i == #path and to or here)
    end
    return game.world.map.id == to
  end
  -- Again from where a wild battle left the walk.
  local function maze(to)
    local here = game.world.map.id
    for _ = 1, 5 do
      if mazeOnce(to) or game.world.map.id ~= here then break end
    end
    return game.world.map.id == to
  end
  local function goTo(to)
    K.cutTrees(game, W, P)
    K.smashRocks(game, W, P)
    return S.goTo(to)
  end

  local function leave(dir, to, opts) return K.leave(game, W, P, dir, to, opts) end

  -- Chain mode (phase 32, the long run's extras): from Red's save, where
  -- the party, the League and the badges are the run's own.
  local chained = L.start(game, "shamouti", {
    badges = K.JOHTO, party = 1, settle = W.settle,
    set = function()
      K.party(game)
      K.afterHallOfFame(game)
      K.badges(save, K.KANTO)
    end,
  })
  save = game.save
  local standInsBefore = #P.standIns

  -- 1. The crossing.
  P.flyTo(game, "SPAWN_VERMILION", "VERMILION_CITY", 10, 6, "up", "Vermilion")
  goTo("SEAGALLOP_FERRY_VERMILION_GATE")
  local m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  L.say("the ferry: %s", short(text(m), 600))
  L.check(P.has(game, "ORANGETICKET"), "the Orange Ticket")
  L.check(at("SEAGALLOP_FERRY_SHAMOUTI_GATE"), "sailed to Shamouti's gate (%s)", game.world.map.id)
  P.shot(game, "shamouti-gate")
  goTo("BEAUTIFUL_BEACH")
  L.check(at("BEAUTIFUL_BEACH"), "Beautiful Beach (%s)", game.world.map.id)
  P.shot(game, "beautiful-beach")
  leave("left", "SHAMOUTI_ISLAND")
  L.check(at("SHAMOUTI_ISLAND"), "Shamouti Island (%s)", game.world.map.id)
  L.say("on Shamouti: %s at (%d,%d)",
    tostring(game.world.playerState), game.world.player.cellX, game.world.player.cellY)
  P.shot(game, "shamouti-island")

  -- The battles' songs (PlayBattleMusic by region).
  local songs = {}
  local World = require("src.world.gen2.World")
  local playBattleMusic = World.playBattleMusic
  World.playBattleMusic = function(self, opts)
    local song = playBattleMusic(self, opts)
    local who = opts and (opts.trainer and opts.trainer.classId or opts.wild and opts.wild.species) or "?"
    songs[#songs + 1] = { map = self.map and self.map.id, who = who, song = song }
    return song
  end

  -- 2. Shamouti Island.
  goTo("SHAMOUTI_POKECENTER_1F")
  L.check(at("SHAMOUTI_POKECENTER_1F"), "the Pokemon Center (%s)", game.world.map.id)
  P.nurse(game)
  P.shot(game, "pokecenter")
  goTo("SHAMOUTI_ISLAND")

  -- The hotel's artist: "no", then the trendy phrase typed on the naming
  -- screen (Crys: the same keys as naming.lua's).
  goTo("SHAMOUTI_HOTEL_1F")
  L.check(at("SHAMOUTI_HOTEL_1F"), "the hotel (%s)", game.world.map.id)
  local NamingScreen = require("src.ui.gen2.NamingScreen")
  local keys = { "right", "right", "a", "down", "right", "right", "right", "right", "right", "right", "a",
    "down", "left", "left", "a", "left", "left", "left", "left", "left", "left", "a", "start", "a" }
  local naming
  P.input = function(top)
    if top and getmetatable(top) == NamingScreen then
      if not naming then
        naming = top
        L.say("the naming screen: %s, %s letters", tostring(top.cartLabel), tostring(top.maxLength))
        P.shot(game, "trendy")
      end
      return table.remove(keys, 1) or "a"
    end
    if game.world.choicebox then return "b" end
  end
  m = P.mark()
  P.talkAt(game, 2, 4, "the artist")
  P.settle(game)
  P.input = function() if game.world.choicebox then return "a" end end
  L.say("the artist: %s", short(text(m), 500))
  L.check(naming ~= nil, "the artist opens the naming screen")
  L.check(naming and naming.cartLabel == "What's trendy?", "its prompt (%s)", tostring(naming and naming.cartLabel))
  L.check(save.trendyPhrase == "Crys", "the trendy phrase is kept (%s)", tostring(save.trendyPhrase))
  local TextBox = require("src.render.TextBox")
  local function shown(mk) return TextBox.substitute(game, text(mk)) or "" end
  L.say("the artist, as shown: %s", short(shown(m), 300))
  L.check(shown(m):find("Crys is") ~= nil, "<TRENDY> in the artist's text")
  local flag = game.world:engineFlagId("ENGINE_CHANGED_TRENDY_PHRASE")
  L.check(flag and game.world:engineFlag(flag), "ENGINE_CHANGED_TRENDY_PHRASE (%s)", tostring(flag))
  m = P.mark()
  P.talkAt(game, 5, 4, "the cooltrainer")
  L.check(shown(m):find("So Crys is") ~= nil, "<TRENDY> in another's text (%s)", short(shown(m), 120))

  -- The Oasis Restaurant: 5000 for the meal, once a day.
  if save.player.money < 5000 then
    save.player.money = 20000
    L.say("stand-in: 20000 money")
  end
  local money = save.player.money
  goTo("SHAMOUTI_HOTEL_RESTAURANT")
  P.settle(game)
  L.say("the restaurant: %d -> %d", money, save.player.money)
  L.check(save.player.money == money - 5000, "the meal costs 5000 (%d -> %d)", money, save.player.money)
  local meal = game.world:engineFlagId("ENGINE_SHAMOUTI_RESTAURANT_CHALLENGE")
  L.check(meal and game.world:engineFlag(meal), "ENGINE_SHAMOUTI_RESTAURANT_CHALLENGE")
  P.shot(game, "restaurant")
  goTo("SHAMOUTI_HOTEL_1F")
  L.check(at("SHAMOUTI_HOTEL_1F"), "out of the restaurant (%s)", game.world.map.id)
  goTo("SHAMOUTI_HOTEL_2F"); goTo("SHAMOUTI_HOTEL_3F")
  L.check(at("SHAMOUTI_HOTEL_3F"), "the hotel's third floor (%s)", game.world.map.id)
  goTo("SHAMOUTI_HOTEL_2F"); goTo("SHAMOUTI_HOTEL_1F"); goTo("SHAMOUTI_ISLAND")

  -- The houses, and the bazaar's merchant (MARTTYPE_BAZAAR).
  -- The Merchant's empty building is Rudy's gym with gpicart's extras (phase
  -- 15, OrangeGyms.lua; orangegyms.lua walks in).
  local houses = { "SHAMOUTI_TOURIST_CENTER", "SHAMOUTI_HOUSE" }
  if not game.data.gen2Maps.SHAMOUTI_GYM then houses[#houses + 1] = "SHAMOUTI_MERCHANT" end
  for _, id in ipairs(houses) do
    goTo(id)
    L.check(at(id), "into %s (%s)", id, game.world.map.id)
    goTo("SHAMOUTI_ISLAND")
  end
  local mart
  P.input = function(top)
    if top and top.martType then mart = mart or top return "b" end
    if game.world.choicebox then return "a" end
  end
  P.talkAt(game, 9, 16, "the bazaar")
  P.settle(game)
  P.input = function() if game.world.choicebox then return "a" end end
  L.check(mart and mart.martType == "BAZAAR", "the bazaar's mart (%s)", tostring(mart and mart.martType))

  -- The Alolan Exeggutor before the tunnel: the Poke Flute channel.
  local expn = game.world:engineFlagId("ENGINE_EXPN_CARD", 3)
  if expn and not game.world:engineFlag(expn) then
    game.world:setEngineFlag(expn, true)
    L.say("stand-in: the EXPN Card")
  end
  save.pokegearFlags = save.pokegearFlags or {}
  if not (save.pokegearFlags.map and save.pokegearFlags.phone and save.pokegearFlags.radio) then
    save.pokegearFlags.map, save.pokegearFlags.phone, save.pokegearFlags.radio = true, true, true
    L.say("stand-in: the Pokegear's cards")
  end
  P.walkTo(game, 16, 9)
  P.shot(game, "exeggutor")
  local song = K.flute(game, P)
  L.check(song == "Music_PokeFluteChannel", "the Poke Flute plays on Shamouti (%s)", tostring(song))
  m = P.mark()
  P.talkFacing(game, 16, 8, "up", "the Exeggutor")
  P.settle(game)
  L.say("the Exeggutor: %s", short(text(m), 300))
  L.check(not P.npcAt(game.world, 16, 8), "the Exeggutor woke and was fought")

  -- 3. The beaches.
  leave("right", "BEAUTIFUL_BEACH")
  game.world.clockHour = 14
  L.say("stand-in: the clock at 14:00 (Darach and Caitlin's hours)")
  goTo("BEAUTIFUL_BEACH_VILLA")
  L.check(at("BEAUTIFUL_BEACH_VILLA"), "the villa (%s)", game.world.map.id)
  m = P.mark()
  P.talkAt(game, 5, 4, "Darach")
  L.say("Darach: %s", short(text(m), 200))
  P.shot(game, "villa")
  game.world.clockHour = nil
  goTo("BEAUTIFUL_BEACH")
  leave("left", "SHAMOUTI_ISLAND")
  leave("up", "ROCKY_BEACH")
  L.check(at("ROCKY_BEACH"), "Rocky Beach (%s)", game.world.map.id)
  P.shot(game, "rocky-beach")
  goTo("ROCKY_BEACH_HOUSE")
  L.check(at("ROCKY_BEACH_HOUSE"), "Rocky Beach's house (%s)", game.world.map.id)
  goTo("ROCKY_BEACH")

  -- 5. Noisy Forest's lost Pikablu and the way to the Shrine Ruins.
  goTo("NOISY_FOREST")
  L.check(at("NOISY_FOREST"), "Noisy Forest (%s)", game.world.map.id)
  P.shot(game, "noisy-forest")
  -- The lost Pikablu (Rocky Beach's boy told of it) sits in the way to the
  -- ruins: found, it goes home, and its owner gives the Odd Souvenir.
  m = P.mark()
  P.talkAt(game, 24, 31, "the Pikablu")
  P.settle(game)
  L.say("the Pikablu: %s", short(text(m), 300))
  L.check(P.has(game, itemId("ODD_SOUVENIR")), "the Odd Souvenir")
  L.check(not P.npcAt(game.world, 24, 31), "the Pikablu went home")
  goTo("SHAMOUTI_SHRINE_RUINS")
  L.check(at("SHAMOUTI_SHRINE_RUINS"), "the Shrine Ruins (%s)", game.world.map.id)
  P.shot(game, "shrine-ruins")
  goTo("NOISY_FOREST"); goTo("ROCKY_BEACH")
  leave("down", "SHAMOUTI_ISLAND")

  -- The tunnel to Warm Beach.
  goTo("SHAMOUTI_TUNNEL")
  L.check(at("SHAMOUTI_TUNNEL"), "Shamouti Tunnel (%s)", game.world.map.id)
  P.shot(game, "tunnel")
  goTo("WARM_BEACH")
  L.check(at("WARM_BEACH"), "Warm Beach (%s)", game.world.map.id)
  P.shot(game, "warm-beach")
  for _, id in ipairs({ "WARM_BEACH_SHACK", "WARM_BEACH_HOUSE" }) do
    goTo(id)
    L.check(at(id), "into %s (%s)", id, game.world.map.id)
    goTo("WARM_BEACH")
  end

  -- 4. Shamouti Coast by Surf, the three islands and their roofs.
  leave("down", "SHAMOUTI_COAST")
  L.check(at("SHAMOUTI_COAST"), "Shamouti Coast (%s)", game.world.map.id)
  P.shot(game, "coast")

  local Music = require("src.core.Music")
  L.say("surfing on the coast: %s, %s", tostring(game.world.playerState), tostring(Music.current()))
  L.check(Music.current() == "Music_SurfRSE", "Ruby/Sapphire's surf song (%s)", tostring(Music.current()))
  for _, isle in ipairs({ "FIRE_ISLAND", "ICE_ISLAND", "LIGHTNING_ISLAND" }) do
    goTo(isle)
    L.check(at(isle), "%s (%s)", isle, game.world.map.id)
    P.shot(game, isle:lower())
    local roof = isle .. "_ROOF"
    maze(roof)
    L.check(at(roof), "%s (%s)", roof, game.world.map.id)
    P.shot(game, roof:lower())
    goTo(isle)
    maze("SHAMOUTI_COAST")
    L.check(at("SHAMOUTI_COAST"), "back on the coast from %s (%s)", isle, game.world.map.id)
    -- The islands' caves wear the party down before the next swim (seed 1
    -- lost to Swimmer Ashe on the way to Lightning Island).
    K.heal(game)
    L.say("stand-in: the party healed after %s", isle)
  end

  -- The songs: every island battle to the Orange Islands' own.
  local orange = 0
  for _, s in ipairs(songs) do
    L.say("battle on %s: %s to %s", tostring(s.map), tostring(s.who), tostring(s.song))
    if s.song == "Music_TrainerBattleSM" or s.song == "Music_WildBattleSM" then orange = orange + 1 end
  end
  L.check(orange > 0, "the islands' battles play Sun and Moon's songs (%d of %d)", orange, #songs)
  World.playBattleMusic = playBattleMusic

  -- 6. The Pokegear's third map, and home by the ferry.
  P.flyTo(game, "SPAWN_SHAMOUTI", "SHAMOUTI_ISLAND", 21, 14, "down", "Shamouti Island")
  local Screens = require("src.ui.Screens")
  local gear = Screens.push(game, "Gen2Pokegear", {
    onClose = function() game.stack:pop() end,
    currentLandmark = game.world:currentLandmarkId(),
  })
  L.U.wait(20)
  L.gearOpen(game, gear, "map")
  L.U.wait(20)
  local region = gear.polishedView and gear.polishedView.mapRegion or gear.mapRegion
  L.say("the Pokegear's map: %s, %s", tostring(gear:card().id), tostring(region))
  P.shot(game, "pokegear-map")
  L.gearClose(game, gear, 30)
  -- The beach's west strip is fenced off from the gate by buoys: by sea
  -- from the island's south-east.
  leave("right", "BEAUTIFUL_BEACH", { sea = true, last = true })
  goTo("SEAGALLOP_FERRY_SHAMOUTI_GATE")
  m = P.mark()
  P.talkAt(game, 6, 4, "the ferry's sailor")
  P.settle(game)
  L.say("the ferry home: %s", short(text(m), 400))
  L.check(at("SEAGALLOP_FERRY_VERMILION_GATE"), "sailed back to Vermilion's gate (%s)", game.world.map.id)

  -- The ticket menus: Orange and Mystic, then all three (B: Cancel).
  local ScriptMenu = require("src.ui.gen2.ScriptMenu")
  local function menuOf()
    local items
    P.input = function(top)
      if top and getmetatable(top) == ScriptMenu then
        items = items or top.items
        return "b"
      end
      if game.world.choicebox then return "b" end
    end
    P.talkAt(game, 6, 4, "the ferry's sailor")
    P.settle(game)
    local names = {}
    for _, it in ipairs(items or {}) do names[#names + 1] = type(it) == "table" and (it.text or it.label or it.name) or tostring(it) end
    return table.concat(names, "/")
  end
  local tickets = { mystic = save.inventory[itemId("MYSTICTICKET")], sea = save.inventory[itemId("OLD_SEA_MAP")] }
  if not tickets.mystic then
    save.inventory[itemId("MYSTICTICKET")] = 1
    L.say("stand-in: the Mystic Ticket")
  end
  -- The run may hold the Old Sea Map already: put aside for the menu of two.
  save.inventory[itemId("OLD_SEA_MAP")] = nil
  local two = menuOf()
  L.say("two tickets: %s", two)
  L.check(two:find("Shamouti") and two:find("Navel") and two:find("Cancel") and not two:find("Faraway"),
    "Orange and Mystic (%s)", two)
  save.inventory[itemId("OLD_SEA_MAP")] = tickets.sea or 1
  if not tickets.sea then L.say("stand-in: the Old Sea Map") end
  local three = menuOf()
  L.say("three tickets: %s", three)
  L.check(three:find("Shamouti") and three:find("Navel") and three:find("Faraway"), "the three tickets (%s)", three)
  L.check(at("SEAGALLOP_FERRY_VERMILION_GATE"), "Cancel stays (%s)", game.world.map.id)
  save.inventory[itemId("MYSTICTICKET")], save.inventory[itemId("OLD_SEA_MAP")] = tickets.mystic, tickets.sea
  P.input = nil

  L.say("stand-ins: %s", #P.standIns > 0 and table.concat(P.standIns, "; ") or "none")
  L.check(#P.standIns == standInsBefore, "no stand-in on the way")
  L.pass((chained and "chain: " or "") .. "the Seagallop and Shamouti")
end
