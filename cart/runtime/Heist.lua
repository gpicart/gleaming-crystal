-- The Rocket heist.
--
-- Not Polished's: the cart's.  Once the Radio Tower is free, Team Rocket
-- holds one place for three days, then another:
--
--   * the period is the day number (wCurDay's counter) divided by three;
--     the place comes from the period and the trainer ID, never the same
--     place twice in a row: the places are shuffled once per block of as
--     many periods as there are places (a hash order), and when a block
--     starts with the place the one before ended on, its first two swap;
--   * the places: Johto's from the start, Kanto's once the player has
--     entered the Hall of Fame; a place whose story is not done yet (its
--     event) is not drawn;
--   * the squad: three grunts (a Rocket or a Rocket girl by the hash) and
--     one executive, Proton, Petrel, Ariana or Archer in turn, with the
--     ROM's classes, pictures, sprites and songs.  Each place's `posts`
--     (docs/dev/heist-chain-plan.md) stand them where they close the way,
--     one after another, each a trainer that sees the player.  The
--     executive only fights once the three grunts are beaten;
--   * Team Rocket's song plays on every map of the place while the squad
--     is there;
--   * the teams (challenge/Generated) from a Rocket pool: the wild species
--     the player can meet that are Poison, Dark, Ghost or Normal, plus the
--     lines the ROM's Rockets use.  A grunt has 2 Pokemon (3 from twelve
--     badges) at the party's highest level minus 2; the executive 4 (5
--     from twelve, 6 from sixteen) at the party's highest level.  Hard's
--     moves, items and spreads on every difficulty, as the wanderer's;
--   * at the end of its three days a squad does not leave while the player
--     is in its place: it goes when the player goes out (one more period at
--     most), and the next heist starts then;
--   * a grunt beaten says a parting line back on the map and warps out
--     (DailyObjects.teleportOut, as the wanderer leaves), gone for the
--     period; a loss is a normal loss and
--     the player can come back while the three days last.  Beating the
--     executive pays the class's money, one item by the period's hash and
--     5 BP, and the squad is gone until the next period;
--   * save.gleamingHeist = { period, beaten = { [slot] = true }, done }.
--
-- It follows EXTRAS: with EXTRAS Off there is no heist.
--
-- Mechanisms: DailyObjects (the World:setMap wrap; a provider that answers
-- a list), one-command scripts (ScriptLink's OWN table), the VM's own
-- `startbattle` with a trainer record of the cart's, and the
-- `trainer.party` hook, as Wanderer.lua.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Heist"):gsub("Heist$", "")

local Generated = require(ROOT .. "challenge.Generated")
local DailyObjects = require(ROOT .. "DailyObjects")

local Heist = {}

Heist.KEY = "gleamingHeist"
Heist.OP = "cart_heist"
Heist.SCRIPT = "cart:heist:"
Heist.TAG = "heist"
Heist.MEMBER = "GLEAMING_HEIST_"
Heist.SALT = 71
Heist.DAYS = 3
Heist.BP = 5
Heist.SQUAD = 4 -- three grunts, then the executive
Heist.EVENT_CLEARED_RADIO_TOWER = 39

-- { map, name (the AGENDA's and the news'), posts (the executive's last),
-- event (the story's, or nil), kanto, maps, entrances, people, thanks }.
-- heist.lua checks every post: reached, on no object, seeing along free
-- floor, and closing the next post (or its `guards` cell) from the
-- place's `entrances` (else from the map's warps).
Heist.PLACES = {
  { map = "SLOWPOKE_WELL_B1F", name = "Slowpoke Well", event = 49,
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "SLOWPOKE", form = "GALARIAN_FORM" },
    greetings = { "Slowpoke tails\nsell for a lot.\vGet lost!", "This well is\nRocket turf now!", "No Kurt to save\nthem this time!" },
    execGreeting = "Back for the\nSlowpoke again?\vNot this time!",
    -- From the well's ladder: the narrow way north, the corridor's turn,
    -- the passage west, the executive in the old Slowpoke room.
    entrances = { SLOWPOKE_WELL_B1F = { { 17, 15 } } },
    posts = {
      { map = "SLOWPOKE_WELL_B1F", x = 15, y = 10, facing = "down", sight = 2 },
      { map = "SLOWPOKE_WELL_B1F", x = 14, y = 6, facing = "down", sight = 2 },
      { map = "SLOWPOKE_WELL_B1F", x = 9, y = 6, facing = "right", sight = 2 },
      { map = "SLOWPOKE_WELL_B1F", x = 5, y = 4, facing = "down", sight = 1 },
    } },
  { map = "GOLDENROD_UNDERGROUND_SWITCH_ROOM", name = "Underground",
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "SNEASEL", form = "HISUIAN_FORM" },
    greetings = { "This tunnel's a\ntoll road now.\vPay up, kid!", "Nobody shops down\nhere without our\vsay-so!", "Lost, kid? The\nwarehouse is ours!" },
    execGreeting = "Our old warehouse\nis open again.\vKeep out, kid!",
    -- From the Goldenrod Underground's stairs: a grunt across the hall, one
    -- where it turns to the emergency shutter (so no shutter goes around
    -- him), one across the corridor past the gap, the executive at its west
    -- end.  All four stand where no shutter has to be open.
    posts = {
      { map = "GOLDENROD_UNDERGROUND_SWITCH_ROOM", x = 26, y = 1, facing = "down", sight = 2 },
      { map = "GOLDENROD_UNDERGROUND_SWITCH_ROOM", x = 22, y = 1, facing = "down", sight = 2 },
      { map = "GOLDENROD_UNDERGROUND_SWITCH_ROOM", x = 15, y = 1, facing = "down", sight = 2 },
      { map = "GOLDENROD_UNDERGROUND_SWITCH_ROOM", x = 12, y = 2, facing = "right", sight = 2 },
    } },
  { map = "TEAM_ROCKET_BASE_B1F", name = "Rocket Hideout", event = 40,
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "VOLTORB", form = "HISUIAN_FORM" },
    greetings = { "The lab's back in\nbusiness. Scram!", "Those statues\nsee everything!", "Mahogany's ours\nagain, kid!" },
    execGreeting = "Our research is\nnot done yet.\vYou're in the way!",
    -- The office room south of the long hall: its one door at (19,8), the
    -- way down to the room, the room's three rows before the plants, the
    -- executive by the desk.
    posts = {
      { map = "TEAM_ROCKET_BASE_B1F", x = 19, y = 8, facing = "up", sight = 2 },
      { map = "TEAM_ROCKET_BASE_B1F", x = 7, y = 10, facing = "right", sight = 1 },
      { map = "TEAM_ROCKET_BASE_B1F", x = 12, y = 11, facing = "down", sight = 2 },
      { map = "TEAM_ROCKET_BASE_B1F", x = 16, y = 13, facing = "up", sight = 2 },
    } },
  { map = "RADIO_TOWER_1F", name = "Radio Tower",
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "MR__MIME", form = "GALARIAN_FORM" },
    greetings = { "This is Team\nRocket radio now!", "Nobody goes up.\nBoss's orders!", "Stay tuned, kid.\nWe're on the air!" },
    execGreeting = "So you're the kid\nwho ruined our\vRadio Tower plan.\nNot this time!",
    maps = { "RADIO_TOWER_1F", "RADIO_TOWER_2F", "RADIO_TOWER_3F", "RADIO_TOWER_4F", "RADIO_TOWER_5F" },
    -- docs/dev/heist-chain-plan.md, the approved picture: one grunt at the
    -- foot of each staircase up (3F's in the Card Key shutter's gap), the
    -- executive at the end of the studio's corridor on 5F.  `guards`: the
    -- cell the post closes (the stairs up), checked by heist.lua.
    posts = {
      { map = "RADIO_TOWER_1F", x = 15, y = 1, facing = "down", sight = 4, guards = { 15, 0 } },
      { map = "RADIO_TOWER_2F", x = 0, y = 1, facing = "down", sight = 2, guards = { 0, 0 } },
      { map = "RADIO_TOWER_3F", x = 14, y = 3, facing = "down", sight = 2, guards = { 17, 0 } },
      { map = "RADIO_TOWER_5F", x = 16, y = 6, facing = "up", sight = 3 },
    },
    -- The tower's people (their objects' cells): one frightened line each
    -- while the squad is there, in place of their own script, so the
    -- Lucky Number, the Radio Card quiz, Buena's show and her prize
    -- counter are closed.  Jigglypuff and Meowth keep their cries.
    people = {
      { map = "RADIO_TOWER_1F", x = 5, y = 6, text = "Team Rocket again!\nThey went\vupstairs. Please\nbe careful!" },
      { map = "RADIO_TOWER_1F", x = 8, y = 6, text = "No Lucky Number\ntoday. Not with\vthose thugs in\nhere!" },
      { map = "RADIO_TOWER_1F", x = 12, y = 6, text = "The quiz is off. I\ncan't think with\vTeam Rocket\naround!" },
      { map = "RADIO_TOWER_1F", x = 17, y = 5, text = "I only came for an\nautograph... I\vwant to go home!" },
      { map = "RADIO_TOWER_1F", x = 17, y = 3, text = "That Rocket by the\nstairs won't let\vanyone up." },
      { map = "RADIO_TOWER_2F", x = 14, y = 5, text = "They cut my show\nmid-password! No\vpoints until\nthey're gone." },
      { map = "RADIO_TOWER_2F", x = 12, y = 7, text = "The prize counter\nis closed. Sorry!" },
      { map = "RADIO_TOWER_2F", x = 6, y = 6, text = "Not again... I\njust got my desk\vback." },
      { map = "RADIO_TOWER_2F", x = 17, y = 2, text = "Shh! Don't let\nthem hear us." },
      { map = "RADIO_TOWER_2F", x = 1, y = 1, text = "I held these\nstairs once. This\vone's too tough\nfor me." },
      { map = "RADIO_TOWER_2F", x = 3, y = 6, text = "No signal, no\nmusic. What a\vdrag." },
      { map = "RADIO_TOWER_3F", x = 7, y = 4, text = "They walked\nstraight to the\vshutter, like they\nknew the way." },
      { map = "RADIO_TOWER_3F", x = 3, y = 4, text = "Yo, champ in the\nmaking! Those\vRockets need a\nlesson!" },
      { map = "RADIO_TOWER_3F", x = 11, y = 3, text = "I'd fight them\nmyself, but my\vPokémon are at the\nCenter..." },
      { map = "RADIO_TOWER_4F", x = 6, y = 4, text = "I'm staying under\nthis desk until\vit's over." },
      { map = "RADIO_TOWER_4F", x = 14, y = 6, text = "They're in the\nstudio upstairs!\vOak's show is off\nthe air!" },
      { map = "RADIO_TOWER_5F", x = 3, y = 6, text = "My tower, again!\nPlease, drive them\vout of the studio!" },
      { map = "RADIO_TOWER_5F", x = 13, y = 5, text = "They're making me\nplay THEIR music.\vHelp!" },
    },
    -- Once the executive falls, for the rest of the period.
    thanks = {
      { map = "RADIO_TOWER_1F", x = 5, y = 6, text = "You saved the\ntower again! Thank\vyou!" },
      { map = "RADIO_TOWER_5F", x = 3, y = 6, text = "You have my\nthanks, once more.\vThe tower is yours\nany time." },
    } },
  { map = "UNION_CAVE_1F", name = "Union Cave",
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "QWILFISH", form = "HISUIAN_FORM" },
    greetings = { "Lapras fetch a\nfine price. Move!", "Nobody crosses\nthis cave today!", "The water down\nhere is ours!" },
    execGreeting = "Poaching pays\nbetter than radio.\vNow get lost!",
    -- Across the passage: two grunts in the narrows by Route 32's door
    -- (from Route 33 the way north passes them too), the third at the
    -- mouth of the side pocket with the ladder down, the executive in it.
    entrances = { UNION_CAVE_1F = { { 17, 15 } } },
    posts = {
      { map = "UNION_CAVE_1F", x = 13, y = 14, facing = "right", sight = 2 },
      { map = "UNION_CAVE_1F", x = 9, y = 15, facing = "right", sight = 1 },
      { map = "UNION_CAVE_1F", x = 5, y = 7, facing = "down", sight = 2 },
      { map = "UNION_CAVE_1F", x = 5, y = 5, facing = "down", sight = 1 },
    } },
  { map = "POWER_PLANT", name = "Power Plant", event = 318, kanto = true,
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "GEODUDE", form = "ALOLAN_FORM" },
    greetings = { "No power for you\ntoday, kid!", "Touch those wires\nand you'll fry!", "We run the grid\nnow. Beat it!" },
    execGreeting = "Without power,\nKanto is ours!\vYou can't stop it!",
    -- From the door: a grunt over the way in, one in the only gap to the
    -- generators, one past it, the executive by the manager.
    posts = {
      { map = "POWER_PLANT", x = 1, y = 16, facing = "right", sight = 3 },
      { map = "POWER_PLANT", x = 10, y = 4, facing = "left", sight = 3 },
      { map = "POWER_PLANT", x = 11, y = 5, facing = "up", sight = 1 },
      { map = "POWER_PLANT", x = 14, y = 9, facing = "left", sight = 2 },
    },
    people = {
      { map = "POWER_PLANT", x = 4, y = 14, text = "Team Rocket broke\nin again! Be\vcareful in there!" },
      { map = "POWER_PLANT", x = 2, y = 9, text = "They're after the\ngenerators!" },
      { map = "POWER_PLANT", x = 6, y = 11, text = "I'm hiding until\nthey're gone." },
      { map = "POWER_PLANT", x = 9, y = 3, text = "I radioed for\nhelp, but nobody\vanswered..." },
      { map = "POWER_PLANT", x = 7, y = 2, text = "Don't touch\nanything! They\vrigged the wires!" },
      { map = "POWER_PLANT", x = 14, y = 10, text = "My plant! Get\nthose crooks away\vfrom my machines!" },
      { map = "POWER_PLANT", x = 5, y = 5, text = "The lights keep\nflickering. It's\vthem, I know it!" },
    },
    thanks = {
      { map = "POWER_PLANT", x = 14, y = 10, text = "You chased them\nout! The plant\vowes you one!" },
    } },
  { map = "CELADON_GAME_CORNER", name = "Game Corner", kanto = true,
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "MEOWTH", form = "ALOLAN_FORM" },
    greetings = { "The house always\nwins. We're the\vhouse now!", "The coins are\nours. Scram!", "Feeling lucky,\nkid? You're not!" },
    execGreeting = "The Game Corner\nwas ours first.\vWe want it back!",
    -- The way up to the old hideout's stairs: the row by the counter (across it,
    -- past the gym guy), the top aisle twice, the executive under the stairs.  From the street's
    -- door (the hideout behind the stairs is entered from here).
    entrances = { CELADON_GAME_CORNER = { { 14, 13 }, { 15, 13 } } },
    posts = {
      { map = "CELADON_GAME_CORNER", x = 8, y = 2, facing = "right", sight = 3 },
      { map = "CELADON_GAME_CORNER", x = 12, y = 1, facing = "left", sight = 2 },
      { map = "CELADON_GAME_CORNER", x = 15, y = 1, facing = "left", sight = 2 },
      { map = "CELADON_GAME_CORNER", x = 17, y = 1, facing = "left", sight = 1 },
    },
    people = {
      { map = "CELADON_GAME_CORNER", x = 5, y = 2, text = "No coins today.\nThe Rockets took\vthe cash box!" },
      { map = "CELADON_GAME_CORNER", x = 3, y = 2, text = "Welcome to... oh,\nno. Not them\vagain!" },
      { map = "CELADON_GAME_CORNER", x = 14, y = 10, text = "They threw me off\nmy lucky machine!" },
      { map = "CELADON_GAME_CORNER", x = 17, y = 7, text = "I'm not moving\nuntil they leave." },
      { map = "CELADON_GAME_CORNER", x = 11, y = 7, text = "The machines stop\nwhenever they\vwalk by. Rigged!" },
      { map = "CELADON_GAME_CORNER", x = 8, y = 10, text = "I hid my coins in\nmy socks. Shh!" },
      { map = "CELADON_GAME_CORNER", x = 11, y = 3, text = "They went up to\ntheir old hideout!" },
      { map = "CELADON_GAME_CORNER", x = 2, y = 8, text = "In my day, the\nRockets ran this\vplace. Again?!" },
    },
    thanks = {
      { map = "CELADON_GAME_CORNER", x = 5, y = 2, text = "Thanks! The coin\ncounter is open\vagain!" },
    } },
  { map = "MOUNT_MOON_1F", name = "Mt. Moon", kanto = true,
    -- The Pokemon they stole here (given back when the executive falls)
    -- and the squad's lines in this place.
    rescue = { species = "VULPIX", form = "ALOLAN_FORM" },
    greetings = { "The Moon Stones\nare ours, kid!", "Clefairy are\nworth a fortune!", "This mountain is\nclosed. Turn back!" },
    execGreeting = "Mt. Moon's riches\nbelong to Team\vRocket!",
    -- From Route 3: one grunt in the way in, one in the corridor to every
    -- ladder, one before the ladder down to Route 4's side (it `guards`
    -- it), the executive by the other ladder east, off the way through.
    entrances = { MOUNT_MOON_1F = { { 11, 23 } } },
    posts = {
      { map = "MOUNT_MOON_1F", x = 11, y = 17, facing = "up", sight = 2 },
      { map = "MOUNT_MOON_1F", x = 16, y = 11, facing = "left", sight = 2 },
      { map = "MOUNT_MOON_1F", x = 4, y = 9, facing = "right", sight = 2, guards = { 4, 4 } },
      { map = "MOUNT_MOON_1F", x = 20, y = 12, facing = "up", sight = 2 },
    } },
}

