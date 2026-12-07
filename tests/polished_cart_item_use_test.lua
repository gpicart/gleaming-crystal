-- The cart's bag effects (cart/runtime/ItemUse.lua) and fishing
-- (cart/runtime/Fishing.lua) on stand-in data.  The real cache's run is
-- cart/tests/drivers/items2.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local ItemUse = dofile("cart/runtime/ItemUse.lua")
local Fishing = dofile("cart/runtime/Fishing.lua")

local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local romText = {
  _RecoveredSomeHPText = "{STRBUF}\nrecovered {NUM}HP!{DONE}",
  _HealthReturnedText = "{STRBUF}'s\nhealth returned.{DONE}",
  _UseSweetHoneyText = "{PLAYER} spread\nthe Sweet Honey!{DONE}",
}

-- Lines.
eq(ItemUse.line(romText, "_RecoveredSomeHPText", "Pidgey", 60), "Pidgey\nrecovered 60HP!", "a line's slots")
eq(ItemUse.line(romText, "_UseSweetHoneyText"), "{PLAYER} spread\nthe Sweet Honey!", "{PLAYER} stays")
eq(ItemUse.line({}, "_WokeUpText", "Abra"), "Abra\nwoke up.", "the fallback line")

-- Amounts.
local mon = { maxHp = 100, hp = 1 }
eq(ItemUse.healAmount("SUPER_POTION", 60, mon), 60, "the parameter is the HP")
eq(ItemUse.healAmount("MAX_POTION", 255, mon), 999, "255 is all of it")
eq(ItemUse.healAmount("SITRUS_BERRY", 0, mon), 25, "Sitrus: a quarter")
eq(ItemUse.healAmount("FIGY_BERRY", 0, mon), 33, "Figy: a third")

local function use(id, param, target, extra)
  local rec = ItemUse.record(id, param, romText)
  local ctx = { mon = target, item = id }
  for k, v in pairs(extra or {}) do ctx[k] = v end
  return rec.use(ctx), rec
end
local r, rec = use("SUPER_POTION", 60, mon)
check(r.used and mon.hp == 61 and rec.action == "heal", "a Super Potion heals 60")
eq(r.text, "?\nrecovered 60HP!", "with Polished's line")
mon.hp = 100
check(not use("POTION", 20, mon).used, "a full mon refuses")
mon.hp = 0
check(not use("POTION", 20, mon).used, "a fainted mon refuses")
mon.hp, mon.nickname = 10, "Bird"
r = use("ENERGY_ROOT", 120, mon)
check(r.used and mon.hp == 100 and r.text:find("bitter"), "Energy Root heals 120 and looks bitter")

-- Statuses by mask.
local burned = { maxHp = 20, hp = 20, status = "brn", nickname = "Abra" }
check(not use("ANTIDOTE", 8, burned).used, "an Antidote leaves a burn")
r = use("RAGECANDYBAR", 255, burned)
check(r.used and burned.status == nil and r.text == "Abra's\nhealth returned.", "255 cures every status")
local asleep = { maxHp = 20, hp = 20, status = "sleep" }
check(use("CHESTO_BERRY", 7, asleep).used, "SLP_MASK cures sleep")
check(ItemUse.record("PERSIM_BERRY", 0, romText) == nil, "the Persim Berry keeps the engine's")

-- The families on the cache's attributes, by engine id.
local items = { POTION = { heldParameter = 20 }, LEPPA_BERRY = { heldParameter = 255 },
  ICE_STONE = { heldParameter = 0 }, PARALYZEHEAL = { heldParameter = 64 }, AIR_BALLOON = { heldParameter = 0 } }
