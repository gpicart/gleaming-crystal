-- Phase 21, PR 1: the cart's two radio stations in the running game
-- (docs/dev/phase21-plan.md, cart/runtime/radio/Stations.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/radio.lua
--
--   1. The knob on 11.5: CHILL CHANNEL, a song of its list plays once (to
--      its loop point), the card prints "♪ <title>" and "A: next song".
--   2. A skips to another song of the list.
--   3. B closes the gear and the song goes on; a warp to another map keeps
--      it; the song's end starts the next one.
--   4. A wild battle on the chill station plays the battle's theme; after
--      it the station comes back with its next song.
--   5. The knob on 14.5: BATTLE CHANNEL; a wild battle keeps the station's
--      song.
--   6. Dead air turns it off, and closing the gear brings the map's theme
--      back.
--   (PR 2) The song banner: "♪ <title>" slides in on the map once the gear
--      is closed, and after a map's sign when the song changes; on the
--      day's outbreak route (once Oak told it) the sign is followed by
--      "<Name> outbreak".
--
-- Stand-ins, all logged: the Pokegear's cards, the warps, the party, the
-- wild battles, the song's end (the headless audio device does not drain
-- a song in real time, so "the song is over" is injected once).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Music = require("src.core.Music")

local function shot(game, label) L.U.still(game, L.out .. "/radio-" .. label .. ".png") end
local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

local function onList(list, song)
  for _, row in ipairs(list) do if row[1] == song then return true end end
  return false
end

local function battleScreen(game, previous)
  local screen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle and top ~= previous then screen = top return true end
  end, 600)
  return screen
end

local function finish(game, screen, during)
  for _ = 1, 4000 do
    if game.stack:top() ~= screen then break end
    if during then during() end
    if screen.battle and screen.battle.enemy then screen.battle.enemy.hp = math.min(screen.battle.enemy.hp or 1, 1) end
    if screen.phase == "menu" then
      L.U.tap(game, "a"); L.U.wait(4)
      if screen.phase == "moves" then screen.moveIndex = 1 L.U.tap(game, "a") end
    elseif screen.phase == "learn" or screen.phase == "ask-forget" or screen.phase == "choose-forget" then
      L.U.tap(game, "b")
    else
      L.U.tap(game, "a")
    end
    L.U.wait(2)
  end
  L.check(game.stack:top() ~= screen, "the battle ended")
  L.U.wait(30)
end

