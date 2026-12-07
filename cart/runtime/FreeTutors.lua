-- The move tutors teach for free.
--
-- Polished 3.2.3's tutors ask for a leaf: the 28 tutors scattered over the
-- regions (Iron Head and Aqua Tail on Route 4, Charm in the National Park
-- gate, Zap Cannon at the Power Plant...) a Silver Leaf, Cianwood's Move
-- Maniac a Gold Leaf.  Each script is the same shape: `checkitem
-- SILVER_LEAF` (or GOLD_LEAF), a "you don't have one" line when it answers
-- 0, `special Special_MoveTutor`, and `takeitem SILVER_LEAF` when a move
-- was learned.  Leaves come from wild Oddish and Bellsprout, so the cost was
-- catching them again and again; gpicart dropped it (2026-11-18).
--
-- Every `checkitem` and `takeitem` of a leaf in Polished's scripts is one of
-- those tutors' (58 rows in 29 scripts, read from the 3.2.3 ROM), so the
-- cart rewrites them all: the check always answers 1 and the take spends
-- nothing.  The "you don't have one" lines are no longer reached.
--
-- The lines a tutor says before the yes/no named the price; FreeTutors.TEXTS
-- say the same without it, in the cart's own words, by the address of the
-- ROM's text.  A line is
-- only replaced while the ROM's line still names a leaf, so a ROM that moved
-- its text keeps its own words rather than taking the wrong ones.
--
-- The leaves stay in the game (wild Oddish and Bellsprout hold them, the
-- catching lesson, the house's lot): items to sell.
local FreeTutors = {}

FreeTutors.LEAVES = { SILVER_LEAF = true, GOLD_LEAF = true }
FreeTutors.CHECK_OP = "cart_free_tutor_check"
FreeTutors.TAKE_OP = "cart_free_tutor_take"

-- \n the second line, \12 a new paragraph (the ROM's `para`).  The lines
-- are the cart's own words (the ROM's text is never copied here).
FreeTutors.TEXTS = {
  -- Safari Zone North, Double-Edge.
  ["06:7869"] = "Your Pokémon can\nlearn Double-Edge\12from me, free!{DONE}",
  -- Route 35's National Park gate, Charm (the question).
  ["14:7667"] = "Charm, for free!\nShall your Pokémon\12learn it? Please?{DONE}",
  -- Route 31, Sleep Talk.
  ["17:6f3d"] = "Your Pokémon can\nlearn to talk in\12its sleep. Free!{DONE}",
  -- Route 40, Knock Off (the question).
  ["19:4f1a"] = "Knock Off, free.\nWant your Pokémon\12to learn it?{DONE}",
  -- Goldenrod Game Corner, Pay Day.
  ["1b:5244"] = "Pay Day for your\nPokémon, free!{DONE}",
  -- Celadon City, Swagger.
  ["1f:6e14"] = "Your Pokémon can\nlearn to Swagger\12just like me!{DONE}",
  -- Route 4, Iron Head and Aqua Tail.
  ["21:7e62"] = "Iron Head! Your\nPokémon can learn\12it from me, free.{DONE}",
  ["21:7e8c"] = "Aqua Tail! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Mr. Psychic's house, Zen Headbutt.
  ["22:77ca"] = "Zen Headbutt! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Cherrygrove Bay, Earth Power.
  ["25:7903"] = "Earth Power! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Viridian City, Dream Eater.
  ["27:6f66"] = "Your Pokémon can\nlearn to eat\12dreams, for free.{DONE}",
  -- Route 46, Rollout.
  ["28:6128"] = "Rollout! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Cianwood's Move Maniac: his introduction and his goodbye on NO.
  ["29:7083"] = "They call me the\nMove Maniac.\12Your Pokémon can\nrecall a move it\12forgot, for free!{DONE}",
  ["29:7146"] = "Come back when a\nPokémon wants an\12old move back!{DONE}",
  -- Ilex Forest, Headbutt.
  ["2a:50ea"] = "Headbutt! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Routes 16/17's gate, Trick Room (the question).
  ["2a:6123"] = "Want your Pokémon\nto learn it free?{DONE}",
  -- Goldenrod Harbor, Hyper Voice.
  ["2c:6305"] = "Hyper Voice! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Goldenrod Museum 2F, Baton Pass.
  ["2c:6c5b"] = "Baton Pass! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Battle Tower, Trick.
  ["30:447b"] = "Trick! Your\nPokémon can learn\12it from me, free…{DONE}",
  -- Mahogany's shop, Agility (the question).
  ["34:789e"] = "Want your Pokémon\nto learn it free?{DONE}",
  -- Celadon Dept. Store 3F, Counter.
  ["35:5b65"] = "Counter! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Yellow Forest, Seed Bomb.
  ["36:5257"] = "Seed Bomb! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Warm Beach's shack, Body Slam and Endure (the questions).
  ["3b:5368"] = "Body Slam, free,\nfor a Pokémon of\12yours. How's that?{DONE}",
  ["3b:5410"] = "Endure, free, for\na Pokémon of\12yours. How's that?{DONE}",
  -- Snowtop Mountain, Icy Wind.
  ["3e:632a"] = "Icy Wind! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Pewter Museum 2F, Seismic Toss.
  ["3f:7dbe"] = "Seismic Toss! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- The Power Plant's manager, Zap Cannon.
  ["40:572b"] = "Manager: My Zap\nCannon! Your\12Pokémon can learn\nit, free.\12It misses a lot,\nbut when it hits,\12it really hits!{DONE}",
  -- Mt. Mortar B1F, Defense Curl.
  ["4a:62df"] = "Defense Curl! Your\nPokémon can learn\12it from me, free.{DONE}",
  -- Scary Cave, Sucker Punch (the question).
  ["4e:4e3e"] = "Sucker Punch, for\nfree. Want to\12learn it?{DONE}",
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
