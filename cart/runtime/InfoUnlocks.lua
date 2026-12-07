-- Information unlocked along the story (docs/dev/info-unlocks-plan.md).
--
-- Not Polished's: eight key items of the cart's (the TM Radar,
-- docs/dev/tm-finder-plan.md, the eighth), each handed out by a story
-- character, each opening one piece of information the screens otherwise
-- keep back.  INFO All (the Comfort page) opens everything from the start;
-- the items are still handed out either way.
--
--   * `InfoUnlocks.has(save, id)` answers every screen: the item is in the
--     bag, or INFO is All.  Nothing else is stored.
--   * The gift: right after the giver's TM (the S.S. Ticket for Elm), one
--     line, the item with the key item jingle, one line on what it does.
--     The rows go into the giver's script once, at load
--     (InfoUnlocks.patchScripts); a script that is not where Polished 3.2.3
--     has it is skipped and logged, and the grant below still gives the item.
--   * The grant: a save whose giver's scene is already past (the TM's event,
--     the S.S. Ticket's for Elm) and has no item gets it silently, on load
--     and on every map entered.  The event the script sets right before the
--     gift, not the badge, so Clair's item still comes from Clair in the
--     Dragon's Den and not on the way out of the shrine.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.InfoUnlocks"):gsub("InfoUnlocks$", "")
local InfoUnlocks = {}

InfoUnlocks.STAT_SCOPE = "STAT_SCOPE"
InfoUnlocks.EVO_CHIP = "EVO_CHIP"
InfoUnlocks.MOVE_JOURNAL = "MOVE_JOURNAL"
InfoUnlocks.NAV_ANTENNA = "NAV_ANTENNA"
InfoUnlocks.TYPE_PRISM = "TYPE_PRISM"
InfoUnlocks.MOVE_CHIP = "MOVE_CHIP"
InfoUnlocks.NAV_BOOSTER = "NAV_BOOSTER"
InfoUnlocks.TM_RADAR = "TM_RADAR"

InfoUnlocks.GIVE_OP = "cart_info_unlock_give"

