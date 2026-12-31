-- Papermon's Battle Scenes beside the cart (cart/runtime/compat/Papermon.lua,
-- PapermonPics.lua, PapermonVenues.lua; docs/dev/papermon.md): finding its
-- tables, the HUD's layout and fall-back, the Pokemon's sizes and gaps, the
-- scenes, and the back pics' white (src/polished/Pokemon.lua matteBack).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local Papermon = require("cart.runtime.compat.Papermon")
local Pics = require("cart.runtime.compat.PapermonPics")
local Venues = require("cart.runtime.compat.PapermonVenues")
local Fx = require("cart.runtime.compat.PapermonFx")
local BattleCards = require("cart.runtime.ui.BattleCards")
local VoxelBattle = require("cart.runtime.compat.VoxelBattle")

-- An ImageData of `rows`: "." clear, "o" white, "#" black.
local ImageData = {}
ImageData.__index = ImageData
local function picture(rows)
  local img = setmetatable({ w = #rows[1], h = #rows, at = {} }, ImageData)
  for y = 0, img.h - 1 do for x = 0, img.w - 1 do
    local c = rows[y + 1]:sub(x + 1, x + 1)
    img.at[y * img.w + x] = c == "#" and { 0, 0, 0, 1 } or { 1, 1, 1, c == "." and 0 or 1 }
  end end
  return img
end
function ImageData:getDimensions() return self.w, self.h end
function ImageData:getWidth() return self.w end
function ImageData:getHeight() return self.h end
function ImageData:getPixel(x, y) return unpack(self.at[y * self.w + x]) end
function ImageData:setPixel(x, y, ...) self.at[y * self.w + x] = { ... } end
function ImageData:mapPixel(fn)
  for k, c in pairs(self.at) do self.at[k] = { fn(k % self.w, math.floor(k / self.w), unpack(c)) } end
end
local function text(img)
  local out = {}
  for y = 0, img.h - 1 do
    local line = {}
    for x = 0, img.w - 1 do
      local r, _, _, a = img:getPixel(x, y)
      line[#line + 1] = a == 0 and "." or r == 0 and "#" or "o"
    end
    out[#out + 1] = table.concat(line)
  end
  return table.concat(out, "/")
end

-- ------------------------------------------------------------ its tables

local function fakePapermon()
  local calls = {}
  local function note(name) return function() calls[#calls + 1] = name end end
  local cards, size = {}, { own = {}, foe = {} }
  for _, name in ipairs(Papermon.CARD_FNS) do cards[name] = note(name) end
  function size.height(species) return species == "ABRA" and 0.9 or nil end
  function size.fit(_, species) return size.height(species) end
  function size.tall() end
  local venues = { venue = function(_, env) return env == "ROUTE" and "route" or "indoors" end,
    forState = function() end }
  local animated = { own = { update = note("own") }, foe = { update = note("foe") } }
  local cutouts = { [false] = {}, [true] = {} }
  local scene = { hudHook = function() end }
  function scene.cutoutImage(d) return cutouts[true][d] end
  function scene.prepare(st) return animated, venues, st end
  function scene.compose() return cards, size end
  local prepare = scene.prepare
  local function drawScene() return scene end
  return { draw = function() return drawScene() end, scene = scene, cards = cards, size = size, venues = venues,
    animated = animated, cutouts = cutouts, calls = calls, prepare = prepare }
end

local fake = fakePapermon()
local found = Papermon.modules(fake.draw)
for _, name in ipairs({ "scene", "cards", "size", "venues", "animated", "cutouts" }) do
  eq(found and found[name], fake[name], "its " .. name .. " is found")
end
local none, why = Papermon.modules(function() return passed end)
eq(none, nil, "nothing without Papermon")
eq(type(why), "string", "and why")

-- ------------------------------------------------------------ the HUD

local s, w, h = Papermon.frame(1280, 720)
eq(s, 3, "three window pixels a HUD pixel at 720p")
eq(w .. "x" .. h, "426x240", "the frame in HUD pixels")
eq(Papermon.frame(1920, 1080), 4, "1080p")
eq(Papermon.frame(200, 100), 1, "never under one")
local L = Papermon.layout(w, h)
eq(L.message.x + 160 <= w, true, "the message box is inside, at the right")
eq(L.player.y + BattleCards.PLAYER_H <= L.message.y, true, "the player's card is over the message box")

Papermon.installCards(fake.cards)
eq(Papermon.installCards(fake.cards), false, "the cards are replaced once")
local on, drawn = true, 0
Papermon.on = function() return on and not Papermon.state.failed end
Papermon.state.Log = { say = function() drawn = drawn + 1 end }
fake.cards.message()
eq(#fake.calls, 0, "with the cart's HUD on, Papermon's box is not drawn")
on = false
fake.cards.message()
eq(fake.calls[1], "message", "off, its own")
on = true
fake.cards.commands(nil)
eq(Papermon.state.failed, true, "an error drawing turns the cart's HUD off")
eq(fake.calls[2], "commands", "and Papermon draws its own")
eq(drawn, 1, "with one log line")

-- A move held for a swap: the scene does not see it, the list does.
Papermon.state.failed = false
local seen, held
local scene = { prepare = function(st) seen, held = st.moveSwapIndex, Papermon.state.held return true end,
  compose = function() error("x") end }
Papermon.installSwap(scene)
local battle = { phase = "moves", moveSwapIndex = 2 }
Papermon.state.battle = battle
eq(scene.prepare(battle), true, "the scene's answer comes back")
eq(seen, nil, "the scene draws without the held move")
eq(held, 2, "the list has it")
eq(battle.moveSwapIndex, 2, "and the battle keeps it")
eq(pcall(scene.compose), false, "an error goes on")
eq(battle.moveSwapIndex, 2, "with the held move back")

-- ------------------------------------------------------------ the cart's data on its cards

local Classic = require("cart.runtime.compat.PapermonClassic")
local Options = require("cart.runtime.Options")
eq(Classic.toolsOf(function() return passed end), nil, "no tools in a function that is not its list")
local label, plate, grid = function() end, function() end, function() end
local tools = Classic.toolsOf(function() return label, plate, grid end)
eq(tools and tools.label, label, "its label is found")
eq(tools and tools.grid, grid, "and its grid")

local depth = 0
love = love or {}
love.graphics = { getStackDepth = function() return depth end,
  push = function() depth = depth + 1 end, pop = function() depth = depth - 1 end }
Papermon.on = function() return false end
local list = {}
local heldRow
local classic = fakePapermon()
Papermon.installCards(classic.cards)
Classic.state.tools = tools
Classic.moves = function(_, _, _, _, row) list[#list + 1] = "ours" heldRow = row end
Papermon.state.held = 3
eq(Papermon.ownsMoves(), true, "with the tools the cart draws the list on its cards")
classic.cards.moves({}, 0, 0)
eq(list[1], "ours", "the cart's list")
eq(heldRow, 3, "with the held row")
eq(#classic.calls, 0, "and not Papermon's")
Classic.moves = function() love.graphics.push() error("x") end
classic.cards.moves({}, 0, 0)
eq(classic.calls[1], "moves", "an error leaves Papermon's list")
eq(depth, 0, "with the graphics stack as it was")
eq(Papermon.ownsMoves(), false, "and the cart's data off")
Papermon.state.held = nil

-- The arrows follow its two by two cards, not the cart's column.
local hooks = {}
local hudHere, gridHere = {}, {}
Papermon.apply({ hooks = { wrap = function(_, name, fn) hooks[name] = fn end } }, Options, nil, nil)
local askHud, askGrid = hooks["battle.status_hud_visible"], hooks["battle.move_grid_navigation"]
local function no() return false end
Papermon.state.tried = true
askHud(function() return true end, hudHere)
eq(askGrid(no, hudHere), false, "a list until its cards draw the moves")
classic.cards.moves(hudHere, 0, 0)
eq(askGrid(no, hudHere), true, "two by two once they do")
eq(askGrid(no, gridHere), false, "only in that battle")
Papermon.on = function() return true end
Papermon.drawMoves = function() end
local column = fakePapermon()
Papermon.installCards(column.cards)
askHud(function() return true end, hudHere)
column.cards.moves(hudHere, 0, 0)
eq(askGrid(no, hudHere), false, "the cart's column stays a list")
Papermon.on = function() return false end

local present = Papermon.present
Papermon.present = function() return true end
eq(Options.get({}, "battleHud"), "classic", "Papermon's cards by default with it")
eq(Options.get({ gleamingOptions = { battleHud = "3d" } }, "battleHud"), "3d", "a choice stays")
Papermon.present = function() return false end
eq(Options.get({}, "battleHud"), "3d", "the cart's without it")
Papermon.present = present

-- ------------------------------------------------------------ sizes

local dex = { entries = { HAPPINY = { height = 6 }, EXEGGUTOR = { height = 20 } },
  forms = { EXEGGUTOR = { ALOLAN_FORM = { height = 109 } } } }
eq(Pics.metres(dex, "HAPPINY"), 0.6, "a new species' height")
eq(Pics.metres(dex, "EXEGGUTOR", "ALOLAN_FORM"), 10.9, "a form's own")
eq(Pics.metres(dex, "NOBODY"), nil, "no entry")
local mons = { player = { species = "EXEGGUTOR", form = "ALOLAN_FORM" }, enemy = { species = "EXEGGUTOR" } }
Pics.installSizes(fake.size, dex, function(side) return mons[side] end, function(mon) return mon and mon.form end)
eq(fake.size.fit(fake.size.own, "EXEGGUTOR"), 10.9, "ours stands at its form's height")
eq(fake.size.fit(fake.size.foe, "EXEGGUTOR"), 2, "the foe at its own")
eq(fake.size.height("ABRA"), 0.9, "Papermon's height without an entry of ours")

-- ------------------------------------------------------------ gaps

VoxelBattle.PIC_GAPS["back/test"] = { { 2, 2 } }
local pic = picture({ ".....", ".###.", ".#o#.", ".#o#.", ".###." })
eq(Pics.cutGaps(pic, "back/test"), true, "a listed gap is cut")
eq(text(pic), "...../.###./.#.#./.#.#./.###.", "with the white joined to it")
eq(Pics.cutGaps(picture({ "ooo", "o#o", "ooo" }), "back/test"), false, "a page not cleared yet is Papermon's")
eq(Pics.cutGaps(pic, "back/other"), false, "no gap listed")
eq(Pics.pathOf({ picCache = { ["a.png"] = pic } }, pic), "a.png", "a picture's path")

local player = picture({ ".....", ".###.", ".#.#.", ".#.#." })
Pics.fillBody(player)
eq(text(player), "...../.###./.#o#./.#o#.", "the player's own white is put back, down to the waist")

package.loaded["src.import.ImageWriter"] = nil
local newImageData = function(iw, ih)
  local rows = {}
  for y = 1, ih do rows[y] = (" "):rep(iw):gsub(" ", ".") end
  return picture(rows)
end
love = love or {}
love.image = { newImageData = newImageData }
local Pokemon = require("src.polished.Pokemon")
eq(text(Pokemon.matteBack(picture({ "ooooo", "o###o", "#ooo#", "#ooo#" }))), "...../.###./#ooo#/#ooo#",
  "a white body cut at the waist stays white")
eq(text(Pokemon.matteBack(picture({ "ooo", "o#o", "o#o" }))), ".../.#./.#.", "the page goes, down its sides")

-- ------------------------------------------------------------ scenes

local own = fake.venues.venue
Venues.install(fake.venues)
local venue = fake.venues.venue
eq(venue("SHAMOUTI_GYM", "INDOOR", "", {}), "gym.water", "Rudy's gym")
eq(venue("WARM_BEACH", "ROUTE", "", {}), "beach", "a beach")
eq(venue("WARM_BEACH", "ROUTE", "", { surfing = true }), "sea", "and its sea")
eq(venue("SHAMOUTI_ISLAND", "TOWN", "", {}), own("SHAMOUTI_ISLAND", "TOWN"), "on land, its own guess")
eq(venue("FARAWAY_ISLAND_SOUTH", "ISOLATED", "", {}), "route", "an island is not a room")
eq(venue("VIOLET_GYM", "INDOOR", "", nil), "indoors", "a map it knows is asked to it")

-- ------------------------------------------------------------ the moves' colours

local function range(a, b, c)
  return ("%.2f %.2f%s"):format(a, b, c == nil and "" or " " .. tostring(c))
end
eq(range(Fx.arena(0x1B)), "0.00 0.30", "a negative is a dark arena")
eq(range(Fx.arena(0xFF)), "0.00 0.30", "and so is an all black one")
eq(range(Fx.arena(0x00)), "0.75 1.00", "a white flash leaves the arena there")
eq(range(Fx.arena(0x90)), "0.25 1.00", "a softer one lights it less")
eq(Fx.veil(0xE4), 0, "no veil on the Pokemon's own colours")
eq(Fx.veil(0x00), -1, "all white")
eq(Fx.veil(0xFF), 1, "all black")
local red = { { 200, 100, 0 } }
eq(Fx.veiled(red, 0x00)[1][3], 255 * Fx.MON_LIGHT, "a lit Pokemon goes towards white")
eq(Fx.veiled(red, 0x00)[1][1] < 255, true, "and is not a white cut-out")
eq(Fx.veiled(red, 0xFF)[1][1], 200 * (1 - Fx.MON_DARK), "a dark one towards black")
eq(red[1][1], 200, "the palette itself does not change")
eq(Fx.tinted({ { 0, 0, 0 } }, { { 100, 100, 100 } })[1][1], 100 * Fx.MON_TINT, "a palette of a move goes in halfway")

-- A scene that asks as Papermon's does: the arena's range, then a sprite's.
local asked
local function ownRange(byte)
  if not byte or byte == 0xE4 then return 0, 1, true end
  return 9, 9, false
end
local move = { anim = { bg = { bgp = 0x1B, scx = 0, scy = 0 } } }
local function ask(state)
  asked = { bgp = state.anim.bg.bgp, on = Fx.state.on }
  return range(Fx.range(ownRange, state.anim.bg.bgp))
end
eq(Fx.frame(ask, move), "0.00 0.30 false", "the arena goes dark")
eq(asked.bgp, nil, "with the byte put away from the pictures")
eq(move.anim.bg.bgp, 0x1B, "and back after")
eq(Fx.state.on, false, "the frame is over")
move.anim.bg.bgp = nil
eq(Fx.frame(ask, move), "0.00 1.00 true", "no flash and no shake: as it is")
move.anim.bg.scx = 252
eq(Fx.frame(ask, move), "0.00 1.00 false", "a shake writes the arena's colours again")
move.anim.bg.bgp = 0x1B
eq(pcall(Fx.frame, function() error("x", 0) end, move), false, "an error goes on to Papermon")
eq(move.anim.bg.bgp, 0x1B, "with the byte back")
eq(Fx.state.on, false, "and the frame over")
move.exitFadeBgp = function() return 0xF9 end
eq(Fx.frame(ask, move), "9.00 9.00 false", "the fade at a battle's end is Papermon's")

-- "+" is the light grey that lines a bubble.
local side = "#+....+#"
local sheet = picture({ "..####..", ".#++++#.", side, side, side, side, ".#++++#.", "..####.." })
for y, row in ipairs({ "", "2345", "16", "16", "16", "16", "2345" }) do
  for x in row:gmatch("%d") do sheet:setPixel(tonumber(x), y - 1, 170 / 255, 170 / 255, 170 / 255, 1) end
end
Fx.fillBubbles(sheet)
eq(select(4, sheet:getPixel(3, 3)), Fx.BUBBLE, "a bubble is filled")
eq(select(4, sheet:getPixel(0, 0)), 0, "and clear around")
eq(Fx.bubbles("assets/battle_anim_gfx_rings.png"), nil, "rings stay hollow")

print(("polished_cart_papermon_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
