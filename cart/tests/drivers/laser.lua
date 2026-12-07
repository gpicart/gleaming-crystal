-- Phase 15, PR 2: Laser, the second of gpicart's extra rivals
-- (docs/dev/phase15-plan.md; cart/runtime/Rivals.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/laser.lua
--
-- His class, picture, palette and theme read off the engine's data, then
-- each of his five battles from its moment of the story (the ROM's events
-- and the Rising Badge set as stand-ins): the player warped next to the
-- trigger cells and walked onto one, Laser walking up from three or more
-- cells away with Zinnia's encounter song playing first, his lines, the
-- battle won, the flag set and Laser gone.
-- Route 33 is also seen with Morty beaten (lapsed) and Blackthorn with
-- Clair beaten but no badge yet (Laser not there).
--
-- Stand-ins, all logged: the parties, the badges and the ROM's events of
-- each moment, the warps to each map (the story drivers walk the way).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "laser")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function strong(data, level)
  local a = Mon.new(data, "TYPHLOSION", level)
  a.moves = { mv("FLAMETHROWER"), mv("EARTHQUAKE", 10), mv("CRUNCH"), mv("THUNDERPUNCH") }
  local b = Mon.new(data, "FERALIGATR", level)
  b.moves = { mv("SURF"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("ICE_PUNCH") }
  local c = Mon.new(data, "TYRANITAR", level)
  c.moves = { mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("STONE_EDGE", 5), mv("FIRE_PUNCH") }
  if level < 80 then return { a, b, c } end
  local d = Mon.new(data, "MACHAMP", level)
  d.moves = { mv("CLOSE_COMBAT", 5), mv("STONE_EDGE", 5), mv("KNOCK_OFF"), mv("BULLET_PUNCH") }
  local e = Mon.new(data, "GENGAR", level)
  e.moves = { mv("SHADOW_BALL"), mv("SLUDGE_BOMB"), mv("THUNDERBOLT"), mv("FOCUS_BLAST", 5) }
  local f = Mon.new(data, "STARMIE", level)
  f.moves = { mv("SURF"), mv("THUNDERBOLT"), mv("ICE_BEAM"), mv("PSYCHIC_M") }
  return { a, b, c, d, e, f }
end

local function rivalsModule()
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#"runtime.Rivals") == "runtime.Rivals" and type(value) == "table"
        and value.byKey then
      return value
    end
  end
end

return function(game)
  L.open("laser")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local Rivals = rivalsModule()
  L.check(Rivals and not Rivals.state.off, "the cart's Rivals is loaded and on")
  local laser = Rivals.byKey("laser")
  L.check(laser ~= nil, "Laser is one of the rivals")

  -- The class.
  local classes = (data.gen2Trainers or data.trainers).classes
  local class = classes.LASER
  L.check(class and class.index == 0xE9, "the LASER class at $E9 (%s)", class and tostring(class.index))
  L.check(class.pic and class.pic:find("walker", 1, true), "with the Walker's picture (%s)", tostring(class.pic))
  L.check(class.battleTheme == "Music_ZinniaBattleORAS", "and Zinnia's battle theme")
  L.check(#(class.trainers or {}) == 5, "five parties")
  local pals = data.gen2Palettes or data.palettes
  local pal = pals and pals.trainers and pals.trainers.LASER
  L.check(pal and pal[2] and pal[2][3] == 181, "his battle palette, the jacket in purple (%s)",
    pal and pal[2] and table.concat(pal[2], ",") or "none")

  save.player.badges = save.player.badges or {}
  save.gleamingRivals = {}
  local function events(list, on)
    for _, n in ipairs(list) do game.world.events:set(n, on) end
  end
  local function present(n)
    local b = laser.battles[n]
    return P.npcAt(game.world, b.at[1], b.at[2]) ~= nil
  end

  -- The songs the scene plays, in order.
  local songs = {}
  local playMusic = Rivals.playMusic
  Rivals.playMusic = function(w, label)
    songs[#songs + 1] = label
    return playMusic(w, label)
  end

  -- The battle song each battle opens to: Zinnia's, then Sinnoh's
  -- champion theme from Blackthorn, the last before the League, on
  -- (gpicart, 2026-11-30).
  local World = require("src.world.gen2.World")
  local playBattleMusic = World.playBattleMusic
  local battleSong
  World.playBattleMusic = function(self, opts)
    local song = playBattleMusic(self, opts)
    battleSong = song
    return song
  end

  -- Where Laser stands when the battle opens, and a shot of it.
  -- The player's cell too: since the first step starts his battle, he can
  -- meet the player on the way to `cell`.
  local npc, metAt, playerAt, intros = nil, {}, {}, 0
  local opened = {}
  P.input = function(top)
    if top and top.battle and not opened[top.battle] then
      opened[top.battle] = true
      intros = intros + 1
      metAt[intros] = npc and { npc.cellX, npc.cellY }
      local pl = game.world.player
      playerAt[intros] = { pl.cellX, pl.cellY }
      L.U.wait(150)
      P.shot(game, "intro-" .. intros)
    end
  end

  local moments = {
    { n = 1, map = "ROUTE_33", from = { 12, 12 }, cell = { 12, 11 }, events = {}, level = 30,
      words = { "Name's Laser", "called Cap", "never ended", "Don't fall", "My number", "registered" } },
    { n = 2, map = "OLIVINE_LIGHTHOUSE_1F", from = { 10, 15 }, cell = { 10, 16 }, events = { 740, 741, 742, 743 },
      level = 40, words = { "at the gate", "He stalls", "Don't fall" } },
    { n = 3, map = "CLIFF_CAVE", from = { 3, 4 }, cell = { 5, 4 }, events = { 744, 745 }, level = 50,
      repel = true, words = { "like him", "Annoying", "Don't fall" } },
    { n = 4, map = "BLACKTHORN_CITY", from = { 14, 15 }, cell = { 14, 14 }, events = { 746, 747 }, level = 80,
      badges = { "ZEPHYR", "HIVE", "PLAIN", "FOG", "MINERAL", "STORM", "GLACIER", "RISING" },
      words = { "Back from the Den", "Cap would call", "League" } },
    { n = 5, map = "LAVENDER_TOWN", from = { 10, 17 }, cell = { 10, 15 }, events = { 73 }, level = 100,
      words = { "my town", "back in", "earned it" } },
  }
  for _, mo in ipairs(moments) do
    P.smartMoves = mo.level >= 80 or nil
    events(mo.events, true)
    for _, b in ipairs(mo.badges or {}) do save.player.badges[b] = true end
    game.save.party = strong(data, mo.level)
    L.say("stand-in: events %s, the team at L%d", table.concat(mo.events, ","), mo.level)
    if mo.repel then
      L.say("stand-in: a repel for the cave")
      game.save.repelSteps = 99999
    end

    if mo.n == 4 then
      -- Clair beaten, no badge yet: Blackthorn is not his moment.
      save.player.badges.RISING = nil
      game.world:warpToMapId(mo.map, mo.from[1], mo.from[2], "up"); P.settle(game)
      L.check(not present(4), "Clair beaten but no Rising Badge: Laser is not in Blackthorn")
      L.check(not Rivals.active(laser, 4, Rivals.envFor(game.world, game.save)), "and his battle 4 is not active")
      save.player.badges.RISING = true
      game.world:warpToMapId("ROUTE_33", 12, 12, "up"); P.settle(game)

      -- Flown off with the badge: he waits on Route 26 too, up the path
      -- past the heal house (gpicart, 2026-11-30), the same battle.
      local also = laser.battles[4].also
      game.world:warpToMapId("ROUTE_26", 9, 54, "up"); P.settle(game)
      L.check(P.npcAt(game.world, also.at[1], also.at[2]) ~= nil, "battle 4: Laser waits on Route 26 too")
      P.shot(game, "before-4-route26")
      songs, battleSong = {}, nil
      local m26 = P.mark()
      P.walkTo(game, 9, 51)
      P.through(game, "Laser 4 on Route 26")
      P.settle(game)
      local text26 = P.joined(P.since(m26))
      L.say("battle 4 on Route 26: %s", text26:sub(1, 300))
      L.check(text26:find("Back from the Den", 1, true), "battle 4 on Route 26: his Blackthorn line")
      L.check(Rivals.won(game.save, laser, 4), "battle 4 won on Route 26")
      L.check(battleSong == laser.music.summit, "battle 4 on Route 26: to %s (%s)", laser.music.summit,
        tostring(battleSong))
      L.check(P.npcAt(game.world, also.at[1], also.at[2]) == nil, "battle 4: Laser gone from Route 26")
      game.world:warpToMapId(mo.map, mo.from[1], mo.from[2], "up"); P.settle(game)
      L.check(not present(4), "and fought there: not in Blackthorn either")
      -- Back to unfought, for Blackthorn's own battle.
      game.save.gleamingRivals.laser[4] = nil
      game.save.party = strong(data, mo.level)
      game.world:warpToMapId("ROUTE_33", 12, 12, "up"); P.settle(game)
    end

    game.world:warpToMapId(mo.map, mo.from[1], mo.from[2], "up"); P.settle(game)
    L.check(present(mo.n), "battle %d: Laser waits on %s", mo.n, mo.map)
    local b = laser.battles[mo.n]
    npc = P.npcAt(game.world, b.at[1], b.at[2])
    P.shot(game, "before-" .. mo.n)
    songs, battleSong = {}, nil
    local m = P.mark()
    P.walkTo(game, mo.cell[1], mo.cell[2])
    P.through(game, "Laser " .. mo.n)
    P.settle(game)
    local text = P.joined(P.since(m))
    L.say("battle %d: %s", mo.n, text:sub(1, 300))
    L.say("battle %d songs: %s", mo.n, table.concat(songs, ", "))
    for _, w in ipairs(mo.words) do
      L.check(text:find(w, 1, true), "battle %d: his line has %q", mo.n, w)
    end
    L.check(songs[1] == "Music_ZinniaEncounterORAS", "battle %d: Zinnia's encounter song first (%s)", mo.n,
      tostring(songs[1]))
    local wantSong = mo.n >= laser.music.summitFrom and laser.music.summit or laser.music.battle
    L.check(battleSong == wantSong, "battle %d: the battle to %s (%s)", mo.n, wantSong, tostring(battleSong))
    local at, pat = metAt[intros], playerAt[intros]
    local near = at and pat and math.abs(at[1] - pat[1]) + math.abs(at[2] - pat[2]) == 1
    local walked = at and (at[1] ~= b.at[1] or at[2] ~= b.at[2])
    L.check(near and walked, "battle %d: he walked up next to the player (%s from %d,%d)", mo.n,
      at and (at[1] .. "," .. at[2]) or "?", b.at[1], b.at[2])
    L.check(Rivals.won(game.save, laser, mo.n), "battle %d won", mo.n)
    L.check(not present(mo.n) and game.world.map.id == mo.map, "battle %d: Laser gone, still on %s",
      mo.n, game.world.map.id)

    -- His number after the first battle (rival-phone-plan.md, PR 2), once.
    local Phone = require("src.core.gen2.Phone")
    L.check(Phone.hasContact(game.save, 61), "battle %d: his number is in the book", mo.n)
    if mo.n > 1 then
      L.check(not text:find("My number", 1, true), "battle %d: no number box again", mo.n)
    end
    if mo.n == 1 then
      -- With the flag cleared and Morty beaten, Route 33's battle has lapsed.
      game.save.gleamingRivals.laser = nil
      events({ 743 }, true)
      game.world:warpToMapId("ROUTE_33", 12, 12, "up"); P.settle(game)
      L.check(not present(1), "Morty beaten before meeting him: Route 33's battle has lapsed")
      events({ 743 }, false)
      Rivals.setWon(game.save, laser, 1)
    end
  end
  Rivals.playMusic = playMusic
  World.playBattleMusic = playBattleMusic
  local remaining = 0
  for n = 1, #laser.battles do
    if Rivals.active(laser, n, Rivals.envFor(game.world, game.save)) then remaining = remaining + 1 end
  end
  L.check(remaining == 0, "no battle left after the fifth")
  L.pass("Laser: Route 33, Olivine's lighthouse, the Cliff Cave, Blackthorn's shore and Lavender, each walked up to")
end
