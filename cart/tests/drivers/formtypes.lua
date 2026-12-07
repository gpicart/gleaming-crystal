-- The variant forms' types on the player's mons (gpicart's playtest,
-- 2026-12-03: a Hisuian Typhlosion's summary said FIRE/GROUND).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/formtypes.lua
--
-- 1. Every variant form in the cache: a mon built in the form, its types
--    written over with the species' (what an old save holds), then
--    Mon.refreshStats (what every summary, party menu and battle start
--    runs) gives the form's types back.
-- 2. A Hisuian Typhlosion's summary: FIRE/GHOST on the page.  Screenshot.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Mon = require("src.battle.gen2.Mon")
local Screens = require("src.ui.Screens")

local function runtimeModule(name)
  for key, value in pairs(package.loaded) do
    if type(key) == "string" and key:sub(-#name - 1) == "." .. name and type(value) == "table" then return value end
  end
end

local function joined(t) return table.concat(t or {}, "/") end

return function(game)
  L.open("formtypes")
  L.game = game
  L.U.wait(30)
  local data, save = game.data, game.save
  local Forms = runtimeModule("runtime.Forms")
  L.check(Forms ~= nil, "the cart's Forms module is loaded")

  -- 1. Every variant form.
  local count, wrong = 0, {}
  local names = {}
  for species in pairs(Forms.state.records) do names[#names + 1] = species end
  table.sort(names)
  for _, species in ipairs(names) do
    local plain = data.pokemon[species]
    for form, rec in pairs(Forms.state.records[species]) do
      local def = plain and rec.kind == "variant" and Forms.def(data, species, form)
      if def and rawget(def, "types") then
        local mon = Mon.new(data, species, 50, { dvs = { form = form } })
        if Forms.of(mon) ~= form then Forms.set(mon, form) end
        mon.types = plain.types
        Mon.refreshStats(mon, data)
        count = count + 1
        if joined(mon.types) ~= joined(def.types) then
          wrong[#wrong + 1] = ("%s/%s %s (want %s)"):format(species, form, joined(mon.types), joined(def.types))
        end
      end
    end
  end
  L.say("variant forms checked: %d", count)
  for _, line in ipairs(wrong) do L.say("wrong: %s", line) end
  L.check(count >= 40, "the cache's variant forms are there (%d)", count)
  L.check(#wrong == 0, "every form keeps its own types after a refresh (%d wrong)", #wrong)

  -- 2. The summary of a Hisuian Typhlosion with the species' types saved.
  local typh = Mon.new(data, "TYPHLOSION", 50, { dvs = { form = "HISUIAN_FORM" } })
  if Forms.of(typh) ~= "HISUIAN_FORM" then Forms.set(typh, "HISUIAN_FORM") end
  typh.types = data.pokemon.TYPHLOSION.types
  L.say("before: saved types %s", joined(typh.types))
  save.party = { typh }
  local screen = Screens.push(game, "Gen2SummaryMenu", {
    party = save.party, index = 1, onClose = function() game.stack:pop() end,
  })
  screen.dirty = true
  L.U.wait(20)
  L.U.still(game, L.out .. "/formtypes-typhlosion.png")
  local view = screen.cartView or {}
  L.say("summary: mon types %s, page types %s", joined(typh.types), joined(view.types))
  L.check(joined(typh.types) == joined(Forms.def(data, "TYPHLOSION", "HISUIAN_FORM").types),
    "the summary's Hisuian Typhlosion is FIRE/GHOST (%s)", joined(typh.types))
  L.pass("the variant forms keep their own types")
end
