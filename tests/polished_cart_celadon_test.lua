-- Phase 13, PR 5b: Celadon's specials (cart/runtime/Celadon.lua): Mr.
-- Hyper's stat menu and refusals, the mint tea's nature, and the handlers
-- the Hotel, the Mansion and Eusine's house call.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Celadon = require("cart.runtime.Celadon")
local Stats = require("cart.runtime.battle.Stats")
local Specials = require("cart.runtime.Specials")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

-- The 3x2 menu: _2DMenu answers (row - 1) * 2 + column; the ROM trains
-- column 1's row (HP, Attack, Defense) or row + 3 (Speed, Sp.Atk, Sp.Def).
local menu = Celadon.hyperMenu()
eq(menu.grid.rows * menu.grid.cols, 6, "six stats in the menu")
eq(Celadon.HYPER_STATS[1], "hp", "row 1, column 1 is HP")
eq(Celadon.HYPER_STATS[2], "speed", "row 1, column 2 is Speed")
eq(Celadon.HYPER_STATS[5], "defense", "row 3, column 1 is Defense")
eq(Celadon.HYPER_STATS[6], "specialDefense", "row 3, column 2 is Sp.Def")
for i, key in ipairs(Celadon.HYPER_STATS) do
  local label = ({ hp = "HP", attack = "Attack", defense = "Defense", speed = "Speed",
    specialAttack = "Sp.Atk", specialDefense = "Sp.Def" })[key]
  eq(Celadon.HYPER_LABELS[i], label, "label " .. i)
end

-- The refusals.
local function mon(level, evs, trained)
  local statExp = Stats.newEVs()
  for k, v in pairs(evs or {}) do statExp[k] = v end
  return { species = "FERALIGATR", level = level, statExp = statExp, dvs = { hyperTrained = trained } }
end
eq(Celadon.hyperRefusal(mon(49), "speed", "modern"), "level", "Modern EVs: level 49 is short of 50")
eq(Celadon.hyperRefusal(mon(50), "speed", "modern"), nil, "Modern EVs: level 50 trains")
eq(Celadon.hyperRefusal(mon(100, { speed = 251 }), "speed", "classic"), "effort", "Classic: 251 EVs is not max effort")
eq(Celadon.hyperRefusal(mon(5, { speed = 252 }), "speed", "classic"), nil, "Classic: 252 EVs trains at any level")
eq(Celadon.hyperRefusal(mon(100, {}), "speed", "none"), "effort", "EVs off: never max effort")
eq(Celadon.hyperRefusal(mon(100, {}, { speed = true }), "speed", "modern"), "already", "a trained stat is refused")
eq(Celadon.hyperRefusal(mon(100, {}, { speed = true }), "attack", "modern"), nil, "another stat is not")

-- The tea: (liked - 1) * 5 + (disliked - 1) in nature_constants order.
eq(Celadon.mintNature(1, 1), Stats.NATURES[1], "Spicy / Spicy: the first nature")
eq(Celadon.mintNature(1, 3), Stats.NATURES[3], "Spicy / Sweet")
eq(Celadon.mintNature(5, 4), Stats.NATURES[24], "Bitter / Dry")
eq(Celadon.mintNature(0, 3), nil, "no flavor: no nature")

-- The handlers.
local function vm(fields)
  local v = { mem = {}, scriptVar = 0 }
  for k, x in pairs(fields or {}) do v[k] = x end
  function v:showRaw() end
  function v:setStringBuffer(s) self.stringBuffer = s end
  return v
end
local m = { species = "EEVEE", level = 20, dvs = { nature = Stats.NATURES[1] } }
local v = vm({ cartMintTeaMon = m })
v.mem[Celadon.MINT_TEA_LIKED], v.mem[Celadon.MINT_TEA_DISLIKED] = 2, 4
Specials.HANDLERS.MintTeaChangeNature(v)
eq(m.dvs.nature, Stats.NATURES[(2 - 1) * 5 + (4 - 1) + 1], "MintTeaChangeNature: Sour / Dry")
eq(v.scriptVar, 2, "it answers disliked - liked")
v = vm({ cartMintTeaMon = { species = "EEVEE", dvs = {} } })
v.mem[Celadon.MINT_TEA_LIKED], v.mem[Celadon.MINT_TEA_DISLIKED] = 3, 3
Specials.HANDLERS.MintTeaChangeNature(v)
eq(v.scriptVar, 0, "a neutral nature answers 0")

local save = { pokedex = { seen = {} } }
Specials.state.speciesByIndex = { [243] = "RAIKOU" }
v = vm({ scriptVar = 243, specials = { world = { game = { save = save } } } })
Specials.HANDLERS.SpecialSeenMon(v)
check(save.pokedex.seen.RAIKOU, "SpecialSeenMon marks the species seen")

check(require("cart.runtime.ScriptLink").ASM[require("cart.runtime.Addresses").routines.Diploma] == "Diploma",
  "callasm Diploma is answered")

print(("polished_cart_celadon_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