local function wildBattle(game, previous)
  local wild = Mon.new(game.data, "PIDGEY", 3, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.hp = wild.maxHp
  L.check(game.world:startBattle({ wild = wild }), "a wild Pidgey battle starts")
  return battleScreen(game, previous)
end

return function(game)
  L.open("radio")
  L.game = game
  L.U.wait(30)
  local data, save, world = game.data, game.save, game.world
  local Screens = require("src.ui.Screens")
  local Stations = cartModule(game, "radio.Stations")
  local Playlists = cartModule(game, "radio.Playlists")
  local lead = Mon.new(data, "TOTODILE", 40)
  lead.moves = { { id = "WATER_GUN", pp = 25, maxPp = 25 } }
  lead.item = nil
  lead.hp = lead.maxHp
  save.party = { lead }
  save.pokegearFlags = { map = true, phone = true, radio = true }
  L.say("stand-in: a party of one, every Pokegear card")
  world:warpToMapId("ROUTE_29", 50, 8, "left")
  L.U.wait(80)
  L.say("stand-in: warped to %s", tostring(world.map and world.map.id))

  local function open()
    return Screens.push(game, "Gen2Pokegear", {
      onClose = function() game.stack:pop() end,
      currentLandmark = world:currentLandmarkId(),
    })
  end
  local function toRadio(gear)
    L.gearOpen(game, gear, "radio")
    L.check(gear:card().id == "radio", "the radio card")
  end
  local function tuneTo(gear, knob)
    gear.tuningKnob = knob - 2
    L.U.tap(game, "up"); L.U.wait(20)
    L.check(gear.tuningKnob == knob, "the knob on %d", knob)
  end
  local function banner(text, frames)
    local seen = false
    L.waitFor("the banner " .. text, function()
      local sgn = world.cartMapSign
      if sgn and sgn.current and sgn.current.name == text and sgn.wy and sgn.wy < 144 then seen = true end
      return seen
    end, frames or 400)
    return seen
  end
  local function view(gear)
    gear:drawPanel()
    return gear.polishedView and gear.polishedView.radio or {}
  end

  -- ------------------------------------------------ 1: the chill station
  local gear = open()
  L.U.wait(20)
  toRadio(gear)
  tuneTo(gear, 44)
  local song = Music.current()
  L.check(onList(Playlists.CHILL, song), "a chill song plays (%s)", tostring(song))
  L.check(Stations.state.on and Stations.state.id == "chill", "the chill station is on")
  local v = view(gear)
  L.check(v.name == "CHILL CHANNEL", "the card's name (%s)", tostring(v.name))
  L.check(v.top == "♪ " .. Playlists.title(song), "the song's line (%s)", tostring(v.top))
  L.check(v.bottom == "A: next song", "the A line (%s)", tostring(v.bottom))
  gear.polishedSig = nil
  L.U.wait(4)
  shot(game, "1-chill")

  -- ------------------------------------------------ 2: A
  L.U.tap(game, "a"); L.U.wait(20)
  local second = Music.current()
  L.check(second ~= song and onList(Playlists.CHILL, second), "A: another chill song (%s)", tostring(second))
  L.check(view(gear).top == "♪ " .. Playlists.title(second), "the line follows")

  -- ------------------------------------------------ 3: the gear closed, a warp, the song's end
  L.gearClose(game, gear, 30)
  L.check(game.stack:top() ~= gear, "B closes the gear")
  L.check(Music.current() == second, "the song goes on (%s)", tostring(Music.current()))
  L.check(banner("♪ " .. Playlists.title(second)), "the song's banner on the map: ♪ %s", Playlists.title(second))
  L.U.wait(20)
  shot(game, "3-banner")
  world:warpToMapId("CHERRYGROVE_CITY", 10, 10, "down")
  L.U.wait(120)
  L.say("stand-in: warped to %s", tostring(world.map and world.map.id))
  L.check(world.map and world.map.id == "CHERRYGROVE_CITY", "in Cherrygrove")
  L.check(Music.current() == second, "a new map keeps the station's song (%s)", tostring(Music.current()))
  local ended = true
  Stations.ended = function() local e = ended ended = false return e end
  L.say("stand-in: the song is over")
  L.U.wait(10)
  Stations.ended = nil
  local third = Music.current()
  L.check(third ~= second and onList(Playlists.CHILL, third), "its end starts the next (%s)", tostring(third))
  L.check(banner("♪ " .. Playlists.title(third)), "its banner after the map's sign")

  -- ------------------------------------------------ 4: a battle on the chill station
  local screen = wildBattle(game)
  L.U.wait(60)
  local inBattle = Music.current()
  L.check(not onList(Playlists.CHILL, inBattle), "the battle plays its theme (%s)", tostring(inBattle))
  finish(game, screen)
  L.U.wait(60)
  local after = Music.current()
  L.check(after == third, "after the battle the station plays the same song again (%s)", tostring(after))
  L.check(Stations.state.on, "still on")

  -- ------------------------------------------------ 5: the battle station
  gear = open()
  L.U.wait(20)
  toRadio(gear)
  L.check(Music.current() == after, "opening the radio card keeps the song")
  tuneTo(gear, 56)
  local bsong = Music.current()
  L.check(onList(Playlists.BATTLE, bsong), "a battle song (%s)", tostring(bsong))
  L.check(view(gear).name == "BATTLE CHANNEL", "the card's name")
  gear.polishedSig = nil
  L.U.wait(4)
  shot(game, "5-battle")
  L.gearClose(game, gear, 30)
  screen = wildBattle(game, screen)
  L.U.wait(60)
  L.check(Music.current() == bsong, "the battle plays with the station (%s)", tostring(Music.current()))
  shot(game, "5-in-battle")
  finish(game, screen)
  L.U.wait(60)
  L.check(onList(Playlists.BATTLE, Music.current()), "after the battle the station plays (%s)",
    tostring(Music.current()))

  -- ------------------------------------------------ 6: dead air
  gear = open()
  L.U.wait(20)
  toRadio(gear)
  -- docs/dev/pokegear-map-radio-plan.md: down jumps to the station
  -- below (CHILL CHANNEL), never to dead air; the knob is set on dead air
  -- by hand to check that leaving there brings the map's theme back.
  tuneTo(gear, 56)
  L.U.tap(game, "down"); L.U.wait(20)
  L.check(gear.tuningKnob == 44, "down from 14.5: CHILL CHANNEL, no dead air between (%d)", gear.tuningKnob)
  gear.tuningKnob = 54
  gear:tuneRadio()
  L.U.wait(20)
  L.check(gear.tuningKnob == 54, "the knob on dead air")
  L.check(not Stations.state.on, "the station is off")
  L.gearClose(game, gear, 60)
  local mapSong = world:mapMusicSong(world.map.id) or data.audio.mapSongs[world.map.id]
  if require("src.world.gen2.FieldMoves").isSurfing(world.playerState) then mapSong = "Music_Surf" end
  L.check(mapSong and Music.current() == mapSong, "the map's theme is back (%s, want %s)", tostring(Music.current()),
    tostring(mapSong))

  -- ------------------------------------------------ 7: the sign's second line
  local Outbreaks = cartModule(game, "Outbreaks")
  local o = Outbreaks.today(save)
  L.check(o, "an outbreak today")
  Outbreaks.record(save).told = o.day
  L.say("stand-in: Oak told today's outbreak (%s on %s)", tostring(o.met), tostring(o.map))
  world:warpToMapId(o.map, 10, 10, "down")
  L.U.wait(10)
  local name = data.pokemon[o.met].name
  local SongBanner = cartModule(game, "ui.SongBanner")
  local line = SongBanner.outbreakText(name)
  L.check(banner(line, 600), "after the route's sign: %s", line)
  L.U.wait(20)
  shot(game, "7-outbreak")

  L.pass("the radio stations: CHILL and BATTLE CHANNEL, A, the gear closed, a warp, the song's end, battles, dead air; the song banner and the outbreak's line")
end
