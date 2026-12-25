-- The Orange Islands' talks: Polished's "TODO"
-- lines replaced and fourteen islanders in the empty interiors, after
-- gpicart's design (his Orange Islands plan in his earlier port, "the islanders'
-- talks"; docs/dev/phase15-plan.md, point 6). OrangeTalk.lua reads
-- it.
--
-- The lines are in English at 18 glyphs a line (\n a new line, \f a new
-- box, \v a scroll), as every other line of the cart's extras.
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local I = {}

-- The ROM's TODO lines, by the map and object (or trainer) that shows them
-- and the place of the text (RomPlaces.lua); the test checks each key still reads
-- "TODO" in the cache and still belongs to that object.
I.todo = {
  { map = "BEAUTIFUL_BEACH_VILLA", object = 1, field = "command",
    who = "Darach by day",
    key = PLACE["DarachMornDayText"],
    text = "I am Darach, Lady\nCaitlin's butler.\fShe is here to\nrest by the sea.\vDo keep your voice\vdown, please." },
  { map = "BEAUTIFUL_BEACH_VILLA", object = 2, field = "command",
    who = "Darach at night",
    key = PLACE["DarachNiteText"],
    text = "Lady Caitlin has\nretired for the\vnight.\fI keep watch. The\nsea is loud after\vdark, but she\vsleeps well here." },
  { map = "BEAUTIFUL_BEACH_VILLA", object = 3, field = "command",
    who = "Caitlin",
    key = PLACE["CaitlinMornDayText"],
    text = "Oh. A visitor.\fThe waves here are\nso calm. I could\vnap all day.\fPerhaps one day\nwe shall battle.\vNot today, though." },
  { map = "BEAUTIFUL_BEACH_VILLA", object = 4, field = "script",
    who = "the night plant",
    key = PLACE["CaitlinNiteScript#1"],
    text = "A potted plant.\nIt smells sweet\vat night." },
  { map = "BEAUTIFUL_BEACH_VILLA", object = 5, field = "command",
    who = "the diary",
    key = PLACE["DarachsBookText"],
    text = "It's a diary.\fDay 12. Darach\nmade tea again.\vThe sea is calm.\vI should stay\vanother week." },
  { map = "WARM_BEACH_HOUSE", object = 1, field = "command",
    who = "the grandfather",
    key = PLACE["WarmBeachHouseGrampsText"],
    text = "That book holds\nShamouti's old\vprophecy.\fFire, ice and\nlightning: three\vislands, three\vtitans.\fAnd the sea's\nguardian keeps\vthem in harmony." },
  { map = "WARM_BEACH_HOUSE", object = 2, field = "command",
    who = "the grandmother",
    key = PLACE["WarmBeachHouseGrannyText"],
    text = "Gramps tells that\nstory every night.\fI've heard it a\nthousand times!\vBut I still like\vhow it ends." },
  { map = "IVYS_HOUSE", object = 1, field = "command",
    who = "Faith",
    key = PLACE["IvysHouseFaithText"],
    text = "Faith: Prof. Ivy\nis out on the\vbeach again.\fShe says the sea\nteaches more than\vany book." },
  { map = "IVYS_HOUSE", object = 2, field = "command",
    who = "Charity",
    key = PLACE["IvysHouseCharityText"],
    text = "Charity: Have you\nmet Luana yet?\fHer gym is on\nthis island. She's\vtough but kind." },
  { map = "SHAMOUTI_COAST", object = 5, field = "seenText",
    who = "Cy, seeing you",
    key = PLACE["GenericTrainerSightseersCyandvi1.SeenText"],
    text = "Cy: We came all\nthis way to see\vthe islands!" },
  { map = "SHAMOUTI_COAST", object = 5, field = "winText",
    who = "Cy, beaten",
    key = PLACE["GenericTrainerSightseersCyandvi1.BeatenText"],
    text = "Cy: Some\nvacation!" },
  { map = "SHAMOUTI_COAST", object = 5, field = "afterText",
    who = "Cy, after",
    key = PLACE["GenericTrainerSightseersCyandvi1#1"],
    text = "Cy: Vi wants to\nsee the shrine on\vFire Island next." },
  { map = "SHAMOUTI_COAST", object = 6, field = "seenText",
    who = "Vi, seeing you",
    key = PLACE["GenericTrainerSightseersCyandvi2.SeenText"],
    text = "Vi: A battle on\nthe beach? How\vfun!" },
  { map = "SHAMOUTI_COAST", object = 6, field = "winText",
    who = "Vi, beaten",
    key = PLACE["GenericTrainerSightseersCyandvi2.BeatenText"],
    text = "Vi: Well, that\nwas a surprise." },
  { map = "SHAMOUTI_COAST", object = 6, field = "afterText",
    who = "Vi, after",
    key = PLACE["GenericTrainerSightseersCyandvi2#1"],
    text = "Vi: Cy forgot the\nsunscreen again." },
}

