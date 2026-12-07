-- Phase 27, PR 6: the text audit (tools/text_audit.lua): its lexer and its
-- checks on made-up strings, then the cart itself, which must come out
-- clean.  With POKEPORT_POLISHED_CACHE set the glyphs are checked too.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Audit = dofile("tools/text_audit.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- ------------------------------------------------------------ the lexer
local lits = Audit.literals('local a = "one\\ntwo" -- "not this"\n--[[ "nor\\nthis" ]]\nb = \'it\\\'s\\vok\'\nc = [[long\nstring]] d = "x"')
eq(#lits, 3, "three short literals, comments and long strings skipped")
eq(lits[1].text, "one\ntwo", "an escape decoded")
eq(lits[2].text, "it's\vok", "a quote and a \\v")
eq(lits[2].line, 3, "its line")
check(Audit.isText("Hello\nthere!"), "a box's text")
check(not Audit.isText("[\n\f\v]"), "a pattern is not")
check(not Audit.isText("%a+\n"), "nor a format other than %s and %d")
check(not Audit.isText("plain"), "nor a string without a break")

-- ------------------------------------------------------------ the checks
eq(#Audit.checkBox("Eighteen glyphs ok\nfine"), 0, "18 fits")
eq(#Audit.checkBox("Nineteen glyphs no!\nfine"), 1, "19 does not")
eq(#Audit.checkBox("one\ntwo\nthree"), 1, "a third line")
eq(#Audit.checkBox("one\ntwo\vthree\nfour\fFive\nsix"), 0, "\\v and \\f start a new pair")
eq(#Audit.checkBox("%s got it\nnow."), 0, "a name of 10")
eq(#Audit.checkBox("%s received\nit."), 1, "a name of 10 and \" received\" do not fit")
eq(#Audit.checkBox("Only %s here at all"), 1, "%s filled with ten")
eq(#Audit.checkBox("%s, %s!", { fill = { s = { 7, 7 } } }), 0, "a fill per %s")
eq(#Audit.checkBox("{PLAYER} received\nthe {ITEM}."), 0, "tokens by their length")
eq(Audit.fill("#MON"), "POKeMON", "# prints as POKé")
eq(#Audit.checkBox("one\ntwo", { lines = 1 }), 1, "a list of one line")
eq(#Audit.checkBox("Seventeen glyphs!", { width = 16, lines = 1 }), 1, "a list's own width")

local charmap = Audit.charmap(os.getenv("POKEPORT_POLISHED_CACHE"))
if charmap then
  local enc = Audit.encoder(charmap)
  eq(#enc("Hello, POKéMON! ¥500 … ★"), 0, "the font has these")
  eq(table.concat(enc("a;b"), ""), ";", "and no semicolon")
  eq(#Audit.checkBox("One; two", { encode = enc }), 1, "a missing glyph is a finding")
else
  print("No POKEPORT_POLISHED_CACHE: the glyphs skipped")
end

-- ------------------------------------------------------------ the cart
local findings, n = Audit.run()
check(n > 1000, "the audit reads the cart's texts (" .. n .. ")")
if #findings > 0 then print(Audit.report(findings)) end
eq(#findings, 0, "the cart's texts all fit")

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
