-- The two ROM scripts the cart corrects (cart/runtime/RomScriptFixes.lua):
-- Elm and Togepi, and Pewter's fossils.
--   luajit tests/polished_cart_romscriptfixes_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart rom script fixes")
local check, eq = S.check, S.eq

local Fixes = require("cart.runtime.RomScriptFixes")

-- The rows as the 3.2.3 extraction has them.
local function fossil(item, species)
  return {
    { op = "takeitem", item = item, quantity = 1 }, { op = "scall", script = "3f:78ac" },
    { op = "givepoke", species = species, level = 20 }, { op = "sjumpfwd", script = "3f:78a6" },
  }
end
local function rom()
  return {
    [Fixes.ELM] = {
      { op = "checkevent", event = 121 }, { op = "iffalsefwd", script = "29:4864" },
      { op = "scall", script = Fixes.ELM_HATCHED, args = { 74, 72 } },
      { op = "jumptext", text = Fixes.ELM_WHERE_TEXT },
    },
    [Fixes.ELM_HATCHED] = {
      { op = "special", id = 55 }, { op = "iftrue", script = "29:4a16" },
      { op = "sjumpfwd", script = Fixes.ELM_EGG_AGAIN, args = { 11 } },
    },
    ["3f:7878"] = fossil(242, 138), ["3f:7888"] = fossil(243, 140), ["3f:7898"] = fossil(244, 142),
  }
end

local scripts = rom()
local elm, fossils = Fixes.patch(scripts)
eq(elm, true, "Elm's placed")
eq(fossils, 3, "the three fossils placed")

do
  local main, hatched = scripts[Fixes.ELM], scripts[Fixes.ELM_HATCHED]
  eq(main[3].op, "sjump", "Elm jumps to the Togepi check: nothing runs after it")
  eq(main[3].script, Fixes.ELM_HATCHED, "the same script")
  eq(hatched[2].script, "29:4a16", "with Togepi: his scene, unchanged")
  eq(hatched[3].op == "checkevent" and hatched[3].event, 121, "without: was he told by phone?")
  eq(hatched[4].op == "iffalsefwd" and hatched[4].script, Fixes.ELM_EGG_AGAIN, "no: the Egg's lines, as before")
  eq(hatched[5].op == "jumpopenedtext" and hatched[5].text, Fixes.ELM_WHERE_TEXT, "yes: where is it?")
end

for _, id in ipairs(Fixes.FOSSILS) do
  local ops = {}
  for i, row in ipairs(scripts[id]) do ops[i] = row.op end
  eq(table.concat(ops, " "), "scall givepoke iffalse_jumpopenedtext takeitem jumpopenedtext",
    id .. ": the fossil goes after the Pokemon is given")
end

elm, fossils = Fixes.patch(scripts)
check(elm == false and fossils == 0, "not twice")
elm, fossils = Fixes.patch({ [Fixes.ELM] = { { op = "end" } }, ["3f:7878"] = { { op = "end" } } })
check(elm == false and fossils == 0, "a script that moved is left alone")
elm, fossils = Fixes.patch(nil)
check(elm == false and fossils == 0, "no data")

S.finish()
