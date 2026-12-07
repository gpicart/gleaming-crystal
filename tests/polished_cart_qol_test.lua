-- Phase 19, PR 1: the cursors with memory (ui/Cursors.lua), the Pokedex's
-- level-up moves page (ui/DexMoves.lua) and the stat tags (ui/StatTags.lua).
-- Without LOVE: the pure parts, on synthetic saves, learnsets and stages.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Cursors = require("cart.runtime.ui.Cursors")
local DexMoves = require("cart.runtime.ui.DexMoves")
local StatTags = require("cart.runtime.ui.StatTags")
local Options = require("cart.runtime.Options")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the options
eq(Options.get({}, "cursorMemory"), true, "CURSOR MEMORY on by default")
eq(Options.get({}, "statTags"), true, "STAT TAGS on by default")
Cursors.state.options = Options
StatTags.state.options = Options
check(Cursors.enabled({}), "cursors on without the key")
check(not Cursors.enabled({ gleamingOptions = { cursorMemory = false } }), "cursors off")
check(not StatTags.enabled({ gleamingOptions = { statTags = false } }), "tags off")

-- ------------------------------------------------------------ FIGHT
local save = {}
eq(Cursors.recall(save, 1, "TOTODILE", 4), nil, "nothing remembered yet")
Cursors.remember(save, 1, "TOTODILE", 3)
eq(Cursors.recall(save, 1, "TOTODILE", 4), 3, "the third move remembered")
eq(Cursors.recall(save, 1, "TOTODILE", 2), 2, "clamped to a shrunk moveset")
eq(Cursors.recall(save, 1, "PIDGEY", 4), nil, "another species in the slot does not inherit")
eq(Cursors.recall(save, 2, "TOTODILE", 4), nil, "another slot has its own")
Cursors.remember(save, 2, "PIDGEY", 4)
eq(Cursors.recall(save, 2, "PIDGEY", 4), 4, "slot 2 remembered")
eq(Cursors.recall(save, 1, "TOTODILE", 4), 3, "slot 1 kept")
check(type(save.gleamingCursors.fight) == "table", "the FIGHT table on the save")
-- The save serializes (keyed tables only).
local SaveSerializer = require("src.core.SaveSerializer")
local back = SaveSerializer.decode(SaveSerializer.encode(save))
eq(back and back.gleamingCursors.fight[1].index, 3, "the FIGHT table survives the serializer")

-- ------------------------------------------------------------ the bag
local game = { save = {} }
game.packCursor = { cursor = { ITEM = 4 }, scroll = { ITEM = 1 }, pocket = "ITEM" }
Cursors.bindPack(game)
eq(game.packCursor, game.save.gleamingCursors.pack, "the session store is the save's")
eq(game.packCursor.cursor.ITEM, 4, "what the session held goes in")
eq(game.packCursor.pocket, "ITEM", "the last pocket goes in")
game.packCursor.cursor.BALL = 2
eq(game.save.gleamingCursors.pack.cursor.BALL, 2, "a new cursor lands in the save")
back = SaveSerializer.decode(SaveSerializer.encode(game.save))
eq(back.gleamingCursors.pack.cursor.BALL, 2, "the bag's cursors survive the serializer")
-- A reload: the store is rebound to the loaded save's table.
local reloaded = { save = back }
Cursors.bindPack(reloaded)
eq(reloaded.packCursor.cursor.BALL, 2, "a reload opens the bag where it was")
eq(reloaded.packCursor.pocket, "ITEM", "and on the last pocket")
-- Off: the store is the engine's own again.
reloaded.save.gleamingOptions = { cursorMemory = false }
Cursors.bindPack(reloaded)
eq(reloaded.packCursor, nil, "off: the save's table is let go")

-- The battle's clear: kept with the option on, cleared with it off.
local BattleState = {
  clearMenuCursors = function(self)
    local pack = self.game.packCursor
    pack.pocket = nil
    pack.cursor.ITEM = nil
    self.cleared = true
  end,
  chooseMenu = function(self, choice) self.chose = choice return true end,
  chooseMove = function(self, index) self.moved = index return true end,
  playerMoves = function(self) return self.moves end,
}
Cursors.patch(BattleState, nil)
local state = setmetatable({ game = { save = {}, packCursor = { cursor = { ITEM = 3 }, scroll = {}, pocket = "BALL" } } },
  { __index = BattleState })
state:clearMenuCursors()
eq(state.game.packCursor.cursor.ITEM, 3, "on: the bag's cursor survives the battle's end")
eq(state.game.packCursor.pocket, "BALL", "on: the last pocket survives")
check(not state.cleared, "on: the engine's clear is not run")
state.game.save.gleamingOptions = { cursorMemory = false }
state:clearMenuCursors()
check(state.cleared, "off: the engine's clear runs")