local ids = {}
for _, e in ipairs(ItemUse.records(items, romText, function(id)
  return ({ LEPPA_BERRY = "MYSTERYBERRY", PARALYZEHEAL = "PARLYZ_HEAL" })[id] or id end)) do
  ids[#ids + 1] = e.id .. ":" .. e.record.action
end
eq(table.concat(ids, ","), "ICE_STONE:stone,MYSTERYBERRY:pp,PARLYZ_HEAL:status,POTION:heal",
  "one record per family item, on the engine's id")

-- Ability Capsule and Ability Patch.
local three = { "OVERGROW", "CHLOROPHYLL", "LEAF_GUARD" }
local function slotMon(slot, extra)
  local m = { species = "X", nickname = "Leaf", dvs = { abilitySlot = slot } }
  for k, v in pairs(extra or {}) do m[k] = v end
  return m
end
eq(ItemUse.abilityTarget("ABILITY_CAP", slotMon(1), three), 2, "a capsule swaps 1 to 2")
eq(ItemUse.abilityTarget("ABILITY_CAP", slotMon(2), three), 1, "and 2 to 1")
eq(ItemUse.abilityTarget("ABILITY_CAP", slotMon(3), three), nil, "a hidden ability refuses the capsule")
eq(ItemUse.abilityTarget("ABILITY_CAP", slotMon(1), { "LEVITATE", "LEVITATE", "X" }), nil,
  "two equal regular abilities refuse the capsule")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(1), three), 3, "a patch gives 1 the hidden one")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(2), three), 3, "and 2")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(3), three), 1, "and the hidden one back to 1")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(1), { "A", "B", "A" }), nil,
  "a patch that would not change the ability refuses")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(1, { isEgg = true }), three), nil, "an egg refuses")
eq(ItemUse.abilityTarget("ABILITYPATCH", { species = "X" }, three), nil, "a mon with no personality refuses")
eq(ItemUse.abilityTarget("ABILITYPATCH", slotMon(1), nil), nil, "no abilities refuse")
local namer = ItemUse.abilityNamer({ abilityOrder = { "NO_ABILITY", "OVERGROW", "LEAF_GUARD" } },
  { abilities = { [0] = "—", "Overgrow", "Leaf Guard" } })
eq(namer("LEAF_GUARD"), "Leaf Guard", "the ROM's ability name by index")
eq(namer("UNKNOWN"), "UNKNOWN", "an unknown ability keeps its id")

