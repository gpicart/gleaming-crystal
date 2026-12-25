-- Phase 8, PR 1: phase 7's debts.  The map name sign's banner
-- (cart/runtime/ui/MapSignBanner.lua) against the ROM's timer and window,
-- the moves' descriptions for the TM/HM pocket (TmPocket.lua), the
-- Park Ball's icon (ui/ItemIcon.lua) and Polished's "Cancel" (MenuStrings.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Banner = dofile("cart/runtime/ui/MapSignBanner.lua")
local TmPocket = dofile("cart/runtime/TmPocket.lua")
local MenuStrings = dofile("cart/runtime/MenuStrings.lua")
local Addresses = require("cart.runtime.Addresses")
local ItemIcon = dofile("cart/runtime/ui/ItemIcon.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The banner's window, frame by frame from a fresh sign.  The pairs (timer
-- after the frame, rWY) were read from the ROM in PyBoy on a warp to Route 29
-- (wLandmarkSignTimer, $ff4a).
eq(Banner.startTimer(0), 0x68, "a fresh sign starts at $68")
local t, wy = Banner.startTimer(0), 144
local seen = {}
while t > 0 do
  local after, newWy = Banner.place(t)
  if newWy then wy = newWy end
  t = after
  seen[t] = wy
end
for _, row in ipairs({ { 0x64, 142 }, { 0x60, 134 }, { 0x5c, 126 }, { 0x58, 120 }, { 0x30, 120 },
    { 0x0c, 120 }, { 0x08, 128 }, { 0x04, 136 }, { 0x00, 144 } }) do
  eq(seen[row[1]], row[2], ("WY at timer $%02x"):format(row[1]))
end
-- InitMapNameSign with a sign already up.
eq(Banner.startTimer(0x40), 0x74, "a standing sign slides out from the top")
eq(Banner.startTimer(0x06), 0x6e, "one sliding out carries on")
eq(Banner.startTimer(0x5d), 0x70, "one sliding in turns back where it is")
eq(Banner.startTimer(0x66), 0x68, "one loading loads again")
eq(Banner.startTimer(0x70), 0x70, "the old one keeps sliding out")
local after, oldWy, which = Banner.place(0x74)
eq(oldWy, 120, "the old sign starts its slide at WY 120")
eq(which, "old", "and it is the old sign that shows")
eq(after, 0x73, "the timer counts down")

-- InitMapNameFrame's layout.
local L = Banner.layout()
local top = {}
for col = 0, 19 do top[#top + 1] = L[1][col].tile end
eq(table.concat(top, ","), "0,2,2,1,1,2,2,1,1,2,2,1,1,2,2,1,1,2,2,0", "the top row's tiles ($f3, $f5 $f5, $f4 $f4...)")
eq(L[1][19].xflip, true, "the top right corner is flipped")
eq(L[2][0].tile, 3, "the middle row starts with $f6")
eq(L[2][19].tile, 4, "and ends with $f7")
eq(L[2][1].name, 0, "the name's tiles start at column 1")
local bottom = {}
for col = 0, 19 do bottom[#bottom + 1] = L[3][col].tile end
eq(table.concat(bottom, ","), "5,7,7,6,6,7,7,6,6,7,7,6,6,7,7,6,6,7,7,5",
  "the bottom row's tiles ($f8, $fa $fa, $f9 $f9...)")
eq(Banner.nameOffset(#"Route 29"), 5, "an eight-letter name starts five tiles in")
eq(Banner.nameOffset(18), 0, "eighteen letters fill the row")
eq(Banner.frameLabel("SIGN_WOOD"), "WoodSignGFX", "SIGN_WOOD's frame")
eq(Banner.frameLabel("SIGN_ROUTE"), "RouteSignGFX", "SIGN_ROUTE's frame")

-- The moves' descriptions.
local moves = { DIG = { id = "DIG" }, CUT = { id = "CUT", description = "old" } }
local filled = TmPocket.fill(moves, {
  DIG = { description = "Digs underground\nthe first turn." },
  CUT = { description = "A basic attack." },
  NONE = { description = "not in the engine" },
})
eq(filled, 2, "two records got Polished's description")
eq(moves.DIG.description, "Digs underground\nthe first turn.", "a TM's move has its description")
eq(moves.CUT.description, "A basic attack.", "Polished's replaces the engine's")
eq(moves.NONE, nil, "a move the engine lacks is not added")

local rows = { { tmhmLabel = "01", showCount = true }, { tmhmLabel = "H1", showCount = false }, { showCount = true } }
eq(TmPocket.hideCounts(rows), 1, "one TM row loses its count")
eq(rows[1].showCount, false, "a TM shows no count")
eq(rows[3].showCount, true, "an item row keeps its count")

-- The Park Ball's icon.
local scripts = { gate = {
  { op = "writetext", text = "ReceivedParkBalls" },
  { op = "callasm", args = Addresses.operands(Addresses.routines.ShowParkBallIcon) },
  { op = "playsound" },
} }
eq(ItemIcon.foldSpecials(scripts), 1, "callasm ShowParkBallIcon is folded")
eq(scripts.gate[1].cartItemIcon, "ShowParkBallIcon", "into the text before it")
eq(scripts.gate[2].op, "playsound", "and taken out of the list")
local other = { s = { { op = "writetext" }, { op = "callasm", args = { 0x03, 0x88, 0x4d } } } }
eq(ItemIcon.foldSpecials(other), 0, "another callasm stays")
local park = ItemIcon.parkBall({ itemColors = { NO_ITEM = { { 0, 80, 80 }, { 112, 160, 40 } } } })
eq(park and park.label, "ParkBallIcon", "the Park Ball's picture")
eq(park and park.colors[2][2], 80, "in ItemIconPalettes' row 0")

-- "Cancel".
local overridden = {}
MenuStrings.apply({ content = { strings = { override = function(_, id, text) overridden[id] = text end } } })
eq(overridden.CANCEL, "Cancel", "CANCEL reads Cancel")
eq(overridden.YES, "Yes", "YES reads Yes")
eq(overridden.NO, "No", "NO reads No")

print(("polished cart phase 7 debts: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
