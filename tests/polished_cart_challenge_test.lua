-- Phase 20, PR 7: the challenges (cart/runtime/challenge/Runs.lua and the
-- rows in Options.lua).  Without LOVE, on synthetic saves.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Options = require("cart.runtime.Options")
local Runs = require("cart.runtime.challenge.Runs")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

Runs.state.options = Options
Options.FORCED.nuzlocke = function(save) return Runs.forced(save, "nuzlocke") end
Options.FORCED.levelCap = function(save) return Runs.forced(save, "levelCap") end

-- ------------------------------------------------------------ the rows
eq(Options.get({}, "challenge"), "off", "CHALLENGE Off by default")
local row = Options.BY_KEY.challenge
check(row.start and row.page and row.locked, "a start row, shown locked on the page")
eq(#Options.BY_KEY.challengeType.values, 18, "eighteen types (Fairy too)")
eq(Options.BY_KEY.challengeType.values[1], "NORMAL", "Normal first")
eq(Options.showValue("challengeType", "FLYING"), "Flying", "a type as the play style screen prints it")
local function keys(list)
  local out = {}
  for _, r in ipairs(list) do out[#out + 1] = r.key end
  return " " .. table.concat(out, " ") .. " "
end
local save = {}
check(not keys(Options.rowsFor("start", save)):find(" challengeType "), "no TYPE row while Off")
Options.set(save, "challenge", "monotype")
check(keys(Options.rowsFor("start", save)):find(" challenge challengeType "), "TYPE after CHALLENGE for Monotype")
check(Options.locked(save, "challenge"), "CHALLENGE does not move on the page")
local page = Options.pageRows({ save = save })
local before = Options.get(save, "challenge")
for _, r in ipairs(page) do
  if r.id == "gleaming.challenge" then r.step({ save = save }, 1) end
end
eq(Options.get(save, "challenge"), before, "the page's step leaves it")

-- ------------------------------------------------------------ Hardcore
local hc = {}
Options.set(hc, "challenge", "hardcore")
eq(Options.get(hc, "nuzlocke"), true, "Hardcore: NUZLOCKE On")
eq(Options.get(hc, "levelCap"), true, "LEVEL CAP On")
check(Runs.noItems(hc), "and No Items")
check(Options.locked(hc, "nuzlocke") and Options.locked(hc, "levelCap"), "both locked")
Options.set(hc, "nuzlocke", false)
eq(Options.get(hc, "nuzlocke"), true, "a set does not turn it Off")
hc.gleamingNuzlocke = { ended = 1 }
eq(Options.get(hc, "nuzlocke"), false, "the Nuzlocke run over: the row as saved")
check(not Options.locked(hc, "nuzlocke"), "and unlocked")
eq(Options.get({}, "nuzlocke"), false, "no challenge: Polished's default")
local ni = {}
Options.set(ni, "challenge", "noItems")
check(Runs.noItems(ni) and not Options.get(ni, "nuzlocke"), "No Items alone")

-- ------------------------------------------------------------ Monotype
local pokemon = {
  PIDGEY = { types = { "NORMAL", "FLYING" }, evolutions = { { into = "PIDGEOTTO" } } },
  PIDGEOTTO = { types = { "NORMAL", "FLYING" }, evolutions = { { into = "PIDGEOT" } } },
  PIDGEOT = { types = { "NORMAL", "FLYING" }, evolutions = {} },
  SENTRET = { types = { "NORMAL" }, evolutions = { { into = "FURRET" } } },
  FURRET = { types = { "NORMAL" }, evolutions = {} },
  AZURILL = { types = { "NORMAL", "FAIRY" }, evolutions = { { into = "MARILL" } } },
  MARILL = { types = { "WATER", "FAIRY" }, evolutions = { { into = "AZUMARILL" } } },
  AZUMARILL = { types = { "WATER", "FAIRY" }, evolutions = {} },
  HOPPIP = { types = { "GRASS", "FLYING" }, evolutions = {} },
  CYNDAQUIL = { types = { "FIRE" }, evolutions = {} },
}
local fam = Runs.families(pokemon)
check(Runs.fits("PIDGEY", "FLYING", fam), "Pidgey is Flying")
check(not Runs.fits("SENTRET", "FLYING", fam), "Sentret is not")
check(Runs.fits("AZURILL", "WATER", fam), "Azurill fits Water by its line")
check(Runs.fits("MARILL", "NORMAL", fam), "Marill fits Normal by Azurill")
check(Runs.fits({ species = "SENTRET", types = { "FLYING" } }, "FLYING", fam), "a form's own types")
local ms = { party = {} }
Options.set(ms, "challenge", "monotype")
Options.set(ms, "challengeType", "FLYING")
ms.party = { { species = "CYNDAQUIL", hp = 20 }, { species = "SENTRET", hp = 10 }, { species = "HOPPIP", hp = 10 },
  { species = "EGG", isEgg = true } }
local boxed = {}
local moved = Runs.sweep(ms, "FLYING", fam, nil, function(i)
  boxed[#boxed + 1] = table.remove(ms.party, i).species
  return true
end)
eq(#moved, 1, "one Pokemon to the box")
eq(boxed[1], "SENTRET", "the off-type one")
check(ms.party[1].gleamingStarter, "the first one marked the starter")
eq(ms.party[1].species, "CYNDAQUIL", "the starter stays, whatever its type")
eq(#ms.party, 3, "the Flying one and the egg stay")
ms.party[#ms.party + 1] = { species = "FURRET", hp = 10 }
Runs.sweep(ms, "FLYING", fam, nil, function(i) table.remove(ms.party, i) return true end)
eq(#ms.party, 3, "a gift later goes too")
local lone = { party = { { species = "SENTRET", hp = 5 } }, gleamingChallenge = { starterMarked = true } }
eq(#Runs.sweep(lone, "FLYING", fam, nil, function() return true end), 0, "never the last Pokemon")
eq(Runs.typeName("FLYING"), "Flying", "the type's name")

-- ------------------------------------------------------------ Solo
local party = { { species = "CYNDAQUIL", hp = 0, isEgg = true }, { species = "TOTODILE", hp = 20 },
  { species = "PIDGEY", hp = 15 } }
eq(Runs.markSolo(party), 2, "the first healthy Pokemon is the solo")
check(party[2].gleamingSolo, "marked")
eq(Runs.markSolo(party), 2, "kept")
eq(Runs.soloFirstHealthy(party), 2, "the battle sends the solo")
party[2].hp = 0
eq(Runs.soloFirstHealthy(party), nil, "the solo down: nobody, whoever else stands")
eq(Runs.soloFirstHealthy({ { species = "X", hp = 3 } }), false, "an enemy party is not judged")
table.remove(party, 2)
eq(Runs.markSolo(party), 2, "the solo gone: the next lead")

-- ------------------------------------------------------------ the HoF
local done = {}
Options.set(done, "challenge", "solo")
eq(Runs.checkCompleted(done, false), nil, "not before the Hall of Fame")
eq(Runs.checkCompleted(done, true), "solo", "the Hall of Fame with Solo On")
check(done.gleamingChallenge.completed.solo, "RECORDS 2's SOLO")
eq(Runs.checkCompleted(done, true), nil, "once")
eq(Runs.checkCompleted({}, true), nil, "Off: nothing")
for _, line in ipairs({ Runs.REFUSED_TYPE:format("Electric"), Runs.BOXED:format("Weepinbell"),
  Runs.PC_REFUSED:format("Electric"), Runs.SOLO_REFUSED:format("Typhlosion"), Runs.NO_ITEMS,
  Runs.COMPLETED:format("Hardcore") }) do
  for part in (line .. "\n"):gmatch("(.-)\n") do
    local n = 0
    for i = 1, #part do local b = part:byte(i) if b < 0x80 or b >= 0xc0 then n = n + 1 end end
    check(n <= 18, "a line of 18 at most: " .. part)
  end
end

print(("%d/%d passed"):format(checks.passed, checks.total))
os.exit(checks.passed == checks.total and 0 or 1)
