-- Polished's radio programs in Polished's words.
--
-- The engine's Pokegear (src/ui/gen2/Pokegear.lua) runs Crystal's
-- programs: Oak's Pokemon Talk, the Pokemon Channel's jingle, Pokemon Music
-- with Ben and Fern, the Lucky Number Show, Places and People, the Rocket
-- broadcast.  Polished's engine/pokegear/radio.asm runs the same segments in
-- the same order, with the same rolls; only the lines differ: mixed case
-- ("Mary: Prof.Oak's", "Pokémon Talk!"), the DJs' notes ("Channel! ♪"),
-- "Today's Lucky" for Crystal's "This week's Lucky", "groovy!" for "now!",
-- "Team Rocket!", "Where is our boss?".  Phase 7's PR 5c gave the stations
-- Polished's names.
--
-- gen1recomp v0.4.7 prints every line from the ROM's text by its
-- pokecrystal label (Radio:line), so Polished's lines come through the
-- routing's rom_text merge and RomTextFixes.lua (the labels Polished names
-- differently, the day names); v0.4.2 printed Strings literals the cart
-- overrode one by one.
--
-- The mon's name: Oak's talk, Mary's reply and the Pokedex Show print the
-- species, and the engine prints its id, which is Crystal's name in
-- capitals ("POLIWHIRL").  Polished's GetPokemonName gives the name table's
-- "Poliwhirl".  The cart wraps the radio's PrintRadioLine (Radio.printLine
-- and .nextLine, src/ui/gen2/Pokegear.lua) to put the name where the id is.  ROM-free: the
-- text comes from the player's ROM through the cache.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local RadioTexts = {}

-- The line with the species id in it as the mon's name.
function RadioTexts.named(text, species, nameOf)
  if type(text) ~= "string" or type(species) ~= "string" then return text end
  local name = nameOf(species)
  if not name or name == species then return text end
  local at, stop = text:find(species, 1, true)
  if not at then return text end
  return text:sub(1, at - 1) .. name .. text:sub(stop + 1)
end

-- The species' name from the cache: pokemon.lua's index into names.lua.
function RadioTexts.nameOf(pokemon, names)
  return function(species)
    local def = pokemon and pokemon[species]
    local index = def and def.index
    return index and names and names[index] or nil
  end
end

function RadioTexts.apply(_mod, cache, Log)
  local nameOf = RadioTexts.nameOf(cache:data("pokemon") or {}, (cache:data("names") or {}).pokemon or {})
  local ok, Pokegear = Patch.require("src.ui.gen2.Pokegear")
  local Radio = ok and type(Pokegear) == "table" and Pokegear.Radio
  if Radio and Radio.printLine then
    local printLine = Patch.original(Radio, "printLine")
    local nextLine = Patch.original(Radio, "nextLine")
    Patch.wrap(Radio, "printLine", function(R, text, ...)
      return printLine(R, RadioTexts.named(text, R.vars and R.vars.species, nameOf), ...)
    end)
    Patch.wrap(Radio, "nextLine", function(R, text, ...)
      return nextLine(R, RadioTexts.named(text, R.vars and R.vars.species, nameOf), ...)
    end)
  end
  RadioTexts.count = (Radio and Radio.printLine) and 1 or 0
  if Log then Log.say("radio: the species' names in Polished's spelling%s", RadioTexts.count > 0 and "" or " (no Radio to wrap)") end
  return RadioTexts.count
end

return RadioTexts
