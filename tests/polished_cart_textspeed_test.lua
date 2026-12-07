-- TEXT SPEED's INSTANT (cart/runtime/TextSpeed.lua,
-- docs/dev/text-box-plan.md, PR 3) without the ROM: the row, and the
-- two typers on INSTANT.  The real run is cart/tests/drivers/textbox.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TextSpeed = require("cart.runtime.TextSpeed")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then
    passed = passed + 1
  else
    print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
  end
end

local row = { key = "textSpeed", values = { "FAST", "MID", "SLOW" }, display = { FAST = "Fast" } }
TextSpeed.row(row)
eq(table.concat(row.values, " "), "INSTANT FAST MID SLOW", "INSTANT first")
eq(row.display.INSTANT, "Instant", "its label")
TextSpeed.row(row)
eq(#row.values, 4, "added once")
eq(TextSpeed.isInstant({ textSpeed = "INSTANT" }), true, "INSTANT is instant")
eq(TextSpeed.isInstant({ textSpeed = "FAST" }), false, "FAST is not")
eq(TextSpeed.isInstant(nil), false, "no options")

-- The patches on stand-ins of the two typers.
local options = { textSpeed = "INSTANT" }
TextSpeed.state.game = { options = options }
local TextBox = { new = function() return {} end }
local Typer = { delay = function() return 3 end }
TextSpeed.patch(TextBox, Typer)
eq(TextBox.new().noLetterDelay, true, "a dialogue box types with no delay")
eq(Typer.delay({}), 0, "a typer's delay is 0")
eq(Typer.delay({ speed = "SLOW" }), 3, "a typer with its own speed keeps it")
options.textSpeed = "MID"
eq(TextBox.new().noLetterDelay, nil, "MID: the engine's typing")
eq(Typer.delay({}), 3, "MID: the engine's delay")

print(("polished_cart_textspeed_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
