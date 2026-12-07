-- The daily Mystery Gift.
--
-- Not Polished's: the cart's, in the player's PC.  A MYSTERY GIFT row after
-- MAIL BOX (before DECORATION in the house) from the start of the game.
-- Once a day it gives one gift, drawn by the day number and the trainer ID
-- (Outbreaks.hash), so a reload does not reroll:
--
--   * one day in ten, a Rare Candy;
--   * four days in ten, a decoration the player does not own yet, from
--     Polished's whole table (phase 25: Decorations.lua's registry); once
--     they own them all, an item instead;
--   * else an item: a Berry or an Ether.
--
-- A decoration goes home (its event flag, Decorations.give); an item to the
-- bag, or to the PC when the bag has no room.  A second visit the same day
-- says "No new gift today."  No option.
--
-- Mechanisms: the `ui.pc.items` hook (the row) and ItemPcMenu.choose wrapped
-- (its answer).
local GameClock = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".GameClock")
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.MysteryGift"):gsub("MysteryGift$", "")

local Gift = {}

Gift.KEY = "gleamingGift"
Gift.SALT = 1000
Gift.ENTRY = { id = "cart_gift", label = "Mystery Gift" }
Gift.BERRIES = { "ORAN_BERRY", "SITRUS_BERRY", "LUM_BERRY", "LEPPA_BERRY", "CHESTO_BERRY", "PECHA_BERRY",
  "RAWST_BERRY", "ASPEAR_BERRY", "PERSIM_BERRY", "CHERI_BERRY" }
-- Until phase 25 the list was Crystal's decoration flags (677-690,
-- 697-715), which are other events in Polished; the gift could only pick
-- the 22 of them whose rows the cart had not patched (688-690, 697-715).
-- `Gift.repair` undoes them once per save that has used the gift
-- (docs/dev/phase25.md has the table).  gpicart (2026-11-11): clear each
-- one unless the story has already passed the point that sets it.
Gift.REPAIR = {
  { flag = 688, name = "EVENT_GOT_WATER_STONE_FROM_BILLS_GRANDPA" },
  { flag = 689, name = "EVENT_GOT_FIRE_STONE_FROM_BILLS_GRANDPA" },
  { flag = 690, name = "EVENT_GOT_THUNDERSTONE_FROM_BILLS_GRANDPA" },
  { flag = 697, name = "EVENT_BATTLE_FACTORY_INTRO" },
  { flag = 698, name = "EVENT_WALL_OPENED_IN_HO_OH_CHAMBER" },
  { flag = 699, name = "EVENT_WALL_OPENED_IN_KABUTO_CHAMBER" },
  { flag = 700, name = "EVENT_WALL_OPENED_IN_OMANYTE_CHAMBER" },
  { flag = 701, name = "EVENT_WALL_OPENED_IN_AERODACTYL_CHAMBER" },
  { flag = 702, name = "EVENT_DOOR_OPENED_IN_RUINS_OF_ALPH",
    keepIf = 590, keepName = "EVENT_DECO_UNOWN_DOLL" },
  { flag = 703, name = "EVENT_BATTLE_TOWER_OPEN",
    keepIf = 73, keepName = "EVENT_BEAT_ELITE_FOUR" },
  { flag = 715, name = "EVENT_HOLE_IN_BURNED_TOWER",
    keepIf = 1678, keepName = "EVENT_RIVAL_BURNED_TOWER" },
}
-- 704-714 stay: 704 is set by the new game (the gift never picked it),
-- 705-707 are the Pokecom Center's welcome lines, 708-714 a caller's gift
-- waiting.
Gift.REPAIRED = "gleamingGiftRepair"

-- Decorations a ROM script gives as a reward and checks again afterwards
-- (the flag is both "owned" and "done"): the gift leaves them to their
-- scripts, or it would skip the scene.  The diploma (Celadon Mansion), the
-- surfing Pikachu (Yellow Forest), Eusine's Abra, the Unown doll (the
-- Research Center), Oak's Eevee and the two trophies (the Hall of Fame).
Gift.NOT_GIFTED = { [564] = true, [571] = true, [589] = true, [590] = true, [598] = true,
  [600] = true, [601] = true }

Gift.TEXT = {
  arrived = "A gift has\narrived!",
  item = "{PLAYER} received\n%s!",
  toPc = "The bag is full,\nso %s\nwent to the PC.",
  deco = "%s\nwas sent home!",
  none = "No new gift today.\nSee you tomorrow!",
}

local function hash(...)
  return require(ROOT .. "Outbreaks").hash(...)
end

-- ------------------------------------------------------------ pure parts

