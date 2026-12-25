-- Polished's items used from the bag, and its fishing (docs/dev/
-- phase6-plan.md, PR 1).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/items2.lua
--
-- 1. The records: every item of Polished's families has the cart's record.
-- 2. Medicines on real mons through the engine's ItemEffects: Polished's
--    amounts (Super Potion 60, Sitrus a quarter, Energy Root 120 and bitter),
--    the Rage Candy Bar curing a burn, the Leppa Berry's 10 PP, the PP Max.
-- 3. A Super Potion used from the pack: the party menu, the HP, the line.
-- 4. TM51 Roost taught from the pack, and the TM kept.
-- 5. A stone: a Thunder Stone on Pikachu, an Ice Stone on Eevee.
-- 6. The Old Rod on Route 32: the map's group, the rolls against Polished's
--    list, and a hooked Pearl through the cast.
-- 7. Sweet Honey in Route 32's grass starts a wild battle and is used up.
-- 8. The Ability Patch from the pack: the party, "Change ability to X?",
--    YES gives the hidden ability; then a Capsule on it has no effect.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
local Mon = require("src.battle.gen2.Mon")
local ItemEffects = require("src.core.gen2.ItemEffects")

local function count(game, id) return (game.save.inventory or {})[id] or 0 end

local function warp(game, map, x, y, facing)
  game.world:warpToMapId(map, x, y, facing or "down")
  L.U.wait(30)
  for _ = 1, 5 do
    local ms = game.world.mapSetup
    if not ms then break end
    L.say("setup: phase %s step %s wait %s; top %s", tostring(ms.phase), tostring(ms.step), tostring(ms.wait),
      tostring(game.stack:top() == game.overworld))
    L.U.wait(60)
  end
  W.settle(game.world)
  W.at(game.world, map, nil, nil, "on " .. map)
end

local function fainted(mon) return (mon.hp or 0) <= 0 end

local function battleOver(game)
  local top = game.stack:top()
  local battle = top and top.battle and top
  if not battle then return true end
  for _ = 1, 600 do
    if battle.battle.over then break end
    L.U.tap(game, "a")
    L.U.wait(battle.phase == "menu" and 10 or 3)
    if battle.phase == "menu" then L.U.tap(game, "a"); L.U.wait(4) end
  end
  for _ = 1, 600 do
    top = game.stack:top()
    if not (top and top.battle) then break end
    L.U.tap(game, "a")
    L.U.wait(3)
  end
  L.U.wait(30)
  return battle.battle.over
end

