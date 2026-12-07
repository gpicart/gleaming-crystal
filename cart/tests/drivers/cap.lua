-- Phase 15, PR 1: Cap, the first of gpicart's extra rivals
-- (docs/dev/phase15-plan.md; cart/runtime/Rivals.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/cap.lua
--
-- Every scene: Zinnia's encounter song first, as he walks up (Laser's).
-- 1. Route 31's gate to Violet with no badge: the "!", the walk up, his
--    line, the can-lose battle lost on purpose (a lone L3 Sentret), the
--    party healed and the story on, Cap gone.  The flag cleared again and
--    Cap talked to first (no "!"), won with the stand-in team.
-- 2. Route 36: with Morty already beaten the battle has lapsed (Cap is not
--    there); with Whitney beaten and Morty not, he waits west of the
--    Sudowoodo and the trigger row starts it.
-- 3. to 6. The Lighthouse's top by Amphy, Mahogany's east exit, Route 26
--    before the League's gate, Vermilion's dock: each from its moment of
--    the story (the ROM's event set as a stand-in), walked into, won, the
--    flag set and Cap gone.  His class, picture, palette, music and boss
--    field are read off the engine's data first.
--
-- Stand-ins, all logged: the parties, the badges and the ROM's events of
-- each moment, the warps to each map (the story drivers walk the way).
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "cap")
local Mon = require("src.battle.gen2.Mon")

local function mv(id, pp) return { id = id, pp = pp or 15, maxPp = pp or 15 } end

local function heal(game)
  for _, mon in ipairs(game.save.party or {}) do
    mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
    mon.status = nil
    for _, m in ipairs(mon.moves or {}) do m.pp = m.maxPp or m.pp end
  end
end

