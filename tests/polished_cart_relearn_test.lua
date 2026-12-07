-- RELEARN, the Move Maniac and the HM rule (cart/runtime/Relearn.lua and
-- ui/RelearnList.lua, phase 12, PR 3b), without the ROM: GetForgottenMoves'
-- list (level, known moves, repeats, the form's own table, an egg), the
-- submenu row, the reminder's flows on a stub game, Special_MoveTutor 0,
-- the HM tables emptied, and the list's cursor and layout (ui/MovesView.lua,
-- docs/dev/move-screens-plan.md).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Relearn = require("cart.runtime.Relearn")
local Forms = require("cart.runtime.Forms")
local RelearnList = require("cart.runtime.ui.RelearnList")
local MovesView = require("cart.runtime.ui.MovesView")
local MonCard = require("cart.runtime.ui.MonCard")
local SmallFont = require("cart.runtime.ui.SmallFont")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq
local function list(t) return table.concat(t, ",") end

-- ------------------------------------------------------------ the rule

local CYNDAQUIL = { levelMoves = {
  { level = 1, move = "TACKLE" }, { level = 1, move = "LEER" }, { level = 6, move = "SMOKESCREEN" },
  { level = 12, move = "EMBER" }, { level = 19, move = "QUICK_ATTACK" }, { level = 12, move = "LEER" },
} }
eq(list(Relearn.forgotten(CYNDAQUIL, 12, { { id = "EMBER" }, { id = "TACKLE" } })), "LEER,SMOKESCREEN",
  "level 12 knowing Ember and Tackle: Leer once, Smokescreen")
eq(list(Relearn.forgotten(CYNDAQUIL, 5, {})), "TACKLE,LEER", "level 5: the level 1 moves")
eq(list(Relearn.forgotten(CYNDAQUIL, 19, { "TACKLE", "LEER", "SMOKESCREEN", "EMBER" })), "QUICK_ATTACK",
  "ids as plain strings count as known")
