-- Polished's items, key items and TMs/HMs in the engine, its bag sizes, its
-- marts, and the items on its maps.
--
-- Polished numbers its items in three spaces (constants/item_constants.asm):
-- the items (1-254, in ItemAttributes order), the key items (1-38) and the
-- machines (TM01-TM75, HM01-HM06, then the move tutors).  Each script command
-- names one space: `giveitem` an item, `givekeyitem` a key item, `givetmhm` a
-- machine (0-based).  The engine has one space, Crystal's, with its own
-- numbers.  So every item goes into the engine by NAME through the `items`
-- registry, and the cart keeps the map from each Polished number to an
-- engine id (`Items.idFor`).  An id the engine already has keeps its engine
-- index; a new one takes the engine's next free index, in Polished's order.
--
-- Renamed items.  Seventeen of Polished's items are Crystal's under another
-- name (PARALYZEHEAL is PARLYZ_HEAL, ORAN_BERRY is BERRY...).  Engine code
-- reads some of those by Crystal's id (ItemEffects' heal and cure tables,
-- the Elixirs, X Special, the Stick's critical hits, Kurt's berries), so the
-- cart keeps Crystal's id and gives it Polished's name, price and held
-- effect: the item shows as Polished's and keeps working.
--
-- Pockets.  Polished's bag has six pockets (ITEM, MEDICINE, BALL, TM_HM,
-- BERRIES, KEY_ITEM); the engine's has four.  gpicart chose Polished's six
-- (2026-11-03), so the cart adds MEDICINE and BERRIES where the engine
-- keeps its pockets.  The bag plan (docs/dev/bag-plan.md) adds a
-- seventh, the cart's own: HELD, after ITEM, for every item of Polished's
-- ITEM pocket whose only use is being held (Items.isHeld).  Each is a patch
-- listed in docs/dev/cart-seams.md:
--   * PackMenu.POCKETS, the pack's pocket list (exported, filled in place
--     in Polished's order);
--   * PackMenu:rebuild, wrapped so the two new pockets show their counts
--     (the engine shows them for ITEM and BALL only);
--   * PackGfx:draw, wrapped so the two new pockets draw the ITEM pocket's
--     bag picture with their own name on the plaque (Crystal's art has four
--     pockets; Polished's own bag art is not in yet);
--   * Vm:pocketName, wrapped for Polished's ItemPocketNames ("Item Pocket",
--     "Med.Pocket", "Ball Pocket", "TM Pocket", "Berry Pocket", "Key
--     Pocket": data/items/pocket_names.asm), the line after
--     "received" in every giveitem;
--   * Bag.capacity, replaced so no pocket is ever full: a pocket's room is
--     the number of items that can live in it (bag plan, decision 3;
--     Polished's rooms, 75 items, 37 medicines..., protected nothing once
--     the held items had their own pocket).
--
-- TMs.  Polished's TMs are not used up when taught.  The engine takes one
-- away through Game2:consumeItem (HMs excepted), so that method is wrapped
-- to keep anything in the TM_HM pocket (a patch, in cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local Items = {}
local ROOT = (((...) or "cart.runtime.Items"):match("^(.-)[^%.]+$"))

-- Added to an HM's number for the TM pocket's order (Items.records).
Items.HM_SORT = 100

-- Polished id -> Crystal id for the same item.
Items.RENAMES = {
  PARALYZEHEAL = "PARLYZ_HEAL", ELIXIR = "ELIXER", MAX_ELIXIR = "MAX_ELIXER",
  BLACK_BELT = "BLACKBELT_I", LEEK = "STICK", UPGRADE = "UP_GRADE",
  X_SP_ATK = "X_SPECIAL",
  ORAN_BERRY = "BERRY", SITRUS_BERRY = "GOLD_BERRY", LUM_BERRY = "MIRACLEBERRY",
  CHERI_BERRY = "PRZCUREBERRY", PECHA_BERRY = "PSNCUREBERRY",
  CHESTO_BERRY = "MINT_BERRY", RAWST_BERRY = "ICE_BERRY",
  ASPEAR_BERRY = "BURNT_BERRY", PERSIM_BERRY = "BITTER_BERRY",
  LEPPA_BERRY = "MYSTERYBERRY",
}

-- Polished's pockets in its own order, with the pack's labels, and the
-- cart's HELD ITEMS second.
Items.POCKET_ORDER = {
  { id = "ITEM", label = "ITEMS" }, { id = "HELD", label = "HELD ITEMS" },
  { id = "MEDICINE", label = "MEDICINE" },
  { id = "BALL", label = "POKé BALLS" }, { id = "TM_HM", label = "TM/HM" },
  { id = "BERRIES", label = "BERRIES" }, { id = "KEY_ITEM", label = "KEY ITEMS" },
}
Items.POCKET_IDS = {}
for _, p in ipairs(Items.POCKET_ORDER) do Items.POCKET_IDS[p.id] = true end
-- ItemPocketNames (data/items/pocket_names.asm), by the engine's pocket ids,
-- and the held pocket's in their shape.
Items.POCKET_NAMES = {
  ITEM = "Item Pocket", HELD = "Held Pocket", MEDICINE = "Med.Pocket", BALL = "Ball Pocket",
  TM_HM = "TM Pocket", BERRIES = "Berry Pocket", KEY_ITEM = "Key Pocket",
}
Items.NEW_POCKETS = { HELD = { plaque = "HELD" }, MEDICINE = { plaque = "MEDIC" },
  BERRIES = { plaque = "BERRY" } }

-- The items that only work held but that Polished's table gives no held
-- effect (HELD_NONE): the effect is in Polished's code instead (Everstone
-- in the evolution and breeding code, Exp. Share and Lucky Egg in the
-- experience, Soothe Bell in the happiness, Light Ball, Leek, Thick Club
-- and Lucky Punch in the damage and critical hits, Armor Suit in Mewtwo's
-- form).  By Polished's id.  The items held to evolve (Dragon Scale,
-- Upgrade, Protector...) are not here: they stay in ITEM with the stones.
Items.HOLD_ONLY = {
  EVERSTONE = true, EXP_SHARE = true, LUCKY_EGG = true, SOOTHE_BELL = true,
  LIGHT_BALL = true, LEEK = true, THICK_CLUB = true, LUCKY_PUNCH = true,
  ARMOR_SUIT = true,
}