local function strong(data, level)
  local a = Mon.new(data, "TYPHLOSION", level)
  a.moves = { mv("FLAMETHROWER"), mv("EARTHQUAKE", 10), mv("CRUNCH"), mv("THUNDERPUNCH") }
  local b = Mon.new(data, "FERALIGATR", level)
  b.moves = { mv("SURF"), mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("ICE_PUNCH") }
  local c = Mon.new(data, "TYRANITAR", level)
  c.moves = { mv("CRUNCH"), mv("EARTHQUAKE", 10), mv("STONE_EDGE", 5), mv("FIRE_PUNCH") }
  if level < 90 then return { a, b, c } end
  -- Cap's last team needs more than three: a full six and the move chosen
  -- turn by turn (P.smartMoves).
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
  L.open("cap")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up")
  local Rivals = rivalsModule()
  L.check(Rivals and not Rivals.state.off, "the cart's Rivals is loaded and on")
  local cap = Rivals.byKey("cap")

  -- The class.
  local classes = (data.gen2Trainers or data.trainers).classes
  local class = classes.CAP
  L.check(class and class.index == 0xE8, "the CAP class at $E8 (%s)", class and tostring(class.index))
  L.check(class.pic and class.pic:find("towertycoon", 1, true), "with the Tower Tycoon's picture (%s)",
    tostring(class.pic))
  L.check(class.battleTheme == "Music_RivalBattleXY", "and the rival's XY battle theme")
  L.check(#(class.trainers or {}) == 6, "six parties")
  local pals = data.gen2Palettes or data.palettes
  local pal = pals and pals.trainers and pals.trainers.CAP
  L.check(pal and pal[2] and pal[2][3] == 231, "his battle palette, the coat in blue (%s)",
    pal and pal[2] and table.concat(pal[2], ",") or "none")

  save.player.badges = save.player.badges or {}
  save.gleamingRivals = {}
  local function events(list, on)
    for _, n in ipairs(list) do game.world.events:set(n, on) end
  end

  local function present(n)
    local b = cap.battles[n]
    return P.npcAt(game.world, b.at[1], b.at[2]) ~= nil
  end

  -- A shot of each battle's opening, once the screen has its colours.
  local opened, intros = {}, 0
  P.input = function(top)
    if top and top.battle and not opened[top.battle] then
      opened[top.battle] = true
      intros = intros + 1
      L.U.wait(150)
      P.shot(game, "intro-" .. intros)
    end
  end
  -- The songs each scene plays: Zinnia's encounter as he walks up (gpicart,
  -- 2026-11-09 08:09), and again as he leaves.
  local songs = {}
  local playMusic = Rivals.playMusic
  Rivals.playMusic = function(w, label)
    songs[#songs + 1] = label
    return playMusic(w, label)
  end
  -- The battle song: the XY rival theme, then Hoenn's champion theme from
  -- Route 26, the last before the League, on (gpicart, 2026-11-30).
  local World = require("src.world.gen2.World")
  local playBattleMusic = World.playBattleMusic
  local battleSong
  World.playBattleMusic = function(self, opts)
    local song = playBattleMusic(self, opts)
    battleSong = song
    return song
  end
  local function scene(n, cell, label)
    local m = P.mark()
    songs, battleSong = {}, nil
    P.walkTo(game, cell[1], cell[2])
    P.through(game, label)
    P.settle(game)
    L.check(songs[1] == "Music_ZinniaEncounterORAS", "battle %d: Zinnia's encounter song as he comes (%s)", n,
      tostring(songs[1]))
    local wantSong = n >= cap.music.summitFrom and cap.music.summit or cap.music.battle
    L.check(battleSong == wantSong, "battle %d: the battle to %s (%s)", n, wantSong, tostring(battleSong))
    return P.joined(P.since(m))
  end

  -- 1. The gate, lost.
  local sentret = Mon.new(data, "SENTRET", 3)
  sentret.moves = { mv("SCRATCH") }
  save.party = { sentret }
  L.say("stand-in: a lone L3 Sentret, no badge")
  world:warpToMapId("ROUTE_31_VIOLET_GATE", 8, 4, "left"); P.settle(game)
  L.check(present(1), "Cap waits in Route 31's gate")
  P.shot(game, "gate")
  local text = scene(1, { 4, 4 }, "Cap at the gate")
  L.say("gate: %s", text:sub(1, 500))
  L.check(text:find("I'm Cap", 1, true), "his line")
  L.check(text:find("Laser", 1, true) and text:find("just hits things", 1, true),
    "Laser, his lifelong rival, and how he battles")
  L.check(text:find("Told you!", 1, true) and not text:find("some\nfire", 1, true),
    "and his goodbye for a loss (playtest: not the one for a win)")
  L.check(Rivals.won(game.save, cap, 1), "battle 1's flag")
  L.check(game.world.map.id == "ROUTE_31_VIOLET_GATE", "no whiteout: still in the gate")
  L.check(not present(1), "Cap is gone")
  L.check((game.save.party[1].hp or 0) > 0, "the party is healed")

  -- 1 again, talked to, won.
  game.save.gleamingRivals = {}
  game.save.party = strong(data, 30)
  game.world:warpToMapId("ROUTE_31_VIOLET_GATE", 8, 5, "left"); P.settle(game)
  L.check(present(1), "with the flag cleared he is back")
  local m = P.mark()
  P.talkAt(game, cap.battles[1].at[1], cap.battles[1].at[2], "Cap talked to")
  P.settle(game)
  text = P.joined(P.since(m))
  L.check(text:find("next time", 1, true) and P.inBattle(game) == nil,
    "talked to first: the scene runs to his goodbye (%s)", text:sub(1, 120))
  L.check(Rivals.won(game.save, cap, 1) and not present(1), "flag set and gone")

  -- 2. Route 36: lapsed, then met.
  events({ 740, 742, 743 }, true)
  for _, b in ipairs({ "ZEPHYR", "HIVE", "PLAIN", "FOG" }) do game.save.player.badges[b] = true end
  game.save.party = strong(data, 40)
  game.world:warpToMapId("ROUTE_36", 44, 9, "left"); P.settle(game)
  L.check(not present(2), "Morty beaten before meeting him: Route 36's battle has lapsed")
  events({ 743 }, false)
  -- EVENT_ROUTE_36_SUDOWOODO: the tree watered and beaten, out of the way.
  events({ 1738 }, true)
  game.world:warpToMapId("ROUTE_31_VIOLET_GATE", 8, 4, "left"); P.settle(game)
  game.world:warpToMapId("ROUTE_36", 44, 9, "left"); P.settle(game)
  L.check(present(2), "Whitney beaten, Morty not: Cap west of the Sudowoodo")
  heal(game)
  text = scene(2, { 38, 9 }, "Cap on Route 36")
  L.say("route 36: %s", text:sub(1, 300))
  L.check(text:find("Took", 1, true) and text:find("drawing board", 1, true), "his lines (%s)", text:sub(1, 120))
  L.check(Rivals.won(game.save, cap, 2) and not present(2), "battle 2 won, Cap gone")
  P.shot(game, "route36")

  -- 3 to 6.
  local moments = {
    { n = 3, map = "OLIVINE_LIGHTHOUSE_6F", from = { 16, 6 }, cell = { 10, 9 }, events = {}, level = 50 },
    { n = 4, map = "MAHOGANY_TOWN", from = { 10, 8 }, cell = { 16, 8 }, events = { 38, 744, 745, 746 }, level = 60 },
    { n = 5, map = "ROUTE_26", from = { 13, 14 }, cell = { 13, 10 }, events = { 747 }, level = 70 },
    { n = 6, map = "VERMILION_CITY", from = { 19, 33 }, cell = { 19, 30 }, events = { 73 }, level = 100 },
  }
  for _, mo in ipairs(moments) do
    events(mo.events, true)
    game.save.party = strong(data, mo.level)
    L.say("stand-in: events %s, the team at L%d", table.concat(mo.events, ","), mo.level)
    if mo.n == 3 then events({ 743 }, true) end
    game.world:warpToMapId(mo.map, mo.from[1], mo.from[2], "up"); P.settle(game)
    if cap.battles[mo.n].hidden then
      -- Mahogany: he waits out of sight on Route 44's road (gpicart,
      -- 2026-11-26) and shows up when the scene starts.
      L.check(Rivals.active(cap, mo.n, Rivals.envFor(game.world, game.save)) and not present(mo.n),
        "battle %d: Cap waits out of sight on %s", mo.n, mo.map)
    else
      L.check(present(mo.n), "battle %d: Cap waits on %s", mo.n, mo.map)
    end
    P.shot(game, "before-" .. mo.n)
    -- Phase 34, PR 3: a loss (Hard's report run lost battle 5) is fought
    -- again with the team healed, from where the scene starts.
    P.boss(game, "Cap " .. mo.n, {
      fight = function() text = scene(mo.n, mo.cell, "Cap " .. mo.n) end,
      won = function() return Rivals.won(game.save, cap, mo.n) end,
      back = function()
        game.save.party = strong(data, mo.level)
        game.world:warpToMapId(mo.map, mo.from[1], mo.from[2], "up"); P.settle(game)
      end,
    })
    L.say("battle %d: %s", mo.n, text:sub(1, 300))
    L.check(Rivals.won(game.save, cap, mo.n), "battle %d won", mo.n)
    L.check(not present(mo.n) and game.world.map.id == mo.map, "battle %d: Cap gone, still on %s", mo.n,
      game.world.map.id)
  end
  local remaining = 0
  for n = 1, 6 do if Rivals.active(cap, n, Rivals.envFor(game.world, game.save)) then remaining = remaining + 1 end end
  L.check(remaining == 0, "no battle left after the sixth")
  -- 7. No battle skipped (rival-phone-plan.md, PR 1): Route 36 walked past
  -- (Morty beaten with it not fought) is owed; the Lighthouse waits for it;
  -- a few steps into Violet he catches up, says his `late` line, and the
  -- missed team is raised to the player's highest level.
  game.save.gleamingRivals = { cap = { [1] = true } }
  events({ 38, 744, 745, 746, 747, 73 }, false)
  events({ 740, 742, 743 }, true)
  game.save.party = strong(data, 90)
  local env = Rivals.envFor(game.world, game.save)
  L.check(Rivals.owed(cap, env) == 2, "Morty beaten with Route 36 not fought: battle 2 owed (%s)",
    tostring(Rivals.owed(cap, env)))
  L.check(not Rivals.active(cap, 3, env), "and the Lighthouse waits for it")
  local mLate = P.mark()
  songs = {}
  local logBefore = #P.log
  local firstSong
  P.boss(game, "Cap catches up", {
    fight = function()
      game.world:warpToMapId("VIOLET_CITY", 20, 19, "right"); P.settle(game)
      P.walkTo(game, 26, 19)
      P.through(game, "Cap catches up")
      firstSong = firstSong or songs[1]
    end,
    won = function() return Rivals.won(game.save, cap, 2) end,
    back = function()
      game.save.party = strong(data, 90)
      game.world:warpToMapId("ROUTE_31_VIOLET_GATE", 8, 4, "left"); P.settle(game)
    end,
  })
  P.settle(game)
  text = P.joined(P.since(mLate))
  L.say("catch-up: %s", text:sub(1, 300))
  L.check(text:find("walked right", 1, true), "his catch-up line (%s)", text:sub(1, 120))
  L.check(text:find("drawing board", 1, true), "and Route 36's own goodbye")
  L.check(firstSong == "Music_ZinniaEncounterORAS", "his music as he comes (%s)", tostring(firstSong))
  L.check(Rivals.won(game.save, cap, 2), "battle 2's flag")
  L.check(game.world.map.id == "VIOLET_CITY", "still in Violet")
  local entry = P.log[logBefore + 1]
  L.check(entry and tostring(entry.party):find("BLASTOISE L90", 1, true),
    "the missed team raised to the player's L90, its ace on top (%s)", entry and entry.party or "no battle")
  env = Rivals.envFor(game.world, game.save)
  L.check(Rivals.owed(cap, env) == nil and Rivals.active(cap, 3, env), "nothing owed, the Lighthouse opens")
  P.shot(game, "catchup")
  -- 8. A story battle starts on its trigger cells only (gpicart, 2026-11-17:
  -- "that they stand or trigger on certain tiles"): a step
  -- in the Lighthouse's top away from them starts nothing.
  game.world:warpToMapId("OLIVINE_LIGHTHOUSE_6F", 16, 6, "down"); P.settle(game)
  L.check(present(3), "Cap waits on the Lighthouse's top")
  P.walkTo(game, 16, 7)
  P.settle(game)
  L.check(not Rivals.won(game.save, cap, 3) and present(3), "a step off his cells: no battle, he still waits")
  Rivals.playMusic = playMusic
  World.playBattleMusic = playBattleMusic
  L.pass("Cap: the gate lost and won, Route 36 lapsed and met, the Lighthouse, Mahogany, Route 26 and Vermilion;"
    .. " a missed battle caught up, raised; a step off his cells starts nothing")
end
