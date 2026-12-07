-- Phase 12, PR 3b: RELEARN, the Move Maniac and HM moves forgettable
-- (docs/dev/phase12-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/relearn.lua
--
-- 1. The party menu: RELEARN under SWITCH on a Quilava that knows only
--    Ember; the reminder's list (screenshot); Leer learned into the free
--    slot, no friendship.  A Quilava knowing everything: the Move Maniac's
--    "Sorry…" line.  A full set with Surf: Surf is forgotten for a move
--    (the engine refused HMs).
-- 2. Cianwood's Move Maniac, free (FreeTutors.lua): no Gold Leaf in the
--    bag, his line says so, then the party under "Tutor which <PK><MN>?"
--    with Able / Not able (screenshot), the list, a move learned,
--    HAPPINESS_LEARNMOVE.  A Gold Leaf in the bag is not taken.
-- 3. The forget list (docs/dev/move-info-plan.md): Polished's MoveScreen
--    in MOVESCREEN_NEWMOVE wherever a move must be forgotten.  Through
--    Game2:learnMoveOn (the TM, tutor and RELEARN path): five rows, the new
--    move last with its power in the panel, row 2 forgotten; A on the fifth
--    row asks "Stop learning?".  A level-up in battle with four moves: the
--    same list over the battle, row 1 forgotten.  The Move Deleter:
--    MOVESCREEN_DELETER, four rows (screenshots of each).
-- 4. The Move Tutor's party list (move-screens-plan.md): the cart's party
--    view, Learned on a mon that knows the move (screenshot).
--
-- Stand-ins, all logged: the party, the Gold Leaf, the warp into the Move
-- Maniac's house.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "relearn")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function knows(mon, id)
  for _, m in ipairs(mon.moves or {}) do if m.id == id then return true end end
  return false
end

local function names(mon)
  local out = {}
  for _, m in ipairs(mon.moves or {}) do out[#out + 1] = m.id end
  return table.concat(out, ",")
end

-- Every string in a TextBox's pages, joined.
local function flatText(t, out)
  out = out or {}
  if type(t) == "string" then out[#out + 1] = t
  elseif type(t) == "table" then for _, v in ipairs(t) do flatText(v, out) end end
  return table.concat(out, " ")
end

return function(game)
  L.open("relearn")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Relearn = runtimeModule("runtime.Relearn")
  L.check(Relearn, "the cart's Relearn is loaded")

  local function quilava(moves)
    local mon = Mon.new(data, "QUILAVA", 20)
    mon.moves = {}
    for _, id in ipairs(moves) do
      local def = data.moves[id]
      mon.moves[#mon.moves + 1] = { id = id, pp = def.pp, maxPp = def.pp }
    end
    mon.happiness = 100
    return mon
  end
  local function tap(key, frames)
    L.U.tap(game, key)
    L.U.wait(frames or 8)
  end
  local function topId()
    local top = game.stack:top()
    return top and top.screenId
  end
  -- Text boxes through to the screen `id` (or the world).
  local function until_(id, frames)
    for _ = 1, frames or 600 do
      if topId() == id then return true end
      if id == nil and not P.busy(game.world) and #game.stack.states <= 1 then return true end
      tap("a", 6)
    end
    return topId() == id
  end

  -- 1. The party menu's RELEARN.
  local mon = quilava({ "EMBER" })
  save.party = { mon }
  L.say("stand-in: a level 20 Quilava knowing only Ember")
  local forgotten = Relearn.movesFor(data, mon)
  L.say("forgotten: %s", table.concat(forgotten, ","))
  L.check(#forgotten >= 3, "Quilava at 20 has level moves to relearn (%d)", #forgotten)
  -- Without the Move Journal (InfoUnlocks.lua) the row is not there.
  save.inventory = save.inventory or {}
  save.inventory.MOVE_JOURNAL = nil
  local party = Screens.push(game, "Gen2PartyMenu", { submenu = true })
  L.U.wait(20)
  tap("a")
  local without = {}
  for i, item in ipairs(party.submenu and party.submenu.items or {}) do without[i] = item.id end
  L.say("no Move Journal: %s", table.concat(without, ","))
  L.check(not table.concat(without, ","):find("RELEARN"), "no Move Journal: no RELEARN")
  L.U.still(game, L.out .. "/relearn-no-journal.png")
  tap("b")
  for _ = 1, 3 do
    if topId() ~= "Gen2PartyMenu" then break end
    game.stack:pop()
  end
  L.U.wait(10)
  save.inventory.MOVE_JOURNAL = 1
  L.say("stand-in: the Move Journal in the bag")
  party = Screens.push(game, "Gen2PartyMenu", { submenu = true })
  L.U.wait(20)
  tap("a")
  local rows = {}
  for i, item in ipairs(party.submenu and party.submenu.items or {}) do rows[i] = item.id end
  L.say("submenu: %s", table.concat(rows, ","))
  local switchAt, relearnAt
  for i, id in ipairs(rows) do
    if id == "SWITCH" then switchAt = i elseif id == "RELEARN" then relearnAt = i end
  end
  L.check(switchAt and relearnAt == switchAt + 1, "RELEARN right under SWITCH")
  L.U.still(game, L.out .. "/relearn-submenu.png")
  party.submenu.index = relearnAt
  tap("a", 20)
  L.check(topId() == "GleamingRelearn", "RELEARN opens the reminder's list (%s)", tostring(topId()))
  L.U.still(game, L.out .. "/relearn-list.png")
  local list = game.stack:top()
  local first = list.ids[1]
  tap("down"); tap("up")
  local before = mon.happiness
  tap("a", 20)
  until_("Gen2PartyMenu")
  L.check(knows(mon, first), "%s learned into the free slot (%s)", first, names(mon))
  L.check(mon.happiness == before, "no friendship from the menu (%s -> %s)", tostring(before), tostring(mon.happiness))

  -- Nothing to offer: a level 2 Cyndaquil knows its two level 1 moves.
  local full = Mon.new(data, "CYNDAQUIL", 2)
  L.say("a Cyndaquil knowing %s; left: %d", names(full), #Relearn.movesFor(data, full))
  L.check(#Relearn.movesFor(data, full) == 0, "nothing for it to relearn")
  save.party[1] = full
  party.index = 1
  tap("a")
  for i, item in ipairs(party.submenu.items) do if item.id == "RELEARN" then party.submenu.index = i end end
  local said
  local say = game.say
  game.say = function(self, text, onDone)
    said = said or text
    return say(self, text, onDone)
  end
  tap("a", 30)
  L.U.still(game, L.out .. "/relearn-none.png")
  game.say = say
  until_("Gen2PartyMenu")
  L.say("no moves: %s", tostring(said):gsub("\n", " / "))
  L.check(said and said:find("Sorry", 1, true), "nothing to relearn: the Sorry… line")
  L.check(topId() == "Gen2PartyMenu", "and back to the party")

  -- An HM in a full set: forgotten for a relearned move.
  local hm = quilava({ "SURF", "EMBER", "SMOKESCREEN", "QUICK_ATTACK" })
  save.party[1] = hm
  party.index = 1
  local want = Relearn.movesFor(data, hm)[1]
  L.check(want ~= nil, "the HM Quilava has something to relearn (%s)", tostring(want))
  tap("a")
  for i, item in ipairs(party.submenu.items) do if item.id == "RELEARN" then party.submenu.index = i end end
  tap("a", 20)
  L.check(topId() == "GleamingRelearn", "the list again")
  tap("a", 20)
  -- "Delete an older move?" YES, then the forget list on Surf (slot 1).
  local forgetShown = false
  for _ = 1, 400 do
    local top = game.stack:top()
    if top and top.screenId == "Gen2MoveDeleter" then
      forgetShown = true
      L.check(top.mode == "newmove" and #top.ids == 5 and top.ids[5] == want,
        "the forget list is MOVESCREEN_NEWMOVE with %s last (%s, %s)", tostring(want), tostring(top.mode),
        table.concat(top.ids or {}, ","))
      L.U.still(game, L.out .. "/relearn-forget.png")
      tap("a", 20)
      break
    end
    if game.world.choicebox or (top and top.choice) then tap("a", 10) else tap("a", 6) end
  end
  L.check(forgetShown, "the forget list")
  until_("Gen2PartyMenu", 800)
  L.check(not knows(hm, "SURF") and knows(hm, want), "Surf forgotten for %s (%s)", tostring(want), names(hm))
  tap("b"); tap("b", 20)
  if game.stack:top() == party then game.stack:pop() end

  -- 2. The Move Maniac.
  local maniac = quilava({ "EMBER" })
  save.party = { maniac, quilava({ unpack(forgotten, 1, math.min(4, #forgotten)) }) }
  save.inventory.GOLD_LEAF = nil
  game.world:warpToMapId("MOVE_MANIACS_HOUSE", 2, 5, "up")
  P.settle(game)
  L.say("stand-in: the warp into the Move Maniac's house")
  L.check(game.world.map.id == "MOVE_MANIACS_HOUSE", "the Move Maniac's house (%s)", game.world.map.id)
  local shotParty, shotList = false, false
  local beforeHappy = maniac.happiness
  P.input = function(top)
    if game.world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2PartyMenu" then
      if not shotParty then
        shotParty = true
        L.U.wait(20)
        L.U.still(game, L.out .. "/relearn-maniac-party.png")
      end
      return "a"
    elseif id == "GleamingRelearn" then
      if not shotList then
        shotList = true
        L.U.wait(10)
        L.U.still(game, L.out .. "/relearn-maniac-list.png")
      end
      return "a"
    end
  end
  local m = P.mark()
  P.talkAt(game, 2, 3, "the Move Maniac")
  P.input = nil
  local maniacSaid = P.joined(P.since(m))
  L.say("the Move Maniac: %s", maniacSaid:sub(1, 400))
  L.check(maniacSaid:find("for free", 1, true) ~= nil and not maniacSaid:find("Leaf", 1, true),
    "his line: free, no leaf")
  L.check(shotParty and shotList, "the party and the list, without a Gold Leaf")
  L.check(#maniac.moves == 2, "a move learned (%s)", names(maniac))
  L.check((maniac.happiness or 0) > (beforeHappy or 0), "HAPPINESS_LEARNMOVE (%s -> %s)",
    tostring(beforeHappy), tostring(maniac.happiness))
  -- A Gold Leaf in the bag stays there.
  save.inventory.GOLD_LEAF = 1
  L.say("stand-in: a Gold Leaf")
  P.input = function(top)
    if game.world.choicebox then return "a" end
    local id = top and top.screenId
    if id == "Gen2PartyMenu" or id == "GleamingRelearn" then return "a" end
  end
  P.talkAt(game, 2, 3, "the Move Maniac, a Gold Leaf in the bag")
  P.input = nil
  L.check(#maniac.moves == 3, "another move learned (%s)", names(maniac))
  L.check((save.inventory.GOLD_LEAF or 0) == 1, "the Gold Leaf kept (%s)", tostring(save.inventory.GOLD_LEAF))

  -- 3. The forget list.
  P.input = nil
  game.world:warpToMapId("MOVE_MANIACS_HOUSE", 2, 5, "up")
  P.settle(game)
  local function forgetList()
    for _ = 1, 400 do
      local top = game.stack:top()
      if top and top.mode == "newmove" then return top end
      tap("a", 6)
    end
  end
  -- Through learnMoveOn, as a TM or a tutor teaches.
  local tm = quilava({ "TACKLE", "EMBER", "LEER", "QUICK_ATTACK" })
  tm.moves[2].pp = 7
  save.party = { tm }
  local learned
  game:learnMoveOn(tm, "FLAMETHROWER", function(l) learned = l end)
  local list3 = forgetList()
  L.check(list3 ~= nil, "learnMoveOn's forget list is the cart's")
  if list3 then
    L.check(list3.screenId == "Gen2MoveDeleter", "under the engine's id (%s)", tostring(list3.screenId))
    local view = list3:view()
    L.check(#view.moves == 5 and view.moves[5].id == "FLAMETHROWER", "five rows, Flamethrower last")
    L.check(view.moves[2].pp == 7 and view.moves[2].maxPp == data.moves.EMBER.pp, "Ember's own PP (%s/%s)",
      tostring(view.moves[2].pp), tostring(view.moves[2].maxPp))
    L.check(list3.cursor == 0 and list3.offset == 0, "the cursor opens on row 1")
    for _ = 1, 4 do tap("down") end
    view = list3:view()
    L.check(view.moves[list3.offset + list3.cursor + 1].id == "FLAMETHROWER", "down to the new move")
    L.check(tonumber(view.moves[5].power) == tonumber(data.moves.FLAMETHROWER.power),
      "its panel has its power (%s)", tostring(view.moves[5].power))
    L.U.wait(10)
    L.U.still(game, L.out .. "/relearn-forget-newmove.png")
    -- A on the new move: "Stop learning?", whose NO goes back to the ask.
    local stopAsked, answeredNo = false, false
    local ChoiceBox = require("src.ui.ChoiceBox")
    tap("a", 20)
    for _ = 1, 200 do
      local top = game.stack:top()
      if top and top.mode == "newmove" then break end
      local isStop = top and top.pages and flatText(top.pages):find("Stop learning", 1, true)
      if isStop then stopAsked = true end
      -- Stop learning? NO (down on its YES/NO box, A), then "Delete an
      -- older move?" YES.
      if stopAsked and not answeredNo and top and not top.pages and getmetatable(top) == ChoiceBox then
        answeredNo = true
        tap("down", 4)
      end
      tap("a", 6)
    end
    L.check(stopAsked, "A on the new move asks Stop learning?")
    local again = game.stack:top()
    L.check(again and again.mode == "newmove", "and NO comes back to the list")
    if again and again.mode == "newmove" then
      tap("down", 6)
      tap("a", 20)
      for _ = 1, 300 do
        if learned ~= nil then break end
        tap("a", 6)
      end
      L.check(learned == true and tm.moves[2].id == "FLAMETHROWER" and knows(tm, "TACKLE"),
        "row 2 forgotten for Flamethrower (%s)", names(tm))
    end
  end

  -- A level-up in battle with four moves.
  local up
  local def = data.pokemon.QUILAVA
  local nextMove, nextLevel
  for _, row in ipairs(def.levelMoves or {}) do
    local at = row.level or 0
    if not nextMove and at > 20 and at <= 40 then nextMove, nextLevel = row.move, row.level end
  end
  L.check(nextMove ~= nil, "Quilava has a level move after 20 (%s at %s)", tostring(nextMove), tostring(nextLevel))
  up = Mon.new(data, "QUILAVA", nextLevel - 1)
  up.moves = {}
  for _, id in ipairs({ "TACKLE", "EMBER", "LEER", "QUICK_ATTACK" }) do
    up.moves[#up.moves + 1] = { id = id, pp = data.moves[id].pp, maxPp = data.moves[id].pp }
  end
  up.experience = Mon.experienceForLevel(Mon.growthFor(data, def.growthRate), nextLevel) - 1
  up.item = nil
  up.hp = up.maxHp
  save.party = { up }
  L.say("stand-in: a level %d Quilava one point from %d, knowing four moves", nextLevel - 1, nextLevel)
  local wild = Mon.new(data, "SENTRET", 30, { wild = true })
  wild.moves = { { id = "SPLASH", pp = 40, maxPp = 40 } }
  wild.item = nil
  wild.hp = 1
  L.check(game.world:startBattle({ wild = wild }), "a wild battle starts")
  local bscreen
  L.waitFor("the battle screen", function()
    local top = game.stack:top()
    if top and top.battle then bscreen = top return true end
  end, 600)
  local battleList
  for _ = 1, 3000 do
    local top = game.stack:top()
    if top and top.mode == "newmove" then battleList = top break end
    if not top or (top ~= bscreen and not top.battle) and bscreen.battle.over then break end
    if bscreen.phase == "menu" then
      bscreen.battle.enemy.hp = 1
      tap("a", 4)
      if bscreen.phase == "moves" then bscreen.moveIndex = 1 tap("a", 2) end
    else
      tap("a", 2)
    end
  end
  L.check(battleList ~= nil, "the level-up's forget list over the battle")
  if battleList then
    L.check(#battleList.ids == 5 and battleList.ids[5] == nextMove, "five rows, %s last (%s)", tostring(nextMove),
      table.concat(battleList.ids, ","))
    L.check(bscreen.phase == "submenu", "the battle waits under it (%s)", tostring(bscreen.phase))
    L.U.wait(10)
    L.U.still(game, L.out .. "/relearn-forget-battle.png")
    tap("a", 20)
    for _ = 1, 600 do
      if game.stack:top() ~= bscreen and not (game.stack:top() and game.stack:top().battle) then break end
      tap("a", 4)
    end
    L.check(up.moves[1].id == nextMove and knows(up, "EMBER"), "Tackle forgotten for %s (%s)", tostring(nextMove),
      names(up))
  end
  P.settle(game)

  -- The Move Deleter's list (World:chooseMoveToDelete).
  local victim = quilava({ "TACKLE", "EMBER", "LEER", "QUICK_ATTACK" })
  save.party = { victim }
  local deletedSlot = "none"
  game.world:chooseMoveToDelete(victim, function(slot) deletedSlot = slot end)
  local dlist = game.stack:top()
  L.check(dlist and dlist.mode == "deleter" and #dlist.ids == 4, "the Move Deleter's list is MOVESCREEN_DELETER (%s)",
    tostring(dlist and dlist.mode))
  L.U.wait(10)
  L.U.still(game, L.out .. "/relearn-deleter.png")
  tap("down"); tap("down"); tap("a", 10)
  L.check(deletedSlot == 3, "row 3 answered (%s)", tostring(deletedSlot))

  -- A long reminder list scrolled to its middle: ▲ and ▼ (move-screens-plan.md).
  local elder = Mon.new(data, "TYPHLOSION", 60)
  elder.moves = { { id = "EMBER", pp = 25, maxPp = 25 } }
  local long = Relearn.movesFor(data, elder)
  L.say("a level 60 Typhlosion knowing Ember: %d moves to relearn", #long)
  if #long > 6 then
    local rl = Screens.push(game, "GleamingRelearn", { mon = elder, moves = long,
      onChoose = function() game.stack:pop() end, onCancel = function() game.stack:pop() end })
    for _ = 1, 6 do tap("down") end
    L.check(rl and rl.offset > 0, "the list scrolled (offset %s)", tostring(rl and rl.offset))
    L.U.wait(10)
    L.U.still(game, L.out .. "/relearn-list-scrolled.png")
    tap("b", 10)
  end

  -- The Move Tutor's party list (docs/dev/move-screens-plan.md,
  -- decision 9): the cart's party view, with Able / Learned.
  local tutee = quilava({ "TACKLE", "EMBER" })
  local knower = quilava({ "TACKLE", "THUNDERPUNCH" })
  save.party = { tutee, knower }
  local tutorDone = "none"
  Screens.push(game, "Gen2MoveTutor", { move = "THUNDERPUNCH", moveName = "ThunderPunch",
    onDone = function(l) tutorDone = l end })
  L.U.wait(20)
  local tutor = game.stack:top()
  local tlist = tutor and tutor.list
  L.check(tlist and tlist.base ~= nil and tlist.ctx ~= nil, "the Move Tutor's list is the cart's party view")
  if tlist and tlist.polishedView then
    local labels = {}
    for i, row in ipairs(tlist.polishedView.rows or {}) do labels[i] = tostring(row.tmhm) end
    L.say("tutor labels: %s", table.concat(labels, ","))
    L.check(tostring((tlist.polishedView.rows or {})[2] and tlist.polishedView.rows[2].tmhm):find("earn") ~= nil,
      "the mon that knows it: Learned")
  end
  L.U.still(game, L.out .. "/relearn-tutor-party.png")
  tap("b", 20)
  L.check(tutorDone == false, "B leaves the tutor (%s)", tostring(tutorDone))

  L.pass("RELEARN, the Move Maniac, an HM forgotten and the forget lists")
end