local function heldEffect(effect)
  return effect ~= nil and effect ~= "HELD_NONE" and effect ~= 0
end

-- Whether an item of any pocket does something while a Pokemon holds it: it
-- has a held effect, or it is one of Items.HOLD_ONLY.  `id` is Polished's id
-- when the record does not carry it (`polishedId`).
function Items.worksHeld(def, id)
  if type(def) ~= "table" then return false end
  return heldEffect(def.heldEffect) or Items.HOLD_ONLY[def.polishedId or id] == true
end

-- Whether an item of Polished's ITEM pocket belongs in HELD ITEMS.
function Items.isHeld(def, id)
  if type(def) ~= "table" then return false end
  if def.pocket == "HELD" then return true end
  return def.pocket == "ITEM" and Items.worksHeld(def, id)
end

-- The pocket a record of Polished's goes in: its own, or HELD (above).
function Items.pocketFor(def, id)
  local pocket = def and Items.POCKET_IDS[def.pocket] and def.pocket or "ITEM"
  if pocket == "ITEM" and Items.isHeld(def, id) then return "HELD" end
  return pocket
end

-- The cart's own items (PR 1: the Gold Bottle Cap, GoldCap.lua):
-- each from one of Polished's (its price, pocket, menus and icon).
Items.EXTRA = {
  { id = "GOLD_BOTTLE_CAP", from = "BOTTLE_CAP", name = "Gold Cap",
    description = "Hyper Trains all\nsix stats at once.",
    -- The Bottle Cap's picture in the Big Nugget's two golds.
    colors = { { 255, 206, 74 }, { 156, 115, 16 } } },
  -- The Ilex Forest Headbutt tutor's key item (TreeMallet.lua): the Rare
  -- Bone's club in the Old Rod's two wood browns.
  { id = "TREE_MALLET", from = "RARE_BONE", name = "Tree Mallet", pocket = "KEY_ITEM",
    description = "A mallet to shake\nHeadbutt trees.",
    colors = { { 197, 156, 66 }, { 156, 107, 8 } } },
  -- The information unlocks (InfoUnlocks.lua,
  -- docs/dev/info-unlocks-plan.md), each a Polished picture in colours of
  -- its own.
  { id = "STAT_SCOPE", from = "SCOPE_LENS", name = "Stat Scope", pocket = "KEY_ITEM",
    description = "Shows IVs and EVs\nin the summary.",
    colors = { { 255, 132, 99 }, { 173, 41, 33 } } },
  { id = "EVO_CHIP", from = "UPGRADE", name = "Evo Chip", pocket = "KEY_ITEM",
    description = "Shows evolutions\nin the Pokédex.",
    colors = { { 173, 214, 255 }, { 66, 107, 214 } } },
  { id = "MOVE_JOURNAL", from = "PORTRAITMAIL", name = "Move Journal", pocket = "KEY_ITEM",
    description = "Lets your team\nrelearn moves.",
    colors = { { 239, 206, 140 }, { 140, 82, 33 } } },
  { id = "NAV_ANTENNA", from = "MAGNET", name = "Nav Antenna", pocket = "KEY_ITEM",
    description = "Lets the DexNav\ncall a species.",
    colors = { { 206, 206, 222 }, { 82, 90, 115 } } },
  { id = "TYPE_PRISM", from = "NEVERMELTICE", name = "Type Prism", pocket = "KEY_ITEM",
    description = "Shows the type of\nHidden Power.",
    colors = { { 222, 165, 255 }, { 115, 57, 189 } } },
  { id = "MOVE_CHIP", from = "DUBIOUS_DISC", name = "Move Chip", pocket = "KEY_ITEM",
    description = "The Pokédex lists\nevery level move.",
    colors = { { 156, 239, 156 }, { 33, 140, 66 } } },
  { id = "NAV_BOOSTER", from = "ELECTIRIZER", name = "Nav Booster", pocket = "KEY_ITEM",
    description = "Lets DexNav calls\nbuild up chains.",
    colors = { { 255, 231, 82 }, { 189, 115, 0 } } },
  -- Bugsy's TM Radar (docs/dev/tm-finder-plan.md): the Zoom Lens.
  { id = "TM_RADAR", from = "ZOOM_LENS", name = "TM Radar", pocket = "KEY_ITEM",
    description = "Use it to see the\nTMs you lack.",
    colors = { { 99, 214, 206 }, { 0, 115, 132 } } },
  -- The Orange Islands' three treasures (OrangeTreasures.lua,
  -- docs/dev/orange-treasures-plan.md): each from its stone's picture.
  { id = "FIRE_RELIC", from = "FIRE_STONE", name = "Fire Relic", pocket = "KEY_ITEM",
    description = "Fire Island's\ntreasure.",
    colors = { { 255, 165, 66 }, { 206, 49, 16 } } },
  { id = "ICE_RELIC", from = "ICE_STONE", name = "Ice Relic", pocket = "KEY_ITEM",
    description = "Ice Island's\ntreasure.",
    colors = { { 173, 231, 255 }, { 41, 115, 206 } } },
  { id = "VOLT_RELIC", from = "THUNDERSTONE", name = "Volt Relic", pocket = "KEY_ITEM",
    description = "Lightning Island's\ntreasure.",
    colors = { { 255, 239, 66 }, { 189, 140, 0 } } },
}