-- The fourteen new islanders: floor cells of the ROM's collision, off the
-- doors and the cells in front of them. `guide` is the Tourist Center's,
-- whose lines name the gyms still missing an Orange badge (`I.guide`).
I.people = {
  { key = "guide", map = "SHAMOUTI_TOURIST_CENTER", at = { 4, 1 }, facing = "down", sprite = "SPRITE_RECEPTIONIST",
    guide = true },
  { key = "tourist", map = "SHAMOUTI_TOURIST_CENTER", at = { 6, 4 }, facing = "left", sprite = "SPRITE_SIGHTSEER_M",
    text = "I came for the\nbeaches. Then I\vheard about the\vgyms!" },
  { key = "oranges", map = "SHAMOUTI_HOUSE", at = { 1, 3 }, facing = "right", sprite = "SPRITE_GRANNY",
    text = "These oranges come\nfrom Valencia.\fThe whole chain is\nnamed after them!" },
  { key = "legend", map = "SHAMOUTI_HOUSE", at = { 5, 5 }, facing = "left", sprite = "SPRITE_YOUNGSTER",
    text = "When the three\nbirds fight, the\vsea's guardian\vrises to calm\vthem. Grandpa says\vit's true!" },
  { key = "fisher", map = "ROCKY_BEACH_HOUSE", at = { 6, 3 }, facing = "left", sprite = "SPRITE_FISHER",
    text = "The fish bite best\nat dawn here." },
  { key = "luana", map = "ROCKY_BEACH_HOUSE", at = { 1, 5 }, facing = "right", sprite = "SPRITE_POKEFAN_F",
    text = "Luana runs the gym\non Valencia.\fHer team wears you\ndown bit by bit.\vBring Full Heals!" },
  { key = "view", map = "SHAMOUTI_HOTEL_2F", at = { 13, 2 }, facing = "left", sprite = "SPRITE_GENTLEMAN",
    text = "The view from my\nroom is the best\von the island." },
  { key = "sun", map = "SHAMOUTI_HOTEL_2F", at = { 8, 3 }, facing = "up", sprite = "SPRITE_BEAUTY",
    text = "I'm here for the\nsun. Battles can\vwait!" },
  { key = "meal", map = "SHAMOUTI_HOTEL_3F", at = { 6, 2 }, facing = "down", sprite = "SPRITE_ROCKER",
    text = "The restaurant\ndownstairs has a\vbattle challenge.\fWin, and the meal\nis worth it!" },
  { key = "roof", map = "SHAMOUTI_HOTEL_3F", at = { 16, 2 }, facing = "left", sprite = "SPRITE_LASS",
    text = "The Fire Island\ngym is on a roof.\vWho builds a gym\von a roof?" },
  { key = "sleep", map = "SHAMOUTI_HOTEL_ROOM_2A", at = { 1, 2 }, facing = "right", sprite = "SPRITE_POKEFAN_M",
    text = "Room service? No?\nThen please let me\vsleep." },
  { key = "papers", map = "SHAMOUTI_HOTEL_ROOM_2B", at = { 5, 3 }, facing = "left", sprite = "SPRITE_TEACHER",
    text = "I'm grading papers\non vacation. Don't\vtell my students." },
  { key = "cissy", map = "SHAMOUTI_HOTEL_ROOM_3B", at = { 1, 2 }, facing = "right", sprite = "SPRITE_COOL_DUDE",
    text = "Cissy beat me\nbefore I even got\vto her!\fWait, no. It was\nher trainers." },
  { key = "years", map = "SHAMOUTI_HOTEL_ROOM_3C", at = { 5, 3 }, facing = "left", sprite = "SPRITE_AROMA_LADY",
    text = "I've come to this\nhotel every year\vfor forty years." },
}

-- The Tourist Center's guide: `start` with no Orange badge, `more` with
-- some, then one line for each gym still without its badge, in the map's
-- order (the gyms take any order; Cissy waits for the other three); `done`
-- with all four.
I.guide = {
  start = "Welcome to the\nOrange Islands!\fFour gyms, in any\norder you like.\vHere they are:",
  more = "More badges to\nget? Here's where\vthe gyms are:",
  rudy = "Rudy's gym is here\nin Shamouti, in\vthe old shop.",
  luana = "Luana is on\nValencia Island.\fSee Prof. Ivy at\nthe Center first.\vThen the ferry at\vBeautiful Beach\vsails there!",
  danny = "Danny waits on top\nof Fire Island's\vshrine.\fTake the tunnel to\nWarm Beach, go\vsouth to the coast\vand Surf to it.\fIts cave leads up\nto the roof. Mind\vthe hole by the\vway out!",
  cissy = "Cissy is on\nLightning Island's\vshrine roof.\fSurf east from\nShamouti Coast,\vpast Ice Island.\fShe only fights\nwho has the other\vthree badges.",
  done = "All four Orange\nBadges! Drake, the\vchampion, waits on\vIce Island's roof.",
}

return I