return function(game)
  L.open("items2")
  L.U.wait(5)
  local data = game.data
  local world = game.world
  world.clockHour = 12

  -- 1. The records.
  local recs = data.gen2ItemEffects or {}
  local want = { "POTION", "SUPER_POTION", "HYPER_POTION", "GOLD_BERRY", "BERRY", "FIGY_BERRY",
    "ENERGY_ROOT", "RAGECANDYBAR", "PEWTERCRUNCH", "MYSTERYBERRY", "PP_MAX", "ICE_STONE",
    "DUSK_STONE", "SHINY_STONE", "ZINC", "FULL_HEAL", "PARLYZ_HEAL" }
  local missing = {}
  for _, id in ipairs(want) do if not recs[id] then missing[#missing + 1] = id end end
  L.check(#missing == 0, "every Polished bag family has a record (missing: %s)", table.concat(missing, " "))

  -- 2. Medicines on real mons.
  local mon = Mon.new(data, "PIDGEY", 30)
  local function hurt(m, hp) m.hp = hp end
  local maxHp = mon.maxHp
  hurt(mon, 1)
  local r = ItemEffects.useOnMon("SUPER_POTION", mon, data)
  L.check(r.used and mon.hp == math.min(maxHp, 61), "Super Potion heals 60 (%d/%d: %s)", mon.hp, maxHp,
    tostring(r.text):gsub("\n", " / "))
  hurt(mon, 1)
  r = ItemEffects.useOnMon("GOLD_BERRY", mon, data)
  L.check(r.used and mon.hp == 1 + math.floor(maxHp / 4), "Sitrus Berry heals a quarter (%d of %d)", mon.hp, maxHp)
  hurt(mon, 1)
  local happy = mon.happiness or 0
  r = ItemEffects.useOnMon("ENERGY_ROOT", mon, data)
  L.check(r.used and mon.hp == math.min(maxHp, 121) and (mon.happiness or 0) < happy and r.text:find("bitter"),
    "Energy Root heals 120 and is bitter (%d, happiness %d -> %d)", mon.hp, happy, mon.happiness or 0)
  hurt(mon, 1)
  r = ItemEffects.useOnMon("POTION", mon, data)
  L.check(r.used and mon.hp == 21, "a Potion heals 20 (%d)", mon.hp)
  mon.hp = mon.maxHp
  r = ItemEffects.useOnMon("POTION", mon, data)
  L.check(not r.used, "a Potion on a full mon has no effect")
  mon.status = "brn"
  r = ItemEffects.useOnMon("RAGECANDYBAR", mon, data)
  L.check(r.used and mon.status == nil, "the Rage Candy Bar cures a burn (%s)", tostring(r.text):gsub("\n", " / "))
  mon.status = "par"
  r = ItemEffects.useOnMon("ANTIDOTE", mon, data)
  L.check(not r.used and mon.status == "par", "an Antidote does not cure paralysis")
  r = ItemEffects.useOnMon("PARLYZ_HEAL", mon, data)
  L.check(r.used and mon.status == nil, "a ParalyzeHeal does")
  local move = Mon.partyMoves(mon)[1]
  local maxPp = Mon.maxPpOf(move, data)
  move.pp = 0
  r = ItemEffects.usePpItem("MYSTERYBERRY", mon, 1, data)
  L.check(r.used and move.pp == math.min(maxPp, 10), "the Leppa Berry restores 10 PP (%d of %d)", move.pp, maxPp)
  local base = (data.moves[move.id] or {}).pp
  r = ItemEffects.usePpItem("PP_MAX", mon, 1, data)
  L.check(r.used and move.ppUps == 3 and Mon.maxPpOf(move, data) == base + 3 * math.min(math.floor(base / 5), 7),
    "the PP Max gives three boosts (%s: %d -> %d)", move.id, base, Mon.maxPpOf(move, data))
  r = ItemEffects.usePpItem("PP_UP", mon, 1, data)
  L.check(not r.used, "and a PP Up after it is maxed out (%s)", tostring(r.text):gsub("\n", " / "))

  -- 3. A Super Potion from the pack, through the party menu.
  local lead = Mon.new(data, "CYNDAQUIL", 50)
  lead.hp = 5
  game.save.party = { lead, Mon.new(data, "PIKACHU", 20), Mon.new(data, "EEVEE", 20), Mon.new(data, "PIDGEY", 20) }
  game.save.inventory = game.save.inventory or {}
  game.save.inventory.SUPER_POTION = 2
  game:usePartyItem("SUPER_POTION")
  L.waitFor("the party menu", function() local t = game.stack:top() return t and t.showItemResult end, 120)
  L.U.shot(game, L.out .. "/items2-party.png")
  L.U.tap(game, "a")
  local text
  for _ = 1, 240 do
    L.U.wait(1)
    if world.lastText then text = world.lastText end
    local top = game.stack:top()
    if top and top.text and type(top.text) == "string" then text = top.text end
  end
  L.U.shot(game, L.out .. "/items2-potion.png")
  for _ = 1, 20 do L.U.tap(game, "a"); L.U.wait(10) end
  for _ = 1, 10 do
    local top = game.stack:top()
    if not (top and (top.showItemResult or top.text)) then break end
    L.U.tap(game, "b"); L.U.wait(10)
  end
  L.check(lead.hp == 65 and count(game, "SUPER_POTION") == 1,
    "the pack's Super Potion healed 60 and one was used (%d HP, %d left)", lead.hp, count(game, "SUPER_POTION"))

  -- 8. The Ability Patch and the Ability Capsule from the pack.
  do
    local Identity
    for name, v in pairs(package.loaded) do
      if type(name) == "string" and name:match("gleaming_crystal%.runtime%.battle%.Identity$") then Identity = v end
    end
    local pika = game.save.party[2]
    pika.dvs.abilitySlot = 1
    local abilities = Identity.abilitiesOf(pika) or {}
    L.say("Pikachu's abilities: %s", table.concat(abilities, ", "))
    game.save.inventory.ABILITYPATCH, game.save.inventory.ABILITY_CAP = 1, 1
    -- Every text box's text, as the cart pushes it (the question's box is
    -- under the YES/NO box once that opens, and keeps its text as pages).
    local TextBox = require("src.render.TextBox")
    local newBox, texts = TextBox.new, {}
    TextBox.new = function(g, text2, ...)
      if type(text2) == "string" then texts[#texts + 1] = text2 end
      return newBox(g, text2, ...)
    end
    local function said(pattern)
      for _, t in ipairs(texts) do if t:find(pattern) then return t end end
      return nil
    end
    local function closeAll()
      for _ = 1, 20 do
        local top = game.stack:top()
        if top == game.overworld or not top then break end
        L.U.tap(game, "b"); L.U.wait(10)
      end
    end
    game:usePartyItem("ABILITYPATCH")
    L.waitFor("the patch's party", function() local t = game.stack:top() return t and t.onChoose end, 120)
    game.stack:top().onChoose(2, pika)
    L.U.wait(60)
    local question = said("Change ability to")
    L.say("question: %s", (tostring(question):gsub("\n", " / ")))
    L.check(question ~= nil and question:upper():find("LIGHTNING") ~= nil,
      "the patch asks Polished's question with the hidden ability")
    L.U.shot(game, L.out .. "/items2-patch-ask.png")
    for _ = 1, 40 do
      L.U.tap(game, "a"); L.U.wait(8)
      if pika.dvs.abilitySlot == 3 and said("changed") then break end
    end
    L.U.shot(game, L.out .. "/items2-patch-done.png")
    L.check(pika.dvs.abilitySlot == 3 and count(game, "ABILITYPATCH") == 0 and Identity.abilityOf(pika) == abilities[3]
      and said("changed") ~= nil,
      "YES gives the hidden ability %s and spends the patch (%d left)", tostring(Identity.abilityOf(pika)),
      count(game, "ABILITYPATCH"))
    closeAll()
    texts = {}
    game:usePartyItem("ABILITY_CAP")
    L.waitFor("the capsule's party", function() local t = game.stack:top() return t and t.onChoose end, 120)
    game.stack:top().onChoose(2, pika)
    L.U.wait(30)
    L.check(said("effect") ~= nil and said("Change ability") == nil and count(game, "ABILITY_CAP") == 1,
      "a Capsule on a hidden ability has no effect and is kept")
    closeAll()
    TextBox.new = newBox
  end

  -- 4. TM51 Roost from the pack.
  game.save.inventory.TM_ROOST = 1
  local pidgey = game.save.party[4]
  game:useFieldItem("TM_ROOST")
  L.waitFor("the teach party", function() local t = game.stack:top() return t and t.onChoose end, 120)
  local canLearn = false
  for _, id in ipairs(data.pokemon.PIDGEY.tmhm or {}) do if id == "ROOST" then canLearn = true end end
  L.check(canLearn, "Pidgey's TM list has Roost")
  game.stack:top().onChoose(4, pidgey)
  local pages = {}
  for _ = 1, 60 do
    L.U.wait(8)
    local top = game.stack:top()
    if top and type(top.text) == "string" and pages[#pages] ~= top.text then pages[#pages + 1] = top.text end
    L.U.tap(game, "a")
  end
  for i, p in ipairs(pages) do L.say("teach page %d: %s", i, (p:gsub("\n", " / "))) end
  local knows = false
  for _, m in ipairs(pidgey.moves or {}) do if m.id == "ROOST" then knows = true end end
  L.check(knows and count(game, "TM_ROOST") == 1, "Pidgey learned Roost and the TM stays (%d)", count(game, "TM_ROOST"))
  local function describe()
    local names = {}
    for i, st in ipairs(game.stack.states) do
      local keys = {}
      for k in pairs(st) do keys[#keys + 1] = tostring(k) end
      table.sort(keys)
      names[i] = table.concat(keys, " ", 1, math.min(#keys, 25))
    end
    return table.concat(names, ",")
  end
  L.say("stack after the TM: %s", describe())
  for _ = 1, 120 do
    if #game.stack.states == 0 then break end
    L.U.tap(game, "a"); L.U.wait(10)
  end
  L.say("stack now: %s", describe())
  W.settle(world)

  -- 5. Stones.
  local pikachu, eevee = game.save.party[2], game.save.party[3]
  r = ItemEffects.useOnMon("THUNDERSTONE", pikachu, data)
  L.check(r.used and r.evolution and r.evolution.into == "RAICHU", "a Thunder Stone evolves Pikachu (%s)",
    tostring(r.evolution and r.evolution.into))
  r = ItemEffects.useOnMon("ICE_STONE", eevee, data)
  L.check(r.used and r.evolution and r.evolution.into == "GLACEON", "an Ice Stone evolves Eevee (%s)",
    tostring(r.evolution and r.evolution.into))
  r = ItemEffects.useOnMon("ICE_STONE", pikachu, data)
  L.check(not r.used, "an Ice Stone does nothing to Pikachu")

  -- 6. The Old Rod on Route 32.
  local Fishing = require("mods.gleaming_crystal.runtime.Fishing")
  warp(game, "ROUTE_32", 6, 10)
  local def = world.maps.ROUTE_32
  L.check(def.fishGroup == "FISHGROUP_QWILFISH", "Route 32 fishes Polished's Qwilfish group (%s)",
    tostring(def.fishGroup))
  local group = Fishing.state.groups[def.fishGroup]
  local allowed = {}
  for _, row in ipairs(group.old) do allowed[row.species or "?"] = true end
  -- Face the water: the first cell next to water on the map.
  local spot
  for y = 4, world.map.height * 2 - 5 do
    for x = 4, world.map.width * 2 - 5 do
      if not spot and world.map:isWalkableCell(x, y) and not world:npcAt(x, y) then
        for _, d in ipairs({ { 0, 1, "down" }, { 1, 0, "right" }, { -1, 0, "left" }, { 0, -1, "up" } }) do
          local P = require("src.world.gen2.Permissions")
          if not spot and P.isWater(world:cellCollisionAcross(world.map, x + d[1], y + d[2])) then
            spot = { x, y, d[3] }
          end
        end
      end
    end
  end
  L.check(spot ~= nil, "Route 32 has a bank")
  L.say("bank at (%d,%d) facing %s; busy %s, top %s", spot[1], spot[2], spot[3], tostring(world:busy()),
    tostring(game.stack:top() and (game.stack:top().name or game.stack:top().text)))
  warp(game, "ROUTE_32_POKECENTER_1F", 3, 5)
  warp(game, "ROUTE_32", spot[1], spot[2], spot[3])
  world.player.facing = spot[3]
  local outcomes, species = {}, {}
  for _ = 1, 300 do
    local outcome, wild = world:rollFishing("OLD_ROD")
    outcomes[outcome] = (outcomes[outcome] or 0) + 1
    if wild then species[wild.species] = (species[wild.species] or 0) + 1 end
    Fishing.state.hooked = nil
  end
  local parts, bad = {}, {}
  for k, v in pairs(outcomes) do parts[#parts + 1] = k .. "=" .. v end
  for k, v in pairs(species) do parts[#parts + 1] = k .. ":" .. v; if not allowed[k] then bad[#bad + 1] = k end end
  table.sort(parts)
  L.say("300 casts: %s", table.concat(parts, " "))
  L.check((outcomes.battle or 0) > 100 and #bad == 0, "the Old Rod hooks Polished's Route 32 list (%s)",
    table.concat(bad, " "))
  L.check((outcomes.item or 0) > 0, "and sometimes an item (%d)", outcomes.item or 0)
  -- One hooked item through the cast, the bite and the VM's verbosegiveitem.
  local Encounter = require("src.battle.gen2.Encounter")
  local triggers = Encounter.triggers
  Encounter.triggers = function() return false end
  Fishing.state.random = function() return 0 end
  game.save.inventory.OLD_ROD = 1
  local pearls = count(game, "PEARL")
  local outcome = world:useRod("OLD_ROD")
  Encounter.triggers = triggers
  Fishing.state.random = nil
  L.check(outcome == "item", "a forced miss hooks an item (%s)", tostring(outcome))
  for i = 1, 200 do
    L.U.wait(2)
    if i % 10 == 0 then
      L.say("fishing %s %s queued %s vm %s states %d", tostring(world.fishing and world.fishing.phase),
        tostring(world.fishing and world.fishing.timer), tostring(world.queuedScript ~= nil),
        tostring(world.vm and world.vm:running()), #game.stack.states)
    end
    if world.textbox then L.U.shot(game, L.out .. "/items2-pearl.png"); break end
  end
  for _ = 1, 30 do
    if world.lastText then L.say("text: %s", (tostring(world.lastText):gsub("\n", " / "))) end
    L.U.tap(game, "a"); L.U.wait(8)
  end
  -- The box holds on the item jingle (Script_verbosegiveitem's waitsfx), and
  -- a driver runs frames far faster than the jingle plays with a real audio
  -- device: give it its real seconds.
  local Sound = require("src.core.Sound")
  local t0 = love.timer.getTime()
  while Sound.sfxBusy() and love.timer.getTime() - t0 < 10 do
    love.timer.sleep(0.05); L.U.wait(1)
  end
  L.say("jingle over after %.1f s (busy %s)", love.timer.getTime() - t0, tostring(Sound.sfxBusy()))
  -- Then the box waits on a press, as it would for a player.
  for i = 1, 40 do
    if not (world.textbox or world.vm and world.vm:running()) then break end
    if i % 10 == 0 then L.say("still %s", tostring(world.lastText):gsub("\n", " / ")) end
    L.U.tap(game, "a"); L.U.wait(8)
  end
  W.settle(world)
  for id, n in pairs(game.save.inventory) do if id:match("PEARL") then L.say("bag %s %s", id, tostring(n)) end end
  L.check(count(game, "PEARL") == pearls + 1, "the Old Rod's item is a Pearl (%d)", count(game, "PEARL"))

  -- 7. Sweet Honey in the grass.
  warp(game, "ROUTE_31", 10, 10)
  local grass
  for y = 0, world.map.height * 2 - 1 do
    for x = 0, world.map.width * 2 - 1 do
      if not grass and world.map:isGrassCell(x, y) and not world:npcAt(x, y) then grass = { x, y } end
    end
  end
  warp(game, "ROUTE_31_VIOLET_GATE", 3, 3)
  warp(game, "ROUTE_31", grass[1], grass[2])
  game.save.inventory.SWEET_HONEY = 2
  -- battleOver presses A: the first move has to be one that hurts.
  lead.moves[1] = { id = "SWIFT", pp = 20, maxPp = 20 }
  local result = world:useFieldItem("SWEET_HONEY")
  L.check(result == "sweet_honey", "Sweet Honey is used from the field (%s)", tostring(result))
  local battle
  for _ = 1, 400 do
    L.U.wait(1)
    local top = game.stack:top()
    if top and top.battle then battle = top break end
    if world.textbox then L.U.tap(game, "a") end
  end
  L.check(battle ~= nil and count(game, "SWEET_HONEY") == 1,
    "on Route 31, it starts a wild battle and one is used (%d left)",
    count(game, "SWEET_HONEY"))
  L.U.wait(30)
  L.U.shot(game, L.out .. "/items2-honey.png")
  local over = battleOver(game)
  L.U.shot(game, L.out .. "/items2-honey-end.png")
  L.check(over, "the battle ends (%s)", tostring(battle.phase))
  L.pass("Polished's bag: medicines, PP, a TM, stones, the Old Rod, Sweet Honey and the ability items")
end
