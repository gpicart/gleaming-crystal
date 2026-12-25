-- The cart's hints in Polished's own NPC lines.
--
-- A few lines of Polished's NPCs gain a sentence that points the player at
-- something easy to miss.  Each row is the ROM's text by label
-- (RomPlaces.lua), the words the ROM's line opens with, and the
-- whole line the cart prints instead, in the cart's own words.  A line is
-- only replaced while the ROM's still opens with `was`, so a ROM that moved
-- its text keeps its own words rather than taking the wrong ones.
--
-- \n the second line, \11 a scroll (the ROM's `cont`), \12 a new box (`para`).
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local NpcHints = {}

NpcHints.ROWS = {
  -- Route 48's nurse (Route48NurseText2), once the party is healed after
  -- Archer is beaten: Yellow Forest's grass has Pikachu that know Fly
  -- (PIKACHU_FLY_FORM) and its water the surfing ones (PIKACHU_SURF_FORM),
  -- which nothing else in the game names.
  {
    key = PLACE["Route48NurseText2"],
    was = "I like to relax",
    text = "I like to relax\nhere. The forest's\11Pokémon are fun\11to watch."
      .. "\12Some Pikachu in\nthere are special."
      .. "\12Some can Fly, and\nI've even seen one\11that Surfs on the\11forest's pond!"
      .. "\12I'll heal your\nPokémon any time!"
      .. "\12Thanks again!{DONE}",
  },
  -- Yellow's line once beaten (YellowForestYellowAfterText): her Fighting
  -- Dojo rematch, which nothing points at (YellowDojo.lua: there any day
  -- until beaten there once, then Friday afternoons).
  {
    key = PLACE["YellowForestYellowGoodbyeText"],
    was = "Yellow: Give that",
    text = "Yellow: Give that\nLight Ball to a\12Pikachu. It makes\nit much stronger!"
      .. "\12I'll be training\nat Saffron's\11Fighting Dojo."
      .. "\12Come battle me\nagain there!{DONE}",
  },
  -- Mr. Fuji's line after the Silph Scope 2 (MrFujiUseThisText, Soul House
  -- B3F): the scope's only use is the ghost in Violet Outskirts' caretaker's
  -- house (VioletOutskirtsGhostBattleScript, a Hisuian Typhlosion), and
  -- nothing in Kanto points back to Johto for it.
  {
    key = PLACE["MrFujiUseThisText"],
    was = "You may use that",
    text = "You may use that\nto find Pokémon\12whose souls are\nnot at rest."
      .. "\12A spirit is said\nto linger at the\11cemetery north of\11Violet City."
      .. "\12Look in the\ncaretaker's house.{DONE}",
  },
  -- Chuck's Storm Badge line (ChuckExplainBadgeText): nothing in the game
  -- says how Fly is used, from the party or with A on a town of the
  -- Pokegear's map (Polished's TownMap_InitFlyPossible), so the badge that
  -- opens it says so before the TM.
  {
    key = PLACE["ChuckExplainBadgeText"],
    was = "The Storm Badge",
    text = "With the Storm\nBadge, you can\12Fly back to every\ntown you have\11visited."
      .. "\12To Fly, use it\nfrom your party,\11or press A on a\11town in the\11Pokégear's map."
      .. "\12Here, take this\ntoo!{DONE}",
  },
  -- The man by the slots in Celadon's Game Corner (CeladonGymGuyText):
  -- Candela, Blanche and Spark wait in the Rocket Hideout's B4F, under the
  -- Game Corner (the switch behind the poster), only in the evening and at
  -- night, and nothing leads to them (docs/dev/hidden-events-hints-plan.md,
  -- decision 3).
  {
    key = PLACE["CeladonGymGuyText"],
    was = "Hey! Champ in",
    text = "Hey there, Champ\nin making!"
      .. "\12Me? I'm saving up\ncoins for a prize\11Pokémon. Still a\11long way to go…"
      .. "\12Odd thing, though.\nAt night, three\11trainers slip\11behind that poster\11in the back.{DONE}",
  },
}

-- Puts the rows over the ROM's lines.  Answers how many lines changed.
function NpcHints.patchTexts(text)
  local n = 0
  if type(text) ~= "table" then return 0 end
  for _, row in ipairs(NpcHints.ROWS) do
    local line = text[row.key]
    if type(line) == "string" and line:sub(1, #row.was) == row.was then
      text[row.key] = row.text
      n = n + 1
    end
  end
  return n
end

function NpcHints.apply(mod, Log)
  local data = mod and mod.game and mod.game.data
  local n = NpcHints.patchTexts(data and data.gen2Text)
  if Log then Log.say("npc hints: %d of %d lines", n, #NpcHints.ROWS) end
end

return NpcHints
