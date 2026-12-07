-- The house's record player (docs/dev/record-player-plan.md, PR 2): the
-- piece (HouseDecor.CART_PIECES), the agent's row, when it plays
-- (HouseMusic.playing), the list screen (ui/RecordPlayer.lua) and its
-- sprite (RecordPlayerSprite.lua).  ROM-free.
--   luajit tests/polished_cart_recordplayer_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart record player")
local check, eq = S.check, S.eq

local HD = require("cart.runtime.HouseDecor")
local HouseMusic = require("cart.runtime.HouseMusic")
local Services = require("cart.runtime.HouseServices")
local Screen = require("cart.runtime.ui.RecordPlayer")
local Sprite = require("cart.runtime.RecordPlayerSprite")

local RP = HD.RECORD_PLAYER

-- ---------------------------------------------------------------- the piece

local attr = HD.attrOf(RP)
check(attr and attr.spriteName == Sprite.NAME, "the piece is the cart's, on its own sprite")
local kind, size = HD.kind(attr)
check(kind == "floor" and size == 1, "a floor piece of one cell")
eq(HD.name(RP), "Record Player", "its name")
eq(HD.lineFor(attr), nil, "no ROM line: A opens the list")
check(not HD.owns(nil, {}, RP), "not owned without the upgrade")
check(HD.owns(nil, { gleamingHouse = { owned = true, upgrades = { record = true } } }, RP), "owned with it")
local base = { { label = "Bed", members = { 2 } } }
local cats = HD.categories(base)
eq(#cats, 2, "the engine's categories, then the cart's")
check(cats[2].label == "Music" and cats[2].members[1] == RP, "Music: the record player")
eq(#base, 1, "the engine's list is left as it is")
local layout = { pieces = {} }
check(HD.place(layout, HD.attrOf, RP, 9, 3), "set up on a floor cell")
local objs = HD.objects(layout, HD.attrOf, function() return "SPRITE_WRONG" end, function() return nil end)
check(#objs == 1 and objs[1].sprite == Sprite.NAME, "drawn on the cart's sprite")
local okp, why = HD.place(layout, HD.attrOf, RP, 10, 3)
check(not okp and why == "standing", "one record player")

-- ---------------------------------------------------------------- the agent

local u = Services.UPGRADES.record
check(u and u.price == 2000 and (u.badges or 0) == 0 and not u.hof, "¥2,000, from the start")
eq(Services.ORDER[1], "record", "first on the agent's list")
local fresh = { gleamingHouse = { owned = true } }
local open = Services.offers(fresh, { badges = 0 })
eq(open[1], "record", "offered with no badge")
eq(Services.price({ gleamingOptions = { casual = true } }, "record"), 1000, "half with CASUAL")
local said = {}
local vm = { showRaw = function(_, t) said[#said + 1] = t end }
local money = 12000
local _, what = Services.talkAgent(vm, {
  save = fresh, progress = function() return { badges = 0 } end,
  money = function() return money end, spend = function(n) money = money - n end,
  yesNo = function(t) said[#said + 1] = t return true end,
  menu = function(_, labels) eq(labels[1], "RECORD PLAYER", "the agent's row") return 1 end,
}, "owned")
eq(what, "bought:record", "bought")
eq(money, 10000, "paid")
check(said[1]:find("record player", 1, true) and said[#said] == Services.TEXT.agentRecordDone, "its own lines")
check(Services.has(fresh, "record"), "kept in the upgrades")

-- ---------------------------------------------------------------- when it plays

local function house(upgrade, pieces)
  return { gleamingHouse = { owned = true, upgrades = { record = upgrade }, decor = { pieces = pieces } } }
end
check(not HouseMusic.playing({}), "no house: no")
check(not HouseMusic.playing(house(nil, { { id = RP, x = 9, y = 3 } })), "not bought: no")
check(not HouseMusic.playing(house(true, {})), "put away: no")
check(HouseMusic.playing(house(true, { { id = RP, x = 9, y = 3 } })), "bought and standing: it plays")
HouseMusic.normal = { CART_HOUSE_1F = "Music_CherrygroveCity" }
eq(HouseMusic.songOf("Music_A"), "Music_A", "a row's song")
eq(HouseMusic.songOf(nil), "Music_CherrygroveCity", "Normal: the room's own")
HouseMusic.normal = nil
-- Put away, the choice stays.
local kept = house(true, { { id = RP, x = 9, y = 3 } })
HouseMusic.choose(kept, "Music_A")
local audio = { songs = { Music_A = {} }, mapSongs = { CART_HOUSE_1F = "Music_N", CART_HOUSE_B1F = "Music_N",
  CART_HOUSE_B2F = "Music_N" } }
eq(HouseMusic.apply(audio, kept), "Music_A", "standing: the choice")
kept.gleamingHouse.decor.pieces = {}
eq(HouseMusic.apply(audio, kept), "Music_N", "put away: Normal")
eq(HouseMusic.song(kept), "Music_A", "the choice still saved")
kept.gleamingHouse.decor.pieces = { { id = RP, x = 4, y = 3 } }
eq(HouseMusic.apply(audio, kept), "Music_A", "set up again: it plays again")
HouseMusic.normal = nil

-- ---------------------------------------------------------------- the screen

local rows = { { label = nil, title = "Normal" } }
for i = 1, 20 do rows[#rows + 1] = { label = "Music_" .. i, title = "Song " .. i } end
local played, chose, cancelled = {}, nil, false
local s = Screen.new(nil, { rows = rows, chosen = "Music_12",
  play = function(l) played[#played + 1] = l end,
  onChoose = function(l) chose = l end, onCancel = function() cancelled = true end })
eq(s.index, 13, "the cursor starts on the house's song")
check(s.offset <= 12 and s.offset + Screen.ROWS >= 13, "and it is in view")
s:press("down")
for _ = 1, Screen.PREVIEW - 1 do s:tick() end
eq(#played, 0, "no song before the pause")
s:press("down")
for _ = 1, Screen.PREVIEW - 1 do s:tick() end
eq(#played, 0, "a move starts the pause again")
s:tick()
eq(played[1], "Music_14", "after the pause the row's song plays")
s:press("up") s:press("down")
for _ = 1, Screen.PREVIEW do s:tick() end
eq(#played, 1, "back on the row already playing: not again")
s:press("up")
for _ = 1, Screen.PREVIEW do s:tick() end
eq(played[2], "Music_13", "another row")
s:press("a")
eq(chose, "Music_13", "A keeps it")
eq(s.done, "chose", "and closes")
s = Screen.new(nil, { rows = rows, onCancel = function() cancelled = true end })
eq(s.index, 1, "nothing chosen: on Normal")
s:press("up")
eq(s.index, #rows, "up from the top: the last row")
eq(Screen.step(1, #rows, "right"), 1 + Screen.ROWS, "right: a page")
eq(Screen.step(#rows, #rows, "right"), #rows, "stops at the end")
s:press("b")
check(cancelled and s.done == "cancel", "B: back")
local list = Screen.layout({ rows = rows, index = 3, offset = 0, chosen = nil, playing = "Normal" })
local texts, note = {}, false
for _, d in ipairs(list) do
  if d.small then texts[#texts + 1] = d.small end
  if d.glyph == Screen.NOTE then note = true end
end
local all = table.concat(texts, "|")
check(all:find("3/21", 1, true) and all:find("Now playing: Normal", 1, true), "the count and what plays")
check(note, "the house's song marked")
check(not all:find("Song 8", 1, true) and all:find("Song 7", 1, true), "eight rows")

-- ---------------------------------------------------------------- the sprite

eq(#Sprite.ROWS, 16, "sixteen rows")
for i, r in ipairs(Sprite.ROWS) do
  check(#r == 16 and not r:find("[^%.ld#]"), "row " .. i .. ": sixteen shades")
end
local px = {}
local img = Sprite.bake(function(w, h)
  return { w = w, h = h, setPixel = function(_, x, y, r) px[y * 16 + x] = r end }
end)
check(img.w == 16 and img.h == 48, "a sheet of three frames")
check(px[0] == 1 and px[1] == 0 and px[16 + 1] == 2 / 3 and px[32 + 16 + 0] == 0, "the shades in every frame")
local sprites = { SPRITE_SNES = { id = "SPRITE_SNES", image = "assets/generated/sprites/snes.png",
  palette = "PAL_OW_BROWN" } }
check(Sprite.apply(sprites), "the def added")
local def = sprites[Sprite.NAME]
check(def.image == "assets/generated/sprites/cart_record_player.png" and def.palette == "PAL_OW_BROWN",
  "on the cart's sheet, in the console's palette")
check(not Sprite.apply({}), "no base: nothing")

S.finish()
