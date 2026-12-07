-- The house's services.
--
-- Not Polished's: the cart's.  The basement of the house (House.lua,
-- CART_HOUSE_B1F) has two fixed places, each empty until its upgrade is
-- bought from the estate agent in Goldenrod's Dept. Store 1F:
--
--   * the catalogue (six badges, Johto's and Kanto's counted, ¥10,000): a
--     clerk with a mart of the cart's.  The stock is the union of what the
--     towns' ordinary Poke Marts sell, read from the ROM's mart lists, each
--     item from the badge count at which its first mart can be reached
--     (HouseServices.CATALOGUE).  ROM prices.  No TMs, no evolution stones,
--     no mail.  He asks for a row first (RECOVERY, POKé BALLS, OTHER;
--     HouseServices.SHOP_ROWS) and the mart opens on that row alone;
--   * the trainer (the Hall of Fame, ¥25,000): HYPER TRAIN is Mr. Hyper's
--     brother's service (one cap trains every stat; he sells no caps;
--     with CASUAL his BUY sells the Ability Capsule and Patch, ¥1000 each),
--     EFFORT is Mr. Efficient's (¥500, the EV editor), NICKNAME the Name
--     Rater's, MINT TEA the Flower Shop's tea (¥500 a cup, the nature
--     picked; gpicart, 2026-11-23).  His EGG MOVE row went to the Tutor Master.  Both are
--     GoldenrodPeople's own functions: the house adds no cheaper or stronger
--     version of anything.  Phase 30: HYPER TRAIN takes a Gold Bottle Cap,
--     or with CASUAL any cap (GoldCap.lua); with CASUAL the trainer comes
--     free (Services.casualTrainer), and stays when CASUAL goes off;
--   * the TM counter (four badges, ¥7,500; phase 26, PR 4, gpicart's): every
--     TM, no HMs, one of each as Polished's TM counters sell them, the list
--     growing with the badges (HouseServices.tmStock).  Polished's counters
--     sell 16 of the 75: those at the ROM's price, from the badge count of
--     their counter (Goldenrod's 5F two, Celadon's 3F eight).  The other 59
--     have no price in the ROM, so the move's power sets the badges and the
--     price (HouseServices.TM_TIERS);
--   * the Tutor Master (the house's four badges, ¥7,500;
--     docs/dev/tutor-master-plan.md): TutorMaster.lua.  Tutor moves by
--     badge and Egg moves, free;
--   * the record player (from the start, ¥2,000;
--     docs/dev/record-player-plan.md): no person, a floor piece of the
--     room's (HouseDecor.CART_PIECES) that picks the house's music
--     (HouseMusic.lua).
--
-- save.gleamingHouse.upgrades = { shop = true, trainer = true, tms = true,
-- tutor = true, record = true, ... }.
--
-- Mechanisms: the agent's talk in House.lua asks HouseServices.talkAgent
-- once the house is owned; the two people through DailyObjects, with
-- one-command scripts; the catalogue a mart of a list of the cart's past
-- Polished's (MART, staged as the cap shop's), its list written for the
-- row picked just before it opens.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseServices"):gsub("HouseServices$", "")

local Services = {}

Services.OP = "cart_house_services"
Services.PREFIX = "cart:houseservices:"
-- Past Polished's 0..43 and the stone clerk's 200 and the cap shop's 201.
Services.MART = 202
-- The TM counter's (PR 4).
Services.MART_TMS = 203
-- The trainer's BUY with CASUAL (gpicart, 2026-11-18): the Ability Capsule
-- and the Ability Patch at their ROM price, as Mr. Hyper's brother sells them.
Services.MART_ABILITY = 204
Services.ABILITY_ITEMS = { "ABILITY_CAP", "ABILITYPATCH" }

Services.UPGRADES = {
  shop = { badges = 6, price = 10000, label = "CATALOGUE" },
  trainer = { hof = true, price = 25000, label = "TRAINER" },
  tms = { badges = 4, price = 7500, label = "TM COUNTER" },
  -- The practice dummy (HouseDummy.lua).
  dummy = { badges = 3, price = 5000, label = "DUMMY" },
  -- Four more plots (Garden.lua).  No person.
  garden = { badges = 5, price = 5000, label = "GARDEN" },
  -- A Day Care of the house's own (HouseDayCare.lua), a
  -- second basement under the first (2026-11-18; a person in the lot before).  Route 34's is already behind the player
  -- at three.
  daycare = { badges = 3, price = 7500, label = "DAY CARE" },
  -- The Tutor Master (TutorMaster.lua): the house's own four badges, no
  -- milestone of his own.
  tutor = { badges = 4, price = 7500, label = "TUTOR MASTER" },
  -- The record player (docs/dev/record-player-plan.md): no person, a
  -- floor piece of the room's (HouseDecor.CART_PIECES), from the start.
  record = { badges = 0, price = 2000, label = "RECORD PLAYER" },
  -- docs/dev/house-life-plan.md, decisions 1 to 3: two more rows' worth
  -- for the catalogue clerk, each needing the clerk.  BOUTIQUE adds STONES
  -- and HELD ITEMS, CANDY adds CANDY.
  boutique = { badges = 6, price = 10000, label = "BOUTIQUE", needs = "shop" },
  -- The gardener (docs/dev/house-life-plan.md, decisions 5 and 6;
  -- Garden.lua): a person in the yard by the field.
  gardener = { badges = 5, price = 5000, label = "GARDENER" },
  candy = { badges = 7, price = 10000, label = "CANDY", needs = "shop" },
  -- The garden pen's levels (docs/dev/garden-pen-plan.md, decisions 13-15;
  -- GardenPen.lua): its chances and its looks, each needing the one
  -- before.  No milestone (gpicart, 2026-11-27): the visitors' species
  -- already follow the badges, the levels only change the chances.
  pen1 = { badges = 0, price = 10000, label = "PEN LVL 1" },
  pen2 = { badges = 0, price = 15000, label = "PEN LVL 2", needs = "pen1" },
  pen3 = { badges = 0, price = 20000, label = "PEN LVL 3", needs = "pen2" },
}
-- The two clerk upgrades come last, so the agent's "later" line still
-- names the catalogue and the trainer first.
Services.ORDER = { "record", "dummy", "daycare", "garden", "shop", "tms", "trainer", "tutor", "gardener", "boutique", "candy",
  "pen1", "pen2", "pen3" }