-- The day's gift: { kind = "item", item } or { kind = "deco", flag }.
-- `unowned` is the list of decoration flags not owned yet, in order.
function Gift.draw(day, trainerId, unowned)
  local h = hash(day, trainerId, Gift.SALT)
  local roll = h % 10
  if roll == 0 then return { kind = "item", item = "RARE_CANDY" } end
  if roll <= 4 and unowned and #unowned > 0 then
    return { kind = "deco", flag = unowned[hash(h, day, 1) % #unowned + 1] }
  end
  if hash(h, day, 2) % 2 == 0 then return { kind = "item", item = "ETHER" } end
  return { kind = "item", item = Gift.BERRIES[hash(h, day, 3) % #Gift.BERRIES + 1] }
end

-- Whether today's gift is still waiting.
function Gift.waiting(save, day)
  local rec = type(save) == "table" and save[Gift.KEY]
  return not (type(rec) == "table" and rec.day == day)
end

-- The rows with MYSTERY GIFT after MAIL BOX.
function Gift.rows(entries)
  local out, placed = {}, false
  for _, e in ipairs(entries or {}) do
    if e.id == Gift.ENTRY.id then return entries end
    out[#out + 1] = e
    if e.id == "mailbox" then
      out[#out + 1] = Gift.ENTRY
      placed = true
    end
  end
  if not placed then out[#out + 1] = Gift.ENTRY end
  return out
end

-- Lines of at most 18 into pages of two.
function Gift.pages(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do lines[#lines + 1] = line end
  local pages = {}
  for i = 1, #lines, 2 do pages[#pages + 1] = { lines[i], lines[i + 1] } end
  return pages
end

-- ------------------------------------------------------------ the game

local function today()
  return GameClock.today()
end

-- The decoration ids by flag: every row of the registry that sets
-- something up (Decorations.lua registers Polished's whole table).
local function decoByFlag()
  local Decorations = require("src.core.gen2.Decorations")
  local out, flags = {}, {}
  local count = require(ROOT .. "Decorations").state.count
  if not count or count == 0 then count = #(Decorations.ATTRIBUTES or {}) end
  for id = 1, count do
    local a = Decorations.attributes(id)
    if a and a.flag and a.flag > 0 and a.action and a.action:find("^SET_UP") and not Gift.NOT_GIFTED[a.flag] then
      if not out[a.flag] then flags[#flags + 1] = a.flag end
      out[a.flag] = id
    end
  end
  return out, Decorations, flags
end
Gift.decoByFlag = decoByFlag

-- The repair, once per save that has used the gift: answers the flags
-- cleared.  For each one, the decoration Crystal's row of that flag was
-- (what the gift announced) is given, as Polished's row of the same kind
-- and name, through `give(crystalFlag)`.
function Gift.repair(save, events, give)
  if type(save) ~= "table" or not events or save[Gift.REPAIRED] then return {} end
  save[Gift.REPAIRED] = 1
  if save[Gift.KEY] == nil then return {} end
  local cleared = {}
  for _, r in ipairs(Gift.REPAIR) do
    if events:get(r.flag) and not (r.keepIf and events:get(r.keepIf)) then
      events:set(r.flag, false)
      cleared[#cleared + 1] = r.flag
      if give then give(r.flag) end
    end
  end
  return cleared
end

-- Gives today's gift on `save` with the world's `events`; answers the text
-- to show and the gift, or the "none" text.
function Gift.receive(save, events, data, day)
  day = day or today()
  if not Gift.waiting(save, day) then return Gift.TEXT.none, nil end
  local byFlag, Decorations, flags = decoByFlag()
  local unowned = {}
  for _, flag in ipairs(flags) do
    if not (events and events:get(flag)) then unowned[#unowned + 1] = flag end
  end
  local tid = tonumber((save.player or {}).id) or 0
  local gift = Gift.draw(day, tid, unowned)
  save[Gift.KEY] = { day = day }
  local T = Gift.TEXT
  if gift.kind == "deco" then
    local id = byFlag[gift.flag]
    if events and id and Decorations.give(events, id) then
      gift.name = Decorations.name(id)
      return T.arrived .. "\n" .. T.deco:format(gift.name), gift
    end
    gift = { kind = "item", item = "ETHER" }
  end
  local Items = require(ROOT .. "Items")
  local Bag = require("src.inventory.Bag")
  local id = Items.engineId(gift.item)
  local def = data and data.items and data.items[id]
  gift.name = (def and def.name) or gift.item
  if Bag.add(save, id, 1, data) then
    return T.arrived .. "\n" .. T.item:format(gift.name), gift
  end
  Bag.pcAdd(save, id, 1, data)
  gift.pc = true
  return T.arrived .. "\n" .. T.toPc:format(gift.name), gift
end

Gift.state = {}

function Gift.apply(mod, Log)
  mod.hooks:wrap("ui.pc.items", function(nextFn, game, entries)
    return Gift.rows(nextFn(game, entries))
  end, HookOrder.of("ui.pc.items", "MysteryGift"))
  -- The repair, once per save, when the world's events exist.
  local function settle()
    local game = mod.game
    local save = game and game.save
    local events = game and game.world and game.world.events
    if type(save) ~= "table" or not events or save[Gift.REPAIRED] then return end
    local Engine = require("src.core.gen2.Decorations")
    local D = require(ROOT .. "Decorations")
    local given = {}
    local cleared = Gift.repair(save, events, function(flag)
      for id, attr in pairs(Engine.ATTRIBUTES) do
        if attr.flag == flag and D.state.recs then
          local to = D.translate(attr, D.state.recs, D.state.notes)
          if to and Engine.give(events, to) then given[#given + 1] = Engine.name(to) end
        end
      end
    end)
    if Log and #cleared > 0 then
      Log.say("mystery gift: repaired %s; gave %s", table.concat(cleared, ", "), table.concat(given, ", "))
    end
  end
  mod.events:on("save.loaded", settle)
  mod.events:on("game.ready", settle)
  mod.events:on("map.entered", settle)
  local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
  local choose = Patch.original(ItemPcMenu, "choose")
  Patch.wrap(ItemPcMenu, "choose", function(self, ...)
    local entry = self.entries and self.entries[self.index]
    if not (entry and entry.id == Gift.ENTRY.id) then return choose(self, ...) end
    local game = self.game
    local world = game and game.world
    local text, gift = Gift.receive(self.save or (game and game.save), world and world.events, game and game.data)
    Gift.state.last = gift or "none"
    if gift and self.playSfx then pcall(self.playSfx, self, "Sfx_Item") end
    self:say(Gift.pages(text))
  end)
  if Log then Log.say("mystery gift: a row in the player's PC, one gift a day") end
  return true
end

return Gift
