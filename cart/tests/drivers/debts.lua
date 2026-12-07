-- Phase 6's debts in the running game (docs/dev/phase7-plan.md, PR 1b).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/debts.lua
--
-- 1. The item's icon in the text box: an item, a key item and a TM given
--    with `verbosegiveitem`, each received line with its icon.
-- 2. The hidden grotto on Route 32: the tree's question, the grotto map (no
--    map sign), the first grotto's Pokemon (its icon on the map in its
--    colours, a battle with its hidden ability, never shiny, at the grotto's
--    level), the way back to Route 32 by the grotto's warp, the grotto empty for the rest of the day; then a
--    new day with an item ball (found with its icon) and one with a hidden
--    item.
-- 3. The party menu: an egg one cycle from hatching shakes at the fast
--    speed, one far from it at the slow one; two Pidgey with other DVs in
--    other colours.
--
-- Stand-ins: the warp onto Route 32 under the tree, the grotto's roll forced
-- for the item and hidden item days, the day moved by hand.  All logged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local P = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/route.lua")(L, W, "debts")
local Mon = require("src.battle.gen2.Mon")
local Battle = require("src.battle.gen2.Battle")
local Screens = require("src.ui.Screens")

local function loaded(pattern)
  for name, mod in pairs(package.loaded) do
    if type(name) == "string" and name:find(pattern) then return mod end
  end
end

