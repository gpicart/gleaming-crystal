-- RomLines (cart/runtime/RomLines.lua, phase 16, PR 1b): the ROM's lines for
-- the scenes the cart scripts, read by label or by a map text's address,
-- without the ROM: stand-ins, the closers dropped, the slots filled or made
-- %s, the scrolled boxes, and a module's table mixing them with its own.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local RomLines = require("cart.runtime.RomLines")

local checks = require("tests.polished_harness").new()
local eq = checks.eq

RomLines.bind(nil, nil)
eq(RomLines.get("SomeText"), nil, "no cache: no line")
eq(RomLines.line("SomeText"), "[SomeText]", "no cache: the stand-in")

RomLines.bind({ SomeText = "One\ntwo.{PROMPT}", Slots = "A {STRBUF}\nB {STRBUF}.{DONE}" },
  { ["3d:5e06"] = "Map\ntext.{DONE}", SomeText = "not this" })
eq(RomLines.line("SomeText"), "One\ntwo.", "a label: {PROMPT} dropped")
eq(RomLines.line("3d:5e06"), "Map\ntext.", "an address: {DONE} dropped")
eq(RomLines.fill(RomLines.line("Slots"), "x", "y"), "A x\nB y.", "slots filled in order")
eq(RomLines.fill(RomLines.line("Slots"), "x"), "A x\nB {STRBUF}.", "a slot with no value stays")
eq(RomLines.format("100% {STRBUF}"), "100%% %s", "%s slots, % escaped")
local pages = RomLines.scrollPages("{STRBUF} was\nreleased outside.\vBye, {STRBUF}!")
eq(#pages, 2, "three lines: two boxes")
eq(pages[2], "released outside.\nBye, {STRBUF}!", "the second box: lines 2 and 3")
eq(#RomLines.scrollPages("One\ntwo."), 1, "two lines: one box")

local T = RomLines.table({
  plain = "SomeText",
  after = { "SomeText", after = "{PROMPT}" },
  built = function() return "<" .. RomLines.line("3d:5e06") .. ">" end,
  missing = "Nowhere",
}, { own = "The cart's." })
eq(T.plain, "One\ntwo.", "a source")
eq(T.after, "One\ntwo.{PROMPT}", "a source and what follows it")
eq(T.built, "<Map\ntext.>", "a built line")
eq(T.missing, "[Nowhere]", "a line the cache lacks")
eq(T.own, "The cart's.", "an own line")
eq(T.nothing, nil, "an unknown key")
RomLines.bind(nil, nil)

print(("romlines: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
