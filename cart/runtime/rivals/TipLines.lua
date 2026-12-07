-- Lyra's, Cap's and Laser's tips on the phone (docs/dev/rival-tips-plan.md,
-- "The lines"; approved by gpicart with the plan, 2026-12-01).  Not
-- Polished's: gpicart's characters.
--
-- Written as the plan writes them: " / " starts a new box.  TipLines.format
-- wraps each box into lines of 18 glyphs at most ({PLAYER} counted as
-- seven): the first break a new line (\n), the next ones a scroll (\v),
-- boxes joined by \f, as rivals/Calls.lua writes its lines by hand.
local TipLines = {}

TipLines.WIDTH = 18
TipLines.PLAYER_WIDTH = 7

-- The greetings: one opens each tip, a box of its own.  `in`: they call;
-- `out`: the player calls them.  Three each, in turn (decision 7).
TipLines.GREETINGS = {
  lyra = {
    ["in"] = { "Hi, {PLAYER}! It's Lyra!", "{PLAYER}? Lyra here!", "Hey, {PLAYER}! Got a second?" },
    out = { "Oh, {PLAYER}! Good timing!", "Lyra here! I was about to call you!", "Hi! I've got news for you!" },
  },
  cap = {
    ["in"] = { "Cap here! Got a minute, {PLAYER}?", "Hey! Cap here.", "{PLAYER}? Cap. I found something." },
    out = { "Cap here! Perfect timing.", "Oh, it's you! I have a tip ready.", "Cap! Listen, this one's good." },
  },
  laser = {
    ["in"] = { "It's Laser. Don't get used to this.", "Laser. Listen up, I'll say it once.",
      "It's me. Laser. Quick one." },
    out = { "What? ...Fine. One thing.", "You again. OK, since you called.", "Laser. Make it fast. Oh, right." },
  },
}