-- The bag's flow: the party list, YES/NO, the slot, the item spent.
do
  local pushed, said, popped = {}, {}, 0
  local saved = { Screens = package.loaded["src.ui.Screens"], TextBox = package.loaded["src.render.TextBox"],
    Strings = package.loaded["src.core.Strings"] }
  package.loaded["src.ui.Screens"] = { push = function(_, name, opts)
    pushed[#pushed + 1] = { name = name, opts = opts }
  end }
  package.loaded["src.render.TextBox"] = { new = function(_, text, onDone, opts)
    return { text = text, onDone = onDone, opts = opts } end }
  package.loaded["src.core.Strings"] = function(s) return s end
  local boxes, spent = {}, {}
  local target = slotMon(1)
  local game = {
    save = { party = { target } },
    stack = { push = function(_, box) boxes[#boxes + 1] = box end, pop = function() popped = popped + 1 end },
    say = function(_, text, onDone) said[#said + 1] = text; if onDone then onDone() end end,
    consumeItem = function(_, id) spent[#spent + 1] = id end,
  }
  local deps = { polishedId = "ABILITYPATCH", romText = {}, abilitiesOf = function() return three end,
    abilityName = function(id) return id == "LEAF_GUARD" and "Leaf Guard" or id end }
  ItemUse.useAbilityItem(game, "ABILITYPATCH", deps)
  eq(pushed[1] and pushed[1].name, "Gen2PartyMenu", "the party list opens")
  eq(pushed[1].opts.prompt, "useItem", "under Use on which")
  pushed[1].opts.onChoose(1, target)
  eq(boxes[1] and boxes[1].text, "Change ability to\nLeaf Guard?", "Polished's question with the new ability")
  boxes[1].opts.choice(false)
  check(target.dvs.abilitySlot == 1 and #spent == 0 and popped == 0, "NO changes nothing and stays on the list")
  pushed[1].opts.onChoose(1, target)
  boxes[2].opts.choice(true)
  check(target.dvs.abilitySlot == 3 and spent[1] == "ABILITYPATCH", "YES writes the hidden slot and spends the patch")
  eq(said[#said], "The ability was\nchanged!", "Polished's line")
  eq(popped, 1, "and the list closes")
  deps.polishedId = "ABILITY_CAP"
  ItemUse.useAbilityItem(game, "ABILITY_CAP", deps)
  pushed[2].opts.onChoose(1, target)
  eq(said[#said], ItemUse.NO_EFFECT, "a capsule on a hidden ability has no effect")
  eq(#boxes, 2, "and asks nothing")
  game.save.party = {}
  ItemUse.useAbilityItem(game, "ABILITY_CAP", deps)
  eq(#pushed, 2, "an empty party opens no list")
  package.loaded["src.ui.Screens"], package.loaded["src.render.TextBox"], package.loaded["src.core.Strings"] =
    saved.Screens, saved.TextBox, saved.Strings
end

-- Fishing.
local polished = {
  fishGroups = { FISHGROUP_SHORE = { chance = 165, itemChance = 178, index = 0,
    old = { { chance = 179, species = "MAGIKARP", level = 10 }, { chance = 255, species = "KRABBY", level = 10 } },
    good = { { chance = 89, species = "MAGIKARP", level = 20 }, { chance = 255, level = 20 } },
    super = {} } },
  timeFish = { day = "CORSOLA", night = "STARYU" },
}
local groups = Fishing.groups(polished)
local good = groups.FISHGROUP_SHORE.good
check(good[2].species == 0 and good[2].day.species == "CORSOLA" and good[2].nite.species == "STARYU",
  "a species-0 row is Corsola by day, Staryu by night")
local function fixed(v) return function() return v end end
eq(Fishing.pick(groups.FISHGROUP_SHORE, "old", "DAY", fixed(179)).species, "MAGIKARP",
  "a roll equal to the chance picks the row")
eq(Fishing.pick(groups.FISHGROUP_SHORE, "old", "DAY", fixed(180)).species, "KRABBY", "one over picks the next")
eq(Fishing.pick(groups.FISHGROUP_SHORE, "good", "EVE", fixed(200)).species, "STARYU", "the evening is night")
eq(Fishing.pick(groups.FISHGROUP_SHORE, "good", "DAY", fixed(200)).species, "CORSOLA", "the day is Corsola")
local fishItems = { old = "PEARL", good = "BIG_PEARL", super = "BOTTLE_CAP" }
local group = polished.fishGroups.FISHGROUP_SHORE
eq(Fishing.hookedItem(group, "old", fishItems, fixed(0)), "PEARL", "a miss under the item chance hooks a Pearl")
eq(Fishing.hookedItem(group, "old", fishItems, fixed(13)), nil, "and over it, nothing")
eq(Fishing.hookedItem(group, "super", fishItems, fixed(0)), "BOTTLE_CAP", "the Super Rod's 1 in 10")
eq(Fishing.hookedItem(group, "super", fishItems, function(n) return n == 10 and 3 or 0 end), nil,
  "and its other nine")
local maps = { ROUTE_32 = {}, X = {} }
eq(Fishing.placeOnMaps(maps, { ROUTE_32 = "FISHGROUP_QWILFISH", NOT_A_MAP = "FISHGROUP_POND" }), 1, "groups onto maps")
eq(maps.ROUTE_32.fishGroup, "FISHGROUP_QWILFISH", "the map's group")

-- The Basement Key: facing the Warehouse Entrance's door, the door's script.
local door = { x = 16, y = 6, scriptKey = "1c:51da" }
local warehouse = { map = { id = "WAREHOUSE_ENTRANCE", def = { bgEvents = { door } } },
  player = { cellX = 16, cellY = 7, facing = "up" } }
eq(ItemUse.basementDoorScript(warehouse), "1c:51da", "facing the door, the door's script")
warehouse.player.facing = "left"
eq(ItemUse.basementDoorScript(warehouse), nil, "facing elsewhere, nothing")
eq(ItemUse.basementDoorScript({ map = { id = "ROUTE_29" }, player = { cellX = 16, cellY = 7, facing = "up" } }),
  nil, "on another map, nothing")

-- The Poke Doll: a wild battle ends with the line; a trainer battle refuses.
local function dollScreen(wild)
  local s = { queue = {}, pushed = {}, used = 0 }
  s.battle = { wild = wild, events = {} }
  function s.battle:emit(ev) self.events[#self.events + 1] = ev end
  function s.battle:endBattle(outcome) self.over, self.outcome = true, outcome end
  function s.battle:takeEvents() local e = self.events; self.events = {}; return e end
  function s:consumeItem() self.used = self.used + 1 end
  function s:pushAll(list) for _, ev in ipairs(list) do self.pushed[#self.pushed + 1] = ev end end
  function s:advanceQueue() self.advanced = true end
  return s
end
local wild = dollScreen(true)
check(ItemUse.usePokeDoll(wild, "POKE_DOLL", { _ItemUsedText = "{PLAYER} used the\n{STRBUF}.{DONE}" }, "KRIS",
  "Poké Doll"), "the doll is used in a wild battle")
eq(wild.battle.outcome, "run", "the battle ends")
eq(wild.used, 1, "one doll is spent")
eq(wild.pushed[1] and wild.pushed[1].text, "KRIS used the\nPoké Doll.", "with Polished's line")
local trainer = dollScreen(false)
check(not ItemUse.usePokeDoll(trainer, "POKE_DOLL", {}, "KRIS"), "not in a trainer battle")
eq(trainer.used, 0, "and nothing is spent")

-- The `item.use` link: "isn't the time" for the tickets in the field pack.
local wrapped
local fakeMod = { hooks = { wrap = function(_, name, fn) if name == "item.use" then wrapped = fn end end } }
ItemUse.hookUse(fakeMod, function(id) return id end, {}, { of = function() return 0 end })
local shown
local pack = { showMessage = function(_, text) shown = text end, romText = function(_, label) return label end }
local passed = false
wrapped(function() passed = true end, {}, nil, "MYSTICTICKET", nil, pack)
eq(shown, "_OakThisIsntTheTimeText", "a ticket says it isn't the time")
check(not passed, "and the engine does not open the party")
wrapped(function() passed = true end, {}, nil, "POTION", nil, pack)
check(passed, "another item goes on to the engine")

-- Anything the engine answered with nothing at all: isn't the time.  A use
-- that opened something, or put up a line, is left alone.
shown = nil
local stack = { top = function(self) return self.screens[#self.screens] end, screens = { pack } }
local game = { stack = stack }
wrapped(function() end, game, nil, "GANLON_BERRY", nil, pack)
eq(shown, "_OakThisIsntTheTimeText", "a pinch berry from the field: isn't the time")
shown = nil
wrapped(function() stack.screens[2] = {} end, game, nil, "POTION", nil, pack)
eq(shown, nil, "a party list opened: nothing added")
stack.screens[2] = nil
pack.message = { "Used." }
wrapped(function() end, game, nil, "REPEL", nil, pack)
eq(shown, nil, "a line of its own: nothing added")
pack.message = nil
shown = nil
stack.push = function(self, screen) self.screens[#self.screens + 1] = screen end
game.save = { polishedApricorns = { 0, 4, 0, 0, 0, 0, 99 } }
game.data = { items = { MOON_BALL = { name = "Moon Ball" } } }
passed = false
wrapped(function() passed = true end, game, nil, "APRICORN_BOX", nil, pack)
local box = stack.screens[2]
check(box and box.screenId == "GleamingApricornBox" and not passed and shown == nil,
  "the Apricorn Box opens its screen over the pack")
check(box and box.counts[2] == 4 and box.counts[7] == 99 and box.index == 2, "with the counts, on the first one held")
check(box and box.balls[3] == "Moon Ball" and box.balls[1] == "LEVEL_BALL" and box.names[1] == "Red Apricorn",
  "the balls' names (the item's, else its id) and the Apricorns'")
stack.screens[2] = nil

print(("polished_cart_item_use_test: %d/%d"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