eq(#Relearn.forgotten(CYNDAQUIL, 1, { "TACKLE", "LEER" }), 0, "everything known: nothing")
eq(#Relearn.forgotten(nil, 50, {}), 0, "no record: nothing")

-- The form's own table (Forms.defFor), and an egg.
local data = {
  moves = { TACKLE = { pp = 35 }, LEER = { pp = 30 }, BITE = { pp = 25 }, EMBER = { pp = 25 } },
  pokemon = { GROWLITHE = { levelMoves = { { level = 1, move = "LEER" }, { level = 4, move = "EMBER" } } } },
}
local defFor = Forms.defFor
Forms.defFor = function(d, mon)
  if mon.form == "HISUIAN" then return { levelMoves = { { level = 1, move = "BITE" } } } end
  return defFor(d, mon)
end
eq(list(Relearn.movesFor(data, { species = "GROWLITHE", level = 10, moves = {} })), "LEER,EMBER", "plain Growlithe")
eq(list(Relearn.movesFor(data, { species = "GROWLITHE", form = "HISUIAN", level = 10, moves = {} })), "BITE",
  "a form reads its own table")
eq(#Relearn.movesFor(data, { species = "GROWLITHE", isEgg = true, level = 1, moves = {} }), 0, "an egg: nothing")
eq(#Relearn.movesFor(data, { species = "EGG", level = 1, moves = {} }), 0, "an EGG species: nothing")

-- ------------------------------------------------------------ the row

local function ids(items)
  local out = {}
  for _, item in ipairs(items) do out[#out + 1] = item.id end
  return list(out)
end
local base = {
  { id = "STATS" }, { id = "SWITCH" }, { id = "MOVE" }, { id = "ITEM" }, { id = "CANCEL" },
}
local rows = Relearn.submenu(base, { species = "GROWLITHE" })
eq(ids(rows), "STATS,SWITCH,RELEARN,MOVE,ITEM,CANCEL", "RELEARN under SWITCH")
eq(rows[3].label, "Relearn", "its label")
check(type(rows[3].onSelect) == "function", "it runs through onSelect")
eq(ids(Relearn.submenu(base, { species = "EGG", isEgg = true })), "STATS,SWITCH,MOVE,ITEM,CANCEL", "an egg: no row")
-- The row needs the Move Journal (InfoUnlocks.lua), or INFO All.
eq(Relearn.allowed({ inventory = {} }), false, "no Move Journal: no row")
eq(Relearn.allowed({ inventory = { MOVE_JOURNAL = 1 } }), true, "the Move Journal: the row")
eq(Relearn.allowed({ inventory = {}, gleamingOptions = { info = "all" } }), true, "INFO All: the row")
local full = {
  { id = "CUT", fieldMove = true }, { id = "SURF", fieldMove = true }, { id = "FLASH", fieldMove = true },
  { id = "STATS" }, { id = "SWITCH" }, { id = "MOVE" }, { id = "ITEM" }, { id = "CANCEL" },
}
eq(ids(Relearn.submenu(full, { species = "X" })), "CUT,SURF,FLASH,STATS,SWITCH,RELEARN,MOVE,ITEM,CANCEL",
  "three field moves: eight rows without MOVE, CANCEL stays")
local over = {
  { id = "CUT", fieldMove = true }, { id = "SURF", fieldMove = true }, { id = "FLASH", fieldMove = true },
  { id = "STATS" }, { id = "SWITCH" }, { id = "ITEM" }, { id = "MAIL" }, { id = "CANCEL" },
}
eq(ids(Relearn.submenu(over, { species = "X" })), "CUT,SURF,FLASH,STATS,SWITCH,RELEARN,ITEM,MAIL",
  "past NUM_MONMENU_ITEMS: CANCEL goes")
local two = {
  { id = "CUT", fieldMove = true }, { id = "SURF", fieldMove = true },
  { id = "STATS" }, { id = "SWITCH" }, { id = "MOVE" }, { id = "ITEM" }, { id = "CANCEL" },
}
eq(ids(Relearn.submenu(two, { species = "X" })), "CUT,SURF,STATS,SWITCH,RELEARN,MOVE,ITEM,CANCEL",
  "two field moves: CANCEL stays")

-- ------------------------------------------------------------ the flows

package.loaded["src.ui.Screens"] = {
  push = function(game, id, opts)
    local inst = { id = id, opts = opts }
    game.stack:push(inst)
    return inst
  end,
}
local happiness = {}
require("src.core.gen2.Happiness").change = function(_mon, kind) happiness[#happiness + 1] = kind end

local function newGame(learnAnswer)
  local game = { data = data, said = {}, sfx = {}, learned = {} }
  game.stack = { states = {} }
  function game.stack:push(s) self.states[#self.states + 1] = s end
  function game.stack:pop() self.states[#self.states] = nil end
  function game.stack:top() return self.states[#self.states] end
  game.world = { playSfxNamed = function(_, name) game.sfx[#game.sfx + 1] = name end }
  function game:say(text, onDone)
    self.said[#self.said + 1] = text
    if onDone then onDone() end
  end
  function game:learnMoveOn(mon, moveId, onDone)
    self.learned[#self.learned + 1] = moveId
    local ok = learnAnswer(mon, moveId)
    if ok then table.insert(mon.moves, { id = moveId }) end
    onDone(ok)
  end
  return game
end

-- Nothing to offer: SFX_WRONG and MoveReminderNoMovesText.
local game = newGame(function() return true end)
local doneWith
Relearn.open(game, { species = "GROWLITHE", level = 1, moves = { { id = "LEER" } } },
  { onDone = function(v) doneWith = v end })
eq(game.sfx[1], "Sfx_Wrong", "no moves: SFX_WRONG")
eq(game.said[1], "[MoveReminderNoMovesText]", "no moves: the Move Maniac's line")
eq(doneWith, false, "no moves: nothing learned")
eq(#game.stack.states, 0, "no moves: no list")

-- The menu's RELEARN: the list, a pick, learned, no friendship.
happiness = {}
game = newGame(function() return true end)
local mon = { species = "GROWLITHE", level = 10, moves = { { id = "TACKLE" } } }
Relearn.fromMenu(mon, game)
local top = game.stack:top()
eq(top and top.id, "GleamingRelearn", "RELEARN opens the list")
eq(list(top.opts.moves), "LEER,EMBER", "with the forgotten moves")
top.opts.onChoose("EMBER")
eq(game.learned[1], "EMBER", "the pick goes to LearnMove")
eq(#game.stack.states, 0, "the list is gone after learning")
eq(#happiness, 0, "RELEARN gives no friendship")

-- Declined at "which move to forget": back to the list (the menu's RELEARN).
game = newGame(function() return false end)
mon = { species = "GROWLITHE", level = 10, moves = { { id = "TACKLE" } } }
Relearn.fromMenu(mon, game)
game.stack:top().opts.onChoose("LEER")
top = game.stack:top()
eq(top and top.id, "GleamingRelearn", "declined: the list again")
top.opts.onCancel()
eq(#game.stack.states, 0, "B leaves it")

-- Special_MoveTutor 0: the party, the list, friendship and 0.
happiness = {}
game = newGame(function() return true end)
local answer
Relearn.tutor(game, function(v) answer = v end)
local party = game.stack:top()
eq(party and party.id, "Gen2PartyMenu", "the Move Maniac opens the party")
eq(party.opts.prompt, "Tutor which <PK><MN>?", "TutorWhichPKMNString")
eq(party.opts.relearner({ species = "GROWLITHE", level = 10, moves = {} }), true, "Able")
eq(party.opts.relearner({ species = "GROWLITHE", level = 1, moves = { { id = "LEER" } } }), false, "Not able")
party.opts.onChoose(1, { species = "EGG", isEgg = true, moves = {} })
eq(game.sfx[#game.sfx], "Sfx_Wrong", "an egg: SFX_WRONG")
eq(game.stack:top(), party, "an egg: the party stays")
mon = { species = "GROWLITHE", level = 10, moves = { { id = "TACKLE" } } }
party.opts.onChoose(1, mon)
game.stack:top().opts.onChoose("LEER")
eq(happiness[1], "LEARNMOVE", "HAPPINESS_LEARNMOVE")
eq(answer, 0, "learned: 0")
eq(#game.stack.states, 0, "the party closes")

-- B on the list goes back to the party; B on the party is -1.
game = newGame(function() return true end)
answer = nil
Relearn.tutor(game, function(v) answer = v end)
party = game.stack:top()
party.opts.onChoose(1, { species = "GROWLITHE", level = 10, moves = {} })
game.stack:top().opts.onCancel()
eq(game.stack:top(), party, "B on the list: the party again")
eq(answer, nil, "and no answer yet")
party.opts.onCancel()
eq(answer, 255, "B on the party: -1")

-- Declined learning under the Move Maniac: back to the party (.didnt_learn).
game = newGame(function() return false end)
answer = nil
Relearn.tutor(game, function(v) answer = v end)
party = game.stack:top()
party.opts.onChoose(1, { species = "GROWLITHE", level = 10, moves = {} })
game.stack:top().opts.onChoose("EMBER")
eq(game.stack:top(), party, "declined: the party again")
eq(answer, nil, "declined: no answer")

-- The special: hScriptVar 0 runs the reminder, other values keep the tutor.
local Specials = require("cart.runtime.Specials")
local seen
Specials.relearner = function(vm) seen = vm return 0 end
local vm = { scriptVar = 0 }
Specials.HANDLERS.MoveTutor(vm)
eq(seen, vm, "Special_MoveTutor 0 is the reminder")
eq(vm.scriptVar, 0, "and its answer")
Specials.relearner = function() return 255 end
vm = { scriptVar = 0 }
Specials.HANDLERS.MoveTutor(vm)
eq(vm.scriptVar, 255, "B: $FF")
Specials.relearner = nil

-- ------------------------------------------------------------ the HM rule

local HM = { CUT = true, SURF = true }
local function learnMoveOn() return HM end
local BATTLE_HM = { FLY = true }
local function update() return BATTLE_HM end
-- Phase 38 (the audit's B10): Game2's table missing stops the load, by name.
local okU, errU = pcall(Relearn.unlockHMs, { learnMoveOn = learnMoveOn }, { update = update })
check(not okU and tostring(errU):find("HM_MOVES", 1, true) ~= nil,
  "no upvalue named HM_MOVES on Game2.learnMoveOn: a loud failure (" .. tostring(errU) .. ")")
eq(Relearn.unlockHMs(nil, { update = update }), 0, "the battle's older table is optional: none")
local HM_MOVES = { CUT = true, STRENGTH = true }
local function learn2() return HM_MOVES end
local function update2() return HM_MOVES and 1 end
eq(Relearn.unlockHMs({ learnMoveOn = learn2 }, { update = update2 }), 2, "both checks found")
eq(next(HM_MOVES), nil, "the table is empty: every HM can be forgotten")
-- The engine's own functions carry it.
local okG, Game2 = pcall(require, "src.core.Game2")
if okG and type(Game2) == "table" then
  local t = Relearn.upvalueTable(Game2.learnMoveOn, "HM_MOVES")
  check(t ~= nil, "Game2.learnMoveOn closes over HM_MOVES")
end
local okB, BattleState = pcall(require, "src.ui.gen2.BattleState")
if okB and type(BattleState) == "table" then
  -- v0.4.7: the battle's check is BattleState:isHMMove, no upvalue.
  check(type(BattleState.isHMMove) == "function", "BattleState has isHMMove")
  eq(Relearn.unlockHMs(nil, BattleState), 1, "and the cart answers it")
  eq(BattleState.isHMMove({}, "CUT"), false, "Cut can be forgotten in battle")
end

-- ------------------------------------------------------------ the list

local function step(c, o, n, key) return table.concat({ RelearnList.step(c, o, n, key) }, ",") end
eq(RelearnList.ROWS, 5, "five rows in view")
eq(step(0, 0, 9, "down"), "1,0", "down")
eq(step(4, 0, 9, "down"), "4,1", "down at the bottom row scrolls")
eq(step(4, 4, 9, "down"), "4,4", "down at the end stays")
eq(step(1, 0, 2, "down"), "1,0", "two moves: down stops")
eq(step(3, 0, 5, "down"), "4,0", "five moves (newmove): down to the fifth, no scroll")
eq(step(4, 0, 5, "down"), "4,0", "and it stays")
eq(step(3, 0, 4, "down"), "3,0", "four moves (deleter): down stops at the fourth")
eq(step(0, 2, 9, "up"), "0,1", "up at the top row scrolls")
eq(step(0, 0, 9, "up"), "0,0", "up at the start stays")
eq(step(2, 1, 12, "left"), "0,1", "left: the top row")
eq(step(0, 6, 12, "left"), "0,1", "left again: a page up")
eq(step(0, 3, 12, "left"), "0,0", "a page up stops at 0")
eq(step(1, 0, 12, "right"), "4,0", "right: the bottom row")
eq(step(4, 0, 12, "right"), "4,5", "right again: a page down")
eq(step(4, 5, 12, "right"), "4,7", "a page down stops at n - 5")
eq(step(0, 0, 2, "right"), "1,0", "right with two moves: the last")
eq(step(0, 0, 4, "right"), "3,0", "right with four: the fourth")

-- ------------------------------------------------------------ the layout

local function mv(name, t, pp, maxPp, power, accuracy, desc)
  return { name = name, typeName = t, type = t, category = "PHYSICAL", pp = pp, maxPp = maxPp or pp,
    power = power, accuracy = accuracy, desc = desc or (name .. " desc.") }
end
local KNOWN = { mv("Ember", "FIRE", 7, 25, 40, 100), mv("Leer", "NORMAL", 30, 30, 0, 100),
  mv("Quick Attack", "NORMAL", 30, 30, 40, 100), mv("Swift", "NORMAL", 20, 20, 60, nil) }
KNOWN[4].neverMiss = true
local function find(out, pred) for _, d in ipairs(out) do if pred(d) then return d end end end
local function findText(out, text) return find(out, function(d) return d.text == text or d.small == text end) end
local function count(out, pred) local n = 0 for _, d in ipairs(out) do if pred(d) then n = n + 1 end end return n end
local function rowsOf(out) return count(out, function(d) return d.text and d.x >= 8 and d.y >= 21 and d.y < 121 end) end

local learnMoves = {}
for i, m in ipairs(KNOWN) do learnMoves[i] = m end
learnMoves[5] = mv("Flamethrower", "FIRE", 15, 15, 90, 100, "A powerful fire attack.")
local out = MovesView.layout({ mode = "newmove", name = "Quilava", level = 36, moves = learnMoves, knownCount = 4,
  cursor = 0, offset = 0, typeColours = { FIRE = { 240, 128, 48 } } })
eq(rowsOf(out), 5, "newmove: five rows in view")
local tile = find(out, function(d) return d.tile end)
eq(tile and tile.tile, "M_LEARN", "newmove: the Learn tile")
check(findText(out, "Forget which?") ~= nil, "and its prompt")
eq(findText(out, "Flamethrower").y, 21 + 4 * 20 + 2, "the new move is the fifth row, at y 101")
eq(findText(out, "Flamethrower").x, 14, "its name 6 px further right")
check(find(out, function(d) return d.glyph and d.y == 101 + 7 end) ~= nil, "the '+' on its tab")
check(find(out, function(d) return d.rect and d.y == 101 and d.w == 10 end) ~= nil, "its green tab")
check(findText(out, "PP 15/15") ~= nil, "its PP as the rows above (default twice)")
check(findText(out, "PP 7/25") ~= nil, "a known move's current/max")
local lit = find(out, function(d) return d.rect == MonCard.COL.picked end)
eq(lit and lit.y, 21, "the cursor on the first known move")
check(findText(out, "Ember desc.") ~= nil, "the footer: the highlighted move's description")
eq(findText(out, "Ember desc.").y, 126, "at y 126")
check(findText(out, "Lv36") ~= nil, "the level in the bar")
check(find(out, function(d) return d.call == "icon" end) ~= nil, "the mini")
out = MovesView.layout({ mode = "newmove", name = "Quilava", level = 36, moves = learnMoves, knownCount = 4,
  cursor = 4, offset = 0 })
lit = find(out, function(d) return d.rect == MonCard.COL.picked end)
eq(lit and lit.y, 101, "the cursor on the new move")
check(findText(out, "A powerful fire attack.") ~= nil, "its description")
check(findText(out, "Pow 90  Acc 100") ~= nil, "its power and accuracy")

local OLD = {}
for i = 1, 9 do OLD[i] = mv("Move" .. string.char(64 + i), "NORMAL", 10 + i, 10 + i, 40, 100) end
out = MovesView.layout({ mode = "reminder", name = "Q", level = 5, moves = OLD, cursor = 2, offset = 0 })
eq(rowsOf(out), 5, "reminder: five rows")
eq(find(out, function(d) return d.tile end).tile, "M_REMIND", "the Remind tile")
check(findText(out, "3/9") ~= nil, "the counter")
check(findText(out, "PP 11") ~= nil, "PP: the default, one number")
check(find(out, function(d) return d.glyph == MovesView.DOWN end) ~= nil, "top: ▼, more below")
check(find(out, function(d) return d.glyph == MovesView.UP end) == nil, "and no ▲")
out = MovesView.layout({ mode = "reminder", name = "Q", level = 5, moves = OLD, cursor = 2, offset = 2 })
check(findText(out, "5/9") ~= nil, "middle: the counter from the offset")
check(findText(out, "MoveC") ~= nil and findText(out, "MoveB") == nil, "the rows from the offset")
check(find(out, function(d) return d.glyph == MovesView.UP end) ~= nil, "▲")
check(find(out, function(d) return d.glyph == MovesView.DOWN end) ~= nil, "and ▼")
out = MovesView.layout({ mode = "reminder", name = "Q", level = 5, moves = OLD, cursor = 4, offset = 4 })
check(findText(out, "9/9") ~= nil, "end: 9/9")
check(find(out, function(d) return d.glyph == MovesView.DOWN end) == nil, "no ▼ at the end")
out = MovesView.layout({ mode = "reminder", name = "Q", level = 5, moves = { OLD[1], OLD[2] }, cursor = 0, offset = 0 })
eq(count(out, function(d) return d.text == "-" end), 3, "a list of two: '-' past the end")
check(find(out, function(d) return d.glyph end) == nil, "no arrows")
out = MovesView.layout({ mode = "reminder", tile = "M_TEACH", name = "Q", level = 5, moves = { OLD[1] } })
eq(find(out, function(d) return d.tile end).tile, "M_TEACH", "the egg tutor's Teach tile")

out = MovesView.layout({ mode = "deleter", name = "Q", level = 5, moves = KNOWN, cursor = 1, offset = 0 })
eq(rowsOf(out), 4, "deleter: four rows")
eq(find(out, function(d) return d.tile end).tile, "M_FORGET", "the Forget tile")
check(findText(out, "Which move?") ~= nil, "its prompt")
eq(findText(out, "A Forget").colour, MovesView.FORGET, "A Forget in red")
eq(findText(out, "Leer desc.").y, 106, "the footer from y 101")
check(findText(out, "Pow ---  Acc 100") ~= nil, "no power: ---")
check(findText(out, "Pow 60  Acc ---") ~= nil, "never misses: ---")
out = MovesView.layout({ mode = "deleter", name = "Q", level = 5, moves = { KNOWN[1] }, cursor = 0, offset = 0 })
eq(count(out, function(d) return d.text == "-" end), 3, "deleter with one move: three '-'")

-- A twelve-letter move with a two-digit PP stays left of its PP.
out = MovesView.layout({ mode = "deleter", name = "Q", level = 5,
  moves = { mv("Dragonbreath", "DRAGON", 20, 20, 60, 100) } })
local nameD, ppD = findText(out, "Dragonbreath"), findText(out, "PP 20/20")
check(nameD.x + 12 * 8 <= ppD.x, "a twelve-letter name clears its PP")
-- A ten-letter nickname: the prompt goes when it would collide.
out = MovesView.layout({ mode = "newmove", name = "Charmander", level = 100, moves = learnMoves, knownCount = 4 })
local nick = findText(out, "Charmander")
local prompt = findText(out, "Forget which?")
check(nick ~= nil, "the nickname")
check(prompt == nil or prompt.x + SmallFont.width(prompt.small) <= nick.x - 3, "the prompt never touches it")

-- ------------------------------------------------------------ the modes

local ctx = { moves = {
  TACKLE = { name = "Tackle", pp = 35, power = 40, accuracy = 100, type = "NORMAL", category = "physical" },
  EMBER = { name = "Ember", pp = 25, power = 40, accuracy = 100, type = "FIRE", category = "special" },
  LEER = { name = "Leer", pp = 30, accuracy = 100, type = "NORMAL", category = "status" },
  QUICK_ATTACK = { name = "Quick Attack", pp = 30, power = 40, accuracy = 100, type = "NORMAL" },
  FLAME_WHEEL = { name = "Flame Wheel", pp = 25, power = 60, accuracy = 100, type = "FIRE" },
}, categoryIndex = {}, typeIndex = {} }
local gameData = { moves = ctx.moves }
local pressed
local fakeGame = { data = gameData, input = { wasPressed = function(_, k) return k == pressed end } }
local q = { nickname = "Quilava", level = 21, moves = {
  { id = "TACKLE", pp = 20 }, { id = "EMBER", pp = 25 }, { id = "LEER", pp = 1 }, { id = "QUICK_ATTACK", pp = 30 },
} }
local function newList(opts)
  local got = {}
  opts.onChoose = function(v) got.choose = v end
  opts.onCancel = function() got.cancel = true end
  return RelearnList.new(ctx, fakeGame, opts), got
end
local function press(screen_, key) pressed = key; screen_:update(0); pressed = nil end

local lst, got = newList({ mode = "newmove", mon = q, newMove = "FLAME_WHEEL" })
local v = lst:view()
eq(#v.moves, 5, "newmove: the four moves and the new one")
eq(v.moves[5].name, "Flame Wheel", "the new move is the fifth row")
eq(v.moves[1].pp .. "/" .. v.moves[1].maxPp, "20/35", "a known move: its current PP over its maximum")
eq(v.moves[3].pp .. "/" .. v.moves[3].maxPp, "1/30", "Leer at 1")
eq(v.moves[5].pp .. "/" .. v.moves[5].maxPp, "25/25", "the new move: its default PP")
eq(lst.cursor, 0, "the cursor opens on row 1 (Polished's)")
press(lst, "down"); press(lst, "a")
eq(got.choose, 2, "A on row 2 answers slot 2")
lst, got = newList({ mode = "newmove", mon = q, newMove = "FLAME_WHEEL" })
for _ = 1, 4 do press(lst, "down") end
eq(lst.offset + lst.cursor + 1, 5, "down four times: the new move's row")
eq(lst.offset, 0, "no scrolling: all five in view")
eq(lst:view().moves[lst.offset + lst.cursor + 1].name, "Flame Wheel", "its panel")
press(lst, "a")
check(got.cancel and got.choose == nil, "A on the new move is cancel (ForgetMove's cp 5)")
lst, got = newList({ mode = "newmove", mon = q, newMove = "FLAME_WHEEL" })
press(lst, "b")
check(got.cancel and got.choose == nil, "B is cancel")
eq(RelearnList.answer("newmove", 4, "QUICK_ATTACK", 4), 4, "row 4: slot 4")
eq(RelearnList.answer("newmove", 5, "FLAME_WHEEL", 4), nil, "row 5: nil")
eq(RelearnList.answer("reminder", 3, "EMBER"), "EMBER", "reminder: the id")
eq(RelearnList.answer("deleter", 3, "LEER", 4), 3, "deleter: the slot")

lst = newList({ mode = "newmove", mon = q, newMove = "FLAME_WHEEL",
  known = { { id = "EMBER", pp = 5 }, { id = "TACKLE", pp = 6 }, { id = "LEER", pp = 7 }, { id = "TACKLE", pp = 8 } } })
local first = lst:view().moves[1]
eq(first.name .. first.pp, "Ember5", "known: the battle's own move list wins over mon.moves")

lst, got = newList({ mode = "deleter", mon = q })
eq(#lst:view().moves, 4, "deleter: four rows, no fifth")
press(lst, "down"); press(lst, "down"); press(lst, "a")
eq(got.choose, 3, "deleter: A answers the slot")

lst, got = newList({ moves = { "EMBER", "LEER" }, mon = q })
eq(lst.mode, "reminder", "reminder is the default")
eq(lst:view().moves[1].pp .. "/" .. lst:view().moves[1].maxPp, "25/25", "reminder: default PP twice")
press(lst, "down"); press(lst, "a")
eq(got.choose, "LEER", "reminder: A answers the id")

-- ------------------------------------------------------------ the wiring

-- learnMoveOn: the pending move while it runs, the outer one back after.
local finishInner
local G = { learnMoveOn = function(_, _, _, onDone) finishInner = onDone end }
Relearn.wrapLearnMoveOn(G)
local outerMon, innerMon = {}, {}
RelearnList.state.pending = nil
local learnedWith
G.learnMoveOn({}, outerMon, "EMBER", function(x) learnedWith = x end)
local outerFinish = finishInner
eq(RelearnList.state.pending.move, "EMBER", "learnMoveOn: the move kept for the list")
G.learnMoveOn({}, innerMon, "LEER")
eq(RelearnList.state.pending.move, "LEER", "a learn inside a learn")
finishInner(true)
eq(RelearnList.state.pending.move, "EMBER", "the outer one back")
outerFinish(false)
eq(RelearnList.state.pending, nil, "and nothing after")
eq(learnedWith, false, "onDone still runs with the answer")

-- The battle: YES opens the list; a slot resolves, cancel asks to stop.
local Screens = require("src.ui.Screens")
local realPush = Screens.push
local pushed
Screens.push = function(_, id, opts) pushed = { id = id, opts = opts }; return pushed end
local B = { answerForgetPrompt = function(self) self.engineList = true end }
Relearn.wrapBattleForget(B)
local popped = 0
local log = {}
local battle = {
  party = { q },
  partyMoves = function(_, m) return m.moves end,
  resolveForget = function(_, index, slot, entry, name)
    log[#log + 1] = ("resolve %d %d %s %s"):format(index, slot, entry.id, name)
  end,
  takeEvents = function() return {} end,
}
local bs = {
  phase = "ask-forget", battle = battle,
  game = { stack = { pop = function() popped = popped + 1 end } },
  pendingLearn = { index = 1, move = { id = "FLAME_WHEEL", pp = 25 }, moveName = "Flame Wheel" },
  askStopLearning = function() log[#log + 1] = "stop" end,
  pushFront = function() log[#log + 1] = "front" end,
  advanceQueue = function() log[#log + 1] = "queue" end,
}
B.answerForgetPrompt(bs, true)
eq(pushed and pushed.id, "GleamingRelearn", "battle YES: the cart's list")
eq(pushed.opts.mode .. " " .. pushed.opts.newMove, "newmove FLAME_WHEEL", "in newmove with the move")
eq(bs.phase, "submenu", "the battle waits under it")
check(not bs.engineList, "the engine's inline list is not reached")
pushed.opts.onChoose(3)
eq(table.concat(log, ","), "resolve 1 3 FLAME_WHEEL Flame Wheel,front,queue", "a slot: resolveForget and the queue")
eq(bs.pendingLearn, nil, "the learn is done")
eq(bs.phase, "resolving", "and the battle goes on")
log = {}
bs.phase, bs.pendingLearn = "ask-forget", { index = 1, move = { id = "FLAME_WHEEL" }, moveName = "Flame Wheel" }
B.answerForgetPrompt(bs, true)
pushed.opts.onCancel()
eq(table.concat(log, ","), "stop", "cancel: Stop learning?")
pushed = nil
bs.phase = "stop-learning"
B.answerForgetPrompt(bs, true)
check(pushed == nil and bs.engineList, "other prompts: the engine's")

-- The Move Deleter.
local W = { chooseMoveToDelete = function() return "engine" end }
Relearn.wrapMoveDeleter(W)
local deleted = "unset"
popped = 0
local world = { game = { stack = { pop = function() popped = popped + 1 end } } }
check(W.chooseMoveToDelete(world, q, function(s) deleted = s end) == true, "the deleter opens the list")
eq(pushed.opts.mode, "deleter", "in deleter mode")
pushed.opts.onChoose(2)
eq(deleted, 2, "a slot")
eq(popped, 1, "the list popped once")
pushed.opts.onCancel()
eq(deleted, 2, "answered once only")
W.chooseMoveToDelete(world, q, function(s) deleted = s end)
pushed.opts.onCancel()
eq(deleted, nil, "B: nil")
Screens.push = realPush

print(("relearn: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