-- The eight, in story order (the TM Radar, docs/dev/tm-finder-plan.md).  `event` is Polished 3.2.3's event the giver's
-- script sets right before the gift (constants/event_flags.asm);
-- `machine` the TM the gift follows, `keyItem` the key item (Elm's).
-- `intro` is the giver's line before the item, `after` the line after it
-- (\n the second line, \11 a scroll, \12 a new box).
InfoUnlocks.ITEMS = {
  { id = "TM_RADAR", giver = "Bugsy", machine = "TM_U_TURN", event = 9,
    intro = "Here, take this\nradar too!{DONE}",
    after = "It lists the TMs\nyou're missing in\11your bag, and\nwhere they are!{DONE}" },
  { id = "STAT_SCOPE", giver = "Whitney", machine = "TM_ATTRACT", event = 10,
    intro = "Oh, and this too!\nIt's my old scope!{DONE}",
    after = "It shows your\nPokémon's IVs and\11EVs in their\nsummary. Cute!{DONE}" },
  { id = "EVO_CHIP", giver = "Morty", machine = "TM_SHADOW_BALL", event = 11,
    intro = "Take this chip as\nwell.{DONE}",
    after = "Your Pokédex will\nnow see how each\11Pokémon evolves.{DONE}" },
  { id = "MOVE_JOURNAL", giver = "Chuck", machine = "TM_DYNAMICPUNCH", event = 12,
    intro = "Wahahah! Take my\ntraining journal!{DONE}",
    after = "With it, your\nPokémon can\11relearn moves\nthey forgot!{DONE}" },
  { id = "NAV_ANTENNA", giver = "Jasmine", machine = "TM_IRON_TAIL", event = 13,
    intro = "...And please take\nthis antenna.{DONE}",
    after = "Your DexNav can\nnow call Pokémon\11out to you.{DONE}" },
  { id = "TYPE_PRISM", giver = "Pryce", machine = "TM_AVALANCHE", event = 14,
    intro = "This prism is\nyours as well.{DONE}",
    after = "It reveals the\ntype of Hidden\11Power.{DONE}" },
  { id = "MOVE_CHIP", giver = "Clair", machine = "TM_DRAGON_PULSE", event = 15,
    intro = "And take this.\nYou earned it.{DONE}",
    after = "Your Pokédex will\nlist every move a\11Pokémon learns.{DONE}" },
  { id = "NAV_BOOSTER", giver = "Elm", keyItem = "S_S_TICKET", event = 42,
    intro = "And one more\nthing, {PLAYER}!{DONE}",
    after = "It boosts your\nDexNav so calls\11can build chains!{DONE}" },
}
InfoUnlocks.BY_ID = {}
for _, row in ipairs(InfoUnlocks.ITEMS) do InfoUnlocks.BY_ID[row.id] = row end

-- ------------------------------------------------------------ the rule

local function options() return require(ROOT .. "Options") end

-- Whether INFO is All on `save`.
function InfoUnlocks.all(save)
  return options().get(save, "info") == "all"
end

-- Whether the save's bag holds `id`.
function InfoUnlocks.owned(save, id)
  local inv = type(save) == "table" and save.inventory
  return type(inv) == "table" and (tonumber(inv[id]) or 0) > 0
end

-- Whether a screen shows what `id` opens: the item, or INFO All.
function InfoUnlocks.has(save, id)
  return InfoUnlocks.owned(save, id) or InfoUnlocks.all(save)
end

-- INFO All for the game being played.
function InfoUnlocks.allNow()
  return InfoUnlocks.all(options().currentSave())
end

-- The same, for the game being played (screens with no save at hand).
function InfoUnlocks.current(id)
  return InfoUnlocks.has(options().currentSave(), id)
end

-- ------------------------------------------------------------ the grant

-- The items a save is owed: the giver's event is set and the bag lacks the
-- item.  `isSet(event)` reads an event flag.
function InfoUnlocks.owed(save, isSet)
  local out = {}
  if type(save) ~= "table" or type(isSet) ~= "function" then return out end
  for _, row in ipairs(InfoUnlocks.ITEMS) do
    if not InfoUnlocks.owned(save, row.id) and isSet(row.event) then out[#out + 1] = row.id end
  end
  return out
end

-- Gives every owed item, silently.  `add(save, id)` puts one in the bag.
-- Answers the ids given.
function InfoUnlocks.grant(save, isSet, add)
  local given = {}
  for _, id in ipairs(InfoUnlocks.owed(save, isSet)) do
    if add(save, id) then given[#given + 1] = id end
  end
  return given
end

-- ------------------------------------------------------------ the gift

local OPEN_ENDS = { jumpopenedtext = true, jumpthisopenedtext = true }

-- The rows of one gift.
function InfoUnlocks.giftRows(row)
  return {
    { op = "writetext", text = "cart:info_unlock_intro_" .. row.id },
    { op = "promptbutton" },
    { op = InfoUnlocks.GIVE_OP, unlock = row.id },
    { op = "writetext", text = "cart:info_unlock_after_" .. row.id },
  }
end

-- Whether `cmd` is the row the gift of `row` follows.  `link` is
-- ScriptLink's: link.machine / link.keyItem name an operand.
function InfoUnlocks.isAnchor(cmd, row, link)
  if type(cmd) ~= "table" then return false end
  local n = cmd.args and cmd.args[1]
  if row.machine and cmd.op == "verbosegivetmhm" then
    local _, id = link.machine(n)
    return id == row.machine
  end
  if row.keyItem and cmd.op == "verbosegivekeyitem" then
    local _, id = link.keyItem(n)
    return id == row.keyItem
  end
  return false
end

-- Puts the gift of `row` into `list` after its anchor: before the first
-- `closetext`, or in place of the `jumpopenedtext` that ends the list (its
-- text first).  Answers true when the list changed.
function InfoUnlocks.patchList(list, row, link)
  local at
  for i, cmd in ipairs(list) do
    if InfoUnlocks.isAnchor(cmd, row, link) then at = i break end
  end
  if not at then return false end
  for j = at + 1, #list do
    local cmd = list[j]
    if type(cmd) == "table" and cmd.op == InfoUnlocks.GIVE_OP then return false end
    if type(cmd) == "table" and cmd.op == "closetext" then
      local rows = InfoUnlocks.giftRows(row)
      rows[#rows + 1] = { op = "waitbutton" }
      for k = #rows, 1, -1 do table.insert(list, j, rows[k]) end
      return true
    end
    if type(cmd) == "table" and OPEN_ENDS[cmd.op] then
      local rows = { { op = "writetext", text = cmd.text }, { op = "promptbutton" } }
      for _, r in ipairs(InfoUnlocks.giftRows(row)) do rows[#rows + 1] = r end
      rows[#rows + 1] = { op = "waitbutton" }
      rows[#rows + 1] = { op = "closetext" }
      rows[#rows + 1] = { op = "end" }
      table.remove(list, j)
      for k = #rows, 1, -1 do table.insert(list, j, rows[k]) end
      return true
    end
  end
  return false
end

-- Every giver's script.  Answers { id = true } for the gifts placed.
function InfoUnlocks.patchScripts(scripts, text, link)
  local placed = {}
  if type(scripts) ~= "table" or not link then return placed end
  for _, row in ipairs(InfoUnlocks.ITEMS) do
    for _, list in pairs(scripts) do
      if type(list) == "table" and InfoUnlocks.patchList(list, row, link) then
        placed[row.id] = true
        break
      end
    end
  end
  if type(text) == "table" then
    for _, row in ipairs(InfoUnlocks.ITEMS) do
      text["cart:info_unlock_intro_" .. row.id] = row.intro
      text["cart:info_unlock_after_" .. row.id] = row.after
    end
  end
  return placed
end

function InfoUnlocks.apply(mod, link, Log)
  local ScriptLink = require(ROOT .. "ScriptLink")
  local game = mod.game
  local data = game and game.data
  local placed = InfoUnlocks.patchScripts(data and data.gen2Scripts, data and data.gen2Text, link)

  if link and link.OWN then
    -- The engine's verbosegiveitem on the item's own index with
    -- SFX_KEY_ITEM (TreeMallet's give).  Nothing when the bag already
    -- holds it.
    link.OWN[InfoUnlocks.GIVE_OP] = function(next, ctx, _, _, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local id = cmd and cmd.unlock
      local def = g and g.data and g.data.items and g.data.items[id]
      if not (vm and def and def.index) or InfoUnlocks.owned(g.save, id) then return nil end
      local world = g.world
      if world and world.playSfxNamed then
        vm.specialSound = function()
          require("src.core.Sound").waitSfxDone()
          world:playSfxNamed("Sfx_KeyItem", ScriptLink.SFX_KEY_ITEM)
        end
      end
      local row = { op = "verbosegiveitem", item = def.index, quantity = 1 }
      local results = { link.call(next, ctx, "verbosegiveitem", { def.index, 1 }, row) }
      vm.specialSound = nil
      if Log then Log.say("info unlocks: %s given", tostring(id)) end
      return unpack(results)
    end
  end

  -- The grant, on load and on every map.
  local function grant()
    local g = mod.game
    local save = g and g.save
    local events = g and g.world and g.world.events
    if type(save) ~= "table" or not events then return end
    local Bag = require("src.inventory.Bag")
    local given = InfoUnlocks.grant(save, function(n)
      local ok, set = pcall(events.get, events, n)
      return ok and set and true or false
    end, function(s, id)
      return Bag.add(s, id, 1, g.data) and true or false
    end)
    if Log and #given > 0 then Log.say("info unlocks: granted %s", table.concat(given, ", ")) end
  end
  if mod.events then
    mod.events:on("game.ready", grant)
    mod.events:on("map.entered", grant)
  end

  if Log then
    local missing = {}
    for _, row in ipairs(InfoUnlocks.ITEMS) do
      if not placed[row.id] then missing[#missing + 1] = row.id end
    end
    Log.say("info unlocks: %d gifts placed%s", #InfoUnlocks.ITEMS - #missing,
      #missing > 0 and (" (NOT FOUND: " .. table.concat(missing, ", ") .. ")") or "")
  end
  return placed
end

return InfoUnlocks