return function(game)
  L.open("debts")
  L.U.wait(30)
  local world, data, save = game.world, game.data, game.save
  L.check(world and world.map, "the world is up (%s)", tostring(world and world.map and world.map.id))
  local ItemIcon, Grottoes, VaryColors = loaded("ui%.ItemIcon$"), loaded("%.Grottoes$"), loaded("ui%.VaryColors$")
  L.check(ItemIcon and Grottoes and VaryColors, "the cart's ItemIcon, Grottoes and VaryColors are loaded")
  local lead = Mon.new(data, "TYPHLOSION", 60)
  lead.moves = { { id = "FLAMETHROWER", pp = 15, maxPp = 15 } }
  save.party = { lead }
  save.inventory = save.inventory or {}

  -- 1. The icon.
  local function engineItem(id)
    local def = data.items[id]
    L.check(type(def) == "table" and def.index, "%s is an engine item (%s)", id, tostring(def and def.index))
    return def
  end
  local function give(id, label)
    local def = engineItem(id)
    local box
    world.vm:start({ { op = "opentext" }, { op = "verbosegiveitem", item = def.index, quantity = 1 },
      { op = "closetext" }, { op = "end" } })
    L.waitFor("the received line for " .. id, function()
      local top = game.stack:top()
      if type(top) == "table" and top.isTextBox and top.cartItemIcon and (top.done or top.waiting) then
        box = top
        return true
      end
      return false
    end, 900)
    L.U.wait(8)
    P.shot(game, "icon-" .. label)
    local pages = P.through(game, "giving " .. id)
    return box, pages
  end
  local POTION = give("POTION", "potion")
  L.check(POTION.cartItemIcon.label ~= nil, "the Potion's line shows the icon %s", tostring(POTION.cartItemIcon.label))
  L.check(POTION.cartItemIcon.colors[2][1] ~= 255 or POTION.cartItemIcon.colors[3][1] ~= 255,
    "in the Potion's own colours")
  local keyId = data.items.BICYCLE and "BICYCLE" or "OLD_ROD"
  local KEY = give(keyId, "key")
  L.check(KEY.cartItemIcon.label ~= nil, "the key item's line shows %s", tostring(KEY.cartItemIcon.label))
  local tm
  for id, def in pairs(data.items) do
    if type(def) == "table" and def.pocket == "TM_HM" and def.teaches == "DYNAMICPUNCH" then tm = id end
  end
  L.check(tm ~= nil, "TM01 is in the engine (%s)", tostring(tm))
  local TM = give(tm, "tm")
  L.check(TM.cartItemIcon.label == "TMHMIcon", "the TM's line shows the TM icon (%s)", tostring(TM.cartItemIcon.label))

  -- 2. The grotto.
  local st = Grottoes.state(save)
  st.contents, st.day, st.current = {}, nil, nil
  world.vm.events:set(Grottoes.SAW_FIRST, false)
  L.say("stand-in: warped under Route 32's grotto tree")
  world:warpToMapId("ROUTE_32", 4, 24, "up"); P.settle(game)
  local battleEnemy
  local new = Battle.new
  Battle.new = function(opts, ...)
    local b = new(opts, ...)
    if type(b) == "table" then battleEnemy = b.enemy end
    return b
  end
  local function enterGrotto(label)
    game.world:warpToMapId("ROUTE_32", 4, 24, "up"); P.settle(game)
    game.world.player.facing = "up"
    local since = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(10)
    local pages = P.through(game, "the grotto tree (" .. label .. ")", since)
    P.settle(game)
    L.check(game.world.map.id == "HIDDEN_TREE_GROTTO", "%s: in the grotto (%s)", label, game.world.map.id)
    if label == "first" then
      -- No map sign on a SPECIAL_MAP (MapSign.lua).
      L.check(game.world.mapSign == nil, "no map sign in the grotto")
      P.shot(game, "grotto-arrive")
    end
    return pages
  end
  local pages = enterGrotto("first")
  L.say("the tree's question: %s", P.joined(pages))
  L.check(st.current == 1, "the grotto is HIDDENGROTTO_ROUTE_32 (%s)", tostring(st.current))
  local content = Grottoes.current(st)
  L.check(content and content.type == Grottoes.POKEMON, "the first grotto ever holds a Pokemon (%s)",
    tostring(content and content.type))
  L.check(world.vm.events:get(Grottoes.SAW_FIRST), "and the first grotto is now seen")
  local mon = P.npcAt(game.world, 4, 4)
  L.check(mon ~= nil, "the grotto's %s stands at (4,4)", tostring(content.species))
  L.check(mon.spriteDef and mon.spriteDef.species == content.species, "drawn as its icon (%s)",
    tostring(mon.spriteDef and mon.spriteDef.id))
  P.walkTo(game, 4, 6); game.world.player.facing = "up"; L.U.wait(20)
  P.shot(game, "grotto-mon")
  P.talkAt(game, 4, 4, "the grotto's Pokemon")
  L.check(battleEnemy ~= nil, "a battle with it")
  L.check(battleEnemy.species == content.species, "the grotto's species (%s)", tostring(battleEnemy.species))
  L.check(battleEnemy.level == 5, "at the grotto's level 5 (%s)", tostring(battleEnemy.level))
  L.check(battleEnemy.dvs and battleEnemy.dvs.abilitySlot == 3, "with its hidden ability (slot %s)",
    tostring(battleEnemy.dvs and battleEnemy.dvs.abilitySlot))
  L.check(not (battleEnemy.dvs and battleEnemy.dvs.shiny), "and not shiny")
  P.settle(game)
  L.check(Grottoes.current(st).type == Grottoes.EMPTY, "the grotto is empty after the battle")
  L.check(P.npcAt(game.world, 4, 4) == nil, "and the Pokemon is gone")
  local back = P.warpsTo(game.world.map.def, "HIDDEN_TREE_GROTTO")[1]
  local ok = P.takeWarp(game, back, "ROUTE_32")
  local _, bx, by = W.where(game.world)
  L.check(ok, "the grotto's warp leads back to Route 32 (%s)", game.world.map.id)
  L.check(bx == 4 and by == 24, "under the tree, at the grotto's warp (%d,%d)", bx, by)
  enterGrotto("same day")
  L.check(Grottoes.current(st).type == Grottoes.EMPTY, "the same day the grotto stays empty")
  L.check(P.npcAt(game.world, 4, 4) == nil, "with nothing in it")
  P.shot(game, "grotto-empty")

  -- A new day with an item ball (a 1 in 5 roll, the first item row).
  local random = Grottoes.random
  local function force(...)
    local list = { ... }
    Grottoes.random = function(n) return math.min(table.remove(list, 1) or 0, n - 1) end
  end
  L.say("stand-in: a new day, the roll forced to an item ball with a Poke Ball")
  st.day = -1
  force(1, 0)
  local balls = save.inventory.POKE_BALL or 0
  enterGrotto("item day")
  L.check(Grottoes.current(st).type == Grottoes.ITEM, "an item ball this time")
  P.walkTo(game, 4, 6); game.world.player.facing = "up"; L.U.wait(20)
  P.shot(game, "grotto-ball")
  local found = P.talkAt(game, 4, 4, "the grotto's ball")
  L.say("found: %s", P.joined(found))
  L.check((save.inventory.POKE_BALL or 0) == balls + 1, "a Poke Ball found (%d to %d)", balls,
    save.inventory.POKE_BALL or 0)
  L.check(Grottoes.current(st).type == Grottoes.EMPTY, "and the grotto is empty again")

  L.say("stand-in: another day, the roll forced to a hidden Mulch")
  st.day = -2
  force(2, 0)
  local mulch = save.inventory.MULCH or 0
  P.takeWarp(game, back, "ROUTE_32")
  enterGrotto("hidden item day")
  L.check(Grottoes.current(st).type == Grottoes.HIDDEN_ITEM, "a hidden item this time")
  P.shot(game, "grotto-hidden")
  -- The spot is floor (block $a6), so the player reads it from the cell
  -- below, walked into facing up, as on the cartridge.
  P.walkTo(game, 4, 5)
  game.world.player.facing = "up"
  local since = game.world.lastText or false
  L.U.tap(game, "a")
  L.U.wait(10)
  local read = P.through(game, "the grotto's hidden item", since)
  L.say("read: %s", P.joined(read))
  L.check((save.inventory.MULCH or 0) == mulch + 1, "the hidden Mulch found (%d to %d)", mulch,
    save.inventory.MULCH or 0)
  Grottoes.random = random
  Battle.new = new

  -- 3. The party menu.
  local PartyMenu = require("src.ui.gen2.PartyMenu")
  local function egg(steps)
    local e = Mon.new(data, "TOGEPI", 5)
    e.isEgg, e.eggSteps = true, steps
    return e
  end
  local soon, far = egg(1), egg(30)
  local function pidgey(dv)
    local p = Mon.new(data, "PIDGEY", 10, {
      dvs = { hp = dv, attack = dv, defense = dv, speed = dv, specialAttack = dv, specialDefense = dv,
        special = dv, nature = "HARDY", abilitySlot = 1, shiny = false, female = false } })
    return p
  end
  local dull, bright = pidgey(12), pidgey(3)
  save.party = { lead, soon, far, dull, bright }
  L.check(PartyMenu.iconHpBand(soon) == "green", "an egg 1 cycle from hatching moves at the fast speed (%s)",
    PartyMenu.iconHpBand(soon))
  L.check(PartyMenu.iconHpBand(far) == "red", "one 30 cycles away at the slow one (%s)", PartyMenu.iconHpBand(far))
  L.check(PartyMenu.iconFrameSteps(soon) < PartyMenu.iconFrameSteps(far),
    "so the close one shakes faster (%d < %d frames)",
    PartyMenu.iconFrameSteps(soon), PartyMenu.iconFrameSteps(far))
  local Palettes = require("src.world.gen2.Palettes")
  local base = Palettes.monColors(game.world.palettes or data.gen2Palettes, "PIDGEY", false)
  if base then
    local a, b = VaryColors.vary(base, dull.dvs, "PIDGEY"), VaryColors.vary(base, bright.dvs, "PIDGEY")
    L.say("Pidgey's colours %s / %s, DVs 12: %s / %s, DVs 3: %s / %s",
      table.concat(base[2], ","), table.concat(base[3], ","), table.concat(a[2], ","), table.concat(a[3], ","),
      table.concat(b[2], ","), table.concat(b[3], ","))
    L.check(a[2][1] ~= b[2][1] or a[2][2] ~= b[2][2] or a[3][1] ~= b[3][1],
      "two Pidgey with other DVs in other colours")
  else
    L.say("no palette table to read Pidgey's colours from (the screenshot shows them)")
  end
  local refresh = Mon.refreshStats
  Mon.refreshStats = function() end
  Screens.push(game, "Gen2PartyMenu", {})
  L.U.wait(40)
  L.U.still(game, L.out .. "/debts-party.png")
  L.U.wait(9)
  L.U.still(game, L.out .. "/debts-party-2.png")
  L.U.tap(game, "b"); L.U.wait(10)
  Mon.refreshStats = refresh
  L.pass("the item icons, the Route 32 grotto, the egg's shake and the colours by DVs")
end