Services.PEOPLE = {
  shop = { sprite = "SPRITE_CLERK" },
  trainer = { sprite = "SPRITE_ACE_TRAINER_M" },
  tms = { sprite = "SPRITE_SUPER_NERD" },
  dummy = { sprite = "SPRITE_WEIRD_TREE" },
  -- The Tutor Master wears the move tutors' sprite, in purple (TutorSprite.lua).
  tutor = { sprite = require(ROOT .. "TutorSprite").NAME },
}

-- The TM counter (PR 4).  Polished's own TM counters, with the badge count
-- from which each is reached.
Services.TM_MARTS = {
  { mart = "MART_GOLDENROD_5F_TM", badges = 2 },
  { mart = "MART_CELADON_3F_TM", badges = 8 },
}
-- A TM no counter sells: by the move's power (0, a status move; 1, a
-- power the battle works out), the first tier whose `upTo` it fits.
Services.TM_TIERS = {
  { upTo = 70, status = false, badges = 4, price = 10000 },
  { upTo = 85, status = true, badges = 8, price = 20000 },
  { upTo = 100, badges = 12, price = 30000 },
  { upTo = math.huge, badges = 16, price = 50000 },
}
-- A move whose listed power is not what it hits for: the counter prices it
-- by this one.  Triple Axel is listed at 20 and hits 20, 40 and 60 (up to
-- 120, if no hit misses): priced as 100, twelve badges.
Services.TM_POWER = { TRIPLE_AXEL = 100 }

-- The catalogue: the towns' marts, each with the badge count from which it
-- can be reached (Johto's gyms in order, then Kanto from the League on).
-- Left out: Mahogany's (the Rocket shop, then held items), the Dept.
-- Stores' upper floors but Goldenrod's 3F (vitamins, TMs, stones), Cianwood's
-- pharmacy, the Harbor, the Underground, Mt. Moon's, Silph Co.'s, the
-- islands' and the BP marts.
Services.CATALOGUE = {
  { mart = "MART_CHERRYGROVE_DEX", badges = 0 },
  { mart = "MART_VIOLET", badges = 0 },
  { mart = "MART_AZALEA", badges = 1 },
  { mart = "MART_GOLDENROD_2F_1", badges = 2 },
  { mart = "MART_GOLDENROD_2F_2", badges = 2 },
  -- The X items (gpicart, 2026-11-26: OTHER did not grow with the badges;
  -- the town marts sell X Attack, Defend and Speed alone, and Dire Hit from
  -- Kanto).  Goldenrod's 3F has all six, Dire Hit and Guard Spec.
  { mart = "MART_GOLDENROD_3F", badges = 2 },
  -- Ether and Elixir (gpicart, 2026-11-26); the Harbor's herbs go to the
  -- HELD ITEMS row (Services.HELD_MORE), not here.
  { mart = "MART_GOLDENROD_HARBOR", badges = 6 },
  { mart = "MART_ECRUTEAK", badges = 3 },
  { mart = "MART_OLIVINE", badges = 4 },
  { mart = "MART_BLACKTHORN", badges = 7 },
  { mart = "MART_INDIGO_PLATEAU", badges = 8 },
  { mart = "MART_VERMILION", badges = 8 },
  { mart = "MART_SAFFRON", badges = 8 },
  { mart = "MART_LAVENDER", badges = 8 },
  { mart = "MART_CERULEAN", badges = 8 },
  { mart = "MART_CELADON_2F_1", badges = 8 },
  { mart = "MART_CELADON_2F_2", badges = 8 },
  { mart = "MART_FUCHSIA", badges = 8 },
  { mart = "MART_PEWTER", badges = 8 },
  { mart = "MART_VIRIDIAN", badges = 8 },
}
-- The catalogue's rows (gpicart, 2026-11-25): talking to the clerk asks
-- which row first, and the mart opens on that row's items alone, in this
-- order (the most useful first).  An item on sale that no row names goes
-- to the last row, after the named ones.  A row with nothing on sale yet
-- is not offered.
Services.SHOP_ROWS = {
  { label = "RECOVERY", items = { "FULL_RESTORE", "MAX_POTION", "HYPER_POTION", "SUPER_POTION", "POTION",
    "MAX_REVIVE", "REVIVE", "FULL_HEAL", "PARALYZEHEAL", "AWAKENING", "BURN_HEAL", "ANTIDOTE", "ICE_HEAL",
    "MAX_ELIXIR", "ELIXIR", "MAX_ETHER", "ETHER" } },
  { label = "Poké Balls", items = { "ULTRA_BALL", "GREAT_BALL", "POKE_BALL", "QUICK_BALL", "DUSK_BALL",
    "TIMER_BALL", "REPEAT_BALL", "HEAL_BALL", "NET_BALL", "NEST_BALL", "DIVE_BALL", "LUXURY_BALL" } },
  { label = "OTHER", items = { "MAX_REPEL", "SUPER_REPEL", "REPEL", "ESCAPE_ROPE", "EXP_SHARE", "X_ATTACK",
    "X_SP_ATK", "X_SPEED", "X_DEFEND", "X_SP_DEF", "X_ACCURACY", "DIRE_HIT", "GUARD_SPEC", "POKE_DOLL",
    "CHARCOAL" } },
}

-- The clerk's rows from the upgrades (docs/dev/house-life-plan.md,
-- decisions 1 to 3), after the catalogue's own.
--
-- CANDY: Rare Candy at the Underground market's ¥4,800 (UndergroundMarket
-- .POOL), three a day before the Hall of Fame (save.gleamingDaily
-- .rareCandy counts the day's), unlimited after; the five Exp. Candies at
-- the candy man's prices (ExpCandyShopData, read from the ROM into their
-- item records: XS ¥100, S ¥800, M ¥3,000, L ¥10,000, XL ¥30,000), never
-- limited.  They go into the Candy Jar (CandyJar.lua), which the clerk
-- hands over the first time if the bag has none.
Services.CANDY_LABEL = "CANDY"
Services.CANDY_ITEMS = { "RARE_CANDY", "EXP_CANDY_XS", "EXP_CANDY_S", "EXP_CANDY_M", "EXP_CANDY_L", "EXP_CANDY_XL" }
Services.RARE_CANDY = "RARE_CANDY"
Services.RARE_CANDY_PRICE = 4800
Services.RARE_CANDY_DAILY = 3
Services.CANDY_JAR = "CANDY_JAR"
-- BOUTIQUE: the stone clerk's nine (GoldenrodPeople.STONES, at their ROM
-- price) and the held items DIFFICULTY Hard's marts sell
-- (battle/challenge/Marts.TIERS), each from the badge count at which
-- those marts sell it, at Polished's prices.  On every difficulty: the
-- row is the upgrade's, not Hard's.
Services.STONES_LABEL = "STONES"
Services.HELD_LABEL = "HELD ITEMS"

