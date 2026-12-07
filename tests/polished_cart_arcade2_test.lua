-- The Battle Arcade's roulette and Dahlia (phase 17, PR 5: the boards and
-- speeds in cart/runtime/annex/Arcade.lua, ui/ArcadeBoard.lua, Dahlia in
-- annex/Brains.lua and Annex.arcadeBattle): the five boards (sixteen
-- panels each, the bands' leans), the speeds, the board screen's layout,
-- cursor, stop and blinks, the brain at the challenges begun on 14, 35 and
-- 56 and at no other, her team, flags and lines.  With
-- POKEPORT_POLISHED_CACHE set, also her two teams in the ROM's pool with
-- distinct species and items, the borrowed picture's class, the sprite.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Annex = require("cart.runtime.Annex")
local Arcade = require("cart.runtime.annex.Arcade")
local Brains = require("cart.runtime.annex.Brains")
local ArcadeBoard = require("cart.runtime.ui.ArcadeBoard")
local L = require("cart.runtime.annex.Lines")
local ExtrasBar = require("cart.runtime.ui.ExtrasBar")
local Rivals = require("cart.runtime.Rivals")
local Rogue = require("cart.runtime.Rogue")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the boards

do
  eq(#Arcade.BOARDS, 5, "five boards")
  local want = { { 9, 3 }, { 8, 4 }, { 6, 6 }, { 4, 8 }, { 3, 9 } }
  for b, board in ipairs(Arcade.BOARDS) do
    eq(#board, 16, ("board %d: sixteen panels"):format(b))
    local n = { good = 0, bad = 0, neutral = 0, NOTHING = 0, BP_UP = 0 }
    for _, id in ipairs(board) do
      local p = Arcade.panel(id)
      ok(p ~= nil, ("board %d: %s is a panel"):format(b, id))
      if p then
        n[Arcade.lean(p)] = n[Arcade.lean(p)] + 1
        if n[p.effect] then n[p.effect] = n[p.effect] + 1 end
      end
    end
    eq(n.good, want[b][1], ("board %d: panels for the player"):format(b))
    eq(n.bad, want[b][2], ("board %d: panels against the player"):format(b))
    eq(n.neutral, 4, ("board %d: four neutral"):format(b))
    if b > 1 then
      local prev = { NOTHING = 0, BP_UP = 0 }
      for _, id in ipairs(Arcade.BOARDS[b - 1]) do
        local p = Arcade.panel(id)
        if prev[p.effect] then prev[p.effect] = prev[p.effect] + 1 end
      end
      ok(n.NOTHING <= prev.NOTHING and n.BP_UP <= prev.BP_UP, ("board %d: NOTHING and BP UP thin out"):format(b))
    end
  end
  eq(Arcade.band(0), 1, "streak 0: the first board")
  eq(Arcade.band(6), 1, "6: the first")
  eq(Arcade.band(7), 2, "7: the second")
  eq(Arcade.band(20), 3, "20: the third")
  eq(Arcade.band(21), 4, "21: the fourth")
  eq(Arcade.band(41), 4, "41: the fourth")
  eq(Arcade.band(42), 5, "42: the fifth")
  eq(Arcade.board(500), Arcade.BOARDS[5], "and on")
  eq(Arcade.lean(Arcade.panel("HP_DOWN:foe")), "good", "HP DOWN on the foe is good")
  eq(Arcade.lean(Arcade.panel("ATK_UP:foe")), "bad", "ATK UP for the foe is bad")
  eq(Arcade.lean(Arcade.panel("LEVEL_DOWN:player")), "bad", "LEVEL DOWN for the player is bad")
  eq(Arcade.lean(Arcade.panel("LEVEL_UP:player")), "good", "LEVEL UP for the player is good")
  eq(Arcade.lean(Arcade.panel("BP_DOWN")), "bad", "BP DOWN is bad")
  eq(Arcade.lean(Arcade.panel("SLEEP:both")), "neutral", "both sides: neutral")
end

-- ------------------------------------------------------------ the speeds

do
  local want = { 24, 18, 12, 8, 5, 5 }
  for c = 1, 6 do eq(Arcade.speed(c), want[c], "challenge " .. c .. "'s speed") end
  eq(Arcade.challengeOf(0), 1, "streak 0: the first challenge")
  eq(Arcade.challengeOf(14), 3, "14: the third")
  eq(Arcade.speed(Arcade.challengeOf(14)), 12, "the third's speed")
end

-- ------------------------------------------------------------ the screen

do
  local SmallFont = require("cart.runtime.ui.SmallFont")
  local board = Arcade.BOARDS[1]
  local list = ArcadeBoard.layout({ board = board, index = 6, battle = 3 })
  ok(#list > 0, "the board laid out")
  local x, y = ArcadeBoard.place(6)
  eq(x, 42, "panel 6: column 1")
  eq(y, 47, "panel 6: row 1")
  x, y = ArcadeBoard.place(16)
  eq(x + ArcadeBoard.CELL_W, 157, "panel 16: the last column, inside the screen")
  eq(y + ArcadeBoard.CELL_H, 117, "panel 16: the last row, above the footer")
  local function rectAt(l, px, py)
    for _, d in ipairs(l) do if d.rect and d.x == px and d.y == py then return d end end
  end
  local function smallOf(l, text)
    for _, d in ipairs(l) do if d.small == text then return d end end
  end
  local px, py = ArcadeBoard.place(6)
  local lean6 = ArcadeBoard.PAL[Arcade.lean(Arcade.panel(board[6]))]
  ok(rectAt(list, px - 1, py - 1) and rectAt(list, px - 1, py - 1).rect == ExtrasBar.COL.gold, "the cursor's gold ring")
  eq(rectAt(list, px + 1, py + 1).rect, lean6[2], "the cursor's card filled in its ink")
  local p1x, p1y = ArcadeBoard.place(1)
  eq(rectAt(list, p1x, p1y).rect, ArcadeBoard.PAL.good[1], "HP DOWN on the foe: a blue card")
  eq(ArcadeBoard.PAL[Arcade.lean(Arcade.panel(board[1]))], ArcadeBoard.PAL.good, "in its lean's colour")
  ok(smallOf(list, Arcade.panel(board[1]).def.label), "the data's label")
  ok(smallOf(list, "Battle 3 of 7"), "the battle in the bar")
  ok(smallOf(list, L.boardStop), "A: stop! in the footer")
  ok(smallOf(list, ArcadeBoard.describe(Arcade.panel(board[6]))), "what the cursor's panel does in the footer")
  local dark = ArcadeBoard.layout({ board = board, index = 6, lit = false, stopped = true })
  eq(rectAt(dark, px, py).rect, lean6[1], "a blink: its own colour")
  ok(not smallOf(dark, L.boardStop), "no A: stop! once stopped")
  eq(ArcadeBoard.next(16, 16), 1, "the cursor wraps")
  for _, id in ipairs(Arcade.allPanels()) do
    local panel = Arcade.panel(id)
    ok(SmallFont.width(panel.def.label) <= ArcadeBoard.CELL_W - 4, id .. ": its label fits a card")
    ok(SmallFont.width(ArcadeBoard.describe(panel)) <= 150, id .. ": its line fits the footer")
  end
  -- The cursor's steps, A, the blinks, the stop.
  local stopped
  local b = ArcadeBoard.new({}, nil, { board = board, speed = 3, start = 1, onStop = function(id) stopped = id end })
  for _ = 1, 3 do b:tick(false) end
  eq(b.index, 2, "a step every 3 frames")
  for _ = 1, 6 do b:tick(false) end
  eq(b.index, 4, "two more")
  b:tick(true)
  ok(b.stopped, "A stops it")
  eq(b.index, 4, "on the panel under the cursor")
  for _ = 1, ArcadeBoard.BLINKS * 2 * ArcadeBoard.BLINK_FRAMES - 1 do b:tick(false) end
  eq(stopped, nil, "blinking")
  ok(b:view().lit == true or b:view().lit == false, "lit or not while blinking")
  b:tick(false)
  eq(stopped, board[4], "then the panel")
  b:tick(true)
  eq(b.index, 4, "and nothing after")
end

-- ------------------------------------------------------------ Dahlia

do
  eq(Arcade.brainFor(14, 6), "silver", "the challenge begun on 14: the seventh is Dahlia, silver")
  eq(Arcade.brainFor(35, 6), "gold", "35: gold")
  eq(Arcade.brainFor(56, 6), "gold", "56: gold")
  eq(Arcade.brainFor(14, 5), nil, "not the sixth")
  local others = 0
  for st = 0, 200 do
    for battle = 0, 6 do
      local m = Arcade.brainFor(st, battle)
      if m and not ((st == 14 or (st >= 35 and (st - 14) % 21 == 0)) and battle == 6) then others = others + 1 end
    end
  end
  eq(others, 0, "no brain anywhere else")
  local d = Brains.byKey("dahlia")
  ok(d ~= nil, "Dahlia listed")
  eq(d.index, 0xEF, "class $EF")
  eq(d.className, "Arcade Star", "the Arcade Star")
  eq(d.sprite, "SPRITE_CAITLIN", "on the map")
  local trainers = { classes = { TOWERTYCOON = { ai = "X" }, AGATHA = { pic = "a.png" }, KIMONO_GIRL = { pic = "k.png" } } }
  eq(Brains.prepare(trainers), 2, "both brains prepared")
  eq(trainers.classes.DAHLIA.pic, "k.png", "the Kimono Girl's picture")
  for _, medal in ipairs({ "silver", "gold" }) do
    local species, items = {}, {}
    for _, m in ipairs(d.teams[medal]) do
      ok(not species[m[3]], medal .. ": " .. m[3] .. " once")
      ok(not items[m[4]], medal .. ": " .. m[4] .. " once")
      species[m[3]], items[m[4]] = true, true
    end
    eq(#d.teams[medal], 3, medal .. ": three")
  end
  local save = {}
  eq(Annex.recordsValues(save).ABRAIN, L.brainNone, "the sign: not yet")
  Brains.setBeaten(save, "dahlia", "silver")
  eq(Annex.recordsValues(save).ABRAIN, L.brainSilver, "the sign: silver")
end

-- A challenge on a fake game begun on a streak of 14: the seventh is hers.
local function fakeEnv(opts)
  local env = { bp = 0, items = {}, battles = {} }
  local save = opts.save
  env.saveRef = save
  function env.save() return save end
  function env.maps()
    return { [Annex.LOBBY] = { group = 9, map = 43 }, [Annex.ARCADE_ROOM] = { group = 9, map = 45, objects = { {} } } }
  end
  function env.sprites() return {} end
  function env.setEvent() end
  function env.heal() end
  function env.itemName(id) return id end
  function env.giveItem(id) env.items[#env.items + 1] = id return true end
  local tiers = { {}, {}, {}, {} }
  for t = 1, 4 do for i = 1, 60 do tiers[t][i] = { species = "SP" .. i, item = "X" .. i } end end
  for _, team in pairs(Brains.byKey("dahlia").teams) do
    for _, m in ipairs(team) do tiers[m[1] + 1][m[2] + 1] = { species = m[3], item = m[4] } end
  end
  function env.tower()
    local trainers = {}
    for i = 1, 132 do trainers[i] = { name = "T" .. i, class = "ARTIST" } end
    return { trainers = trainers, classSprites = {}, tiers = tiers }
  end
  function env.numTrainers() return 132 end
  function env.random(n) return 0 % math.max(1, n) end
  function env.drawTeam() return { { tier = 0, index = 0 }, { tier = 0, index = 1 }, { tier = 0, index = 2 } } end
  function env.arcadeEvs() return 0 end
  function env.monCtx() return {} end
  function env.roll() return "NOTHING" end
  function env.entrants(list, level)
    local out = {}
    for i, m in ipairs(list) do out[i] = { species = m.species, level = level } end
    return out
  end
  function env.buildSets(picks, level, ev)
    env.lastPicks, env.lastEv = picks, ev
    local out = {}
    for i in ipairs(picks) do out[i] = { species = "X", level = level } end
    return out
  end
  local outcomes = opts.outcomes or {}
  function env.facilityBattle(_vm, trainer)
    local n = #env.battles + 1
    env.battles[n] = { trainer = trainer, picks = env.lastPicks, ev = env.lastEv }
    return outcomes[n] or "win"
  end
  function env.select() return { 1, 2, 3 } end
  function env.quickSave() return true end
  function env.giveBP(n) env.bp = env.bp + (n or 0) end
  function env.writeArcade() end
  return env
end

local function play(scene, env, answers)
  local vm = { shown = {} }
  function vm:showRaw(text) self.shown[#self.shown + 1] = text end
  local Specials = require("src.script.gen2.Specials")
  local shared = Specials.shared
  local held = shared.showRawHeld
  shared.showRawHeld = function(v, text) v:showRaw(text) end
  local co = coroutine.create(function() return scene(vm, function() end, env) end)
  local i = 0
  local okc, res = coroutine.resume(co)
  while okc and coroutine.status(co) == "suspended" do
    i = i + 1
    local a = answers and answers[i]
    if a == nil then a = true end
    okc, res = coroutine.resume(co, a)
  end
  shared.showRawHeld = held
  ok(okc, "the scene ran (" .. tostring(res) .. ")")
  return table.concat(vm.shown, "|"), res
end

local function seeded(streak)
  local party = {
    { species = "A", dvs = { attack = 1 }, otId = 1 }, { species = "B", dvs = { attack = 2 }, otId = 1 },
    { species = "C", dvs = { attack = 3 }, otId = 1 },
  }
  local save = { party = party }
  local s = Arcade.state(save)
  s.streak, s.record = streak, streak
  return save
end
local NO = { true, false, false, false, false, false, false }

do
  local save = seeded(14)
  local env = fakeEnv({ save = save })
  local text, res = play(Annex.arcadeDeskScene, env, NO)
  eq(res, "won", "the third challenge won")
  local t = env.battles[7].trainer
  eq(t.class, "DAHLIA", "the seventh: Dahlia")
  eq(t.medal, "silver", "silver")
  eq(t.greeting, L.dahlia.silver.greeting, "her greeting")
  eq(t.sprite, "SPRITE_CAITLIN", "her sprite")
  eq(env.battles[7].ev, 252, "252 EVs")
  local p = env.battles[7].picks
  ok(p and p[1].tier == 2 and p[1].index == 27 and p[2].index == 34 and p[3].index == 10, "her silver three")
  eq(env.battles[6].trainer.class, "ARTIST", "the sixth: a Tower trainer")
  ok(Brains.beaten(save, "dahlia", "silver"), "the silver flag")
  ok(text:find("the Arcade Star!", 1, true), "her battle announced")
  eq(save.gleamingArcade.streak, 21, "the streak counts her")
  -- 35: gold.
  local save2 = seeded(35)
  local env2 = fakeEnv({ save = save2, outcomes = { "win", "win", "win", "win", "win", "win", "lose" } })
  local _, res2 = play(Annex.arcadeDeskScene, env2, NO)
  eq(res2, "lost", "lost to her")
  eq(env2.battles[7].trainer.medal, "gold", "35: gold")
  ok(env2.battles[7].picks[1].index == 43, "her gold three")
  eq(Brains.beaten(save2, "dahlia", "gold"), false, "no flag on a loss")
  -- 7: no brain.
  local env3 = fakeEnv({ save = seeded(7) })
  play(Annex.arcadeDeskScene, env3, NO)
  eq(env3.battles[7].trainer.class, "ARTIST", "the second challenge: no brain")
end

-- ------------------------------------------------------------ the lines

do
  local lines = { L.arcadeBrain, L.arcadeBeat, L.boardStop, L.boardBattle }
  for _, medal in ipairs({ "silver", "gold" }) do
    for _, k in ipairs({ "greeting", "again", "won", "lost" }) do
      ok(L.dahlia[medal][k], medal .. " " .. k .. " written")
      lines[#lines + 1] = L.dahlia[medal][k]
    end
  end
  for _, line in ipairs(lines) do
    local errs = Rivals.lineErrors(Rogue.fill(line, { N = "7" }))
    eq(#errs, 0, ("18 glyphs (%s)"):format(errs[1] or line))
  end
end

-- ------------------------------------------------------------ the cache

local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/battle_tower.lua")
if f then
  f:close()
  local BT = dofile(root .. "/data/generated/battle_tower.lua")
  local TR = dofile(root .. "/data/generated/trainers.lua")
  local SP = dofile(root .. "/data/generated/sprites.lua")
  local d = Brains.byKey("dahlia")
  for medal, team in pairs(d.teams) do
    local picks = Brains.team(BT.tiers, d, medal)
    ok(picks ~= nil, "dahlia " .. medal .. ": in the pool")
    for i, m in ipairs(team) do
      eq(picks and picks[i].index, m[2], ("dahlia %s %s: the index as written"):format(medal, m[3]))
    end
  end
  ok(TR.classes.KIMONO_GIRL and TR.classes.KIMONO_GIRL.pic, "the Kimono Girl's picture")
  local sprites = SP.sprites or SP
  ok(sprites.SPRITE_CAITLIN ~= nil, "SPRITE_CAITLIN")
  for id, c in pairs(TR.classes) do
    if id ~= "DAHLIA" and c.index == 0xEF then ok(false, "$EF taken by " .. id) end
  end
else
  print("(no POKEPORT_POLISHED_CACHE: the ROM's data is not checked)")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
