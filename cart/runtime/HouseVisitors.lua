-- The house's visitors.
--
-- Not Polished's: the cart's.  Most days somebody waits in the house's room
-- (House.lua), on the cell above the table's right half that phase 25 left
-- free of decorations:
--
--   * one visitor a day or none.  The day's visitor is drawn from the day
--     number and the trainer ID (Generated.hash) among those the story has
--     unlocked, never yesterday's visitor again, and one day in four nobody
--     comes.  The draw is kept in save.gleamingDaily.visitor (Daily.lua
--     clears it), so a reload neither rerolls it nor repeats a gift;
--   * the pool (docs/dev/house-life-plan.md, decisions 13 to 18), in three
--     groups: family and professors (Mom, Prof. Elm and Prof. Oak, from the
--     day the house is bought; Oak once the Pokedex is had), friends (Lyra
--     from the purchase, Kurt once back from the Slowpoke Well, Bill once
--     met in Ecruteak), rivals (Silver after Mt. Moon,
--     EVENT_BEAT_RIVAL_IN_MT_MOON; Cap and Laser from their first battle);
--   * a person comes in one of three ways (Visitors.mode): a gift (Mom,
--     Elm, Oak, Kurt, Bill), a friend's visit with an item and a line of
--     their own (Lyra, Cap and Laser before their last battle; Cap and
--     Laser then ask for a battle too, with the party of the last story
--     battle fought against them: gpicart, 2026-11-27), a battle
--     (Silver; Lyra, Cap and Laser after it: Lyra's final battle sets
--     NEW_BARK_TOWN's scene back to 2 after Dragon's Den set it to 1, so
--     "Dragon Pulse given and the scene is 2"; Cap's and Laser's last
--     battle won, Rivals.lua);
--   * the draw is by group, then by person: whoever never visited goes
--     first (a group with such people before one without), then evenly;
--   * Mom brings three Berries of one kind, Elm one item (a Rare Candy one
--     visit in five, else a Bottle Cap, a PP Up or an Ether); a full bag
--     sends it to the PC;
--   * a rival asks for a battle.  NO leaves them there for the day.  The
--     party is their last story party (the ROM's rows for Silver and Lyra,
--     chosen by the player's starter as the ROM does; Cap's and Laser's
--     records), every level raised by the same amount so the highest equals
--     the player's highest (never lowered), the moves their own.  The
--     battle can be lost (BATTLETYPE_CANLOSE): no white-out, no money lost,
--     the party healed after it either way.  A win pays the class's money
--     (the battle's own payout) and 3 BP (1 before phase 29's economy);
--   * after the visit the visitor leaves; save.gleamingHouse.guests[key] =
--     { visits, wins, losses, firstWin } counts it (the guest book, PR 4);
--   * the first win against each fighter (PR 4) sends home a decoration not
--     owned yet, from the Mystery Gift's list, or a Rare Candy once they
--     are all owned (Visitors.prize).
--
-- The AGENDA's YOU page shows "Visitor: <name>" while somebody waits.  It
-- follows EXTRAS.  On the house's map the Nuzlocke's releases do not apply
-- (every CART_ map is a facility's, Snapshot.EXCLUDED); LEVEL CAP does not
-- cap the visitor, who scales to the player.
--
-- Mechanisms: DailyObjects (the visitor), a one-command script, the VM's
-- `loadtrainer` + `startbattle` with `loadvar VAR_BATTLETYPE`, and the
-- `trainer.party` hook raising the loaded party's levels.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseVisitors"):gsub("HouseVisitors$", "")

local Visitors = {}

Visitors.OP = "cart_house_visitor"
Visitors.SCRIPT = "cart:housevisitor"
Visitors.TAG = "housevisitor"
Visitors.SALT = 2611
Visitors.EMPTY_ONE_IN = 4
Visitors.CELL = { 8, 4 }
Visitors.BP = 3
Visitors.VAR_BATTLETYPE, Visitors.BATTLETYPE_CANLOSE = 0x03, 1
Visitors.TEXT_WIN = "cart:housevisitor:win"
Visitors.TEXT_LOSS = "cart:housevisitor:loss"

Visitors.EVENT = {
  GOT_TOTODILE = 29, GOT_CHIKORITA = 30, DRAGON_PULSE = 15,
  BEAT_RIVAL_IN_MT_MOON = 673,
  -- EVENT_CLEARED_SLOWPOKE_WELL (CatchRate.KURT_EVENT).
  CLEARED_SLOWPOKE_WELL = 49,
  -- EcruteakPokeCenter1FBillScript's first `checkevent`/`setevent`: Bill's
  -- intro heard (read off the ROM, Polished 3.2.3).
  MET_BILL = 83,
}

-- The groups of the draw, in order (decision 18).
Visitors.GROUPS = { "family", "friends", "rivals", "leaders" }

Visitors.BERRIES = { "ORAN_BERRY", "SITRUS_BERRY", "LUM_BERRY", "LEPPA_BERRY", "CHESTO_BERRY", "PECHA_BERRY",
  "RAWST_BERRY", "ASPEAR_BERRY", "PERSIM_BERRY", "CHERI_BERRY" }
Visitors.ELM_ITEMS = { "BOTTLE_CAP", "PP_UP", "ETHER" }
-- Before the Hall of Fame Elm brings a PP Up, an Ether or five of a rarer
-- Berry (decision 13).
Visitors.RARE_BERRIES = { "LIECHI_BERRY", "GANLON_BERRY", "SALAC_BERRY", "PETAYA_BERRY", "APICOT_BERRY",
  "KEE_BERRY", "FIGY_BERRY" }
Visitors.ELM_EARLY = { { "PP_UP", 1 }, { "ETHER", 1 }, { "RARE_BERRY", 5 } }
-- Kurt's balls, in the Apricorn Box's order (Red Level, Blue Lure, Yellow
-- Moon, Green Friend, White Fast, Black Heavy, Pink Love).
Visitors.KURT_BALLS = { "LEVEL_BALL", "LURE_BALL", "MOON_BALL", "FRIEND_BALL", "FAST_BALL", "HEAVY_BALL",
  "LOVE_BALL" }
Visitors.STONES = { "LEAF_STONE", "FIRE_STONE", "WATER_STONE", "THUNDERSTONE", "ICE_STONE",
  "MOON_STONE", "SUN_STONE", "DUSK_STONE", "SHINY_STONE" }
-- Oak's balls by the Pokedex's caught count (decision 16): the first tier
-- whose `below` the count is under.
Visitors.OAK_TIERS = {
  { below = 35, item = "POKE_BALL" },
  { below = 80, item = "GREAT_BALL" },
  { below = 155, item = "ULTRA_BALL" },
  { item = "ULTRA_BALL", rare = { "DREAM_BALL", "QUICK_BALL", "DUSK_BALL" } },
}
-- The friends' items by badges (decision 14): the first tier whose
-- `below` the badge count is under; one row of `items` a visit.
Visitors.FRIEND_GIFTS = {
  laser = {
    { below = 4, items = { { "X_ATTACK", 2 }, { "X_SP_ATK", 2 }, { "X_SPEED", 2 }, { "X_DEFEND", 2 },
      { "X_SP_DEF", 2 } } },
    { below = 8, items = { { "HP_UP", 1 }, { "PROTEIN", 1 }, { "IRON", 1 }, { "CARBOS", 1 }, { "CALCIUM", 1 },
      { "ZINC", 1 } } },
    { items = { { "HP_UP", 2 }, { "PROTEIN", 2 }, { "IRON", 2 }, { "CARBOS", 2 }, { "CALCIUM", 2 },
      { "ZINC", 2 } } },
  },
  cap = {
    { below = 3, items = { { "REVIVE", 2 }, { "SUPER_POTION", 3 } } },
    { below = 6, items = { { "PP_UP", 1 }, { "EXP_CANDY_S", 3 }, { "REVIVE", 3 } } },
    { items = { { "PP_UP", 2 }, { "EXP_CANDY_M", 2 }, { "MAX_REVIVE", 1 } } },
  },
  lyra = {
    { below = 4, items = { { "POKE_BALL", 5 }, { "SWEET_HONEY", 1 }, { "RARE_BERRY", 3 } } },
    { below = 8, items = { { "GREAT_BALL", 5 }, { "SWEET_HONEY", 2 }, { "RARE_BERRY", 3 } } },
    { items = { { "ULTRA_BALL", 5 }, { "SWEET_HONEY", 3 }, { "RARE_BERRY", 5 } } },
  },
}

-- The people, in the pool's order.  `fight` people have `class` (the
-- trainer class) and `member(env)` (the row of their last story party).
Visitors.PEOPLE = {
  { key = "mom", name = "MOM", tab = "Mom", sprite = "SPRITE_MOM", group = "family" },
  { key = "elm", name = "PROF.ELM", tab = "Elm", sprite = "SPRITE_ELM", group = "family" },
  { key = "oak", name = "PROF.OAK", tab = "Oak", sprite = "SPRITE_OAK", group = "family" },
  { key = "lyra", name = "LYRA", tab = "Lyra", sprite = "SPRITE_LYRA", fight = true, class = "LYRA1",
    group = "friends",
    -- NewBarkTown.asm's final battle: Totodile 11, Chikorita 12, else 10.
    rows = { totodile = 11, chikorita = 12, other = 10 } },
  { key = "kurt", name = "KURT", tab = "Kurt", sprite = "SPRITE_KURT", group = "friends" },
  { key = "bill", name = "BILL", tab = "Bill", sprite = "SPRITE_BILL", group = "friends" },
  { key = "silver", name = "SILVER", tab = "{RIVAL}", sprite = "SPRITE_RIVAL", fight = true, class = "RIVAL2",
    group = "rivals",
    -- MountMoon1F.asm: Totodile 1, Chikorita 2, else 3.
    rows = { totodile = 1, chikorita = 2, other = 3 } },
  { key = "cap", name = "CAP", tab = "Cap", fight = true, rival = "cap", group = "rivals" },
  { key = "laser", name = "LASER", tab = "Laser", fight = true, rival = "laser", group = "rivals" },
}