local META = {
  keyItems = true, machines = true, pockets = true, candies = true,
  engine = true, source = true, generation = true, timeCapsule = true,
}

function Items.engineId(polishedId)
  return Items.RENAMES[polishedId] or polishedId
end

local function isMachine(m)
  return m.number and m.id and not m.id:match("^MT_")
end

-- The three maps from Polished's numbers to engine ids, from the cache's
-- items.lua.  `machine` is keyed by the script's 0-based operand.
function Items.numbering(polished)
  local regular, key, machine = {}, {}, {}
  for id, def in pairs(polished) do
    if not META[id] and type(def) == "table" and def.index then
      regular[def.index] = Items.engineId(id)
    end
  end
  for id, def in pairs(polished.keyItems or {}) do
    if type(def) == "table" and def.index then key[def.index] = id end
  end
  for _, m in ipairs(polished.machines or {}) do
    if isMachine(m) then machine[m.number - 1] = m.id end
  end
  return { regular = regular, key = key, machine = machine }
end

-- What a TM sells for: the price on the first mart that sells it, or 0
-- (Polished's TMs are not sold back).
local function machinePrices(marts)
  local prices = {}
  for _, list in ipairs(marts and marts.lists or {}) do
    for _, row in ipairs(list.items or {}) do
      if row.price and prices[row.item] == nil then prices[row.item] = row.price end
    end
  end
  return prices
end

-- The records, in registration order: { id, record, base } where base is
-- the engine's current record for that id, or nil for a new one.
function Items.records(polished, marts, existing)
  local out = {}
  local function add(id, record)
    local base = existing(id)
    if base then
      -- Keep the engine's own fields (its index, its effect wiring) and put
      -- Polished's over them.
      local merged = {}
      for k, v in pairs(base) do merged[k] = v end
      for k, v in pairs(record) do merged[k] = v end
      merged.index = base.index
      record = merged
    end
    record.id = id
    out[#out + 1] = { id = id, record = record, base = base }
  end

  local regular = {}
  for id, def in pairs(polished) do
    if not META[id] and type(def) == "table" and def.index then regular[#regular + 1] = id end
  end
  table.sort(regular, function(a, b) return polished[a].index < polished[b].index end)
  for _, id in ipairs(regular) do
    local def = polished[id]
    add(Items.engineId(id), {
      name = def.name, price = def.price or 0,
      pocket = Items.pocketFor(def, id),
      heldEffect = def.heldEffect, heldParameter = def.heldParameter,
      description = def.description, fieldMenu = def.fieldMenu, battleMenu = def.battleMenu,
      canToss = true, canSelect = false, polishedId = id, polishedIndex = def.index,
    })
  end

  -- The cart's own items: each a copy of one of Polished's
  -- with its own name and description, registered after Polished's so no
  -- index of theirs moves.
  for _, extra in ipairs(Items.EXTRA) do
    local def = polished[extra.from]
    if type(def) == "table" then
      -- A key item (extra.pocket) is free, one of a kind and never tossed,
      -- with no use from the bag.
      local key = extra.pocket == "KEY_ITEM"
      add(extra.id, {
        name = extra.name, price = key and 0 or def.price or 0,
        pocket = key and "KEY_ITEM" or Items.POCKET_IDS[def.pocket] and def.pocket or "ITEM",
        heldEffect = "HELD_NONE", heldParameter = 0,
        description = extra.description,
        fieldMenu = key and "ITEMMENU_NOUSE" or def.fieldMenu, battleMenu = key and "ITEMMENU_NOUSE" or def.battleMenu,
        canToss = not key, canSelect = false, cartItem = true, cartIconFrom = extra.from, cartColors = extra.colors,
      })
    end
  end

  local keys = {}
  for id, def in pairs(polished.keyItems or {}) do
    if type(def) == "table" and def.index then keys[#keys + 1] = id end
  end
  table.sort(keys, function(a, b) return polished.keyItems[a].index < polished.keyItems[b].index end)
  for _, id in ipairs(keys) do
    local def = polished.keyItems[id]
    add(id, {
      name = def.name, price = 0, pocket = "KEY_ITEM",
      heldEffect = "HELD_NONE", heldParameter = 0,
      description = def.description, fieldMenu = def.fieldMenu, battleMenu = def.battleMenu,
      canToss = false, canSelect = def.selectable and true or false,
      polishedId = id, polishedKeyIndex = def.index,
    })
  end

  -- The Exp. Candies: sold by the Underground's candy
  -- man and kept in the Candy Jar, never in a pocket (CandyJar.lua sends
  -- them there).  Their price is the shop's.
  local candyPrices = {}
  for _, row in ipairs(marts and marts.expCandy or {}) do candyPrices[row.item] = row.price end
  local candies = {}
  for id, def in pairs(polished.candies or {}) do
    if type(def) == "table" and def.index then candies[#candies + 1] = id end
  end
  table.sort(candies, function(a, b) return polished.candies[a].index < polished.candies[b].index end)
  for _, id in ipairs(candies) do
    local def = polished.candies[id]
    add(id, {
      name = def.name, price = candyPrices[id] or 0, pocket = "ITEM",
      heldEffect = "HELD_NONE", heldParameter = 0, description = def.description,
      fieldMenu = "ITEMMENU_NOUSE", battleMenu = "ITEMMENU_NOUSE",
      canToss = false, canSelect = false, polishedId = id, polishedCandy = def.index,
    })
  end

  local prices = machinePrices(marts)
  for _, m in ipairs(polished.machines or {}) do
    if isMachine(m) then
      add(m.id, {
        name = m.label, price = prices[m.id] or 0, pocket = "TM_HM",
        heldEffect = "HELD_NONE", heldParameter = 0,
        fieldMenu = "ITEMMENU_PARTY", battleMenu = "ITEMMENU_NOUSE",
        canToss = false, canSelect = false,
        -- The pocket sorts by tmNumber: the HMs after every TM, the cart's
        -- new ones included (Polished numbers HM01 76, as TM76 is now).
        tmNumber = m.id:find("^HM_") and (Items.HM_SORT + m.number) or m.number,
        tmLabel = m.label, teaches = m.move,
        polishedId = m.id, polishedMachine = m.number,
      })
    end
  end

  -- The cart's new TMs (Teachables.lua, docs/dev/tm-tutor-egg-plan.md):
  -- TM76 on, Polished's TMs' fields with the cart's numbers.  The house's
  -- TM counter prices them (HouseServices.tmRowsFor).
  -- The fangs carry the price of their shop row (TmPlaces.SHOP).
  local shopPrice = {}
  for _, r in ipairs(require(ROOT .. "TmPlaces").SHOP.rows) do shopPrice[r.tm] = r.price end
  for _, m in ipairs(require(ROOT .. "Teachables").machines()) do
    add(m.id, {
      name = m.label, price = shopPrice[m.id] or 0, pocket = "TM_HM",
      heldEffect = "HELD_NONE", heldParameter = 0,
      fieldMenu = "ITEMMENU_PARTY", battleMenu = "ITEMMENU_NOUSE",
      canToss = false, canSelect = false,
      tmNumber = m.number, tmLabel = m.label, teaches = m.move,
      polishedId = m.id, polishedMachine = m.number, cartMachine = true,
    })
  end
  return out
end

-- ---------------------------------------------------------------- marts

-- Polished's MARTTYPE_* (constants/mart_constants.asm), by its number, as
-- the dialog the engine has.  The engine knows STANDARD, BITTER, BARGAIN
-- and PHARMACY (src/ui/gen2/MartMenu.lua); Polished's other money marts
-- differ in their lines only, so they open as STANDARD; the candy man's
-- has no BUY/SELL/QUIT, so it opens as BITTER and CandyJar.lua gives it its
-- lines.  BLUECARD is Buena's prize counter, paid in Blue Card points
-- (runtime/BlueCardMart.lua adds it).  BP is the clerks' flow at the cart's dialog
-- 11, paid in save.cartBattlePoints (runtime/BPMart.lua).
Items.MART_DIALOG = {
  MARTTYPE_STANDARD = 0, MARTTYPE_BITTER = 1, MARTTYPE_BARGAIN = 2, MARTTYPE_PHARMACY = 3,
  MARTTYPE_ROOFTOP = 0, MARTTYPE_SILPH = 5, MARTTYPE_ADVENTURER = 6,
  MARTTYPE_INFORMAL = 7, MARTTYPE_BAZAAR = 8, MARTTYPE_TM = 0, MARTTYPE_EXP_CANDY = 1,
  MARTTYPE_BP = 11,
}

-- SilphMart, AdventurerMart, InformalMart and BazaarMart (engine/items/
-- mart.asm) are HerbShop's flow (the intro, BuyMenu, the come-again; no
-- SELL) with their own lines, each one a label of the ROM's
-- (.SilphMartPointers and its siblings, the Text_* aliases resolved).
-- They opened as STANDARD before, with BUY/SELL/QUIT and
-- the standard clerk's lines.  They get the engine's dialog numbers 5 to 8
-- (Polished's own MARTTYPE_* numbers; the engine has 0 to 3), registered
-- on MartMenu's MART_TYPES with the PHARMACY flow's transcriptions behind.
Items.CLERK_MARTS = {
  [5] = { name = "SILPH", labels = {
    intro = "SilphMartIntroText", comeAgain = "SilphMartComeAgainText",
    howMany = "_HowManyText", finalPrice = "_PharmacyFinalPriceText",
    thanks = "_BargainShopThanksText", packFull = "_PharmacyPackFullText",
    noMoney = "_PharmacyNoMoneyText" } },
  [6] = { name = "ADVENTURER", labels = {
    intro = "AdventurerMartIntroText", comeAgain = "AdventurerMartComeAgainText",
    howMany = "_HowManyText", finalPrice = "_MartFinalPriceText",
    thanks = "_BargainShopThanksText", packFull = "_BargainShopPackFullText",
    noMoney = "_BargainShopNoFundsText" } },
  [7] = { name = "INFORMAL", labels = {
    intro = "InformalMartIntroText", comeAgain = "_PharmacyComeAgainText",
    howMany = "_HowManyText", finalPrice = "_PharmacyFinalPriceText",
    thanks = "_PharmacyThanksText", packFull = "_PharmacyPackFullText",
    noMoney = "_PharmacyNoMoneyText" } },
  [8] = { name = "BAZAAR", labels = {
    intro = "BazaarMartIntroText", comeAgain = "AdventurerMartComeAgainText",
    howMany = "_HowManyText", finalPrice = "_PharmacyFinalPriceText",
    thanks = "_BargainShopThanksText", packFull = "_PharmacyPackFullText",
    noMoney = "_PharmacyNoMoneyText" } },
  -- BTMart's lines (.BTMartPointers): Polished's MARTTYPE_BP is 11.
  [11] = { name = "BP", labels = {
    intro = "BTMartHowMayIHelpYouText", comeAgain = "BTMartComeAgainText",
    howMany = "_MartHowManyText", finalPrice = "BTMartCostsThisMuchText",
    thanks = "_MartThanksText", packFull = "BTMartBagFullText",
    noMoney = "BTMartInsufficientFundsText" } },
}

-- Puts the clerks' dialogs on the engine's MartMenu tables.
-- gen1recomp v0.4.7 dropped MartMenu.TEXTS (the Strings fallbacks): the
-- dialogs are LABELS alone, and a type absent from them reads as STANDARD.
-- Its MART_TYPES is local too, so a clerk's number is turned into the
-- type's name before MartMenu.new reads it (a name in LABELS is taken as is).
function Items.registerClerkMarts(MartMenu)
  if not MartMenu.LABELS then return false end
  local base = MartMenu.TEXTS and MartMenu.TEXTS.PHARMACY
  for number, row in pairs(Items.CLERK_MARTS) do
    if MartMenu.MART_TYPES then MartMenu.MART_TYPES[number] = row.name end
    if MartMenu.TEXTS then MartMenu.TEXTS[row.name] = setmetatable({}, { __index = base }) end
    MartMenu.LABELS[row.name] = row.labels
  end
  if not MartMenu.MART_TYPES and not MartMenu.cartClerkTypes then
    MartMenu.cartClerkTypes = true
    local new = Patch.original(MartMenu, "new")
    Patch.wrap(MartMenu, "new", function(game, opts, ...)
      local row = opts and type(opts.martType) == "number" and Items.CLERK_MARTS[opts.martType]
      if row then
        local copy = {}
        for k, v in pairs(opts) do copy[k] = v end
        copy.martType = row.name
        opts = copy
      end
      return new(game, opts, ...)
    end)
  end
  return true
end

-- The engine reads 34 marts ("0".."33", MartMenu's NUM_MARTS) and Polished
-- has 44.  The first 33 take their own slot; slot 33 is the cart's: a
-- `pokemart` for Polished's 34th mart or later writes that mart's list
-- there first (Items.stage, from ScriptLink).
Items.STAGE_SLOT = 33

-- Items no mart sells in the cart: the Linking Cord (Celadon Dept. Store
-- 4F), which does nothing here (Evolutions.lua: its rows evolve at 37).
Items.NOT_SOLD = { LINKING_CORD = true }

function Items.martLists(marts)
  local lists, points = {}, {}
  for i, list in ipairs(marts and marts.lists or {}) do
    local ids = {}
    for _, row in ipairs(list.items or {}) do
      local id = not Items.NOT_SOLD[row.item] and Items.engineId(row.item) or nil
      if id then ids[#ids + 1] = id end
      -- The BP marts' rows carry their price in points (`db item, points`).
      if id and row.points then
        points[i - 1] = points[i - 1] or {}
        points[i - 1][id] = row.points
      end
    end
    lists[i - 1] = ids
  end
  local function plain(rows)
    local ids = {}
    for _, row in ipairs(rows or {}) do ids[#ids + 1] = Items.engineId(row.item) end
    return ids
  end
  local bargain = {}
  for _, row in ipairs(marts and marts.bargain or {}) do
    bargain[#bargain + 1] = { item = Items.engineId(row.item), price = row.price }
  end
  return lists, bargain, {
    MARTTYPE_ROOFTOP = plain(marts and marts.rooftop and marts.rooftop[1]),
    MARTTYPE_EXP_CANDY = plain(marts and marts.expCandy),
  }, points
end

-- What a `pokemart` opens: the engine's dialog number and mart id, or nil
-- and why.  `polishedType` is the MARTTYPE_* name, `martId` Polished's
-- number.  `write(slot, ids)` puts a list into the engine's marts.  With
-- `save`, a money mart's list takes the tail `Items.martTail` answers
-- (phase 18's shops on Hard, challenge/Marts.lua), staged like a later
-- mart.
function Items.martFor(state, polishedType, martId, write, save)
  local dialog = Items.MART_DIALOG[polishedType]
  if dialog == nil then return nil, (polishedType or "?") .. " pays in points the engine does not keep" end
  local special = state.special[polishedType]
  if special then
    write(Items.STAGE_SLOT, special)
    return dialog, Items.STAGE_SLOT
  end
  if dialog == Items.MART_DIALOG.MARTTYPE_BARGAIN then return dialog, 0 end
  -- A BP mart's prices: its list's points, for the mart about to open.
  if state.points then Items.stagedPoints = state.points[martId] end
  local tail = Items.martTail and dialog == Items.MART_DIALOG.MARTTYPE_STANDARD
    and Items.martTail(save, martId) or nil
  if tail and state.lists[martId] then
    local ids = {}
    for _, id in ipairs(state.lists[martId]) do ids[#ids + 1] = id end
    for _, id in ipairs(tail) do ids[#ids + 1] = id end
    write(Items.STAGE_SLOT, ids)
    return dialog, Items.STAGE_SLOT
  end
  if martId < Items.STAGE_SLOT then return dialog, martId end
  local list = state.lists[martId]
  if not list then return nil, "no mart " .. tostring(martId) end
  write(Items.STAGE_SLOT, list)
  return dialog, Items.STAGE_SLOT
end

-- ---------------------------------------------------------------- maps

-- Item balls and hidden items, once the items are in: the engine reads an
-- item ball's `itemball = { item, quantity }` (World's A-press arm) and a
-- hidden item's `hiddenItem = { item, event }` on a BGEVENT_ITEM row
-- (src/world/gen2/HiddenItems.lua), both with the engine's item index.
-- These are writes into tables the cart itself put in game.data
-- (DataRouting), like MapEvents'.
-- MapEvents switched Polished's hidden items off (kind -1) until now; they
-- come back on as Crystal's BGEVENT_ITEM (7).
Items.BGEVENT_ITEM = 7

--
-- `machineName(id)` gives a machine's ball line ("HM06 Waterfall"), kept in
-- Items.machineBalls by engine index for the ball's pickup script (below).
Items.machineBalls = {}
-- constants/script_constants.asm (const_def -1): PLAYEREVENT_ITEMBALL 3,
-- PLAYEREVENT_TMHMBALL 10, PLAYEREVENT_KEYITEMBALL 11.
Items.PLAYEREVENT_KEYITEMBALL = 11

function Items.placeOnMaps(maps, indexOf, numbering, machineName)
  local counts = { balls = 0, hidden = 0, missing = 0 }
  for _, def in pairs(maps) do
    if type(def) == "table" then
      for _, obj in ipairs(def.objects or {}) do
        if obj.typeId == 1 and obj.cartMachine then
          -- A ball of the cart's (TmPlaces.lua): the TM by its engine id.
          local index = indexOf(obj.cartMachine)
          if index then
            obj.itemball = { item = index, quantity = 1 }
            if machineName then Items.machineBalls[index] = machineName(obj.cartMachine) end
            counts.balls = counts.balls + 1
          else
            counts.missing = counts.missing + 1
          end
        elseif obj.typeId == 1 and obj.item then
          -- `tmhmball` writes the machine's (0-based) constant and a
          -- quantity of 0; `itemball` an item and its quantity.
          -- The ball's player event (the object's sight byte):
          -- PLAYEREVENT_KEYITEMBALL's item is a key item, numbered apart.
          local key = obj.sight == Items.PLAYEREVENT_KEYITEMBALL
          local tm = not key and (obj.quantity or 1) == 0
          local id = key and numbering.key and numbering.key[obj.item]
            or tm and numbering.machine[obj.item] or numbering.regular[obj.item]
          local index = indexOf(id)
          if index then
            obj.itemball = { item = index, quantity = (tm or key) and 1 or obj.quantity }
            if tm and machineName then Items.machineBalls[index] = machineName(numbering.machine[obj.item]) end
            counts.balls = counts.balls + 1
          else
            counts.missing = counts.missing + 1
          end
        end
      end
      for _, ev in ipairs(def.bgEvents or {}) do
        if ev.polishedEvent == "BGEVENT_ITEM" and ev.item then
          local index = indexOf(numbering.regular[ev.item])
          if index and ev.eventFlag then
            ev.kind = Items.BGEVENT_ITEM
            ev.hiddenItem = { item = index, event = ev.eventFlag }
            counts.hidden = counts.hidden + 1
          else
            counts.missing = counts.missing + 1
          end
        end
      end
    end
  end
  return counts
end

-- ---------------------------------------------------------------- apply

-- The patches listed at the top.  `engine` gives the modules, so a test can
-- hand in stand-ins.
Items.SFX_GET_TM = 0x9b

-- How many items can live in each pocket of `items`, counted once per
-- items table (the registries do not change after the boot).
local rooms = setmetatable({}, { __mode = "k" })
function Items.rooms(items)
  if type(items) ~= "table" then return {} end
  local out = rooms[items]
  if out then return out end
  out = {}
  for _, def in pairs(items) do
    if type(def) == "table" and def.pocket then out[def.pocket] = (out[def.pocket] or 0) + 1 end
  end
  rooms[items] = out
  return out
end

-- The pocket Lyra's pack opens on.  The engine plays Crystal's
-- TutorialPack: the pack opens and the DUDE_RIGHT_A stream presses RIGHT
-- once, then A, which in Crystal's order (ITEM, BALL, ...) crosses from
-- the items to the balls.  The cart's order has HELD ITEMS and MEDICINE in
-- between, and a pack has no Cancel row any more (bag plan, decision 5), so
-- RIGHT from ITEMS landed on an empty HELD ITEMS where A has nothing to
-- pick: the lesson stopped there for good.  Opening on the pocket before
-- BALL keeps the one press landing on the balls whatever the order.
function Items.tutorialPocket(pockets)
  for i, p in ipairs(pockets or {}) do
    if p.id == "BALL" then
      local before = pockets[i - 1] or pockets[#pockets]
      return before and before.id or "BALL"
    end
  end
  return nil
end

function Items.patchEngine(engine)
  local Bag, Game2 = engine.Bag, engine.Game2
  local capacity = Bag.capacity
  Patch.replace(Bag, "capacity", function(data, pocket)
    local items = data and data.items
    if not items then
      local ok, Data = pcall(require, "src.core.Data")
      items = ok and type(Data) == "table" and Data.items or nil
    end
    local room = Items.rooms(items)[pocket or "ITEM"]
    if room then return math.max(room, capacity(data, pocket)) end
    return capacity(data, pocket)
  end)
  local consume = Patch.original(Game2, "consumeItem")
  Patch.wrap(Game2, "consumeItem", function(self, itemId)
    local def = self.data and self.data.items and self.data.items[itemId]
    if def and def.pocket == "TM_HM" then return end
    return consume(self, itemId)
  end)

  local PackMenu = engine.PackMenu
  local pockets = PackMenu.POCKETS
  local labels = {}
  for _, p in ipairs(pockets) do labels[p.id] = p.label end
  for i = #pockets, 1, -1 do pockets[i] = nil end
  for i, p in ipairs(Items.POCKET_ORDER) do pockets[i] = { id = p.id, label = labels[p.id] or p.label } end
  -- Give from the party (HeldItemMenu) and from the PC's boxes opens the
  -- bag as a chooser with no pocket named: on HELD ITEMS (decision 7).
  -- A caller that names its pocket (the garden's Berries) keeps it.
  -- Lyra's catching lesson opens on the pocket before the balls, so that
  -- the engine's one RIGHT press (DUDE_RIGHT_A) lands on them; see
  -- Items.tutorialPocket.  Her pack is not the player's, so it neither
  -- reads nor writes the player's remembered pocket and rows.
  if PackMenu.new then
    local new = Patch.original(PackMenu, "new")
    Patch.wrap(PackMenu, "new", function(game, opts, ...)
      local tutorial = type(opts) == "table" and opts.tutorial
      if type(opts) == "table" and opts.pocket == nil and (opts.give or tutorial) then
        local copy = {}
        for k, v in pairs(opts) do copy[k] = v end
        copy.pocket = tutorial and Items.tutorialPocket(pockets) or "HELD"
        opts = copy
      end
      local menu = new(game, opts, ...)
      if tutorial and type(menu) == "table" then
        menu.cursorStore = nil
        menu.index, menu.scroll = 1, 0
      end
      return menu
    end)
  end
  local rebuild = Patch.original(PackMenu, "rebuild")
  Patch.wrap(PackMenu, "rebuild", function(self, ...)
    local result = rebuild(self, ...)
    local pocket = self:pocket()
    if pocket and Items.NEW_POCKETS[pocket.id] then
      for _, row in ipairs(self.rows or {}) do row.showCount = true end
    end
    return result
  end)

  local PackGfx, Chrome = engine.PackGfx, engine.Chrome
  local draw = Patch.original(PackGfx, "draw")
  Patch.wrap(PackGfx, "draw", function(self, pocketId, ...)
    local new = Items.NEW_POCKETS[pocketId]
    if not new then return draw(self, pocketId, ...) end
    local result = draw(self, "ITEM", ...)
    Chrome.box(0, 7, 5, 3)
    Chrome.printThrough(new.plaque, 0, 8, Chrome.DEFAULT_BOX_PALETTE)
    return result
  end)

  -- A TM or HM ball (FindTMHMInBallScript, engine/events/itemball.asm):
  -- "<PLAYER> found HM06 Waterfall!" (the machine's name, a space and its
  -- move's) and SFX_GET_TM, where the engine's ball script, Crystal's, names
  -- the machine alone and rings SFX_ITEM.  The "put the HM06 in the TM
  -- Pocket." line after it is the engine's itemnotify, as tmhmnotify's.
  -- `drainSfx` (ScriptLink's playsound) stops whatever effect is still
  -- going first: the engine's PlaySFX drops an effect whose id is above
  -- the sounding one's, and SFX_GET_TM's ($9b) is above nearly all, so the
  -- TM ball rang nothing (playtest, 2026-11-18).
  local HiddenItems = engine.HiddenItems
  if HiddenItems then
    local ballPickup = Patch.original(HiddenItems, "ballPickupScript")
    -- gen1recomp v0.4.7 adds `data` (the ROM's text) after sfxId.
    Patch.wrap(HiddenItems, "ballPickupScript", function(item, quantity, objectId, sfxId, ...)
      local script = ballPickup(item, quantity, objectId, sfxId, ...)
      local name = Items.machineBalls[item]
      if not name then return script end
      for i, row in ipairs(script) do
        if row.op == "getitemname" then
          script[i] = { op = "getstring", string = name }
        elseif row.op == "playsound" then
          script[i] = { op = "playsound", id = sfxId and sfxId("Sfx_GetTm", Items.SFX_GET_TM) or Items.SFX_GET_TM,
            drainSfx = true }
        end
      end
      return script
    end)
  end

  local Vm = engine.Vm
  Patch.replace(Vm, "pocketName", function(self, item)
    local pocket = self.getItemPocketFn and item and self.getItemPocketFn(item)
    return Items.POCKET_NAMES[pocket] or Items.POCKET_NAMES.ITEM
  end)
end

function Items.apply(mod, cache, Log)
  local polished = cache:data("items")
  local marts = cache:data("marts")
  local registry = mod.content.items
  local stats = { overridden = 0, added = 0, removed = 0, failed = 0 }
  local failures = {}
  local function fail(id, err)
    stats.failed = stats.failed + 1
    if #failures < 8 then failures[#failures + 1] = tostring(id) .. ": " .. tostring(err) end
  end
  local function existing(id)
    local ok, def = pcall(registry.get, registry, id)
    return ok and def or nil
  end

  local numbering = Items.numbering(polished)
  local records = Items.records(polished, marts, existing)
  local mine = {}
  for _, entry in ipairs(records) do
    mine[entry.id] = true
    local ok, err
    if entry.base then
      ok, err = pcall(registry.override, registry, entry.id, entry.record)
      if ok then stats.overridden = stats.overridden + 1 end
    else
      ok, err = pcall(registry.register, registry, entry.id, entry.record)
      if ok then stats.added = stats.added + 1 end
    end
    if not ok then fail(entry.id, err) end
  end
  -- Crystal's TMs and HMs Polished does not have would share TM numbers
  -- with Polished's: they go.  Crystal's other items stay (engine code
  -- reads some by id), out of reach of Polished's scripts.
  local stale = {}
  for id in registry:each() do
    local def = existing(id)
    if not mine[id] and def and def.pocket == "TM_HM" then stale[#stale + 1] = id end
  end
  for _, id in ipairs(stale) do
    local ok, err = pcall(registry.remove, registry, id)
    if ok then stats.removed = stats.removed + 1 else fail(id, err) end
  end

  -- The bag's room (Bag.capacity, below; Gen 2's `constants` registry
  -- writes gen2Constants, which Bag does not read).
  Items.patchEngine({
    Bag = require("src.inventory.Bag"), Game2 = require("src.core.Game2"),
    PackMenu = require("src.ui.gen2.PackMenu"), PackGfx = require("src.ui.gen2.PackGfx"),
    Chrome = require("src.ui.gen2.Chrome"), Vm = require("src.script.gen2.Vm"),
    HiddenItems = require("src.world.gen2.HiddenItems"),
  })

  -- The marts.
  local lists, bargain, special, points = Items.martLists(marts)
  local martRegistry = mod.content.marts
  stats.marts = 0
  for n = 0, Items.STAGE_SLOT - 1 do
    if lists[n] then
      local okMart, errMart = pcall(martRegistry.override, martRegistry, tostring(n), lists[n])
      if okMart then stats.marts = stats.marts + 1 else fail("mart " .. n, errMart) end
    end
  end
  local okBargain, errBargain = pcall(martRegistry.override, martRegistry, "bargain", bargain)
  if not okBargain then fail("bargain", errBargain) end

  local okMenu, MartMenu = Patch.require("src.ui.gen2.MartMenu")
  if okMenu and type(MartMenu) == "table" then Items.registerClerkMarts(MartMenu) end

  Items.state = {
    numbering = numbering, lists = lists, special = special, points = points,
    martTypes = cache:data("constants").martTypeOrder or {},
  }
  stats.failures = failures
  if Log then
    Log.say("items: %d of the engine's given Polished's attributes, %d new, %d of Crystal's TMs/HMs removed, %d refused; %d marts",
      stats.overridden, stats.added, stats.removed, stats.failed, stats.marts)
    for _, line in ipairs(failures) do Log.say("  items refused: %s", line) end
  end
  return stats
end

-- A machine's ball line from game.data: "HM06 Waterfall".
function Items.machineName(data)
  return function(id)
    local items, moves = data and data.items, data and data.moves
    local def = items and items[id]
    if type(def) ~= "table" then return nil end
    local move = moves and def.teaches and moves[def.teaches]
    local label = def.tmLabel or def.name or id
    return move and move.name and (label .. " " .. move.name) or label
  end
end

-- After the registries are in game.data: the engine index for an engine id.
function Items.indexOf(data)
  return function(id)
    local def = id and data and data.items and data.items[id]
    return type(def) == "table" and def.index or nil
  end
end

return Items