-- The held items the game's other money marts sell (gpicart, 2026-11-26:
-- the row had far fewer than the game), from the badge count at which the
-- mart is reached: Goldenrod Harbor's herbs at six (as Hard's tier there),
-- Mahogany's second list (after the Rocket hideout) at seven, Shamouti's
-- two shops (the Orange Islands, after the League) at eight.  The BP marts'
-- items stay theirs.
Services.HELD_MORE = {
  { badges = 6, items = { "MIRROR_HERB", "DESTINY_KNOT" } },
  { badges = 7, items = { "AIR_BALLOON", "QUICK_CLAW", "KINGS_ROCK" } },
  { badges = 8, items = { "MENTAL_HERB", "POWER_HERB", "WHITE_HERB", "BIG_ROOT", "DAMP_ROCK", "HEAT_ROCK",
    "SMOOTH_ROCK", "ICY_ROCK", "LIGHT_CLAY" } },
}

-- The held items on sale at `badges`, in the tiers' order.
function Services.heldStock(badges)
  local Marts = require(ROOT .. "battle.challenge.Marts")
  local out, seen = {}, {}
  local tiers = {}
  for _, tier in ipairs(Marts.TIERS) do tiers[#tiers + 1] = tier end
  for _, tier in ipairs(Services.HELD_MORE) do tiers[#tiers + 1] = tier end
  for _, tier in ipairs(tiers) do
    if (badges or 0) >= tier.badges then
      for _, id in ipairs(tier.items) do
        if not seen[id] then
          seen[id] = true
          out[#out + 1] = id
        end
      end
    end
  end
  return out
end

-- How many Rare Candies are left today: nil when there is no limit (the
-- Hall of Fame entered).
function Services.rareCandyLeft(save, hof)
  if hof then return nil end
  local d = type(save) == "table" and type(save.gleamingDaily) == "table" and save.gleamingDaily or {}
  return math.max(0, Services.RARE_CANDY_DAILY - (tonumber(d.rareCandy) or 0))
end

-- `n` Rare Candies bought today.
function Services.rareCandyBought(save, n)
  if type(save) ~= "table" then return end
  if type(save.gleamingDaily) ~= "table" then save.gleamingDaily = {} end
  save.gleamingDaily.rareCandy = (tonumber(save.gleamingDaily.rareCandy) or 0) + (n or 0)
end

-- The upgrades' rows for `save` at `badges`: { { label, items, prices } },
-- `prices` the rows' own prices by Polished id (the rest are the items'
-- records').
function Services.upgradeRows(save, badges)
  local out = {}
  if Services.has(save, "candy") then
    local items = {}
    for i, id in ipairs(Services.CANDY_ITEMS) do items[i] = id end
    out[#out + 1] = { label = Services.CANDY_LABEL, items = items, candy = true,
      prices = { [Services.RARE_CANDY] = Services.RARE_CANDY_PRICE } }
  end
  if Services.has(save, "boutique") then
    local People = require(ROOT .. "GoldenrodPeople")
    local stones = {}
    for i, id in ipairs(People.STONES) do stones[i] = id end
    out[#out + 1] = { label = Services.STONES_LABEL, items = stones }
    local held = Services.heldStock(badges)
    if #held > 0 then out[#out + 1] = { label = Services.HELD_LABEL, items = held } end
  end
  return out
end

-- Every row the clerk offers: the catalogue's, then the upgrades'.
function Services.clerkRows(stock, save, badges)
  local rows = Services.shopRows(stock)
  for _, row in ipairs(Services.upgradeRows(save, badges)) do rows[#rows + 1] = row end
  return rows
end

-- Items never in the catalogue, whatever mart sells them.
Services.NEVER = {
  LEAF_STONE = true, FIRE_STONE = true, WATER_STONE = true, THUNDERSTONE = true, ICE_STONE = true,
  MOON_STONE = true, SUN_STONE = true, DUSK_STONE = true, SHINY_STONE = true, LINKING_CORD = true,
  -- The Harbor's held items: BOUTIQUE's (Services.HELD_MORE).
  MIRROR_HERB = true, DESTINY_KNOT = true,
}

Services.TEXT = {
  agentAsk = "Your dream house\nis waiting! What\vshall we add?",
  agentConfirm = "%s\nin the basement:\v¥%s. Shall I?",
  agentShop = "A catalogue clerk",
  agentTrainer = "A trainer",
  agentTms = "A TM counter",
  agentDummy = "A practice dummy",
  agentTutor = "A Tutor Master",
  agentGarden = "Four more plots\nin the garden:\v¥%s. Shall I?",
  agentGardenDone = "Done and dusted!\nGo see the garden!",
  agentDayCare = "A Day Care in a\nsecond basement:\v¥%s. Shall I?",
  agentDayCareDone = "Done and dusted!\nThe Day-Care is\vtwo floors down!",
  agentRecord = "A record player\nfor your room:\v¥%s. Shall I?",
  agentRecordDone = "It's yours! Set it\nup in your room!",
  agentBoutique = "Stones and held\nitems for your\vclerk: ¥%s.\nShall I?",
  agentCandy = "Candies for your\nclerk: ¥%s.\vShall I?",
  agentGardener = "A gardener for\nyour berry trees:\v¥%s. Shall I?",
  agentGardenerDone = "Done and dusted!\nHe's out in the\vyard already!",
  agentClerkDone = "Done and dusted!\nYour clerk has\vsomething new!",
  agentPen = "A finer garden pen\nfor wild visitors:\v¥%s.\nShall I?",
  agentPenDone = "Done and dusted!\nGo see the pen in\vthe yard!",
  agentPoor = "Come back with\n¥%s.\fNo money, no\nmansion, I'm\vafraid!",
  agentDone = "Done and dusted!\nGo take a look\vdownstairs!",
  agentNo = "No rush! The house\nisn't going\vanywhere.",
  agentShopLater = "How's the house?\fWith six badges,\nI'll put a\vcatalogue clerk in\nthe basement.",
  agentTrainerLater = "How's the house?\fOnce you're in the\nHALL OF FAME, I'll\vput a trainer in\nthe basement.",
  shopHello = "Welcome home!\nStraight from the\vcatalogue, with\nfree delivery!\fIf the marts sell\nit, so do I. And\vmore comes with\nevery badge!\fWhat are you\nlooking for?",
  shopMore = "Anything else\ncatch your eye?",
  shopBye = "Come again!",
  -- The CANDY row.
  candyJar = "Candies go in a\nCANDY JAR. Here,\vtake this one!",
  candyLeft = "I can sell {N}\nmore RARE CANDY\vtoday.",
  candyOut = "That's all the\nRARE CANDY for\vtoday. Come back\ntomorrow!",
  trainerHello = "Hey! Your Pokémon\nlook like they\vcould use a\nworkout.\fWhat'll it be?",
  trainerMore = "Anything else? I\ngot all day!",
  trainerNoCaps = "No BOTTLE CAP?\nMr. Hyper's\vbrother sells\nthem in GOLDENROD.",
  -- Without CASUAL only a gold cap trains six.
  trainerNoGold = "Six stats at once\ntake a GOLD CAP.\fThe weekly cup at\nthe PLATEAU gives\vthem to winners.",
  agentCasual = "Oh, and with\nCASUAL on, the\vtrainer comes with\nthe house. Free!",
  trainerEffort = "For ¥{PRICE} I can\nset a Pokémon's\veffort just the\nway you like it.\fShall I?",
  trainerBye = "Keep it up! Come\nback after your\vnext battle!",
  trainerOff = "Pokémon don't put\nin any effort\vthese days…",
  -- MINT TEA: the Flower Shop's tea in his own words.
  teaHello = "Mint tea, fresh\nfrom GOLDENROD!\fOne sip changes a\nPokémon's nature.\fA cup is ¥{PRICE}.\nShall I brew one?",
  teaWhich = "Who gets the tea?",
  teaEgg = "An Egg can't\ndrink tea!",
  teaNoMoney = "You don't have\nenough money.",
  teaSame = "{STRBUF} already\nhas that nature!\fNo charge, then.",
  teaServe = "Here you go.\nCareful, it's hot!",
  teaChanged = "{STRBUF}'s\nnature changed!",
  -- The nickname.
  nickWhich = "Whose nickname?",
  nickEgg = "An Egg doesn't\nhave a name yet!",
  nickTraded = "{STRBUF} came\nfrom another\vtrainer. Its name\nstays as it is.",
  nickWhat = "What should\n{STRBUF} be\vcalled?",
  nickDone = "From now on, it's\n{STRBUF}!",
  nickSame = "{STRBUF} keeps\nits name.",
  -- Before the counters' shops (the ROM's "Welcome!" follows).
  tmsHello = "TMs, fresh off the\nshelf! More show\vup with every\nbadge you earn.",
  abilityHello = "Capsules and\nPatches! Good luck\vfinding those\nanywhere else.",
}
-- EGG MOVE went to the Tutor Master (docs/dev/tutor-master-plan.md).
-- MINT TEA is the Flower Shop's (gpicart, 2026-11-23).
Services.TRAINER_MENU = { "HYPER TRAIN", "EFFORT", "NICKNAME", "MINT TEA", "QUIT" }
-- With CASUAL a BUY row comes before QUIT.
Services.TRAINER_MENU_CASUAL = { "HYPER TRAIN", "EFFORT", "NICKNAME", "MINT TEA", "BUY", "QUIT" }

-- ------------------------------------------------------------ the state

local function house() return require(ROOT .. "House") end

function Services.record(save)
  local rec = house().record(save)
  if type(rec.upgrades) ~= "table" then rec.upgrades = {} end
  return rec.upgrades
end

function Services.has(save, key)
  return type(save) == "table" and type(save.gleamingHouse) == "table"
    and type(save.gleamingHouse.upgrades) == "table" and save.gleamingHouse.upgrades[key] == true
end

-- Whether `progress` ({ badges, hof }) meets `key`'s milestone.
function Services.qualifies(key, progress)
  local u = Services.UPGRADES[key]
  if not u then return false end
  progress = progress or {}
  if u.badges and (progress.badges or 0) < u.badges then return false end
  if u.hof and not progress.hof then return false end
  if u.red and not progress.red then return false end
  return true
end

-- What the agent offers: the upgrades qualified for and not bought, in
-- order, and the first one not bought that is not qualified for (nil when
-- none is left).
function Services.offers(save, progress)
  local open, later = {}, nil
  for _, key in ipairs(Services.ORDER) do
    local needs = Services.UPGRADES[key].needs
    if not Services.has(save, key) and not (needs and not Services.has(save, needs)) then
      if Services.qualifies(key, progress) then
        open[#open + 1] = key
      elseif not later then
        later = key
      end
    end
  end
  return open, later
end

-- The purchase: `env.money()`, `env.spend(n)`.  true, or false and why
-- ("owned", "early", "poor", "bought").
-- An upgrade's price for `save`: ¥100 each with CHEAP IMPROVEMENTS
-- (gpicart, 2026-12-07; it was a tenth), else half with CASUAL (phase 30).
-- The house's own price is House.PRICE, untouched.
Services.CHEAP_PRICE = 100
function Services.price(save, key)
  local u = Services.UPGRADES[key]
  if not u then return 0 end
  local Options = require(ROOT .. "Options")
  local amount = u.price
  if Options.get(save, "cheapImprovements") == true then
    return Services.CHEAP_PRICE
  end
  return Options.price(save, amount)
end

function Services.buy(save, key, progress, env)
  local u = Services.UPGRADES[key]
  if not (u and house().owned(save)) then return false, "owned" end
  if Services.has(save, key) then return false, "bought" end
  if u.needs and not Services.has(save, u.needs) then return false, "early" end
  if not Services.qualifies(key, progress) then return false, "early" end
  local price = Services.price(save, key)
  if env.money() < price then return false, "poor" end
  env.spend(price)
  Services.record(save)[key] = true
  return true
end

local function badgeCount(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

-- The save's progress for the milestones: { badges, hof }.
function Services.progress(save)
  local DailyObjects = require(ROOT .. "DailyObjects")
  return { badges = badgeCount(save), hof = DailyObjects.hofEntered(save),
    red = type(save) == "table" and save.gleamingRedBeaten and true or false }
end

-- ------------------------------------------------------------ the catalogue

-- The stock at `badges`: item ids in the marts' order, each once.  `marts`:
-- the ROM's mart data ({ lists = { { id, items = { { item } } } } }).
-- `isTm(id)` answers whether an item is a machine.
-- Sold by no mart for money (gpicart, 2026-11-26: Max Elixir only for the
-- Blue Card's points, Max Ether nowhere): in RECOVERY from the Hall of
-- Fame, at their ROM price, unlimited.
Services.AFTER_HOF = { "MAX_ELIXIR", "MAX_ETHER" }

function Services.stock(marts, badges, isTm, hof)
  local byId = {}
  for _, list in ipairs(marts and marts.lists or {}) do
    if list.id then byId[list.id] = list end
  end
  local out, seen = {}, {}
  for _, row in ipairs(Services.CATALOGUE) do
    local list = byId[row.mart]
    if list and (badges or 0) >= row.badges then
      for _, e in ipairs(list.items or {}) do
        local id = e.item
        if id and not seen[id] and not Services.NEVER[id] and not id:find("MAIL$")
            and not id:find("^TM_") and not id:find("^HM_") and not (isTm and isTm(id)) then
          seen[id] = true
          out[#out + 1] = id
        end
      end
    end
  end
  if hof then
    for _, id in ipairs(Services.AFTER_HOF) do
      if not seen[id] then
        seen[id] = true
        out[#out + 1] = id
      end
    end
  end
  return out
end

-- The catalogue's rows for `stock` (Services.stock's ids): { { label,
-- items } }, each row's items in SHOP_ROWS' order, the rows with nothing
-- on sale left out.
function Services.shopRows(stock)
  local onSale, placed = {}, {}
  for _, id in ipairs(stock or {}) do onSale[id] = true end
  local out = {}
  for _, row in ipairs(Services.SHOP_ROWS) do
    local items = {}
    for _, id in ipairs(row.items) do
      if onSale[id] and not placed[id] then
        placed[id] = true
        items[#items + 1] = id
      end
    end
    out[#out + 1] = { label = row.label, items = items }
  end
  local last = out[#out]
  for _, id in ipairs(stock or {}) do
    if not placed[id] then
      placed[id] = true
      last.items[#last.items + 1] = id
    end
  end
  local kept = {}
  for _, row in ipairs(out) do
    if #row.items > 0 then kept[#kept + 1] = row end
  end
  return kept
end

-- The TM counter's rows: { id, price, badges } for every TM, in number
-- order.  `machines`: { { id, number, move } } (Polished's TMs and HMs),
-- `power(move)`, `marts` the ROM's mart data.
function Services.tmRows(machines, power, marts)
  local byId = {}
  for _, list in ipairs(marts and marts.lists or {}) do
    if list.id then byId[list.id] = list end
  end
  local rom = {}
  for _, row in ipairs(Services.TM_MARTS) do
    for _, e in ipairs((byId[row.mart] or {}).items or {}) do
      if e.item and not rom[e.item] and e.price then rom[e.item] = { price = e.price, badges = row.badges } end
    end
  end
  local tms = {}
  for _, m in ipairs(machines or {}) do
    if type(m.id) == "string" and m.id:find("^TM_") then tms[#tms + 1] = m end
  end
  table.sort(tms, function(a, b) return (a.number or 0) < (b.number or 0) end)
  local out = {}
  for _, m in ipairs(tms) do
    local r = rom[m.id]
    if not r then
      local p = Services.TM_POWER[m.move] or tonumber(power(m.move)) or 0
      for _, t in ipairs(Services.TM_TIERS) do
        if (p == 0 and t.status) or (p > 0 and p <= t.upTo) then
          r = { price = t.price, badges = t.badges, cart = true }
          break
        end
      end
    end
    out[#out + 1] = { id = m.id, price = r.price, badges = r.badges, cart = r.cart }
  end
  return out
end

-- The ids on sale at `badges`.
function Services.tmStock(rows, badges)
  local out = {}
  for _, r in ipairs(rows or {}) do
    if (badges or 0) >= r.badges then out[#out + 1] = r.id end
  end
  return out
end

-- ------------------------------------------------------------ the people

-- The basement's people for `save`: { key = place } for each upgrade bought.
function Services.people(save)
  local out = {}
  for _, key in ipairs(Services.ORDER) do
    if Services.PEOPLE[key] and Services.has(save, key) then out[#out + 1] = key end
  end
  return out
end

function Services.provider(world, mapId)
  local H = house()
  if mapId ~= H.BASEMENT then return nil end
  local game = world and world.game
  local save = game and game.save
  if not (save and H.on(save) and H.owned(save)) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local out = {}
  for _, key in ipairs(Services.people(save)) do
    local place = H.SERVICE_PLACES[key]
    out[#out + 1] = DailyObjects.object({ x = place.x, y = place.y, sprite = Services.PEOPLE[key].sprite,
      movement = place.movement, scriptKey = Services.PREFIX .. key, tag = "houseservices" }, sprites)
  end
  return out
end

-- ------------------------------------------------------------ the talks

local function S() return require("src.script.gen2.Specials").shared end

local function thousands(n)
  local s = tostring(math.floor(n))
  return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
Services.thousands = thousands

-- CASUAL's trainer: with CASUAL on and the house owned, the
-- trainer is the house's, free.  Answers whether it was given now.
function Services.casualTrainer(save)
  if not (require(ROOT .. "Options").casual(save) and house().owned(save)) then return false end
  if Services.has(save, "trainer") then return false end
  Services.record(save).trainer = true
  return true
end

-- The agent's line for the next upgrade not open yet (`later` from
-- Services.offers), nil when it has none.
function Services.laterLine(later)
  local T = Services.TEXT
  return ({ shop = T.agentShopLater, trainer = T.agentTrainerLater })[later]
end

-- The agent, once the house is owned.  `env`: save, progress(), money(),
-- spend(n), yesNo(text), menu(text, labels) -> index (0 on B), sfx(name).
-- Answers what happened: "later", "none", "no", "poor", "bought:<key>",
-- "cancel".
function Services.talkAgent(vm, env, ownedLine)
  local T = Services.TEXT
  local save = env.save
  local progress = env.progress()
  if Services.casualTrainer(save) then
    vm:showRaw(T.agentCasual)
    return vm:showRaw(T.agentDone), "casual"
  end
  local open, later = Services.offers(save, progress)
  -- The furniture catalogue (HouseFurniture.lua), always there once the
  -- house is owned: a row after the upgrades.
  if env.furniture then
    local labels = {}
    for _, key in ipairs(open) do labels[#labels + 1] = Services.UPGRADES[key].label end
    labels[#labels + 1] = Services.FURNITURE
    labels[#labels + 1] = "CANCEL"
    local pick = env.menu(T.agentAsk, labels) or 0
    if pick == #open + 1 then
      env.furniture()
      return vm:showRaw(T.agentNo), "furniture"
    end
    if not open[pick] then
      if #open == 0 and Services.laterLine(later) then return vm:showRaw(Services.laterLine(later)), "later" end
      return vm:showRaw(T.agentNo), "cancel"
    end
    return Services.confirm(vm, env, save, progress, open[pick])
  end
  if #open == 0 then
    if Services.laterLine(later) then return vm:showRaw(Services.laterLine(later)), "later" end
    return vm:showRaw(ownedLine), "none"
  end
  local labels = {}
  for _, key in ipairs(open) do labels[#labels + 1] = Services.UPGRADES[key].label end
  labels[#labels + 1] = "CANCEL"
  local pick = env.menu(T.agentAsk, labels) or 0
  local key = open[pick]
  if not key then return vm:showRaw(T.agentNo), "cancel" end
  return Services.confirm(vm, env, save, progress, key)
end

Services.FURNITURE = "FURNITURE"

-- An upgrade chosen on the agent's menu: her question, the purchase, her
-- line.
function Services.confirm(vm, env, save, progress, key)
  local T = Services.TEXT
  local price = Services.price(save, key)
  local what = ({ shop = T.agentShop, trainer = T.agentTrainer, tms = T.agentTms, dummy = T.agentDummy,
    tutor = T.agentTutor })[key]
  local ask = what and T.agentConfirm:format(what, thousands(price))
    or (({ daycare = T.agentDayCare, record = T.agentRecord, boutique = T.agentBoutique, candy = T.agentCandy,
      gardener = T.agentGardener, pen1 = T.agentPen, pen2 = T.agentPen, pen3 = T.agentPen })[key]
      or T.agentGarden):format(thousands(price))
  if not env.yesNo(ask) then return vm:showRaw(T.agentNo), "no" end
  local ok, why = Services.buy(save, key, progress, env)
  if not ok then
    if why == "poor" then return vm:showRaw(T.agentPoor:format(thousands(price))), "poor" end
    return vm:showRaw(T.agentNo), why
  end
  if env.sfx then env.sfx("Sfx_Transaction") end
  local done = ({ garden = T.agentGardenDone, daycare = T.agentDayCareDone, record = T.agentRecordDone,
    boutique = T.agentClerkDone, candy = T.agentClerkDone, gardener = T.agentGardenerDone,
    pen1 = T.agentPenDone, pen2 = T.agentPenDone, pen3 = T.agentPenDone })[key]
    or T.agentDone
  vm:showRaw(done)
  -- A purchase that opens another upgrade (BOUTIQUE and CANDY after the
  -- catalogue, the pen's next level): she says so here, as her calls
  -- never do (HouseAgentPhone.lua).
  if require(ROOT .. "HouseAgentPhone").opensMore(save, key, progress) then
    vm:showRaw(require(ROOT .. "HouseAgentPhone").TEXT.opens)
  end
  return nil, "bought:" .. key
end

-- A Pokemon from another trainer (the Name Rater's CheckIfMonIsYourOT:
-- the OT's name and ID both have to match; a mon with neither is yours).
function Services.traded(mon, player)
  if type(mon) ~= "table" or type(player) ~= "table" then return false end
  if mon.ot ~= nil and mon.ot ~= player.name then return true end
  if mon.otId ~= nil and mon.otId ~= player.id then return true end
  return false
end

-- NICKNAME: free, the Name Rater's rule.  `env`: player
-- ({ name, id }), select() -> mon or nil, rename(mon) -> new name or nil.
function Services.nickname(vm, env)
  local T = Services.TEXT
  vm:showRaw(T.nickWhich)
  local mon = env.select()
  if not mon then return "cancel" end
  if mon.isEgg then vm:showRaw(T.nickEgg) return "egg" end
  local current = mon.nickname or env.speciesName(mon) or tostring(mon.species)
  vm:setStringBuffer(current)
  if Services.traded(mon, env.player) then vm:showRaw(T.nickTraded) return "traded" end
  vm:showRaw(T.nickWhat)
  local name = env.rename(mon)
  if not name or name:match("^%s*$") or name == current then
    vm:setStringBuffer(current)
    vm:showRaw(T.nickSame)
    return "same"
  end
  mon.nickname = name
  vm:setStringBuffer(name)
  vm:showRaw(T.nickDone)
  return "renamed"
end

-- The catalogue clerk: the rows, then the mart on the row picked, then
-- the rows again until CANCEL or B.  `env`: rows() -> Services.clerkRows'
-- rows (or stock() -> ids, the catalogue's alone), menu(text, labels) ->
-- index (0 on B), open(ids, row).  The CANDY row: hasJar() and giveJar()
-- (the jar handed over first), candyLeft() (nil for no limit); with none
-- left today the Rare Candy is not on the row.  Answers the labels opened,
-- joined by commas ("cancel" if none).
function Services.talkShop(vm, env)
  local T = Services.TEXT
  local prompt = T.shopHello
  local opened = {}
  while true do
    local rows = env.rows and env.rows() or Services.shopRows(env.stock())
    local labels = {}
    for i, row in ipairs(rows) do labels[i] = row.label end
    labels[#labels + 1] = "CANCEL"
    local row = rows[env.menu(prompt, labels) or 0]
    if not row then
      vm:showRaw(T.shopBye)
      return #opened > 0 and table.concat(opened, ",") or "cancel"
    end
    opened[#opened + 1] = row.label
    local items = row.items
    if row.candy then
      if env.hasJar and not env.hasJar() then
        vm:showRaw(T.candyJar)
        if env.giveJar then env.giveJar() end
      end
      local left = env.candyLeft and env.candyLeft()
      if left == 0 then
        vm:showRaw(T.candyOut)
        items = {}
        for _, id in ipairs(row.items) do
          if id ~= Services.RARE_CANDY then items[#items + 1] = id end
        end
      elseif left then
        vm:showRaw((T.candyLeft:gsub("{N}", tostring(left))))
      end
    end
    env.open(items, row)
    prompt = T.shopMore
  end
end

-- The trainer.  `penv`: GoldenrodPeople's env; `menu(text, labels)`;
-- `extra`: nickname() and buy() (the ability items' mart, with CASUAL).
-- The rows are told apart by their labels.
function Services.talkTrainer(vm, penv, menu, extra)
  local People = require(ROOT .. "GoldenrodPeople")
  local T = Services.TEXT
  local prompt = T.trainerHello
  local last = "quit"
  while true do
    local casual = require(ROOT .. "Options").casual(penv.save and penv.save() or nil)
    local labels = casual and Services.TRAINER_MENU_CASUAL or Services.TRAINER_MENU
    local row = labels[menu(prompt, labels) or 0]
    prompt = T.trainerMore
    if row == "BUY" then
      if extra and extra.buy then extra.buy() end
      last = "buy"
    elseif row == "HYPER TRAIN" then
      last = People.hyperTrain(vm, penv, casual and T.trainerNoCaps or T.trainerNoGold)
    elseif row == "EFFORT" then
      People.talkEfficient(vm, penv, { hello = T.trainerEffort, bye = T.trainerBye, off = T.trainerOff })
      last = "effort"
    elseif row == "NICKNAME" and extra and extra.nickname then
      last = "nickname:" .. tostring(extra.nickname())
    elseif row == "MINT TEA" then
      last = "tea:" .. tostring(People.talkTea(vm, penv, {
        hello = T.teaHello, which = T.teaWhich, egg = T.teaEgg, noMoney = T.teaNoMoney,
        same = T.teaSame, serve = T.teaServe, changed = T.teaChanged, bye = T.trainerBye,
      }))
    else
      vm:showRaw(T.trainerBye)
      return last
    end
  end
end

Services.state = {}

-- The clerk's menu: the engine's script menu while it fits (five labels,
-- CANCEL included, keep its frame above the text box), the scrolling one
-- past that (decision 4).  The question stays in the text box under it.
Services.MENU_FIT = 5
function Services.menu(vm, g, penv, text, labels)
  local People = require(ROOT .. "GoldenrodPeople")
  if #labels <= Services.MENU_FIT or not (g and g.stack) then
    return S().block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
  end
  local shown = {}
  for i, label in ipairs(labels) do shown[i] = People.mixedCase(label) end
  return S().block(vm, function(done)
    local TextBox = require("src.render.TextBox")
    local box = TextBox.new(g, text, nil, { instant = true, stay = {} })
    g.stack:push(box)
    if g.world then g.world.lastText = text end
    local ScrollMenu = require(ROOT .. "ui.ScrollMenu")
    g.stack:push(ScrollMenu.new(g, { labels = shown, onDone = function(index)
      if g.stack:top() == box then g.stack:pop() end
      done(index or 0)
    end }))
  end) or 0
end

-- The next mart the clerk opens: `row`'s own prices (CASUAL halves them as
-- it does the cart's other prices) and the Rare Candy's day (decision 2).
-- Read by the MartMenu wraps in Services.apply.
function Services.arm(save, row)
  if not (row and (row.prices or row.candy)) then
    Services.state.armed = nil
    return
  end
  local Items = require(ROOT .. "Items")
  local Options = require(ROOT .. "Options")
  local prices = {}
  for id, price in pairs(row.prices or {}) do
    local engineId = Items.engineId(id)
    if engineId then prices[engineId] = Options.price(save, price) end
  end
  Services.state.armed = { save = save, prices = prices, candy = row.candy and Items.engineId(Services.RARE_CANDY) }
end

-- The armed rows' prices on a mart's entries (in place).
function Services.priceEntries(entries, armed)
  if not armed then return entries end
  for _, e in ipairs(entries or {}) do
    local price = armed.prices[e.id]
    if price then e.price = price end
  end
  return entries
end

-- The MartMenu wraps for the clerk's armed rows: the prices, and the Rare
-- Candy's quantity box topped at the day's rest, the day's count kept.
function Services.wrapMart()
  local Patch = require(ROOT .. "Patch")
  local MartMenu = require("src.ui.gen2.MartMenu")
  local CommonText = require("src.core.gen2.CommonText")
  local new = Patch.original(MartMenu, "new")
  Patch.wrap(MartMenu, "new", function(g, opts, ...)
    local armed = Services.state.armed
    Services.state.armed = nil
    local self = new(g, opts, ...)
    if armed and type(self) == "table" then
      self.cartClerk = armed
      Services.priceEntries(self.entries, armed)
    end
    return self
  end)
  local build = Patch.original(MartMenu, "buildEntries")
  Patch.wrap(MartMenu, "buildEntries", function(self, ...)
    local r = build(self, ...)
    if self.cartClerk then Services.priceEntries(self.entries, self.cartClerk) end
    return r
  end)
  local offer = Patch.original(MartMenu, "offerToBuy")
  Patch.wrap(MartMenu, "offerToBuy", function(self, ...)
    local armed = self.cartClerk
    local entry = self.selected and self:selected()
    if not (armed and armed.candy and entry and entry.id == armed.candy) then return offer(self, ...) end
    local left = Services.rareCandyLeft(armed.save, require(ROOT .. "DailyObjects").hofEntered(armed.save))
    if left == 0 then
      self:say(CommonText.pages(Services.TEXT.candyOut))
      return
    end
    local r = offer(self, ...)
    if left and self.qtyMax then self.qtyMax = math.min(self.qtyMax, left) end
    return r
  end)
  local complete = Patch.original(MartMenu, "completePurchase")
  Patch.wrap(MartMenu, "completePurchase", function(self, ...)
    local armed = self.cartClerk
    local entry = self.qtyItem
    if not (armed and armed.candy and entry and entry.id == armed.candy) then return complete(self, ...) end
    local before, qty = self:money(), self.qty
    local r = complete(self, ...)
    if self:money() < before then Services.rareCandyBought(armed.save, qty) end
    return r
  end)
end

-- The TM rows from the game's data, once; the prices the ROM leaves at 0
-- are written onto the TMs' records, so the counter (MartMenu prices a row
-- from its item) charges them.  A TM with a ROM price keeps it.
function Services.tmRowsFor(data)
  if Services.state.tmRows then return Services.state.tmRows end
  local Items = require(ROOT .. "Items")
  local items = data and data.items or {}
  local moves = data and data.moves or {}
  local machines = {}
  for id, def in pairs(items) do
    if type(def) == "table" and def.polishedMachine and type(def.polishedId) == "string" then
      machines[#machines + 1] = { id = def.polishedId, number = def.polishedMachine, move = def.teaches }
    end
  end
  local rows = Services.tmRows(machines, function(move)
    local m = moves[move]
    return m and m.power or 0
  end, Services.state.marts)
  for _, r in ipairs(rows) do
    local def = items[Items.engineId(r.id)]
    if def and (tonumber(def.price) or 0) == 0 then def.price = r.price end
  end
  Services.state.tmRows = rows
  return rows
end

function Services.apply(mod, link, Log, marts)
  local Items = require(ROOT .. "Items")
  local People = require(ROOT .. "GoldenrodPeople")
  local H = house()
  local game = mod.game
  local data = game and game.data
  Services.state.marts = marts
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register("houseservices", Services.provider)
  Services.wrapMart()
  if data and data.gen2Scripts then
    data.gen2Scripts[Services.PREFIX .. "shop"] = {
      { op = "faceplayer" }, { op = "opentext" },
      { op = Services.OP, what = "shop" },
      { op = "closetext" }, { op = "end" },
    }
    data.gen2Scripts[Services.PREFIX .. "tms"] = {
      { op = "faceplayer" }, { op = "opentext" },
      { op = Services.OP, what = "tms" },
      { op = "pokemart", martType = 0, martId = Services.MART_TMS, args = { 0, Services.MART_TMS % 256, 0 } },
      { op = "closetext" }, { op = "end" },
    }
    data.gen2Scripts[Services.PREFIX .. "dummy"] = {
      { op = "opentext" },
      { op = Services.OP, what = "dummy" },
      { op = "closetext" }, { op = "end" },
    }
    data.gen2Scripts[Services.PREFIX .. "trainer"] = {
      { op = "faceplayer" }, { op = "opentext" },
      { op = Services.OP, what = "trainer" },
      { op = "closetext" }, { op = "end" },
    }
    data.gen2Scripts[Services.PREFIX .. "tutor"] = {
      { op = "faceplayer" }, { op = "opentext" },
      { op = Services.OP, what = "tutor" },
      { op = "closetext" }, { op = "end" },
    }
  end
  local penv = People.env(mod)
  local function isTm(id)
    local item = data and data.items and data.items[Items.engineId(id)]
    return type(item) == "table" and (item.pocket == "TM_HM" or item.pocket == "TM") or false
  end
  if link and link.OWN then
    link.OWN[Services.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd) then return nil end
      if cmd.what == "shop" then
        Services.state.last = Services.talkShop(vm, {
          rows = function()
            local badges = badgeCount(g.save)
            local hof = require(ROOT .. "DailyObjects").hofEntered(g.save)
            return Services.clerkRows(Services.stock(Services.state.marts, badges, isTm, hof), g.save, badges)
          end,
          menu = function(text, labels)
            return Services.menu(vm, g, penv, text, labels)
          end,
          hasJar = function()
            local id = Items.engineId(Services.CANDY_JAR)
            return not id or (tonumber((g.save.inventory or {})[id]) or 0) > 0
          end,
          giveJar = function()
            local def = g.data and g.data.items and g.data.items[Items.engineId(Services.CANDY_JAR)]
            if not (def and def.index) then return end
            local ScriptLink = require(ROOT .. "ScriptLink")
            local w = g.world
            if w and w.playSfxNamed then
              vm.specialSound = function()
                require("src.core.Sound").waitSfxDone()
                w:playSfxNamed("Sfx_KeyItem", ScriptLink.SFX_KEY_ITEM)
              end
            end
            link.call(next, ctx, "verbosegiveitem", { def.index, 1 },
              { op = "verbosegiveitem", item = def.index, quantity = 1 })
            vm.specialSound = nil
          end,
          candyLeft = function()
            return Services.rareCandyLeft(g.save, require(ROOT .. "DailyObjects").hofEntered(g.save))
          end,
          open = function(items, row)
            local ids = {}
            for i, id in ipairs(items) do ids[i] = Items.engineId(id) end
            if Items.state and Items.state.lists then Items.state.lists[Services.MART] = ids end
            Services.state.stock = ids
            Services.arm(g.save, row)
            S().block(vm, function(done)
              local w = g.world
              if not (w and w.openMart) then return done() end
              People.stage(g, Services.MART)
              w:openMart(0, Items.STAGE_SLOT, function() done() end)
            end)
          end,
        })
      elseif cmd.what == "tms" then
        local rows = Services.tmRowsFor(g.data)
        local ids = {}
        for i, id in ipairs(Services.tmStock(rows, badgeCount(g.save))) do ids[i] = Items.engineId(id) end
        if Items.state and Items.state.lists then Items.state.lists[Services.MART_TMS] = ids end
        Services.state.tmStock = ids
        -- With CASUAL the rows the cart priced are half.
        local halve = {}
        for _, r in ipairs(rows) do if r.cart then halve[Items.engineId(r.id)] = true end end
        require(ROOT .. "Casual").armMart(g.save, halve)
        vm:showRaw(Services.TEXT.tmsHello)
      elseif cmd.what == "dummy" then
        local Dummy = require(ROOT .. "HouseDummy")
        if Dummy.handler then
          Dummy.handler(vm, function(op, row)
            row.op = op
            return link.call(next, ctx, op, row.args or {}, row)
          end)
        end
      elseif cmd.what == "tutor" then
        local EggTutor = require(ROOT .. "EggTutor")
        local Master = require(ROOT .. "TutorMaster")
        local tenv = EggTutor.state.env or EggTutor.env(mod)
        Services.state.last = Master.talk(vm, function(text, labels)
          return S().block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end, {
          tutorMove = function()
            return Master.tutorMove(vm, tenv, function()
              local _, mon = S().selectMon(vm, "choose")
              return mon
            end)
          end,
          eggMove = function()
            local _, r = EggTutor.talk(vm, tenv, { hello = Master.TEXT.eggHello, bye = Master.TEXT.bye }, 0)
            return r
          end,
        })
      elseif cmd.what == "trainer" then
        Services.state.last = Services.talkTrainer(vm, penv, function(text, labels)
          return S().block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end, {
          buy = function()
            local ids = {}
            for i, id in ipairs(Services.ABILITY_ITEMS) do ids[i] = Items.engineId(id) end
            if Items.state and Items.state.lists then Items.state.lists[Services.MART_ABILITY] = ids end
            vm:showRaw(Services.TEXT.abilityHello)
            S().block(vm, function(done) penv.shop(Services.MART_ABILITY, done) end)
          end,
          nickname = function()
            return Services.nickname(vm, {
              player = g.save.player or {},
              speciesName = function(mon)
                local def = g.data and g.data.pokemon and g.data.pokemon[mon.species]
                return def and def.name
              end,
              select = function()
                local _, mon = S().selectMon(vm, "choose")
                return mon
              end,
              rename = function(mon)
                local h = S().hooks(vm)
                if not h.renameMon then return nil end
                return S().block(vm, function(done) h.renameMon(mon, done) end)
              end,
            })
          end,
        })
      end
      return nil
    end
  end
  mod.events:on("game.ready", function() Services.state.tmRows = nil end)
  if Log then Log.say("house services: the catalogue (%d marts), the TM counter, the trainer and the Tutor Master " ..
    "in the basement", #Services.CATALOGUE) end
  return true
end

return Services