-- The sixteen leaders (decision 17), each from their badge: REMATCH's
-- list (LeaderRematches.lua), its sprites and badges.
local Rematches = require(ROOT .. "LeaderRematches")
Visitors.LEADERS = {}
for _, r in ipairs(Rematches.LEADERS) do
  local class, sprite = r[1], r[3]
  Visitors.LEADERS[#Visitors.LEADERS + 1] = { class, Rematches.BADGES[class][2], class:gsub("_", "."), sprite }
end
for _, l in ipairs(Visitors.LEADERS) do
  Visitors.PEOPLE[#Visitors.PEOPLE + 1] = { key = l[1]:lower(), name = l[3], tab = Rematches.speaker(l[1]),
    sprite = l[4], fight = true, leader = true, class = l[1], badge = l[2], group = "leaders" }
end
-- A leader's roster: the first before Red, the second (the Dojo's,
-- LeaderRematches.MEMBER) after.
Visitors.LEADER_MEMBER = { before = Rematches.FIRST, after = Rematches.MEMBER }

Visitors.LINES = {
  mom = {
    "Hi, honey! I was\nin CHERRYGROVE, so\vI dropped by.",
    "What a lovely\nhouse! Are you\veating well?",
    "I brought some\nBerries from home!",
  },
  elm = {
    "Hello! My research\nbrought me nearby.",
    "So this is your\nhouse! Very nice.",
    "Take this. It may\nhelp your Pokémon!",
  },
  silver = { ask = "…Nice place.\nDon't think it\vmakes you soft.\fBattle me. Now.",
    later = "Hmph. I'll wait.", win = "…Tch. You're still\nthe better one.",
    loss = "See? Don't get\ncomfortable.", after = "I'll be back." },
  lyra = { ask = "Hi! I came to see\nyour new house!\fWant to battle\nlike old times?",
    later = "OK! I'll stay a\nbit, then.", win = "Wow, you're even\nstronger now!",
    loss = "Yay! I won this\none!", after = "Thanks for having\nme! See you!" },
  cap = { ask = "Hey, the house\nlooks great!\fHow about a match\nbefore I go?",
    later = "Sure, I'll hang\naround.", win = "Ha! You got me\nagain!",
    loss = "Got you this\ntime!", after = "See you on the\nroad!" },
  -- The new gift visitors' lines (decisions 15 and 16).
  oak = {
    hello = "Hello! I was in\nthe area, so I\vthought I'd visit.",
    rate = "Let me see your\nPOKéDEX… {N}\vcaught. Splendid!",
    gift = "These should help\nyou fill it up!",
  },
  kurt = {
    hello = "Hm! So this is\nyour place. Not\vbad at all.",
    gift = "I made you some\nBALLS. And some\vAPRICORNS, to grow\nyour own!",
  },
  bill = {
    hello = "Hiya! BILL here.\nNice place you\vgot!",
    gift = "I found this in my\nparents' attic.\vMaybe you can use\nit!",
  },
  -- The friends' visits before their last battle (decision 14): where the
  -- journey is ({N}: the badges), then the item and why.
  friend = {
    lyra = {
      hello = "Hi! {N} badges\nalready? You're\vdoing great!",
      gift = "Here, for catching\nand caring for\vyour Pokémon!",
    },
    cap = {
      hello = "Hey! {N} badges,\nhuh? The road's\vlong, though.",
      gift = "Take this for the\nroad. You'll need\vit more than me.",
    },
    laser = {
      hello = "{N} badges. Hmph.\nI have more.",
      gift = "Take this. Maybe\nthen you'll keep\vup with me.",
    },
  },
  -- Cap and Laser after a friend's gift (gpicart, 2026-11-27): the
  -- battle they ask for; later, win, loss and after are their rematch's.
  friendAsk = {
    cap = "Got a minute? I\nhave a new trick\vto try out.\fA quick match?",
    laser = "Gift's done. Now\nthe real reason.\fBattle. Quick.",
  },
  -- The leaders (decision 17): ask, later, win (the player wins), loss,
  -- after.
  falkner = { ask = "I flew over to see\nyour house!\fA friendly battle\nbefore I go?",
    later = "I'll perch here a\nwhile, then.", win = "You still soar\nabove me!",
    loss = "My birds needed\nthat one!", after = "I'll fly by again!" },
  bugsy = { ask = "I found a rare bug\nnear your yard!\fWant to battle\nwhile I'm here?",
    later = "Okay! I'll look\nfor more bugs.", win = "You're so strong!\nI'll study more.",
    loss = "My research paid\noff!", after = "See you around!" },
  whitney = { ask = "Wow, cute house!\fNow let's battle!\nNo crying today!",
    later = "Aww… I'll wait,\nthen!", win = "Waaah! …Just\nkidding! Fun!",
    loss = "Yay! I won! Don't\ncry, okay?", after = "Bye-bye! Come see\nme in GOLDENROD!" },
  morty = { ask = "I foresaw this\nvisit.\fShall we see what\nelse I foresee?",
    later = "I'll wait. I see\nyou'll come.", win = "I didn't see that\none coming.",
    loss = "As I foresaw.", after = "Until we meet\nagain." },
  chuck = { ask = "Wahahah! Nice\nplace! Strong\vwalls!\fLet's test your\nstrength too!",
    later = "I'll do push-ups\nuntil you're set!", win = "Wahah! What a\nworkout!",
    loss = "Wahahah! Train\nharder!", after = "Back to the\nwaterfall!" },
  jasmine = { ask = "Um… Hello. Your\nhouse is lovely.\fWould you… battle\nwith me?",
    later = "Oh… That's fine.\nI'll wait.", win = "You are strong…\nas steel.",
    loss = "Oh! I won… Sorry.", after = "I should check on\nAMPHY. Bye…" },
  pryce = { ask = "Hm. A warm house.\nToo warm.\fLet's cool it\ndown with a\vbattle.",
    later = "Hm. I've waited\nlonger.", win = "Hmph. The ice\nthaws again.",
    loss = "Old ice still\nbites.", after = "Stay warm, child." },
  clair = { ask = "So this is where\nyou live.\fBattle me. I want\nto see how much\vyou've grown.",
    later = "Hmph. Don't keep\nme waiting.", win = "…Fine. You're\nstill the better.",
    loss = "See? I'm the\nbest!", after = "Don't slack off." },
  brock = { ask = "Hey! Rock-solid\nhouse you've got.\fHow about a\nfriendly battle?",
    later = "Sure thing. I'll\nwait.", win = "Solid as ever.\nGreat battle!",
    loss = "My rocks held\nfirm this time!", after = "Take care, now!" },
  misty = { ask = "So this is your\nplace! Not bad!\fCome on, let's\nbattle!",
    later = "Fine, I'll wait.\nDon't be long!", win = "Ugh! You splashed\nme again!",
    loss = "Ha! Water wins!", after = "Bye! Come swim at\nCERULEAN!" },
  lt_surge = { ask = "Hey, kid! Nice\nbase you got!\fReady for a\nshock?",
    later = "Roger that. I'll\nstand by.", win = "Whoa! You're\nelectrifying!",
    loss = "Ha! Zapped!", after = "Dismissed, kid!" },
  erika = { ask = "Oh my, what a\nlovely garden.\fWould you care\nfor a battle?",
    later = "Of course. I'll\nenjoy the flowers.", win = "Lovely… You\nbloom so well.",
    loss = "My flowers won\ntoday.", after = "I must go water\nmine. Farewell." },
  janine = { ask = "Surprise! You\ndidn't see me\vcome in, did you?\fBattle me!",
    later = "I'll hide until\nyou're ready.", win = "Ugh… Father would\nbe impressed.",
    loss = "Ninja victory!", after = "Poof! …I mean,\nbye!" },
  sabrina = { ask = "I knew you would\nbe home today.\fShall we battle?",
    later = "I know you'll\nsay yes later.", win = "I foresaw this…\nbut still.",
    loss = "As I saw it.", after = "Farewell." },
  blaine = { ask = "Hah! Nice place!\nHot enough?\fLet's heat things\nup! Battle!",
    later = "Hah! I'll warm up\nmeanwhile.", win = "Hah! You've still\ngot the fire!",
    loss = "Hah! Burned!", after = "Back to my\nvolcano!" },
  blue = { ask = "Yo! So this is\nyour place.\fCome on, show me\nwhat you've got!",
    later = "Tch. Don't make\nme wait.", win = "Tch… You're still\nthe best, huh?",
    loss = "Smell ya later!", after = "See ya. Don't get\nrusty." },
  laser = { ask = "Your house, huh?\nIt's quiet here.\fLet's make some\nnoise. Battle!",
    later = "I'll be right\nhere.", win = "Not bad at all.",
    loss = "Too slow!", after = "Don't fall\nbehind." },
}