-- The tips, by key (cart/runtime/Tips.lua's LIST says whose and when).
TipLines.TIPS = {
  -- Lyra
  gift = "The PC in your room has a gift for you every day. / Look for MYSTERY GIFT on it!",
  dexnav = "Did you see the DexNav? It's under the Pokédex in your menu. / It shows who lives on each route!",
  sumdex = "In a Pokémon's summary, press START! / It opens its Pokédex page, with its moves!",
  today = "On your Pokégear's map, press SELECT! / It lists today's events, north to south!",
  radio = "Try 11.5 and 14.5 on your radio! / Nonstop music, calm or for battles. / And 17.5 has the day's news!",
  mallet = "The Headbutt man in Ilex Forest has a present now. / A Tree Mallet! It shakes trees, no Pokémon needed!",
  eggtutor = "The Day-Care couple's daughter teaches egg moves! / She's in their house on Route 34.",
  apricorn = "Kurt is home in Azalea again! / Bring him Apricorns and he makes special balls. / " ..
    "Your Apricorn Box shows what you have, too!",
  catchrate = "Kurt says every ball has its odds! / Turn on CATCH RATE in Options. Your bag shows them in battle!",
  garden = "Your yard has a field, right? / Plant Berries or Apricorns there. They're ready the next day!",
  lot = "Your boxed Pokémon play in your yard! / Talk to them. They like it, and some find things!",
  pen = "Wild Pokémon visit the pen in your yard! Morning, day and night. / " ..
    "Some are rare. And honey on the tree brings more, all day!",
  daycare = "My mom's friend in Goldenrod sells a Day Care for your basement! / Two more Pokémon growing at home!",
  chain = "Elm's Nav Booster makes chains! / Battle the same Pokémon again and again. The next ones get better!",
  photo = "You're in the Hall of Fame! Hang your Champion Photo at home!",
  -- Cap
  effect = "My secret? I know what hits hard. / Turn on EFFECTIVENESS in Options. Every move gets a mark!",
  sort = "Messy bag? Press START in it. / Sort by name or quantity, or see it as a grid!",
  select = "Battle trick: on the menu, SELECT uses your last item again. / A ball, a potion. No digging!",
  tea = "The Flower Shop lady in Goldenrod brews mint tea. / " ..
    "It changes a Pokémon's nature. Half my strategy is right there!",
  stones = "The stone clerk on Dept. Store 4F in Goldenrod sells every stone. / Evolve right when it suits you!",
  dummy = "I test my moves on a dummy. / Get one for your basement from the agent in Goldenrod! / " ..
    "It shows the damage of every hit!",
  tms = "Missing a TM? Your basement can sell them all! / Ask the agent for the TM counter.",
  tutor = "The house agent sells a Tutor Master. Free tutor moves and egg moves, any time!",
  shop = "Shopping takes too long. Get the catalogue clerk for your basement! / " ..
    "He sells what the marts sell, at home!",
  trainer = "Champion now, huh? The agent has a trainer for your basement. / Hyper Training, EVs, mint tea. " ..
    "All at home!",
  -- Laser
  rematch = "Beat a trainer? Fight them again. / Turn on REMATCH in Options. More battles. Good.",
  hard = "Too easy for you? It is for me. / Set DIFFICULTY to Hard. Then we'll talk.",
  trial = "A sailor at Vermilion's ferry gate sails to Trial Isle. / Ten floors of fights. My kind of place.",
  arcade = "Trial Isle has a second building. / The Battle Arcade: a roulette before each fight. Chaos. / I love it.",
  orange = "The Orange Islands have four gyms. / Hidden. Rudy's is behind Shamouti's Merchant door. / " ..
    "Find the rest yourself.",
}

-- Laser's three of Lyra's calls (Announce.lua's CALLER): the wanderer,
-- the heists and Red's.
TipLines.LASER_CALLS = {
  wanderer = "Laser. There's a trainer wandering Johto. / Strong, too. A new route every day. " ..
    "Your AGENDA says where. Go.",
  radio = "You kicked Team Rocket out? Hmph. / Some squads still rob places. The AGENDA says where. / " ..
    "Go crush them. And there's a seller down in the Underground.",
  red = "You beat Red? I'm next. Watch. / Meanwhile, the Gym Leaders want rematches. And someone wants your " ..
    "title. / Check your AGENDA.",
}

-- A word's width in glyphs: UTF-8 characters, {PLAYER} as seven.
function TipLines.width(word)
  local n = 0
  local rest = tostring(word or ""):gsub("{PLAYER}", function()
    n = n + TipLines.PLAYER_WIDTH
    return ""
  end)
  for _ in rest:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
  return n
end

-- One box's words into lines of TipLines.WIDTH at most.
function TipLines.wrap(box)
  local lines, line, width = {}, nil, 0
  for word in tostring(box or ""):gmatch("%S+") do
    local w = TipLines.width(word)
    if line and width + 1 + w <= TipLines.WIDTH then
      line, width = line .. " " .. word, width + 1 + w
    else
      if line then lines[#lines + 1] = line end
      line, width = word, w
    end
  end
  if line then lines[#lines + 1] = line end
  return lines
end

-- " / "-separated boxes into the text engine's form.
function TipLines.format(text)
  local boxes = {}
  for box in (tostring(text or "") .. " / "):gmatch("(.-)%s+/%s+") do
    local lines = TipLines.wrap(box)
    if #lines > 0 then
      local out = lines[1]
      for i = 2, #lines do out = out .. (i == 2 and "\n" or "\v") .. lines[i] end
      boxes[#boxes + 1] = out
    end
  end
  return table.concat(boxes, "\f")
end

-- Every text (greetings, tips and the extra tables a later PR adds), for the
-- unit test's width check: { label, text }.
function TipLines.all()
  local out = {}
  for _, who in ipairs({ "lyra", "cap", "laser" }) do
    for _, way in ipairs({ "in", "out" }) do
      for i, g in ipairs(TipLines.GREETINGS[who][way]) do
        out[#out + 1] = { ("%s %s %d"):format(who, way, i), g }
      end
    end
  end
  local keys = {}
  for k in pairs(TipLines.TIPS) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do out[#out + 1] = { k, TipLines.TIPS[k] } end
  for _, k in ipairs({ "wanderer", "radio", "red" }) do
    out[#out + 1] = { "laser call " .. k, TipLines.LASER_CALLS[k] }
  end
  return out
end

return TipLines
