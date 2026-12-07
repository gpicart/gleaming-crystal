-- The naming screen (docs/dev/naming-plan.md), without the ROM.  The real run
-- is cart/tests/drivers/naming.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local Naming = dofile("cart/runtime/ui/Naming.lua")

-- data/text/input_chars.asm: five rows of nine on both boards.
for _, board in ipairs({ Naming.UPPER, Naming.LOWER }) do
  eq(#board, 5, "five rows")
  for i = 1, 5 do eq(#board[i], 9, "nine cells in row " .. i) end
end
eq(table.concat(Naming.UPPER[4], ","), "/,(,),¥,<PK>,<MN>,★,♥,♪", "the upper symbols")
eq(table.concat(Naming.UPPER[5], ","), "?,!,♂,♀,.,,,:,&,%", "the upper punctuation")
eq(Naming.UPPER[3][9], " ", "a space after Z")
eq(table.concat(Naming.LOWER[4], ","), "é,'d,'l,'m,'r,'s,'t,'v,0", "the lower ligatures and 0")
eq(table.concat(Naming.LOWER[5], ""), "123456789", "the digits")
eq(Naming.LOWER[3][9], "-", "a dash after z")

-- The OBJ rows for the player's walking icon.
local objects = {}
for i = 1, 32 do objects[i] = { i, i, i } end
local pals = Naming.palettes({ objects = objects })
eq(pals.object(3)[1], objects[9], "OBJ 2 for Crys")
eq(Naming.palettes(nil).object(1), nil, "no rows without a cache")

-- The layout (docs/dev/naming-plan.md, "Design"), from plain states.
local function find(list, key, value)
  for _, d in ipairs(list) do
    if d[key] ~= nil and (value == nil or d[key] == value) then return d end
  end
end
local function count(list, key, value)
  local n = 0
  for _, d in ipairs(list) do
    if d[key] ~= nil and (value == nil or d[key] == value) then n = n + 1 end
  end
  return n
end
local function state(over)
  local st = { kind = "nickname", text = "Flami", maxLength = 10, lower = true, rows = Naming.LOWER,
    row = 1, col = 3, monName = "Cyndaquil", gender = "female", shiny = true, icon = true }
  for k, v in pairs(over or {}) do st[k] = v end
  return st
end

local nick = Naming.layout(state())
local tile = find(nick, "tile")
eq(tile.tile .. "/" .. tile.label, "N_PEN/Nickname", "a nickname's tile")
eq(tile.colour, Naming.COLOURS.mon, "red for a Pokémon")
eq(find(nick, "pill").pill, "abc", "the lower board's pill")
eq(find(nick, "subject").subject, "Cyndaquil", "the species under the bar")
eq(find(nick, "gender").gender, "♀", "its gender")
eq(find(nick, "shiny") ~= nil, true, "the shiny star")
eq(find(nick, "counter").counter, "5/10", "five of ten")
eq(find(nick, "counter").x + require("cart.runtime.ui.SmallFont").width("5/10"), 151, "right-aligned at 151")
eq(find(nick, "call", "icon").x, 11, "the mini in its box")
eq(find(nick, "next").next, 6, "the orange underline on the sixth slot")
eq(find(nick, "next").x, 34 + 4 + 5 * 10, "at the sixth slot's left")
eq(count(nick, "key"), 45, "forty-five keys")
eq(find(nick, "key", "m").x, 9 + 3 * 16 + 3, "m centred on its key")
eq(find(nick, "button", "OK") ~= nil and find(nick, "button", "Shift") ~= nil, true, "the buttons")
eq(find(nick, "space"), nil, "no space on the lower board")

local caps = Naming.layout(state({ text = "", lower = false, rows = Naming.UPPER, row = 0, col = 0, shiny = false }))
eq(find(caps, "pill").pill, "ABC", "the upper board's pill")
eq(find(caps, "next").next, 1, "the underline on the first slot when empty")
eq(find(caps, "counter").counter, "0/10", "nothing typed")
eq(find(caps, "shiny"), nil, "no star")
eq(find(caps, "space") ~= nil, true, "the space is a key")
eq(find(caps, "key", "<PK>") ~= nil, true, "<PK> on the upper board")

local full = Naming.layout(state({ text = "Flamingoes", bottom = 3 }))
eq(find(full, "next"), nil, "no underline when full")
eq(find(full, "counter").counter, "10/10", "full")

local player = Naming.layout({ kind = "player", label = nil, text = "", maxLength = 7, rows = Naming.UPPER,
  row = 0, col = 0, icon = true })
eq(find(player, "tile").label, "Your name", "the player's tile")
eq(find(player, "tile").colour, Naming.COLOURS.person, "blue for a person")
eq(find(player, "subject"), nil, "no subject line for a person")
eq(find(player, "call", "icon") ~= nil, true, "the walking icon")

local boxL = Naming.layout({ kind = "box", text = "Wat", maxLength = 8, rows = Naming.LOWER, row = 0, col = 4,
  boxName = "Box 3", tileColour = { 1, 2, 3 }, lower = true })
eq(find(boxL, "tile").tile, "N_BOX", "the box's tile glyph")
eq(find(boxL, "tile").colour[3], 3, "in the theme's colour")
eq(find(boxL, "subject").subject, "Box 3", "the box's current name")
eq(find(boxL, "glyph").colour[1], 1, "the box glyph in the theme's colour")

local long = "What is the trendiest phrase of all?"
local trendyL = Naming.layout({ kind = "trendy", label = long, text = "", maxLength = 10, rows = Naming.UPPER,
  row = 0, col = 0, icon = true })
local cut = find(trendyL, "tile").label
eq(cut:sub(-2), "..", "a long prompt cut with ..")
eq(find(trendyL, "tile").w + 3 <= find(trendyL, "small", "SEL").x - 4, true, "the tile ends before SEL")
eq(find(trendyL, "call", "icon"), nil, "no icon box for the trendy phrase")

-- A hooked board with six rows still fits above the buttons.
local six = { Naming.LOWER[1], Naming.LOWER[2], Naming.LOWER[3], Naming.LOWER[4], Naming.LOWER[5], Naming.LOWER[1] }
local r6 = Naming.cursorRect({ rows = six, row = 5, col = 8 })
eq(r6.y + r6.h <= 125, true, "a sixth row ends above the buttons")
eq(count(Naming.layout(state({ rows = six })), "key"), 54, "fifty-four keys")

-- The cursor's rectangles.
local function rectOf(st) local r = Naming.cursorRect(st) return r.x .. "," .. r.y .. "," .. r.w .. "," .. r.h end
eq(rectOf({ rows = Naming.UPPER, row = 4, col = 8 }), "137,110,14,13", "the last key")
eq(rectOf({ rows = Naming.UPPER, row = 0, col = 8 }), "137,50,14,13", "the top right key")
eq(rectOf({ rows = Naming.UPPER, bottom = 1 }), "9,127,46,13", "Shift")
eq(rectOf({ rows = Naming.UPPER, bottom = 2 }), "57,127,46,13", "Del")
eq(rectOf({ rows = Naming.UPPER, bottom = 3 }), "105,127,46,13", "OK")

-- Lengths count glyphs, not bytes.
eq(Naming.length("Crys"), 4, "four letters")
eq(Naming.length("é♥"), 2, "two glyphs in five bytes")
eq(Naming.dropLast("Abé"), "Ab", "delete takes the whole é")
eq(Naming.dropLast(""), "", "nothing to delete")

-- The screen, patched: the first letter switches to lower case, deleting
-- back to nothing to upper case; a full name parks the cursor on End.
local NamingScreen = require("src.ui.gen2.NamingScreen")
-- gen1recomp v0.4.7's screen reads its prompts from the ROM's text by
-- label (data.text); any label answers its own name here.
-- It also loads its frame tiles from menu_gfx.lua and its colours from
-- diploma.lua; without LOVE the tiles are stand-ins.
require("src.ui.gen2.TileSheet").loadImage = function() return {} end
local game = { data = { text = setmetatable({}, { __index = function(_, k) return k end }),
  gen2MenuGfx = { border = "b", middleLine = "m", underLine = "u", cursor = "c" },
  gen2Diploma = { bgPalette = {} } } }
local cache = { root = "", data = function() return {} end }
eq(Naming.apply({ game = game }, cache, nil), true, "applied")
local screen = NamingScreen.new(game, { type = "player", gender = "enby", maxLength = 7 })
eq(Naming.label(Naming.state(screen)), "Your name", "the player's tile")
eq(screen:bottomRow(), 5, "Shift, Del and End under five rows")
eq(screen:characterAt(0, 0), "A", "upper first")
screen:addCharacter("C")
eq(screen.lower, true, "lower case after the first letter")
eq(screen:characterAt(0, 0), "a", "the lower board")
screen:addCharacter("r")
screen:deleteCharacter()
eq(screen.lower, true, "still lower with a letter left")
screen:deleteCharacter()
eq(screen.lower, false, "upper again when empty")
screen.text = "Crysta"
screen.lower = true
screen:addCharacter("é")
eq(screen.text, "Crystaé", "a seven-glyph name of eight bytes")
eq(screen.row, 5, "full: the cursor on the bottom row")
eq(screen.col, 6, "on OK")
eq(screen:addCharacter("x"), false, "nothing more")
local rect = Naming.cursorRect(Naming.state(screen))
eq(rect.x .. "," .. rect.y .. "," .. rect.w .. "," .. rect.h, "105,127,46,13", "OK's button")
screen.row, screen.col = 0, 0
rect = Naming.cursorRect(Naming.state(screen))
eq(rect.x .. "," .. rect.y .. "," .. rect.w .. "," .. rect.h, "9,50,14,13", "the first key")

local rival = NamingScreen.new(game, { type = "rival" })
eq(Naming.label(Naming.state(rival)), "Rival's name", "the rival's tile")
local box = NamingScreen.new(game, { type = "box", boxName = "Box 3", tileColour = { 10, 20, 30 } })
eq(Naming.label(Naming.state(box)), "Box name", "the box's tile")
eq(Naming.state(box).boxName, "Box 3", "the box's current name")
eq(Naming.tileColour(Naming.state(box))[2], 20, "the box's theme colour")
local trendy = NamingScreen.new(game, { type = "trendy", prompt = "What's trendy?", maxLength = 10 })
eq(Naming.label(Naming.state(trendy)), "What's trendy?", "a caller's own prompt")
eq(box:bottomRow(), 5, "a box has the same board")

print(("polished_cart_naming_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
