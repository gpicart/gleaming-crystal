-- The move tutors teach for free.
--
-- Polished's tutors ask for a leaf: the 27 tutors scattered over the
-- regions (Iron Head and Aqua Tail on Route 4, Charm in the National Park
-- gate...) a Silver Leaf, Cianwood's Move
-- Maniac a Gold Leaf.  Each script is the same shape: `checkitem
-- SILVER_LEAF` (or GOLD_LEAF), a "you don't have one" line when it answers
-- 0, `special Special_MoveTutor`, and `takeitem SILVER_LEAF` when a move
-- was learned.  Leaves come from wild Oddish and Bellsprout, so the cost was
-- catching them again and again; gpicart dropped it (2026-11-18).
--
-- Every `checkitem` and `takeitem` of a leaf in Polished's scripts is one of
-- those tutors' (56 rows of 28 tutors in 3.3.0), so the
-- cart rewrites them all: the check always answers 1 and the take spends
-- nothing.  The "you don't have one" lines are no longer reached.
--
-- The lines a tutor says before the yes/no named the price; FreeTutors.TEXTS
-- say the same without it, in the cart's own words, by the label of the
-- ROM's text (RomPlaces.lua).  A line is
-- only replaced while the ROM's line still names a leaf, so a ROM that moved
-- its text keeps its own words rather than taking the wrong ones.
--
-- The Power Plant's manager stopped asking for one in 3.3.0 (Zap Cannon):
-- his script and his line are the ROM's.
--
-- The leaves stay in the game (wild Oddish and Bellsprout hold them, the
-- catching lesson, the house's lot): items to sell.
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local FreeTutors = {}

FreeTutors.LEAVES = { SILVER_LEAF = true, GOLD_LEAF = true }
FreeTutors.CHECK_OP = "cart_free_tutor_check"
FreeTutors.TAKE_OP = "cart_free_tutor_take"

-- \n the second line, \12 a new paragraph (the ROM's `para`).  The lines
-- are the cart's own words (the ROM's text is never copied here).
FreeTutors.TEXTS = {
  -- Safari Zone North, Double-Edge.
  [PLACE["Text_SafariZoneNorthTutorDoubleEdge"]] = "Your Pokémon can\nlearn Double-Edge\12from me, free!{DONE}",
  -- Route 35's National Park gate, Charm (the question).
  [PLACE["Text_Route35NationalParkGateTutorQuestion"]] =
    "Charm, for free!\nShall your Pokémon\12learn it? Please?{DONE}",
  -- Route 31, Sleep Talk.
  [PLACE["Text_Route31TutorSleepTalk"]] = "Your Pokémon can\nlearn to talk in\12its sleep. Free!{DONE}",
  -- Route 40, Knock Off (the question).
  [PLACE["Route40FisherScript.QuestionText"]] = "Knock Off, free.\nWant your Pokémon\12to learn it?{DONE}",
  -- Goldenrod Game Corner, Pay Day.
  [PLACE["Text_GoldenrodGameCornerTutorPayDayQuestion"]] = "Pay Day for your\nPokémon, free!{DONE}",
  -- Celadon City, Swagger.
  [PLACE["Text_CeladonCityTutorSwagger"]] = "Your Pokémon can\nlearn to Swagger\12just like me!{DONE}",
  -- Route 4, Iron Head and Aqua Tail.
  [PLACE["Text_Route4TutorIronHead"]] = "Iron Head! Your\nPokémon can learn\12it from me, free.{DONE}",
  [PLACE["Text_Route4TutorAquaTail"]] = "Aqua Tail! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Mr. Psychic's house, Zen Headbutt.
  [PLACE["Text_MrPsychicsHouseTutorZenHeadbutt"]] = "Zen Headbutt! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Cherrygrove Bay, Earth Power.
  [PLACE["Text_CherrygroveBayTutorEarthPower"]] = "Earth Power! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Viridian City, Dream Eater.
  [PLACE["Text_ViridianCityTutorDreamEater"]] = "Your Pokémon can\nlearn to eat\12dreams, for free.{DONE}",
  -- Route 46, Rollout.
  [PLACE["Text_Route46TutorRollout"]] = "Rollout! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Cianwood's Move Maniac: his introduction and his goodbye on NO.
  [PLACE["MoveReminderIntroText"]] =
    "They call me the\nMove Maniac.\12Your Pokémon can\nrecall a move it\12forgot, for free!{DONE}",
  [PLACE["MoveReminderCancelText"]] = "Come back when a\nPokémon wants an\12old move back!{DONE}",
  -- Ilex Forest, Headbutt.
  [PLACE["Text_IlexForestTutorHeadbutt"]] = "Headbutt! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Routes 16/17's gate, Trick Room (the question).
  [PLACE["Text_Route1617Gate2FTutorQuestion"]] = "Want your Pokémon\nto learn it free?{DONE}",
  -- Goldenrod Harbor, Hyper Voice.
  [PLACE["Text_GoldenrodHarborTutorHyperVoice"]] = "Hyper Voice! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Goldenrod Museum 2F, Baton Pass.
  [PLACE["GoldenrodMuseum2FTutorBatonPassText"]] = "Baton Pass! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Battle Tower, Trick.
  [PLACE["BattleTowerTutorTrickScript#1"]] = "Trick! Your\nPokémon can learn\12it from me, free…{DONE}",
  -- Mahogany's shop, Agility (the question).
  [PLACE["Text_MahoganyMart1FTutorQuestion"]] = "Want your Pokémon\nto learn it free?{DONE}",
  -- Celadon Dept. Store 3F, Counter.
  [PLACE["Text_CeladonDeptStore3FTutorCounter"]] = "Counter! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Yellow Forest, Seed Bomb.
  [PLACE["Text_YellowForestTutorSeedBomb"]] = "Seed Bomb! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Warm Beach's shack, Body Slam and Endure (the questions).
  [PLACE["Text_WarmBeachShackBodySlamTutorBodySlamQuestion"]] =
    "Body Slam, free,\nfor a Pokémon of\12yours. How's that?{DONE}",
  [PLACE["Text_WarmBeachShackEndureTutorEndureQuestion"]] =
    "Endure, free, for\na Pokémon of\12yours. How's that?{DONE}",
  -- Snowtop Mountain, Icy Wind.
  [PLACE["Text_SnowtopMountainInsideTutorIcyWind"]] = "Icy Wind! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Pewter Museum 2F, Seismic Toss.
  [PLACE["Text_Museum2FTutorSeismicToss"]] = "Seismic Toss! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Mt. Mortar B1F, Defense Curl.
  [PLACE["Text_MountMortarB1FTutorDefenseCurl"]] = "Defense Curl! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Scary Cave, Sucker Punch (the question).
  [PLACE["ScaryCave1FPharmacistScript.QuestionText"]] = "Sucker Punch, for\nfree. Want to\12learn it?{DONE}",
}

local function namesLeaf(text)
  return type(text) == "string" and (text:find("Leaf", 1, true) or text:find("Leaves", 1, true)) ~= nil
end

-- Rewrites every leaf `checkitem` / `takeitem` row.  `nameOf(n)` answers
-- the item's id for Polished's item number.  Answers how many rows changed.
function FreeTutors.patchScripts(scripts, nameOf)
  local n = 0
  for _, list in pairs(scripts or {}) do
    if type(list) == "table" then
      for i, row in ipairs(list) do
        if type(row) == "table" and (row.op == "checkitem" or row.op == "takeitem") then
          local item = row.item or (row.args and row.args[1])
          local id = type(item) == "string" and item or (nameOf and nameOf(item))
          if FreeTutors.LEAVES[id] then
            list[i] = { op = row.op == "checkitem" and FreeTutors.CHECK_OP or FreeTutors.TAKE_OP, cartFrom = row }
            n = n + 1
          end
        end
      end
    end
  end
  return n
end

-- Puts FreeTutors.TEXTS over the ROM's lines that still name a leaf.
-- Answers how many lines changed.
function FreeTutors.patchTexts(text)
  local n = 0
  if type(text) ~= "table" then return 0 end
  for key, line in pairs(FreeTutors.TEXTS) do
    if namesLeaf(text[key]) then
      text[key] = line
      n = n + 1
    end
  end
  return n
end

function FreeTutors.apply(mod, link, Log)
  local data = mod.game and mod.game.data
  local nameOf = link and link.item and function(n)
    local _, id = link.item(n)
    return id
  end
  local rows = FreeTutors.patchScripts(data and data.gen2Scripts, nameOf)
  local lines = FreeTutors.patchTexts(data and data.gen2Text)
  if link and link.OWN then
    link.OWN[FreeTutors.CHECK_OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if vm then vm.scriptVar = 1 end
      return nil
    end
    link.OWN[FreeTutors.TAKE_OP] = function()
      return nil
    end
  end
  if Log then Log.say("free tutors: %d leaf rows, %d lines", rows, lines) end
end

return FreeTutors