-- FIGHT through the patched methods.
local mon = { species = "TOTODILE" }
state = setmetatable({
  game = { save = {} }, phase = "moves", moveIndex = 1, moves = { {}, {}, {} },
  battle = { playerIndex = 2, player = mon },
}, { __index = BattleState })
state:chooseMove(3)
eq(state.moved, 3, "the move goes through")
state.phase, state.moveIndex = "menu", 1
state:chooseMenu("fight")
eq(state.moveIndex, 3, "FIGHT opens on the remembered move")
eq(state.chose, "fight", "and the menu choice goes through")
state.battle.player = { species = "PIDGEY" }
state.moveIndex = 1
state:chooseMenu("fight")
eq(state.moveIndex, 1, "another Pokemon in the slot opens on the first move")
state.game.save.gleamingOptions = { cursorMemory = false }
state.battle.player = mon
state.moveIndex = 1
state:chooseMenu("fight")
eq(state.moveIndex, 1, "off: the first move")

-- ------------------------------------------------------------ the Dex page
local def = { levelMoves = {
  { level = 1, move = "SCRATCH" }, { level = 1, move = "LEER" }, { level = 6, move = "WATER_GUN" },
  { level = 13, move = "RAGE" }, { level = 100, move = "HYDRO_PUMP" },
} }
local moves = { SCRATCH = { name = "SCRATCH" }, LEER = { name = "LEER" }, WATER_GUN = { name = "WATER GUN" },
  RAGE = { name = "RAGE" } }
local rows = DexMoves.rows(def, moves)
eq(#rows, 5, "five level-up moves")
eq(DexMoves.line(rows[1]), "  1 SCRATCH", "level 1, right-aligned")
eq(DexMoves.line(rows[3]), "  6 WATER GUN", "the move's name")
eq(DexMoves.line(rows[5]), "100 HYDRO PUMP", "a move with no name row prints its id")
eq(#DexMoves.rows(nil, moves), 0, "no species, no rows")
eq(DexMoves.clampScroll(5, 10), 0, "ten rows fit, no scroll")
eq(DexMoves.clampScroll(5, 20), 5, "twenty rows scroll")
eq(DexMoves.clampScroll(9, 20), 6, "to the last full page")
eq(DexMoves.clampScroll(-1, 20), 0, "not above the top")

-- ------------------------------------------------------------ the tags
local tags = StatTags.select({ attack = 2, defense = 0, speed = -1, accuracy = -3, evasion = 1,
  specialAttack = 1, specialDefense = 1 })
eq(#tags, 4, "at most four tags")
eq(tags[1].stat, "accuracy", "the largest stage first")
eq(tags[1].letters, "AC", "accuracy's letters")
eq(tags[2].stat, "attack", "then +2")
eq(tags[3].stat, "specialAttack", "ties in the stats' order")
eq(tags[4].stat, "specialDefense", "the fourth")
eq(#StatTags.select({ attack = 0 }), 0, "no stage, no tag")
eq(#StatTags.select(nil), 0, "no stages, no tag")
local enemy = StatTags.layout("enemy", { attack = -1 })
eq(enemy[1].x, 1, "the enemy's first tag at column 1")
eq(enemy[1].y, 3, "under the enemy's HUD, row 3")
local player = StatTags.layout("player", { attack = 2, defense = 1, speed = 1 })
eq(player[1].x .. "," .. player[1].y, "8,6", "the player's first tag above its name")
eq(player[3].x .. "," .. player[3].y, "8,5", "the third a row up")
local px = StatTags.pixels({ letters = "AT", stage = 2 }, 8, 6)
check(px[1].rect and px[1].w == 15 and px[1].x == 64 and px[1].y == 48, "the plate at the tile")
local inks = {}
for _, p in ipairs(px) do inks[p.ink] = (inks[p.ink] or 0) + 1 end
check((inks.up or 0) > 0 and (inks.down or 0) == 0, "a raised stat is drawn in the up colour")
check((inks.text or 0) > 0, "the letters")
local maxX = 0
for _, p in ipairs(px) do if not p.rect then maxX = math.max(maxX, p.x) end end
check(maxX <= 64 + 14, "the tag stays inside its plate")
px = StatTags.pixels({ letters = "SP", stage = -6 }, 1, 3)
inks = {}
for _, p in ipairs(px) do inks[p.ink] = (inks[p.ink] or 0) + 1 end
check((inks.down or 0) > 0 and (inks.up or 0) == 0, "a lowered stat in the down colour")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
