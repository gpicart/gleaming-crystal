-- What the players wear and hold: PlayerSheets.lua's running and fishing
-- sheets, Players.lua's rows, Fishing.lua's "Keep fishing?", and the marks of
-- a held item (ui/HeldMark.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local PlayerSheets = require("cart.runtime.PlayerSheets")
local Players = require("cart.runtime.Players")
local Fishing = require("cart.runtime.Fishing")
local HeldMark = require("cart.runtime.ui.HeldMark")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

-- The players, in wPlayerGender's order.
eq(table.concat(Players.ORDER, " "), "male female enby beta", "four players")
eq(Players.key({ player = { gender = "beta" } }), "beta", "Krys")
eq(Players.key({}), "male", "a save without the row is Chris's")
eq(Players.isGirl("beta"), true, "Krys is a girl")
eq(Players.isGirl("enby"), false, "Crys is not")
eq(Players.sprite("enby", "run"), "SPRITE_CRYS_RUN", "a sheet for each state")

-- The stride.
local stride = PlayerSheets.stride
eq(stride("normal", true, true, false), "run", "a running step")
eq(stride("normal", false, true, true), "run", "between two of them")
eq(stride("normal", false, true, false), "normal", "stopped")
eq(stride("normal", true, false, true), "normal", "walking")
eq(stride("surf", true, true, true), nil, "on the water the sheet stays")

-- wear: only between the player's own two sheets.
do
  local walk, run, costume = {}, {}, {}
  local player = { spriteDef = walk, moving = true, cartRunning = true }
  function player:setSprite(def) self.spriteDef = def end
  local world = { player = player, sprites = { SPRITE_KRIS = walk, SPRITE_KRIS_RUN = run }, playerState = "normal",
    game = { save = { player = { gender = "female" } } }, applySpritePalette = function() end }
  PlayerSheets.wear(world)
  eq(player.spriteDef, run, "puts the running sheet on")
  player.moving, player.cartRunning = false, false
  PlayerSheets.wear(world)
  eq(player.spriteDef, walk, "and takes it off")
  player.spriteDef, player.moving, player.cartRunning = costume, true, true
  PlayerSheets.wear(world)
  eq(player.spriteDef, costume, "a costume is left alone")
end
eq(PlayerSheets.fishSheet("beta", "surf"):match("[%w_]+%.png$"), "beta_surf_fish.png", "fishing from the water")
eq(PlayerSheets.fishSheet("male", "normal"):match("[%w_]+%.png$"), "chris_fish.png", "and from the bank")

-- Fishing: the engine's World, as far as a cast needs it.
local rolls, asked, begun
local World = {}
World.__index = World
function World:rollFishing(rod)
  rolls[#rolls + 1] = rod .. " " .. tostring(self.playerState)
  return "nofish"
end
function World.updateFishing() end
function World:beginFishing(outcome) begun, self.fishing = outcome, { phase = "cast", timer = 0, outcome = outcome } end
function World.npcAt(self, x, y) return self.somebody and x == 5 and y == 6 or nil end
function World.romLine() return "Keep fishing?" end
function World.showText(_, _, done) done() end
function World.askYesNo(_, done) asked = done end
local state = { groups = {} }
Fishing.patchWorld(World, state)
local function cast(playerState, somebody)
  rolls = {}
  local world = setmetatable({ playerState = playerState, somebody = somebody, map = { id = "POND" }, maps = {},
    player = { cellX = 5, cellY = 5, facing = "down", fishing = true } }, World)
  return world, (world:rollFishing("OLD_ROD"))
end
do
  local world = cast("surf")
  eq(rolls[1], "OLD_ROD normal", "a surfing player can fish: the engine rolls as if on foot")
  eq(world.playerState, "surf", "and goes on surfing")
  local _, outcome = cast("normal", true)
  eq(outcome, "nowhere", "not where somebody stands")
  eq(#rolls, 0, "and nothing is rolled")
  world = cast("normal")
  world:beginFishing("nofish")
  world:updateFishing()
  eq(type(asked), "function", "no bite: the question")
  asked(true)
  eq(rolls[2], "OLD_ROD normal", "Yes rolls the same rod")
  eq(begun, "nofish", "and casts it")
  world:updateFishing()
  asked(false)
  eq(world.fishing, nil, "No puts the rod away")
  eq(world.player.fishing, nil, "and the player stands")
end

-- The marks.
local items = { ORAN_BERRY = { pocket = "BERRIES" }, LEFTOVERS = { pocket = "HELD", heldEffect = "HELD_LEFTOVERS" },
  NUGGET = { pocket = "ITEM" } }
eq(HeldMark.row("ORAN_BERRY", items), 3, "a Berry")
eq(HeldMark.row("NUGGET", items), 2, "an item that does nothing while held")
eq(HeldMark.row("FLOWER_MAIL", items), 0, "a mail")
eq(HeldMark.row(nil, items), nil, "nothing in hand")
eq(HeldMark.monRow({ item = "LEFTOVERS" }, items), 1, "an item that works")

print(("polished cart player sheets: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
