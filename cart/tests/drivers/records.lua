-- Phase 19, PR 7: the trainer card's records (scene 7 of
-- docs/dev/phase19-plan.md), on the card of
-- docs/dev/trainer-card-plan.md since its PR 1.
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/records.lua
--
-- 1. The Records card (the licence's second button), with no achievement
--    met on a new save's marks.
-- 2. Four met (a shiny caught through the catch event, Red beaten, a Tower
--    streak of 21, a Trial Isle win): the card counts them and the marks
--    are those four.
-- 3. The Nuzlocke's memorial: five fallen, newest first, A on the Records
--    card opens it, B back; with none, the randomizer's seed, a line on the
--    licence.
-- 4. Phase 28: Completion, on the Stats card (the third button), eight
--    rows and the total; with EXTRAS Off the Orange badges, the Hall, the
--    Arcade and the extras' story ends left out.
--
-- 5. The counters' achievements (Achievements.lua): steps one short of
--    1,000, then the 1,000th: the boxes on the map and 3 Repels; the
--    Stats card shows the next tier ("37/50"); with EXTRAS Off a tier
--    passed waits, and is paid once EXTRAS is on; every tier's items are
--    Polished's.
-- 6. The licence and the Badges card: Johto's row alone, then three rows
--    (8 Johto, 5 Kanto, 1 Orange), the cursor walked to a badge not won
--    and to Orange's row; B back to the licence on the Badges button.
--    Then all of Kanto, the cursor on Blue's Earth Badge and Sabrina's Marsh
--    Badge: Kanto's own faces (LeaderGFX2).
-- 7. The rank stars on the licence, none to all four (shots).
--
-- Stand-ins, all logged: the marks written on the save, the fallen list,
-- the counters' values, the 1,000th step, the badges.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "records")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

-- The trainer card, opened on the licence, then `button` (1 Badges, 2
-- Records, 3 Stats) picked and opened with A when given.
local function openCard(game, button)
  local card
  card = require("src.ui.Screens").push(game, "Gen2TrainerCard", {
    onClose = function() if game.stack:top() == card then game.stack:pop() end end,
  })
  L.U.wait(10)
  if button then
    for _ = 2, button do L.U.tap(game, "right") L.U.wait(4) end
    L.U.tap(game, "a") L.U.wait(8)
  end
  return card
end

return function(game)
  L.open("records")
  L.game = game
  L.U.wait(30)
  local save = game.save
  local Records = runtimeModule("runtime.Records")
  local Card = runtimeModule("ui.TrainerCardScreen")
  local R = runtimeModule("runtime.Randomizer")
  local Options = runtimeModule("runtime.Options")
  L.check(Records and Card and R and Options, "the cart's Records, TrainerCardScreen and Randomizer are loaded")
  -- The achievements wait for part 5 (a save's counters may be past tiers).
  local Achievements = runtimeModule("runtime.Achievements")
  L.check(Achievements, "the cart's Achievements is loaded")
  Achievements.state.off = true
  -- 5 (first, on the map as the driver starts). The counters' achievements.
  local Counters = runtimeModule("runtime.Counters")
  local Items = runtimeModule("runtime.Items")
  local function bag(id) return (save.inventory or {})[Items.engineId(id)] or 0 end
  local missing = {}
  for _, key in ipairs(Achievements.ORDER) do
    for _, tier in ipairs(Achievements.TIERS[key]) do
      for _, row in ipairs(tier.items) do
        if not (game.data.items and game.data.items[Items.engineId(row[1])]) then missing[#missing + 1] = row[1] end
      end
    end
  end
  L.check(#missing == 0, "every tier's item is in the game's table (%s)", table.concat(missing, ","))
  L.say("screens on the stack: %d", #game.stack.states)
  local keepCounters, keepPaid = save[Counters.KEY], save[Achievements.KEY]
  save[Counters.KEY] = { steps = 999 }
  local paidAll = {}
  for _, key in ipairs(Achievements.ORDER) do paidAll[key] = 0 end
  save[Achievements.KEY] = paidAll
  local extrasWas = Options.get(save, "extras")
  Options.set(save, "extras", true)
  L.say("stand-in: 999 steps, no achievement paid, EXTRAS on")
  P.input = function() if game.world.choicebox then return "b" end end
  Achievements.state.off, Achievements.state.last = nil, nil
  local repels = bag("REPEL")
  local mark = P.mark()
  -- The step itself is the engine's world.stepped event (Counters.lua,
  -- qol20.lua walks it); here the counter's last step is stood in, so the
  -- part runs wherever the save stands.
  Counters.add(save, "steps")
  L.say("stand-in: the 1,000th step counted")
  for _ = 1, 4 do
    if Achievements.state.last then break end
    L.U.wait(Achievements.IDLE_FRAMES + 2)
    -- `false`: the box already up when the wait ends is read too.
    P.settle(game, false)
  end
  local said = P.joined(P.since(mark))
  L.say("the boxes: %s", said:gsub("\n", " "):sub(1, 300))
  local last = Achievements.state.last or {}
  L.check(Counters.get(save, "steps") == 1000, "the step counted (%d)", Counters.get(save, "steps"))
  L.check(#last == 1 and last[1].key == "steps" and last[1].at == 1000, "the 1,000 steps' achievement (%d)", #last)
  L.check(said:find("Achievement!", 1, true) and said:find("1,000 steps", 1, true), "its boxes")
  L.check(bag("REPEL") == repels + 3, "3 Repels (%d)", bag("REPEL") - repels)
  L.check(Achievements.paid(save, "steps") == 1, "paid once")
  -- The page: the next tier.
  save[Counters.KEY].wildKOs = 37
  local counters = openCard(game, 3)
  local view = counters.cartView or {}
  L.check(view.screen == "stats", "the Stats card (%s)", tostring(view.screen))
  local wild
  for _, c in ipairs((view.stats or {}).counters or {}) do if c.key == "wildKOs" then wild = c.value end end
  L.check(wild == "37/50", "Wild KOs with its next tier (%s)", tostring(wild))
  P.shot(game, "counters-next-tier")
  if game.stack:top() == counters then game.stack:pop() L.U.wait(10) end
  L.check(game.stack:top() == nil, "the card closed")
  L.check(Achievements.pageValue(save, "wildKOs", "37", "Wild KOs", true) == "37/50", "Wild KOs: 37/50")
  -- EXTRAS Off: a tier passed waits.
  save[Counters.KEY].wildKOs = 10
  Options.set(save, "extras", false)
  L.say("stand-in: 10 wild KOs, EXTRAS Off")
  Achievements.state.last = nil
  local balls = bag("POKE_BALL")
  for _ = 1, 3 do L.U.wait(20) P.settle(game) end
  L.check(Achievements.state.last == nil and bag("POKE_BALL") == balls, "EXTRAS Off: nothing paid")
  Options.set(save, "extras", true)
  L.say("EXTRAS on again")
  for _ = 1, 4 do
    if Achievements.state.last then break end
    L.U.wait(Achievements.IDLE_FRAMES + 2)
    -- `false`: the box already up when the wait ends is read too.
    P.settle(game, false)
  end
  L.check(bag("POKE_BALL") == balls + 5, "EXTRAS on: 5 Poké Balls (%d)", bag("POKE_BALL") - balls)
  P.input = nil
  Options.set(save, "extras", extrasWas ~= false)
  save[Counters.KEY], save[Achievements.KEY] = keepCounters, keepPaid
  Achievements.state.off = true


  local keep = {
    records = save.gleamingRecords, red = save.gleamingRedBeaten, streaks = save.cartTowerStreaks,
    rogue = save.gleamingRogue, nuz = save.gleamingNuzlocke, rand = save.gleamingRandomizer,
    opt = Options.get(save, "randomizer"),
  }
  save.gleamingRecords, save.gleamingRedBeaten, save.cartTowerStreaks = nil, nil, nil
  save.gleamingRogue, save.gleamingNuzlocke = nil, nil
  Options.set(save, "randomizer", "off")

  local function open() return openCard(game, 2) end
  -- B until the card is closed (a card, then the licence).
  local function close(card)
    for _ = 1, 3 do
      if game.stack:top() ~= card then return end
      L.U.tap(game, "b") L.U.wait(10)
    end
  end
  local function back() L.U.tap(game, "b") L.U.wait(8) end
  -- The card's records met: their number and keys.
  local function count(card)
    local n, on = 0, {}
    for _, e in ipairs(((card.cartView or {}).records or {}).list or {}) do
      if e.met then n = n + 1 on[#on + 1] = e.key end
    end
    return n, table.concat(on, ",")
  end

  -- 1.
  local card = open()
  L.check(card and card.cartView and card.cartView.screen == "records", "the second button: the Records card (%s)",
    tostring(card and card.cartView and card.cartView.screen))
  L.check(#card.cartView.records.list == #Records.LIST and #card.cartView.records.list2 == #Records.LIST2,
    "the records and the challenges on one card")
  local before = count(card)
  L.say("met before the stand-ins: %d", before)
  P.shot(game, "empty")
  close(card)

  -- 2.
  L.say("stand-in: a shiny caught, Red beaten, a Tower streak of 21, a Trial Isle win")
  require("src.mods.Runtime").emit("pokemon.caught", { mon = { species = "SENTRET", shiny = true } })
  L.check(save.gleamingRecords and save.gleamingRecords.shinies == 1, "the catch event counts the shiny")
  save.gleamingRedBeaten = true
  save.cartTowerStreaks = { towerCur = 0, towerTop = 21, factoryCur = 0, factoryTop = 0, swapCount = 0 }
  save.gleamingRogue = { wins = 1 }
  card = open()
  L.U.wait(4)
  local n, on = count(card)
  P.shot(game, "four-met")
  L.say("met: %d (%s)", n, on)
  L.check(n == before + 4 and on:find("red", 1, true) and on:find("shiny", 1, true) and on:find("tower", 1, true)
    and on:find("trial", 1, true), "four more met")
  close(card)

  -- 3.
  L.say("stand-in: five fallen")
  save.gleamingNuzlocke = { fallen = {} }
  for i, name in ipairs({ "SENTRET", "PIDGEY", "RATTATA", "GEODUDE", "ZUBAT" }) do
    save.gleamingNuzlocke.fallen[i] = { name = name, species = name, level = 3 + i }
  end
  card = open()
  local fallen = card.cartView.records.fallen
  L.check(fallen and #fallen == 5 and fallen[1].name == "ZUBAT", "newest first (%s)",
    tostring(fallen and fallen[1] and fallen[1].name))
  L.U.tap(game, "a") L.U.wait(8)
  L.check(card.cartView.screen == "memorial", "A: the memorial")
  P.shot(game, "memorial")
  L.U.tap(game, "down") L.U.wait(4)
  L.check((card.cartView.scroll or 0) == 0, "five fit: no scroll")
  back()
  L.check(card.cartView.screen == "records", "B: back to the marks")
  close(card)
  save.gleamingNuzlocke = nil
  Options.set(save, "randomizer", "wild")
  R.setSeed(save, 12345)
  card = openCard(game)
  L.check(card.cartView and card.cartView.seed == "12345", "the seed on the licence (%s)",
    tostring(card.cartView and card.cartView.seed))
  P.shot(game, "seed")
  close(card)

  -- 4. Phase 28, PR 5: COMPLETION, the last page: LEFT from the first
  -- page; eight rows and the total; with EXTRAS Off the Orange badges and
  -- the extras' facilities and story are left out.
  local Completion = runtimeModule("runtime.Completion")
  L.check(Completion, "the cart's Completion is loaded")
  card = openCard(game, 3)
  L.check(card.cartView and card.cartView.screen == "stats", "the third button: the Stats card")
  local rows = card.cartView.stats.parts or {}
  L.check(#rows == 8, "eight rows (%d)", #rows)
  for _, row in ipairs(rows) do L.say("  %s  %d/%d", row.label, row.done, row.all) end
  L.say("total %d%%", card.cartView.stats.total)
  local byKey = {}
  for _, row in ipairs(rows) do byKey[row.key] = row end
  L.check(byKey.badges and byKey.badges.all == 20, "with EXTRAS, twenty badges")
  L.check(byKey.story and byKey.story.done >= 1, "Red beaten counts in STORY (%s)",
    tostring(byKey.story and byKey.story.done))
  L.check(byKey.decor and byKey.decor.all >= 50, "the decorations that can be owned (%s)",
    tostring(byKey.decor and byKey.decor.all))
  L.check(byKey.trainers and byKey.trainers.all > 300, "the trainers of every landmark (%s)",
    tostring(byKey.trainers and byKey.trainers.all))
  local counted = 0
  for _, c in ipairs(card.cartView.stats.counters) do
    counted = counted + 1
    L.check(c.key ~= "playTime", "no Time among the counters")
  end
  L.check(counted == 10, "ten counters (%d)", counted)
  P.shot(game, "completion")
  back()
  L.check(game.stack:top() == card and card.cartView.screen == "hub", "B: back to the licence")
  L.check(card.cartView.pick == 3, "on the Stats button")
  close(card)
  local extras = Options.get(save, "extras")
  Options.set(save, "extras", false)
  card = openCard(game, 3)
  byKey = {}
  for _, row in ipairs(card.cartView.stats.parts or {}) do byKey[row.key] = row end
  L.check(byKey.badges and byKey.badges.all == 16 and byKey.facility.all == 2 and byKey.story.all == 2,
    "EXTRAS Off: sixteen badges, two facilities, two story ends")
  P.shot(game, "completion-extras-off")
  close(card)
  Options.set(save, "extras", extras ~= false)

  -- 6. The licence and the Badges card.
  local player = save.player
  local keepBadges = { player.badges, player.kantoBadges, save.gleamingOrangeBadges }
  player.badges, player.kantoBadges, save.gleamingOrangeBadges = {}, {}, nil
  L.say("stand-in: no badge")
  card = openCard(game)
  L.check(card.cartView.pick == 1, "the licence opens on the Badges button")
  P.shot(game, "licence")
  L.U.tap(game, "a") L.U.wait(8)
  L.check(card.cartView.screen == "badges" and #card.cartView.badges.rows == 1, "no badge: Johto's row alone")
  P.shot(game, "badges-none")
  close(card)
  player.badges = { ZEPHYR = true, HIVE = true, PLAIN = true, FOG = true, STORM = true, MINERAL = true,
    GLACIER = true, RISING = true }
  player.kantoBadges = { BOULDER = true, CASCADE = true, THUNDER = true, RAINBOW = true, SOUL = true }
  save.gleamingOrangeBadges = { rudy = true }
  L.say("stand-in: 8 Johto badges, 5 Kanto, Rudy's")
  card = openCard(game, 1)
  local b = card.cartView.badges
  L.check(#b.rows == 3 and b.won == 14 and b.all == 20, "three rows, 14/20 (%d rows, %d/%d)", #b.rows, b.won, b.all)
  P.shot(game, "badges")
  L.U.tap(game, "down") L.U.wait(4)
  for _ = 1, 5 do L.U.tap(game, "right") L.U.wait(4) end
  local c = card.cartView.cursor
  L.check(c.row == 2 and c.col == 6, "the cursor on Marsh (%d,%d)", c.row, c.col)
  P.shot(game, "badges-not-won")
  L.U.tap(game, "down") L.U.wait(4)
  c = card.cartView.cursor
  L.check(c.row == 3 and c.col == 4, "down: Orange's row, the column clamped (%d,%d)", c.row, c.col)
  L.U.tap(game, "left") L.U.tap(game, "left") L.U.tap(game, "left") L.U.wait(6)
  P.shot(game, "badges-orange")
  back()
  L.check(card.cartView.screen == "hub" and card.cartView.pick == 1, "B: the licence, on Badges")
  back()
  L.check(game.stack:top() ~= card, "B on the licence: the card closed")
  -- Kanto's faces come out of LeaderGFX2 (Blue's Earth Badge once showed
  -- Johto's Clair): all eight Kanto badges, the cursor on Blue's.
  player.kantoBadges = { BOULDER = true, CASCADE = true, THUNDER = true, RAINBOW = true, SOUL = true,
    MARSH = true, VOLCANO = true, EARTH = true }
  card = openCard(game, 1)
  L.U.tap(game, "down") L.U.wait(4)
  for _ = 1, 7 do L.U.tap(game, "right") L.U.wait(4) end
  c = card.cartView.cursor
  L.check(c.row == 2 and c.col == 8, "the cursor on Earth (%d,%d)", c.row, c.col)
  P.shot(game, "badges-kanto-blue")
  for _ = 1, 2 do L.U.tap(game, "left") L.U.wait(4) end
  P.shot(game, "badges-kanto-sabrina")
  close(card)
  player.badges, player.kantoBadges, save.gleamingOrangeBadges = keepBadges[1], keepBadges[2], keepBadges[3]

  -- 7. The rank stars, earned one by one (the view stood in: the marks
  -- behind them are part 2's and the unit tests').
  card = openCard(game)
  L.check(type(card.cartView.rank) == "table", "the licence reads the ranks")
  local order = { "hof", "badges", "dex", "completion" }
  for n2 = 0, 4 do
    local rank = {}
    for i = 1, n2 do rank[order[i]] = true end
    card.cartView.rank = rank
    L.U.wait(4)
    P.shot(game, "rank-" .. n2)
  end
  close(card)

  save.gleamingRecords, save.gleamingRedBeaten, save.cartTowerStreaks = keep.records, keep.red, keep.streaks
  save.gleamingRogue, save.gleamingNuzlocke, save.gleamingRandomizer = keep.rogue, keep.nuz, keep.rand
  Options.set(save, "randomizer", keep.opt or "off")
  L.pass("the trainer card: Records, the seed, Completion with EXTRAS On and Off, the counters' achievements,"
    .. " the licence and Badges")
end
