-- The Radio Tower 3F woman no longer gives GBC Sounds
-- (cart/runtime/RemovedGifts.lua).  Without the ROM.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local RemovedGifts = require("cart.runtime.RemovedGifts")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The cache's rows for RadioTower3FCooltrainerFScript's .NoRockets (18:726d).
local function script()
  return {
    { op = "faceplayer" }, { op = "opentext" },
    { op = "writetext", text = "18:7421", args = { 33, 116 } },
    { op = "promptbutton" },
    { op = "verbosegivekeyitem", args = { 11 } },
    { op = "iffalse_endtext" },
    { op = "writetext", text = "18:7448", args = { 72, 116 } },
    { op = "waitbutton" }, { op = "closetext" },
    { op = "setevent", event = 76, args = { 76, 0 } },
    { op = "end" },
  }
end
local items = { keyItems = { GBC_SOUNDS = { index = 11 } }, POTION = { index = 11 } }
local scripts = { ["18:726d"] = script(), ["01:0001"] = { { op = "verbosegiveitem", args = { 11, 1 } } } }
-- A stand-in for the ROM's thanks: it promises a token.
local texts = { ["18:7421"] = "A stand-in thanks\nwith a token.{DONE}" }

local gifts, lines = RemovedGifts.apply(scripts, texts, items)
eq(gifts, 1, "one gift taken out")
eq(lines, 1, "one line changed")
local ops = {}
for _, row in ipairs(scripts["18:726d"]) do ops[#ops + 1] = row.op end
eq(table.concat(ops, ","), "faceplayer,opentext,writetext,waitbutton,closetext,setevent,end",
  "she thanks you, closes the box and still sets her event")
check(not texts["18:7421"]:find("token", 1, true), "the thanks no longer promise a token")
eq(scripts["01:0001"][1].op, "verbosegiveitem", "a pocket item with the same number is left alone")

local again = RemovedGifts.apply(scripts, texts, items)
eq(again, 0, "running it twice changes nothing")

print(("polished cart removed gifts: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
