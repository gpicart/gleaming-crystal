-- The bag's Squirtbottle on Route 36 (cart/runtime/Squirtbottle.lua): the
-- slice of Polished's SudowoodoScript the engine runs as WateredWeirdTreeScript.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Squirtbottle = dofile("cart/runtime/Squirtbottle.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- maps/Route36.asm SudowoodoScript as the cache keeps it.
local scripts = {
  talk = { { op = "checkkeyitem" }, { op = "iftruefwd", script = "fight" }, { op = "waitsfx" }, { op = "end" } },
  fight = {
    { op = "opentext" }, { op = "writetext" }, { op = "yesorno" }, { op = "iffalse_endtext" }, { op = "closetext" },
    { op = "showtext", text = "used" }, { op = "waitsfx" }, { op = "loadwildmon" }, { op = "startbattle" },
  },
}
local rows = Squirtbottle.slice(scripts.talk, scripts)
eq(rows and #rows, 4, "WateredWeirdTreeScript: the rows past the closetext")
eq(rows and rows[1].text, "used", "it starts with UsedSquirtbottleText")
eq(rows and rows[4].op, "startbattle", "and runs to the battle")
eq(Squirtbottle.slice({ { op = "end" } }, scripts), nil, "no arm, no slice")

print(("polished_cart_squirtbottle_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
