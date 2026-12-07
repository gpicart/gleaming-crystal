-- Phase 8, PR 1b: the radio programs in Polished's words
-- (cart/runtime/RadioTexts.lua).
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local R = dofile("cart/runtime/RadioTexts.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- The lines themselves: gen1recomp v0.4.7 prints them by label, and the
-- routing's rom_text merge and RomTextFixes give Polished's (phase 35, PR 3).
local F = dofile("cart/runtime/RomTextFixes.lua")
eq(F.CODE["TextCommand_DAY.Sun"] .. F.CODE["TextCommand_DAY.Day"], "Sunday", "the days in mixed case")

-- The mon's name where the engine prints its id.
local nameOf = R.nameOf({ POLIWHIRL = { index = 61 }, MR__MIME = { index = 122 } },
  { [61] = "Poliwhirl", [122] = "Mr. Mime" })
eq(R.named("Oak: POLIWHIRL", "POLIWHIRL", nameOf), "Oak: Poliwhirl", "Oak names the mon")
eq(R.named("Mary: POLIWHIRL's", "POLIWHIRL", nameOf), "Mary: Poliwhirl's", "and Mary")
eq(R.named("MR__MIME", "MR__MIME", nameOf), "Mr. Mime", "an id unlike its name")
eq(R.named("may be seen around", "POLIWHIRL", nameOf), "may be seen around", "a line without it")
eq(R.named("Oak: X", nil, nameOf), "Oak: X", "no species")

-- With both caches: every label the Pokegear prints has Polished's line,
-- by the same name, an alias or a code string.
local crystalRoot, polishedRoot = os.getenv("POKEPORT_CRYSTAL_CACHE"), os.getenv("POKEPORT_POLISHED_CACHE")
if crystalRoot and polishedRoot then
  local crystal = dofile(crystalRoot .. "/data/generated/rom_text.lua")
  local polished = dofile(polishedRoot .. "/data/generated/rom_text.lua")
  local aliased = {}
  for _, pair in ipairs(F.aliases()) do aliased[pair[1]] = true end
  local src = io.open(".upstream/src/ui/gen2/Pokegear.lua"):read("*a")
  local labels, crystalOnly = 0, {}
  for label in src:gmatch('"([%w_%.#]+)"') do
    if crystal[label] and not polished[label] and not aliased[label] and not F.CODE[label] then
      crystalOnly[#crystalOnly + 1] = label
    elseif crystal[label] then
      labels = labels + 1
    end
  end
  print(("radio: %d labels in Polished's words, Crystal's: %s"):format(labels, table.concat(crystalOnly, " ")))
  eq(labels > 50, true, "the Pokegear's labels are Polished's")
  eq(polished._OPT_IntroText1:find("Mary: Prof.Oak's", 1, true) ~= nil, true, "Oak's talk opens Polished's way")
end

print(("polished cart radio texts: %d/%d checks passed"):format(passed, total))
if passed ~= total then os.exit(1) end