Visitors.TEXT = {
  ask = "Battle?",
  bp = "{PLAYER} got\n%d BP!",
  item = "{PLAYER} received\n%s!",
  items = "{PLAYER} received\n%d %s!",
  toPc = "The bag is full,\nso it went to the\vPC.",
  agenda = "%s at home",
}

local function hash(...) return require(ROOT .. "challenge.Generated").hash(...) end
local function house() return require(ROOT .. "House") end

function Visitors.person(key)
  for _, p in ipairs(Visitors.PEOPLE) do if p.key == key then return p end end
end

-- ------------------------------------------------------------ the pool

-- `env`: owned, hof, event(n), scene(mapId), rivalDone(key).  The keys
-- unlocked, in the people's order.
-- `env` also: pokedex (the Pokedex is had), rivalStarted(key) (their first
-- battle won).
function Visitors.pool(env)
  local out = {}
  if not env.owned then return out end
  local on = {
    mom = true,
    elm = true,
    oak = env.pokedex ~= false,
    lyra = true,
    kurt = env.event(Visitors.EVENT.CLEARED_SLOWPOKE_WELL),
    bill = env.event(Visitors.EVENT.MET_BILL),
    silver = env.event(Visitors.EVENT.BEAT_RIVAL_IN_MT_MOON),
  }
  for _, l in ipairs(Visitors.LEADERS) do
    on[l[1]:lower()] = env.badge and env.badge(l[2]) or false
  end
  -- Not while they wait at Mt. Silver's summit.
  for _, k in ipairs({ "cap", "laser" }) do
    local started = env.rivalDone(k) or (env.rivalStarted and env.rivalStarted(k))
    on[k] = started and not (env.away and env.away(k)) or false
  end
  for _, p in ipairs(Visitors.PEOPLE) do
    if on[p.key] then out[#out + 1] = p.key end
  end
  return out
end

-- How `key` comes today: "gift", "friend" or "fight" (decision 14).
function Visitors.mode(key, env)
  if key == "silver" then return "fight" end
  local p = Visitors.person(key)
  if p and p.leader then return "fight" end
  if key == "lyra" then
    local final = env.event(Visitors.EVENT.DRAGON_PULSE) and env.scene("NEW_BARK_TOWN") == 2
    return final and "fight" or "friend"
  end
  if key == "cap" or key == "laser" then return env.rivalDone(key) and "fight" or "friend" end
  return "gift"
end

-- A person's group.
function Visitors.group(key)
  local p = Visitors.person(key)
  return p and p.group or "family"
end

-- The day's draw: a key or false (nobody).  `yesterday`: yesterday's
-- visitor's key, left out when anybody else can come.  By group, then by
-- person (decision 18): `visited(key)` answers whether somebody has come
-- before; while anyone in the pool never has, the draw is among them, in
-- a group that has them.
function Visitors.draw(day, trainerId, pool, yesterday, visited)
  local h = hash(day, trainerId, Visitors.SALT)
  if h % Visitors.EMPTY_ONE_IN == 0 then return false end
  local list = {}
  for _, k in ipairs(pool or {}) do
    if k ~= yesterday or #pool == 1 then list[#list + 1] = k end
  end
  -- One person in the pool, and it came yesterday: nobody today.
  if #list == 0 or (#pool == 1 and pool[1] == yesterday) then return false end
  if visited then
    local fresh = {}
    for _, k in ipairs(list) do if not visited(k) then fresh[#fresh + 1] = k end end
    if #fresh > 0 then list = fresh end
  end
  local groups, members = {}, {}
  for _, g in ipairs(Visitors.GROUPS) do members[g] = {} end
  for _, k in ipairs(list) do
    local g = Visitors.group(k)
    if not members[g] then members[g] = {} end
    if #members[g] == 0 then groups[#groups + 1] = g end
    table.insert(members[g], k)
  end
  local from = members[groups[hash(h, day, 1) % #groups + 1]]
  return from[hash(h, day, 2) % #from + 1]
end

-- Whether `key` has a visit in the guest book.
function Visitors.visited(save, key)
  local g = Visitors.guests(save)[key]
  return type(g) == "table" and (tonumber(g.visits) or 0) > 0
end

-- save.gleamingHouse.guests.
function Visitors.guests(save)
  local rec = house().record(save)
  if type(rec.guests) ~= "table" then rec.guests = {} end
  return rec.guests
end

function Visitors.guest(save, key)
  local g = Visitors.guests(save)
  if type(g[key]) ~= "table" then g[key] = { visits = 0, wins = 0, losses = 0 } end
  return g[key]
end

-- The day's visit: { key, done } (key false: nobody), drawn once a day.
function Visitors.today(save, day, trainerId, env)
  local DailyObjects = require(ROOT .. "DailyObjects")
  local daily = DailyObjects.daily(save)
  if type(daily.visitor) == "table" then return daily.visitor end
  local rec = house().record(save)
  local last = type(rec.lastVisitor) == "table" and rec.lastVisitor or {}
  local yesterday = last.day == day - 1 and last.key or nil
  local key = Visitors.draw(day, trainerId, Visitors.pool(env), yesterday,
    function(k) return Visitors.visited(save, k) end)
  daily.visitor = { key = key, day = day }
  if key then rec.lastVisitor = { day = day, key = key } end
  return daily.visitor
end

-- Who waits now: the key, or nil.
function Visitors.waiting(save, day, trainerId, env)
  local H = house()
  if not (H.owned(save) and H.on(save)) then return nil end
  local v = Visitors.today(save, day, trainerId, env)
  -- Once both have beaten Red they wait in the room with the invitation
  -- (RivalsFinale.lua), whoever the day's visitor was.
  if env.invites and env.invites() then return "invitation", v end
  if v.key and not v.done then return v.key, v end
  return nil
end

-- ------------------------------------------------------------ the fight

-- The starter the player took, for the ROM's rows: "totodile",
-- "chikorita" or "other".
function Visitors.starter(event)
  if event(Visitors.EVENT.GOT_TOTODILE) then return "totodile" end
  if event(Visitors.EVENT.GOT_CHIKORITA) then return "chikorita" end
  return "other"
end

-- The class and member a fighter loads: class id, class index (nil for a
-- ROM class: the routed data knows it), member number.  `last`: for Cap
-- and Laser, the last story battle fought (a friend's visit's battle);
-- nil for their last party.
function Visitors.trainerOf(p, event, redBeaten, last)
  if p.leader then
    return p.class, nil, redBeaten and Visitors.LEADER_MEMBER.after or Visitors.LEADER_MEMBER.before
  end
  if p.rival then
    local Rivals = require(ROOT .. "Rivals")
    local r = Rivals.byKey(p.rival)
    return r.class, r.index, last or #r.battles
  end
  return p.class, nil, p.rows[Visitors.starter(event)]
end

-- The levels raised: every level up by the amount that brings the party's
-- highest to `top` (never lowered), at most 100.  Answers the new levels.
function Visitors.scaled(levels, top)
  local high = 0
  for _, l in ipairs(levels) do high = math.max(high, l) end
  local delta = math.max(0, (top or 0) - high)
  local out = {}
  for i, l in ipairs(levels) do out[i] = math.min(100, l + delta) end
  return out, delta
end

-- The engine's loaded party, raised in place.  `restat(mon)`;
-- `evolve(mon, from, to)` (optional) turns a raised mon into what it grows
-- into on the way, as LEVEL SCALING's trainers do (Silver's Haunter raised
-- to 80 is a Gengar; gpicart's playtest, 2026-11-18).
function Visitors.raise(party, top, restat, evolve)
  local levels = {}
  for i, mon in ipairs(party or {}) do levels[i] = tonumber(mon.level) or 1 end
  local out, delta = Visitors.scaled(levels, top)
  if delta == 0 then return party, 0 end
  for i, mon in ipairs(party) do
    if evolve then evolve(mon, levels[i], out[i]) end
    -- The level it had: the visitor's items grow with it (TrainerBag.lua).
    if out[i] > levels[i] then mon.cartRaisedFrom = levels[i] end
    mon.level = out[i]
    mon.hp = nil
    if restat then restat(mon) end
    if mon.stats and mon.stats.hp then mon.hp = mon.stats.hp end
  end
  return party, delta
end

-- The visit counted.  `result`: "gift", "won", "lost".  Answers whether
-- it was the first win against that person.  `again`: the battle after a
-- friend's gift, the same visit (not counted twice).
function Visitors.done(save, key, result, again)
  local g = Visitors.guest(save, key)
  if not again then g.visits = (g.visits or 0) + 1 end
  local first = false
  if result == "won" then
    g.wins = (g.wins or 0) + 1
    if not g.firstWin then
      g.firstWin = true
      first = true
    end
  elseif result == "lost" then
    g.losses = (g.losses or 0) + 1
  end
  return first
end

-- ------------------------------------------------------------ the first win

-- The first win against a person brings a decoration not
-- owned yet (Mystery Gift's set, MysteryGift.decoByFlag), picked from the
-- trainer id and the person; with every one owned, a Rare Candy.
-- `unowned`: the flags not owned yet, in order.  Answers { kind = "deco",
-- flag } or { kind = "item", item }.
function Visitors.prize(key, trainerId, unowned)
  if unowned and #unowned > 0 then
    local n = 0
    for i, p in ipairs(Visitors.PEOPLE) do if p.key == key then n = i end end
    return { kind = "deco", flag = unowned[hash(trainerId, Visitors.SALT, 11, n) % #unowned + 1] }
  end
  return { kind = "item", item = "RARE_CANDY" }
end

Visitors.TEXT_PRIZE = {
  deco = "%s\nwas sent home!",
  item = "{PLAYER} received\n%s!",
}

-- The prize given in the running game: `g` the game, `env.giveItem`.
-- Answers the prize.
function Visitors.givePrize(g, vm, key, giveItem)
  local events = g and g.world and g.world.events
  local Gift = require(ROOT .. "MysteryGift")
  local byFlag, Decorations, flags = Gift.decoByFlag()
  local unowned = {}
  for _, flag in ipairs(flags) do
    if not (events and events:get(flag)) then unowned[#unowned + 1] = flag end
  end
  local tid = tonumber(((g.save or {}).player or {}).id) or 0
  local prize = Visitors.prize(key, tid, unowned)
  if prize.kind == "deco" then
    local id = byFlag[prize.flag]
    if events and id and Decorations.give(events, id) then
      prize.name = Decorations.name(id)
      vm:showRaw(Visitors.TEXT_PRIZE.deco:format(prize.name))
      return prize
    end
    prize = { kind = "item", item = "RARE_CANDY" }
  end
  local name = giveItem and giveItem(prize.item, 1) or prize.item
  prize.name = name
  vm:showRaw((Visitors.TEXT_PRIZE.item:format(name):gsub("{PLAYER}", Visitors.playerName(g.save))))
  return prize
end

-- ------------------------------------------------------------ the gifts

local function tierOf(tiers, n)
  for _, t in ipairs(tiers) do
    if not t.below or (n or 0) < t.below then return t end
  end
  return tiers[#tiers]
end

-- A RARE_BERRY row made a Berry.
local function rareBerry(item, h)
  if item ~= "RARE_BERRY" then return item end
  return Visitors.RARE_BERRIES[hash(h, 5) % #Visitors.RARE_BERRIES + 1]
end

-- What a visitor brings on `day`: { item, count, more = { { item, count,
-- apricorn } } } (`apricorn`: an Apricorn Box index, not an item).  `ctx`:
-- hof, badges, caught (the Pokedex's), mode ("friend" for a friend's
-- visit).
function Visitors.gift(key, day, trainerId, ctx)
  ctx = ctx or {}
  local h = hash(day, trainerId, Visitors.SALT, 7)
  if key == "mom" then
    return { item = Visitors.BERRIES[h % #Visitors.BERRIES + 1], count = 3 }
  end
  if key == "elm" then
    if ctx.hof == false then
      local row = Visitors.ELM_EARLY[hash(h, 2) % #Visitors.ELM_EARLY + 1]
      return { item = rareBerry(row[1], h), count = row[2] }
    end
    if h % 5 == 0 then return { item = "RARE_CANDY", count = 1 } end
    return { item = Visitors.ELM_ITEMS[hash(h, 2) % #Visitors.ELM_ITEMS + 1], count = 1 }
  end
  if key == "oak" then
    local t = tierOf(Visitors.OAK_TIERS, ctx.caught)
    local out = { item = t.item, count = 5 }
    if t.rare then out.more = { { item = t.rare[hash(h, 3) % #t.rare + 1], count = 2 } } end
    return out
  end
  if key == "kurt" then
    local n = #Visitors.KURT_BALLS
    local ball = hash(h, 4) % n + 1
    local apricorn = (ball + hash(h, 6) % (n - 1)) % n + 1
    return { item = Visitors.KURT_BALLS[ball], count = 3, more = { { apricorn = apricorn, count = 3 } } }
  end
  if key == "bill" then
    return { item = Visitors.STONES[hash(h, 8) % #Visitors.STONES + 1], count = 1 }
  end
  local tiers = Visitors.FRIEND_GIFTS[key]
  if tiers then
    local t = tierOf(tiers, ctx.badges)
    local row = t.items[hash(h, 10) % #t.items + 1]
    return { item = rareBerry(row[1], h), count = row[2] }
  end
  return { item = "POTION", count = 1 }
end

-- A line with {N}.
local function withN(text, n) return (text:gsub("{N}", tostring(n or 0))) end

-- The day's line for a gift visitor.
function Visitors.giftLine(key, day, trainerId)
  local lines = Visitors.LINES[key]
  return lines[hash(day, trainerId, Visitors.SALT, 9) % #lines + 1]
end

function Visitors.playerName(save)
  local name = type(save) == "table" and type(save.player) == "table" and save.player.name
  return (tostring(name or "PLAYER"):gsub("%%", "%%%%"))
end

-- ------------------------------------------------------------ the scene

-- The visitor warps out (DailyObjects.teleportOut), as the wanderer does.
function Visitors.leave(vm, run, env)
  require(ROOT .. "DailyObjects").teleportOut(vm, run, env.world)
end

Visitors.state = {}

-- `env`: save, day, trainerId, pool (the pool env), giveItem(item, count)
-- -> name, toPc; yesNo(text); heal(); data; playerTop(); setLines(win,
-- loss); firstWin(key) (PR 4).
function Visitors.scene(vm, run, env)
  local save = env.save
  local key, v = Visitors.waiting(save, env.day, env.trainerId, env.pool)
  if not key or key == "invitation" then return "gone" end
  local p = Visitors.person(key)
  local T = Visitors.TEXT
  -- The visitor's own lines wear the name tab (ui/SpeakerTab.lua); the
  -- narration ("{PLAYER} received…") does not.
  local tab = require(ROOT .. "ui.SpeakerTab")
  local function says(fn, ...) return tab.as(p.tab, fn, ...) end
  local function line(text) return says(vm.showRaw, vm, text) end
  run("faceplayer", {})
  local mode = Visitors.mode(key, env.pool)
  -- Cap and Laser as friends: the gift, then a battle asked (once the
  -- gift is given, talking again only asks).
  local friendFight = mode == "friend" and Visitors.LINES.friendAsk[key] ~= nil
  if mode ~= "fight" and not (friendFight and v.gifted) then
    local ctx = { hof = env.pool.hof, badges = env.badges, caught = env.caught }
    local NL = Visitors.LINES[key]
    if mode == "friend" then
      local F = Visitors.LINES.friend[key]
      line(withN(F.hello, env.badges))
      line(F.gift)
    elseif key == "oak" then
      line(NL.hello)
      line(withN(NL.rate, env.caught))
      line(NL.gift)
    elseif key == "kurt" or key == "bill" then
      line(NL.hello)
      line(NL.gift)
    else
      line(Visitors.giftLine(key, env.day, env.trainerId))
    end
    local g = Visitors.gift(key, env.day, env.trainerId, ctx)
    local rows = { { item = g.item, count = g.count } }
    for _, m in ipairs(g.more or {}) do rows[#rows + 1] = m end
    local anyPc = false
    for _, r in ipairs(rows) do
      local name, toPc
      if r.apricorn then
        name = env.giveApricorn and env.giveApricorn(r.apricorn, r.count) or "APRICORN"
      else
        name, toPc = env.giveItem(r.item, r.count)
      end
      local text = r.count > 1 and T.items:format(r.count, name) or T.item:format(name)
      vm:showRaw((text:gsub("{PLAYER}", Visitors.playerName(save))))
      if env.itemSfx then env.itemSfx() end
      anyPc = anyPc or toPc
    end
    if anyPc then vm:showRaw(T.toPc) end
    Visitors.done(save, key, "gift")
    if friendFight then v.gifted = true end
  end
  if mode ~= "fight" and not friendFight then
    v.done = true
    run("closetext", {})
    Visitors.leave(vm, run, env)
    return mode
  end
  local L = Visitors.LINES[key]
  -- The lines after the finale.
  local ask = friendFight and Visitors.LINES.friendAsk[key]
    or Visitors.finale and Visitors.finale.askLine(save, key) or L.ask
  if not says(env.yesNo, ask) then
    line(L.later)
    return "later"
  end
  run("closetext", {})
  local last = friendFight and env.pool.rivalLast and env.pool.rivalLast(key) or nil
  local classId, index, member = Visitors.trainerOf(p, env.pool.event, env.pool.redBeaten, last)
  local class = env.data and env.data.trainers and env.data.trainers.classes
    and env.data.trainers.classes[classId] or {}
  index = index or class.index
  if not (index and member) then return "gone" end
  v.done = true
  if env.setLines then env.setLines(L.win, L.loss) end
  -- A leader's battle pays BP alone (decision 17): no money.
  Visitors.state.fight = { top = env.playerTop(), noMoney = p.leader or nil }
  run("winlosstext", { winText = Visitors.TEXT_WIN, lossText = Visitors.TEXT_LOSS,
    args = { Visitors.TEXT_WIN, Visitors.TEXT_LOSS } })
  run("loadtrainer", { class = index, member = member, args = { index, member } })
  run("loadvar", { args = { Visitors.VAR_BATTLETYPE, Visitors.BATTLETYPE_CANLOSE } })
  run("startbattle", {})
  Visitors.state.fight = nil
  if vm.aborted then return "aborted" end
  local lost = vm.battleOutcome == "lose"
  run(lost and "reloadmap" or "reloadmapafterbattle", {})
  if vm.aborted then return "aborted" end
  if env.heal then env.heal() end
  run("opentext", {})
  local result = lost and "lost" or "won"
  local first = Visitors.done(save, key, result, friendFight)
  if not lost then
    save.cartBattlePoints = math.min(65535, (tonumber(save.cartBattlePoints) or 0) + Visitors.BP)
    vm:showRaw((T.bp:format(Visitors.BP):gsub("{PLAYER}", Visitors.playerName(save))))
    -- No decoration for a leader: sixteen more would empty the Mystery
    -- Gift's list (decision 17).
    if first and env.firstWin and not p.leader then env.firstWin(key) end
  end
  line(L.after)
  run("closetext", {})
  Visitors.leave(vm, run, env)
  return result
end

-- ------------------------------------------------------------ the wiring

-- The Pokedex's caught count.
function Visitors.caughtCount(save)
  local n = 0
  for _, has in pairs(save and save.pokedex and save.pokedex.caught or {}) do if has then n = n + 1 end end
  return n
end

function Visitors.poolEnv(game)
  local save = game and game.save
  local world = game and game.world
  local events = world and world.events
  local DailyObjects = require(ROOT .. "DailyObjects")
  local Rivals = require(ROOT .. "Rivals")
  return {
    owned = house().owned(save),
    hof = DailyObjects.hofEntered(save),
    event = function(n) return events ~= nil and events:get(n) and true or false end,
    scene = function(mapId)
      local scenes = world and world.mapScenes or (save and save.mapScenes) or {}
      return tonumber(scenes[mapId]) or 0
    end,
    rivalDone = function(k)
      local r = Rivals.byKey(k)
      return r ~= nil and Rivals.won(save, r, #r.battles)
    end,
    rivalStarted = function(k)
      local r = Rivals.byKey(k)
      return r ~= nil and Rivals.won(save, r, 1)
    end,
    -- The last story battle fought against him: its number, or nil.
    rivalLast = function(k)
      local r = Rivals.byKey(k)
      if not r then return nil end
      for n = #r.battles, 1, -1 do
        if Rivals.won(save, r, n) then return n end
      end
    end,
    pokedex = type(save) == "table" and save.pokedexReceived == true,
    badge = function(name)
      local player = type(save) == "table" and save.player or {}
      return ((player.badges or {})[name] or (player.kantoBadges or {})[name]) and true or false
    end,
    redBeaten = type(save) == "table" and save.gleamingRedBeaten and true or false,
    away = function(k) return Visitors.finale ~= nil and Visitors.finale.away(game, k) end,
    invites = function() return Visitors.finale ~= nil and Visitors.finale.invites(game) end,
  }
end

local function waitingFor(game)
  local DailyObjects = require(ROOT .. "DailyObjects")
  local save = game and game.save
  if not save then return nil end
  return Visitors.waiting(save, DailyObjects.today(), DailyObjects.trainerId(save), Visitors.poolEnv(game))
end
Visitors.waitingFor = waitingFor

function Visitors.object(world, mapId)
  if mapId ~= house().ROOM then return nil end
  local game = world and world.game
  local key = waitingFor(game)
  if not key then return nil end
  if key == "invitation" then return Visitors.finale.roomObjects(game) end
  local p = Visitors.person(key)
  local sprite = p.sprite
  if p.rival then sprite = require(ROOT .. "Rivals").byKey(p.rival).sprite end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  return DailyObjects.object({ x = Visitors.CELL[1], y = Visitors.CELL[2], sprite = sprite,
    movement = "STANDING_DOWN", scriptKey = Visitors.SCRIPT, tag = Visitors.TAG }, sprites)
end

function Visitors.agendaRows(game)
  local key = waitingFor(game)
  if not key then return {} end
  local town = require(ROOT .. "House").TOWN
  local who = key == "invitation" and "Cap & Laser" or Visitors.person(key).name
  return { { icon = "visitor", title = "Visitor", detail = Visitors.TEXT.agenda:format(who), map = town } }
end

-- A rematch waiting in the room starts on the player's first step there,
-- wherever it is (gpicart's playtest, 2026-11-17: the player could walk past
-- a visitor and never be asked): the visitor who fights notices the player,
-- walks up and asks; on the invitation's day, Cap notices the player and
-- the invitation plays.  Mom's and Elm's visits still wait to be talked to.
-- Once each time the player comes into the room (StepEvents.once).
function Visitors.stepStart(world)
  if not (world and world.map and world.map.id == house().ROOM) then return false end
  local key = waitingFor(world.game)
  if not key then return false end
  local tag, script, walk = Visitors.TAG, Visitors.SCRIPT, true
  if key == "invitation" then
    tag, script, walk = Visitors.finale.TAG .. ":room:cap", Visitors.finale.ROOM_SCRIPT, false
  elseif Visitors.mode(key, Visitors.poolEnv(world.game)) ~= "fight" then
    return false
  end
  local StepEvents = require(ROOT .. "StepEvents")
  if StepEvents.fired("housevisitor") then return false end
  for i, obj in ipairs(world.map.def and world.map.def.objects or {}) do
    if obj.cartDaily == tag then
      StepEvents.once("housevisitor")
      return require(ROOT .. "Rivals").startWalkIn(world, obj.index or i, script, walk)
    end
  end
  return false
end

-- The evolve step of Visitors.raise on the engine's data: Scaling.evolve
-- with the trainer rules (catch-up, the fixed targets), the species, name,
-- types and gender of the new one; the moves stay the visitor's own.
function Visitors.evolver(data, classId, memberId)
  if type(data) ~= "table" or type(data.pokemon) ~= "table" then return nil end
  local Scaling = require(ROOT .. "battle.Scaling")
  local seed = Scaling.trainerSeed({ class = tonumber(classId) or 0, member = memberId })
  return function(mon, from, to)
    local species = Scaling.evolve(data.pokemon, mon.species, from, to, {
      item = mon.item, form = mon.form, trainer = true, seed = seed, stats = mon.stats })
    local def = data.pokemon[species]
    if species == mon.species or not def then return end
    local Mon = require("src.battle.gen2.Mon")
    local Forms = require(ROOT .. "Forms")
    local form = Forms.of(mon)
    if form and not Forms.record(species, form) then Forms.set(mon, nil) end
    local before = mon.species
    mon.species, mon.name, mon.types = species, def.name or species, def.types
    Forms.syncTypes(data, mon)
    mon.gender = Mon.gender(def, mon.dvs, { species = species, level = to })
    mon.cartScaledEvolved = before
  end
end

function Visitors.apply(mod, link, Log)
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register(Visitors.TAG, Visitors.object)
  local StepEvents = require(ROOT .. "StepEvents")
  StepEvents.install()
  StepEvents.register("housevisitor", function(world) return Visitors.stepStart(world) end)
  local game = mod.game
  local d = game and game.data
  if d and d.gen2Scripts then
    d.gen2Scripts[Visitors.SCRIPT] = { { op = "opentext" }, { op = Visitors.OP }, { op = "closetext" }, { op = "end" } }
  end
  local Identity = require(ROOT .. "battle.Identity")
  -- A leader's battle: no money (decision 17).
  local okB, Battle = pcall(require, "src.battle.gen2.Battle")
  if okB and type(Battle) == "table" and Battle.awardPrizeMoney then
    local Patch = require(ROOT .. "Patch")
    local award = Patch.original(Battle, "awardPrizeMoney")
    Patch.wrap(Battle, "awardPrizeMoney", function(self, ...)
      local f = Visitors.state.fight
      if f and f.noMoney then return nil end
      return award(self, ...)
    end)
  end
  mod.hooks:wrap("trainer.party", function(nextFn, classId, memberId, party)
    local out = nextFn(classId, memberId, party)
    local f = Visitors.state.fight
    if f and type(out) == "table" then
      local g = mod.game
      local _, delta = Visitors.raise(out, f.top, function(mon) Identity.restat(mon, g and g.data) end,
        Visitors.evolver(g and g.data, classId, memberId))
      Visitors.state.raised = delta
    end
    return out
  end, HookOrder.of("trainer.party", "HouseVisitors"))
  local Agenda = require(ROOT .. "ui.Agenda")
  Agenda.sources[#Agenda.sources + 1] = function()
    return { you = Visitors.agendaRows(mod.game) }
  end
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  local Items = require(ROOT .. "Items")
  local Wanderer = require(ROOT .. "Wanderer")
  if link and link.OWN then
    link.OWN[Visitors.OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local world = g and g.world
      if not (vm and world and g.save) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local S = require("src.script.gen2.Specials").shared
      local function giveItem(item, count)
        local Bag = require("src.inventory.Bag")
        local id = Items.engineId(item)
        local def = g.data and g.data.items and g.data.items[id]
        local name = (def and def.name) or item
        if Bag.add(g.save, id, count, g.data) then return name, false end
        Bag.pcAdd(g.save, id, count, g.data)
        return name, true
      end
      Visitors.state.last = Visitors.scene(vm, run, {
        save = g.save, data = g.data, world = world,
        day = DailyObjects.today(), trainerId = DailyObjects.trainerId(g.save),
        pool = Visitors.poolEnv(g),
        badges = require(ROOT .. "HouseServices").progress(g.save).badges,
        caught = Visitors.caughtCount(g.save),
        giveApricorn = function(n, count)
          local ApricornBox = require(ROOT .. "ApricornBox")
          ApricornBox.add(g.save, n, count)
          local Specials = require(ROOT .. "Specials")
          local names = Specials.state and Specials.state.apricornNames
          local name = (names and names[n]) or require(ROOT .. "Garden").APRICORN_NAMES[n]
          return ApricornBox.plural(name, count)
        end,
        playerTop = function() return Wanderer.partyLevel(g.save.party) end,
        yesNo = function(text)
          S.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        heal = function() if world.healParty then world:healParty() end end,
        setLines = function(win, loss)
          if g.data and g.data.gen2Text then
            g.data.gen2Text[Visitors.TEXT_WIN] = win .. "{DONE}"
            g.data.gen2Text[Visitors.TEXT_LOSS] = loss .. "{DONE}"
          end
        end,
        giveItem = giveItem,
        -- The gift's jingle with its line, before the visitor warps out.
        itemSfx = function() if penv.sfx then penv.sfx("Sfx_Item") end end,
        firstWin = function(key)
          Visitors.state.prize = Visitors.givePrize(g, vm, key, giveItem)
          if penv.sfx then penv.sfx("Sfx_Item") end
        end,
      })
      return nil
    end
  end
  if Log then Log.say("house visitors: one a day from %d people in %d groups", #Visitors.PEOPLE, #Visitors.GROUPS) end
  return true
end

return Visitors