-- A place's posts, one per squad slot: { map, x, y, facing, sight, guards }.
function Heist.posts(place)
  return place.posts
end

-- The maps the place spans (the music plays on each).
function Heist.maps(place) return place.maps or { place.map } end

function Heist.onPlace(place, mapId)
  for _, id in ipairs(Heist.maps(place)) do if id == mapId then return true end end
  return false
end

-- The cells a post sees: `sight` cells in a line from it, the way it faces.
Heist.FACING = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
function Heist.sightCells(post)
  local d, out = Heist.FACING[post.facing or "down"], {}
  for k = 1, post.sight or 0 do out[k] = { post.x + d[1] * k, post.y + d[2] * k } end
  return out
end

-- Team Rocket's song on every map of the place while the squad is there
-- (the story's takeover's, World.mapMusicLabel's).
Heist.SONG = "Music_RocketTheme"

Heist.EXECUTIVES = {
  { class = "PROTON", sprite = "SPRITE_PROTON", name = "Proton" },
  { class = "PETREL", sprite = "SPRITE_PETREL", name = "Petrel" },
  { class = "ARIANA", sprite = "SPRITE_ARIANA", name = "Ariana" },
  { class = "ARCHER", sprite = "SPRITE_ARCHER", name = "Archer" },
}
Heist.GRUNTS = {
  { class = "GRUNTM", sprite = "SPRITE_ROCKET", name = "Grunt" },
  { class = "GRUNTF", sprite = "SPRITE_ROCKET_GIRL", name = "Grunt" },
}
-- The executive's item: one of these by the period's hash, or one period
-- in ten the Master Ball.
Heist.PRIZES = {
  { "BIG_NUGGET", 1 }, { "PP_MAX", 1 }, { "BOTTLE_CAP", 1 }, { "ABILITY_CAP", 1 }, { "RARE_CANDY", 3 },
  { "ABILITYPATCH", 1 }, { "GOLD_BOTTLE_CAP", 1 },
}
Heist.MASTER = { "MASTER_BALL", 1 }
Heist.MASTER_ONE_IN = 10
-- The Rocket pool's types from the wild: none since the Rocket teams'
-- rewrite (docs/dev/rocket-teams-plan.md, PR 2; gpicart, 2026-11-25).  The
-- pool is the lines of the Rocket classes' rows only: a wild Normal type
-- (Smeargle, Fearow) read as anyone's team.
Heist.TYPES = {}
-- What a grunt never gets (the plan: Tyranitar is for the bosses; an
-- executive may have one once the party is at 55).
Heist.GRUNT_NEVER = { TYRANITAR = true }
Heist.ROCKET_CLASSES = { "GRUNTM", "GRUNTF", "PROTON", "PETREL", "ARIANA", "ARCHER" }

-- The cart's lines, 18 glyphs a line.
Heist.GRUNT_GREETINGS = {
  "Team Rocket is\nback in business!\vBeat it, kid!",
  "This place is\nours for now.\vYou want trouble?",
  "The boss said no\nwitnesses. Sorry,\vkid!",
}
Heist.EXEC_GREETING = "So you're the kid\nwho ruined our\vRadio Tower plan.\nNot this time!"
Heist.EXEC_WAIT = "Deal with my\ngrunts first."
Heist.EXEC_PRIZE = "Fine, take it and\nleave us alone!"
Heist.EXEC_BP = "You also earned\n5 BP for driving\vTeam Rocket out!"
Heist.GRUNT_WIN = "Urgh! I'm out of\nhere!"
Heist.GRUNT_LOSS = "Ha! Now scram!"
Heist.EXEC_WIN = "We'll be back.\nTeam Rocket never\vgives up!"
-- The executive's last word names the next period's place (a hint).
Heist.EXEC_WIN_NEXT = "Laugh while you\ncan. Next we hit\v%s!"
Heist.RESCUE_FOUND = "They left behind a\nstolen Pokemon!"
Heist.RESCUE_GOT = "%s received\n%s!"
Heist.RESCUE_BOX = "It went to the\nPC's box."
Heist.RESCUE_FORM = { ALOLAN_FORM = "An Alolan form!", GALARIAN_FORM = "A Galarian form!", HISUIAN_FORM = "A Hisuian form!" }
-- The rescued Pokemon: the party's highest level minus this, at least 5.
Heist.RESCUE_UNDER = 5
Heist.EXEC_LOSS = "Know your place,\nkid."
-- The parting line back on the map, before the Rocket warps out
-- (DailyObjects.teleportOut): one per grunt post, so the three of a
-- squad each say their own; the executive's after the prize.
Heist.GRUNT_LEAVES = {
  "Mark my words,\nwe'll be back!",
  "Retreat! Team\nRocket never\vforgets a face!",
  "This isn't over,\nkid! Later!",
}
Heist.EXEC_LEAVES = "Team Rocket,\nmove out!"
Heist.TEXT = {
  gruntWin = "cart:heist:gruntwin", gruntLoss = "cart:heist:gruntloss",
  execWin = "cart:heist:execwin", execLoss = "cart:heist:execloss",
}

-- ------------------------------------------------------------ the draw

function Heist.period(day) return math.floor((tonumber(day) or 0) / Heist.DAYS) end

-- The days the period still has, today included (3, 2 or 1).
function Heist.daysLeft(day) return Heist.DAYS - (math.floor(tonumber(day) or 0) % Heist.DAYS) end

-- The places that can be drawn: `ctx.kanto` (the Hall of Fame entered) and
-- `ctx.event(n)` (a story event set).  Returns the PLACES rows, in order.
function Heist.eligible(ctx)
  local out = {}
  for _, p in ipairs(Heist.PLACES) do
    if (not p.kanto or ctx.kanto) and (not p.event or (ctx.event and ctx.event(p.event))) then
      out[#out + 1] = p
    end
  end
  return out
end

-- Block `b`'s order of 1..n (a hash sort).
function Heist.order(b, trainerId, n)
  local keyed = {}
  for i = 1, n do keyed[i] = { i = i, k = Generated.hash(b, trainerId or 0, i, Heist.SALT) } end
  table.sort(keyed, function(x, y) if x.k ~= y.k then return x.k < y.k end return x.i < y.i end)
  local out = {}
  for i, e in ipairs(keyed) do out[i] = e.i end
  return out
end

-- The index (1..n) of the period's place among `n` eligible places.
function Heist.placeIndex(period, trainerId, n)
  if n <= 0 then return nil end
  if n == 1 then return 1 end
  if n == 2 then return (period + Generated.hash(trainerId or 0, Heist.SALT)) % 2 + 1 end
  local b, i = math.floor(period / n), period % n
  local perm = Heist.order(b, trainerId, n)
  if b > 0 then
    local before = Heist.order(b - 1, trainerId, n)
    if perm[1] == before[n] then perm[1], perm[2] = perm[2], perm[1] end
  end
  return perm[i + 1]
end

function Heist.executive(period) return Heist.EXECUTIVES[period % #Heist.EXECUTIVES + 1] end

-- The prize: { item, quantity }.
function Heist.prize(period, trainerId)
  local h = Generated.hash(period, trainerId or 0, Heist.SALT, 9)
  if h % Heist.MASTER_ONE_IN == 0 then return Heist.MASTER end
  return Heist.PRIZES[math.floor(h / Heist.MASTER_ONE_IN) % #Heist.PRIZES + 1]
end

function Heist.gruntSize(badges) return (badges or 0) >= 12 and 3 or 2 end
function Heist.execSize(badges)
  badges = badges or 0
  if badges >= 16 then return 6 end
  if badges >= 12 then return 5 end
  return 4
end

-- Slot `slot` of the squad (1..3 a grunt, 4 the executive).
function Heist.member(period, trainerId, slot)
  if slot == Heist.SQUAD then
    local e = Heist.executive(period)
    return { class = e.class, sprite = e.sprite, name = e.name, executive = true,
      seed = Generated.hash(period, trainerId or 0, slot, Heist.SALT) }
  end
  local h = Generated.hash(period, trainerId or 0, slot, Heist.SALT)
  local g = Heist.GRUNTS[h % #Heist.GRUNTS + 1]
  return { class = g.class, sprite = g.sprite, name = g.name, seed = h,
    greeting = math.floor(h / 2) % #Heist.GRUNT_GREETINGS + 1 }
end

-- ------------------------------------------------------------ the state

local function options() return require(ROOT .. "Options") end

local function badges(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

local function eventSet(world, n)
  local events = world and world.events
  if not events then return false end
  local ok, v = pcall(events.get, events, n)
  return ok and v and true or false
end

-- save.gleamingHeist for `period` (a new period starts it again).
function Heist.record(save, period)
  if type(save) ~= "table" then return {} end
  local rec = save[Heist.KEY]
  if type(rec) ~= "table" or rec.period ~= period then
    rec = { period = period, beaten = {}, done = false }
    save[Heist.KEY] = rec
  end
  if type(rec.beaten) ~= "table" then rec.beaten = {} end
  return rec
end

-- Whether record `rec` (the period before `period`'s) can be carried into
-- `period`: the squad still there.  Heist.today adds "the player is in its
-- place".
function Heist.carried(rec, period)
  return type(rec) == "table" and type(rec.period) == "number" and rec.period == period - 1 and not rec.done
end

-- The period's heist: { period, place (a PLACES row), map, daysLeft, rec }
-- or nil.  `day` defaults to today.
function Heist.today(save, world, day)
  if type(save) ~= "table" or not options().extrasOn(save) then return nil end
  if not eventSet(world, Heist.EVENT_CLEARED_RADIO_TOWER) then return nil end
  day = day or DailyObjects.today()
  local period = Heist.period(day)
  -- At midnight a squad does not leave while the player is in its place
  -- (any of its maps): it stays until the player goes out, then the next
  -- period's heist starts.  One more period at most.
  local old = save[Heist.KEY]
  if Heist.carried(old, period) then
    local place, tid = Heist.placeFor(save, world, old.period)
    local here = world and world.map and world.map.id
    if place and here and Heist.onPlace(place, here) then
      return { period = old.period, place = place, map = place.map, daysLeft = Heist.daysLeft(day),
        trainerId = tid, rec = old, carried = true }
    end
  end
  local place, tid = Heist.placeFor(save, world, period)
  if not place then return nil end
  return { period = period, place = place, map = place.map, daysLeft = Heist.daysLeft(day),
    trainerId = tid, rec = Heist.record(save, period) }
end

-- The PLACES row `period` draws, and the trainer ID (no record touched).
function Heist.placeFor(save, world, period)
  local tid = DailyObjects.trainerId(save)
  local places = Heist.eligible({ kanto = DailyObjects.hofEntered(save),
    event = function(n) return eventSet(world, n) end })
  local i = Heist.placeIndex(period, tid, #places)
  return i and places[i] or nil, tid
end

-- The executive's last word: the next period's place, or the plain line.
function Heist.execWinText(save, world, period)
  local okN, nextPlace = pcall(Heist.placeFor, save, world, period + 1)
  if okN and nextPlace and nextPlace.name then return Heist.EXEC_WIN_NEXT:format(nextPlace.name) end
  return Heist.EXEC_WIN
end

-- The place's greeting for `member`.
function Heist.leaving(member, slot)
  if member and member.executive then return Heist.EXEC_LEAVES end
  local n = #Heist.GRUNT_LEAVES
  return Heist.GRUNT_LEAVES[((tonumber(slot) or 1) - 1) % n + 1]
end

function Heist.greeting(place, member)
  if member.executive then return (place and place.execGreeting) or Heist.EXEC_GREETING end
  local list = (place and place.greetings) or Heist.GRUNT_GREETINGS
  return list[member.greeting] or list[1]
end

-- The rescued Pokemon's level for `party`.
function Heist.rescueLevel(party)
  return math.max(5, Heist.partyLevel(party) - Heist.RESCUE_UNDER)
end

-- Perfect DVs and the hidden ability on `mon` (its form kept); `restat`
-- builds its stats again.
function Heist.perfect(mon, restat)
  if type(mon) ~= "table" then return mon end
  mon.dvs = mon.dvs or {}
  for _, k in ipairs({ "hp", "attack", "defense", "speed", "special", "specialAttack", "specialDefense" }) do
    mon.dvs[k] = 15
  end
  mon.dvs.abilitySlot = 3
  if restat then
    restat(mon)
    mon.hp = mon.maxHp or mon.hp
  end
  return mon
end

-- Gives place `rescue` ({ species, form }) at `level`: the engine's
-- givepoke (the OT, the caught data, the dex) with the form named ahead,
-- then perfect.  The party full: the box, as a catch.  Returns the mon and
-- "party" or "box", or nil (no room anywhere).
function Heist.giveRescue(world, data, save, rescue, level, restat)
  local def = data and data.pokemon and data.pokemon[rescue.species]
  if not (world and world.givePoke and def and def.index and save) then return nil end
  save.party = save.party or {}
  local Boxes = require("src.core.gen2.Boxes")
  local full = #save.party >= Boxes.PARTY_SIZE
  local box
  if full then
    local current = math.max(1, math.min(Boxes.NUM_BOXES, math.floor(tonumber(save.currentBox) or 1)))
    if not Boxes.isFull(save, current) then box = current end
    for i = 1, Boxes.NUM_BOXES do
      if not box and not Boxes.isFull(save, i) then box = i end
    end
    if not box then return nil end
  end
  local Forms = require(ROOT .. "Forms")
  Forms.pend(rescue.species, rescue.form)
  local mon = world:givePoke(def.index, level, 0)
  Forms.pend(nil)
  if type(mon) ~= "table" then return nil end
  Forms.set(mon, rescue.form)
  Heist.perfect(mon, restat)
  if not full then return mon, "party" end
  for i = #save.party, 1, -1 do if save.party[i] == mon then table.remove(save.party, i) end end
  table.insert(Boxes.box(save, box), 1, mon)
  Boxes.enterBox(mon, data)
  return mon, "box"
end

-- Whether the squad is still there, and the heist.
function Heist.active(save, world)
  local h = Heist.today(save, world)
  return h ~= nil and not h.rec.done, h
end

function Heist.gruntsLeft(rec)
  local n = 0
  for slot = 1, Heist.SQUAD - 1 do if not rec.beaten[slot] then n = n + 1 end end
  return n
end

-- The AGENDA's row (the Today page; ui/Agenda.lua's records): the place,
-- then the days the squad stays, today included.
function Heist.agendaRows(save, world)
  local h = Heist.today(save, world)
  if not h then return {} end
  if h.rec.done then return { { icon = "rocket", title = "Rockets", detail = "Driven out", done = true } } end
  return { { icon = "rocket", title = "Rockets", map = h.map,
    detail = ("%s - %d day%s"):format(h.place.name, h.daysLeft, h.daysLeft == 1 and "" or "s") } }
end

-- ------------------------------------------------------------ the teams

Heist.state = { encounters = nil, pokemon = nil, extra = {}, pools = {}, party = nil }

-- The Rocket species of the ROM's classes (`classes`: data.trainers.classes
-- as the cache has it): every species in their parties, sorted.
function Heist.rocketSpecies(classes)
  local set = {}
  local function walk(t, seen)
    if type(t) ~= "table" or seen[t] then return end
    seen[t] = true
    if type(t.species) == "string" then set[t.species] = true end
    for _, v in pairs(t) do walk(v, seen) end
  end
  for _, c in ipairs(Heist.ROCKET_CLASSES) do walk(classes and classes[c], {}) end
  local out = {}
  for id in pairs(set) do out[#out + 1] = id end
  table.sort(out)
  return out
end

function Heist.pool(kanto)
  local key = kanto and "kanto" or "johto"
  local hit = Heist.state.pools[key]
  if hit then return hit end
  local list = Generated.pool(Heist.state.encounters, Heist.state.pokemon,
    { johto = true, kanto = kanto and true or nil },
    { types = Heist.TYPES, extra = Heist.state.extra })
  Heist.state.pools[key] = list
  return list
end

function Heist.partyLevel(party)
  local top = 1
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg then top = math.max(top, tonumber(mon.level) or 1) end
  end
  return top
end

-- A member's size and level.
function Heist.shape(member, n, top)
  if member.executive then return Heist.execSize(n), top end
  return Heist.gruntSize(n), math.max(2, top - 2)
end

-- The member's dressed party and class: `env` = { save, data, newMon,
-- restat, itemId }.
function Heist.party(member, env)
  local save = env.save
  local n = badges(save)
  local size, level = Heist.shape(member, n, Heist.partyLevel(save.party))
  local team = Generated.team({
    size = size, level = level, pool = Heist.pool(DailyObjects.hofEntered(save)),
    pokemon = Heist.state.pokemon, seed = member.seed,
    exclude = not member.executive and Heist.GRUNT_NEVER or nil,
  })
  local classes = env.data and env.data.trainers and env.data.trainers.classes or {}
  local class = classes[member.class] or {}
  return Generated.dress(team, {
    data = env.data, badges = n, seed = member.seed,
    difficulty = options().get(save, "difficulty"),
    itemId = env.itemId, newMon = env.newMon, restat = env.restat, cls = class.index,
  }), class
end

-- ------------------------------------------------------------ the wiring

-- The squad's objects on `mapId`: a list (DailyObjects takes lists).  A
-- post that sees is a trainer of the engine's (OBJECTTYPE_GENERICTRAINER,
-- its `sight`): the engine's eyesight test engages it, and the cart's
-- wrap of World:startTrainerScript swaps the engine's trainer script for
-- the heist's scene.  The executive sees nobody while grunts stand (the
-- "deal with my grunts first" guard).  `cx, cy`: the cell the player
-- arrives on; a post standing there waits for the next load (decision 8).
function Heist.objects(world, mapId, cx, cy)
  local game = world and world.game
  local save = game and game.save
  local active, h = Heist.active(save, world)
  if not (active and Heist.onPlace(h.place, mapId)) then return nil end
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local classes = data and data.trainers and data.trainers.classes or {}
  local out = {}
  for slot, post in ipairs(Heist.posts(h.place)) do
    if slot <= Heist.SQUAD and post.map == mapId and not h.rec.beaten[slot]
        and not (post.x == cx and post.y == cy) then
      local m = Heist.member(h.period, h.trainerId, slot)
      local o = DailyObjects.object({ x = post.x, y = post.y, sprite = m.sprite,
        movement = "STANDING_" .. string.upper(post.facing or "down"),
        scriptKey = Heist.SCRIPT .. slot, tag = Heist.TAG }, sprites)
      o.cartHeistSlot = slot
      if not (m.executive and Heist.gruntsLeft(h.rec) > 0) then Heist.arm(o, post, slot, classes[m.class]) end
      out[#out + 1] = o
    end
  end
  return out
end

-- Makes object `o` of post `post` a trainer that sees (class `class`).
function Heist.arm(o, post, slot, class)
  if (post.sight or 0) > 0 and class and class.index then
    o.type, o.typeId, o.sight = "OBJECTTYPE_GENERICTRAINER", 3, post.sight
    o.trainer = { class = class.index, member = Heist.MEMBER .. slot, scriptKey = Heist.SCRIPT .. slot }
  end
end

-- The last grunt beaten on the executive's own map (the Rocket Hideout,
-- the caves): the executive standing there starts seeing now, not at the
-- next load.
function Heist.armExecutive(world, h)
  if not (world and world.npcs) or Heist.gruntsLeft(h.rec) > 0 then return end
  local classes = world.game and world.game.data and world.game.data.trainers and world.game.data.trainers.classes or {}
  for _, npc in ipairs(world.npcs) do
    local def, slot = npc.def, npc.def and npc.def.cartHeistSlot
    if slot and not def.trainer then
      local m = Heist.member(h.period, h.trainerId, slot)
      local post = Heist.posts(h.place)[slot]
      if m.executive and post then Heist.arm(def, post, slot, classes[m.class]) end
    end
  end
end

-- The heist's trainer scripts, run in place of the engine's
-- (trainer_scripts.asm's, World.lua): seen, the "!", the walk up and the
-- squaring up, then the scene; talked to, the scene alone.
function Heist.trainerScript(slot, seen)
  local list = {}
  if seen then
    list = {
      { op = "encountermusic" },
      { op = "showemote", emote = 0, object = -2, frames = 30 },
      { op = "trainerapproach" },
      { op = "faceobject", a = 0, b = 1 },
    }
  end
  list[#list + 1] = { op = "opentext" }
  list[#list + 1] = { op = Heist.OP, slot = slot }
  list[#list + 1] = { op = "closetext" }
  list[#list + 1] = { op = "end" }
  return list
end

-- The line a person of the place says now instead of their own script:
-- `obj` an object def on `mapId` (its home cell).  Returns a text key
-- (Heist.personKey) or nil.  While the squad is there, the frightened
-- line; once the executive falls, the thanks for the rest of the period.
function Heist.personKey(place, which, i) return ("cart:heist:%s:%s:%d"):format(place.map, which, i) end
function Heist.personLine(world, mapId, obj)
  if type(obj) ~= "table" or obj.cartDaily or obj.trainer then return nil end
  local game = world and world.game
  local h = Heist.today(game and game.save, world)
  if not h then return nil end
  local which = h.rec.done and "thanks" or "people"
  for i, p in ipairs(h.place[which] or {}) do
    if p.map == mapId and p.x == obj.x and p.y == obj.y then return Heist.personKey(h.place, which, i), p.text end
  end
  return nil
end

-- The text key for an A press on `npc` (a live object on the current map),
-- or nil for its own script.  Mid-step or not: a walker (the Power Plant's
-- (7,2) paces left and right) is still one of the place's people, matched
-- by its home cell, and talkObject freezes it like any other object.
function Heist.talkLine(world, npc)
  local def = npc and npc.def
  if not (def and world and world.map) then return nil end
  return Heist.personLine(world, world.map.id, def)
end

-- The song for `mapId` while the squad holds it, or nil.
function Heist.song(world, mapId)
  local game = world and world.game
  local active, h = Heist.active(game and game.save, world)
  if not (active and Heist.onPlace(h.place, mapId)) then return nil end
  local audio = game.data and game.data.audio
  if audio and audio.songs and not audio.songs[Heist.SONG] then return nil end
  return Heist.SONG
end

-- Gives `item` x `qty`: the bag, or the PC when the bag is full.  Returns
-- the item's name and whether it went to the PC.
function Heist.give(save, data, engineId, qty)
  local Bag = require("src.inventory.Bag")
  local def = data and data.items and data.items[engineId]
  local name = (def and def.name) or tostring(engineId)
  if Bag.add(save, engineId, qty, data) then return name, false end
  Bag.pcAdd(save, engineId, qty, data)
  return name, true
end

-- The scene of slot `slot`, inside its one-command script.  `run(op, row)`.
function Heist.scene(vm, run, env, slot)
  local save = env.save
  local active, h = Heist.active(save, env.world)
  if not active or h.rec.beaten[slot] then return "gone" end
  local member = Heist.member(h.period, h.trainerId, slot)
  run("faceplayer", {})
  if member.executive then
    if Heist.gruntsLeft(h.rec) > 0 then
      vm:showRaw(Heist.EXEC_WAIT)
      return "wait"
    end
  end
  vm:showRaw(Heist.greeting(h.place, member))
  run("closetext", {})
  local party, class = Heist.party(member, env)
  if #party == 0 or not class.index then return "gone" end
  Heist.state.party = party
  local T = Heist.TEXT
  local win, loss = member.executive and T.execWin or T.gruntWin, member.executive and T.execLoss or T.gruntLoss
  local texts = env.data and env.data.gen2Text
  if member.executive and texts then texts[T.execWin] = Heist.execWinText(save, env.world, h.period) .. "{DONE}" end
  run("winlosstext", { winText = win, lossText = loss, args = { win, loss } })
  local roster = {}
  for i, mon in ipairs(party) do roster[i] = { species = mon.species, level = mon.level } end
  local id = Heist.MEMBER .. slot
  vm.trainer = {
    class = class.index, classId = member.class, className = class.name, member = id,
    id = id, name = member.name, roster = roster,
    attributes = class.attributes, items = {}, baseMoney = class.baseMoney,
  }
  run("startbattle", {})
  Heist.state.party = nil
  if vm.aborted then return "lost" end
  run("reloadmapafterbattle", {})
  if vm.aborted then return "lost" end
  local player = tostring((save.player or {}).name or "You")
  h.rec.beaten[slot] = true
  run("opentext", {})
  if member.executive then
    h.rec.done = true
    local prize = Heist.prize(h.period, h.trainerId)
    local engineId = env.itemId(prize[1])
    vm:showRaw(Heist.EXEC_PRIZE)
    local name, pc = Heist.give(save, env.data, engineId, prize[2])
    h.rec.prize = prize[1]
    local count = prize[2] > 1 and (prize[2] .. " ") or ""
    vm:showRaw(("%s received\n%s%s!"):format(player, count, name))
    if pc then vm:showRaw("The bag is full,\nso it went to\vthe PC.") end
    save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + Heist.BP)
    vm:showRaw(Heist.EXEC_BP)
  end
  -- The parting line, then the warp out: the Rocket is gone (beaten is
  -- already set, so the next load leaves the post empty too).
  vm:showRaw(Heist.leaving(member, slot))
  run("closetext", {})
  DailyObjects.teleportOut(vm, run, env.world)
  -- What the executive left behind, found once the squad is gone.
  local rescue = member.executive and h.place and h.place.rescue
  if rescue and env.rescue then
    local mon, where = env.rescue(rescue, Heist.rescueLevel(save.party))
    if mon then
      h.rec.rescued = rescue.species
      run("opentext", {})
      vm:showRaw(Heist.RESCUE_FOUND)
      vm:showRaw(Heist.RESCUE_GOT:format(player, env.monName and env.monName(mon) or rescue.species))
      if Heist.RESCUE_FORM[rescue.form] then vm:showRaw(Heist.RESCUE_FORM[rescue.form]) end
      if where == "box" then
        vm:showRaw(require(ROOT .. "GiftBox").lineOf(env.data, save, mon) or Heist.RESCUE_BOX)
      end
      run("closetext", {})
    end
  end
  if not member.executive then Heist.armExecutive(env.world, h) end
  -- The place's own song back (the battle's reload put Team Rocket's on).
  local world = env.world
  if member.executive and world and world.playMapMusic then pcall(world.playMapMusic, world) end
  return member.executive and "won" or "beaten"
end

function Heist.apply(mod, cache, link, Log)
  local okE, enc = pcall(cache.data, cache, "encounters")
  local okP, pokemon = pcall(cache.data, cache, "pokemon")
  local okT, trainers = pcall(cache.data, cache, "trainers")
  Heist.state.encounters = okE and type(enc) == "table" and enc or {}
  Heist.state.pokemon = okP and type(pokemon) == "table" and (pokemon.pokemon or pokemon) or {}
  Heist.state.extra = Heist.rocketSpecies(okT and type(trainers) == "table" and trainers.classes or {})
  DailyObjects.install()
  DailyObjects.register(Heist.TAG, Heist.objects)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    for slot = 1, Heist.SQUAD do
      d.gen2Scripts[Heist.SCRIPT .. slot] = {
        { op = "opentext" }, { op = Heist.OP, slot = slot }, { op = "closetext" }, { op = "end" },
      }
    end
  end
  if d and d.gen2Text then
    local T = Heist.TEXT
    d.gen2Text[T.gruntWin] = Heist.GRUNT_WIN .. "{DONE}"
    d.gen2Text[T.gruntLoss] = Heist.GRUNT_LOSS .. "{DONE}"
    d.gen2Text[T.execWin] = Heist.EXEC_WIN .. "{DONE}"
    d.gen2Text[T.execLoss] = Heist.EXEC_LOSS .. "{DONE}"
    for _, place in ipairs(Heist.PLACES) do
      for _, which in ipairs({ "people", "thanks" }) do
        for i, p in ipairs(place[which] or {}) do d.gen2Text[Heist.personKey(place, which, i)] = p.text .. "{DONE}" end
      end
    end
  end
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    if type(memberId) == "string" and memberId:sub(1, #Heist.MEMBER) == Heist.MEMBER and Heist.state.party then
      return Heist.state.party
    end
    return nextFn(classId, memberId, party)
  end, HookOrder.of("trainer.party", "Heist"))
  local World = require("src.world.gen2.World")
  local Patch = require(ROOT .. "Patch")
  local startTrainerScript = Patch.original(World, "startTrainerScript")
  Patch.wrap(World, "startTrainerScript", function(self, npc, script, sight, ...)
    local def = npc and npc.def
    if def and def.cartDaily == Heist.TAG and def.cartHeistSlot then
      script = Heist.trainerScript(def.cartHeistSlot, sight ~= nil)
      -- LAST_TALKED for the scene's `disappear` (the eyesight test sets none).
      if self.vm then self.vm.lastTalked = (def.index or 0) + 1 end
    end
    return startTrainerScript(self, npc, script, sight, ...)
  end)
  local talkObject = Patch.original(World, "talkObject")
  Patch.wrap(World, "talkObject", function(self, npc, ...)
    local key = self.vm and Heist.talkLine(self, npc)
    if key then
      self.talkNpc = npc
      self:freezeNpc(npc)
      return true, self.vm:start({ { op = "jumptextfaceplayer", text = key } })
    end
    return talkObject(self, npc, ...)
  end)
  local mapMusicSong = Patch.original(World, "mapMusicSong")
  Patch.wrap(World, "mapMusicSong", function(self, mapId, ...)
    return Heist.song(self, mapId) or mapMusicSong(self, mapId, ...)
  end)
  local Items = require(ROOT .. "Items")
  local Identity = require(ROOT .. "battle.Identity")
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function(save, _, gear)
    local world = gear.game and gear.game.world
    -- A heist lasts days, so it goes under WEEK.
    return { today = Heist.agendaRows(save, world) }
  end
  if link and link.OWN then
    link.OWN[Heist.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save and cmd and cmd.slot) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local Mon = require("src.battle.gen2.Mon")
      Heist.state.last = Heist.scene(vm, run, {
        save = g.save, world = world, data = g.data,
        newMon = function(species, level) return Mon.new(g.data, species, level, {}) end,
        restat = function(mon) Identity.restat(mon, g.data) end,
        itemId = function(id) return Items.engineId and Items.engineId(id) or id end,
        rescue = function(rescue, level)
          return Heist.giveRescue(world, g.data, g.save, rescue, level, function(mon) Identity.restat(mon, g.data) end)
        end,
        monName = function(mon)
          local def = g.data.pokemon and g.data.pokemon[mon.species]
          return (def and def.name) or tostring(mon.species)
        end,
      }, cmd.slot)
      return nil
    end
  end
  if Log then
    Log.say("heist: Team Rocket holds a place for three days (%d places, %d Rocket species)",
      #Heist.PLACES, #Heist.state.extra)
  end
  return true
end

return Heist
