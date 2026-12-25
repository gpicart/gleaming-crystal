-- The cable car's ride, without a window (cart/runtime/CableCarRide.lua).
local Ride = require("cart.runtime.CableCarRide")

local pass, total = 0, 0
local function check(ok, name)
  total = total + 1
  if ok then pass = pass + 1 else print("FAIL " .. name) end
end
local function eq(got, want, name)
  check(got == want, ("%s: %s, not %s"):format(name, tostring(got), tostring(want)))
end

local function run(ride, frames, skipAt)
  for i = 1, frames do ride:update(i == skipAt) end
end

-- The sequence: a fade, the landscape, a fade.
do
  local ride = Ride.new(false)
  eq(ride:whiteness(), 1, "starts white")
  run(ride, Ride.FADE)
  eq(ride.phase, "main", "after the fade in")
  eq(ride:whiteness(), 0, "nothing white")
  eq(math.floor(ride.carX + 0.5), Ride.CAR_X, "the car hangs mid-screen")
  run(ride, Ride.MAIN)
  eq(ride.phase, "out", "600 frames of landscape")
  check(not ride:done(), "not done yet")
  run(ride, Ride.FADE)
  check(ride:done(), "done")
  eq(ride:whiteness(), 1, "ends white")
end

-- B during the ride skips to the fade; during the fade it does nothing.
do
  local ride = Ride.new(false)
  run(ride, Ride.FADE + 10, 5)
  eq(ride.phase, "main", "no skipping the fade in")
  ride:update(true)
  eq(ride.phase, "out", "skipped")
end

-- Up runs to the left and the car climbs to the right; down is the mirror.
do
  local up, down = Ride.new(false), Ride.new(true)
  local upY, downY = select(2, up:car()), select(2, down:car())
  check(up.carX < Ride.CAR_X and down.carX > Ride.CAR_X, "each comes in from its side")
  check(upY > downY, "going up starts lower")
  run(up, 100)
  run(down, 100)
  check(up.cloudX < 160 and down.cloudX > 95, "the cloud goes the landscape's way")
  check(up:bands()[15].scroll > 0 and down:bands()[15].scroll < 0, "so do the trees")
end

-- The bands cover the screen once; their pieces cover any width.
do
  local ride = Ride.new(true)
  run(ride, 333)
  local y = 0
  for i, band in ipairs(ride:bands()) do
    eq(band.y, y, "band " .. i .. " follows the one above")
    y = y + band.h
    local x = -48
    for _, piece in ipairs(Ride.pieces(band, -48, 208)) do
      check(piece.x == x and piece.width > 0, "no gap in band " .. i)
      check(piece.column >= 0 and piece.column + piece.width <= (band.columns or 256), "inside the pattern")
      x = x + piece.width
    end
    eq(x, 208, "band " .. i .. " reaches the right edge")
  end
  eq(y, Ride.HEIGHT, "the whole height")
end

-- The cliff's edge goes down to the left, on the Game Boy's corner and past
-- it, and its rows follow one another.
for shift = 0, 23 do
  local ride = Ride.new(false)
  ride.cliffX = shift
  local narrow, wide = ride:cliffRows(160), ride:cliffRows(208)
  check(#wide > #narrow, "a wide window shows more cliff")
  check(narrow[1].y <= 76 and narrow[1].row == Ride.BLANK[shift + 1], "first row at " .. shift)
  eq(wide[#wide].y, 143, "down to the last scanline")
  for i = 2, #wide do
    if not (wide[i].x <= wide[i - 1].x and wide[i].row == (wide[i - 1].row + 1) % 24) then
      check(false, "row " .. i .. " at " .. shift)
    end
  end
end

-- The player's four pixels to each side.
do
  local ride = Ride.new(false)
  local bumps = 0
  for _ = 1, 10 do if ride:movePlayer("left") then bumps = bumps + 1 end end
  eq(ride.player.dx, -4, "stops at the wall")
  eq(bumps, 6, "and bumps into it")
  check(ride:movePlayer("up") and ride.player.facing == "up", "up only turns")
  ride:movePlayer(nil)
  check(not ride.player.walking and ride.player.facing == "up", "stands")
end

eq(Ride.sunMoonY(12), 4, "noon")
eq(Ride.sunMoonY(0), 4, "midnight")
eq(Ride.sunMoonY(18), 44, "six in the evening")

print(("polished cart cable car: %d/%d checks passed"):format(pass, total))
os.exit(pass == total and 0 or 1)
