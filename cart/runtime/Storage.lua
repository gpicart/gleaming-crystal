-- Polished's storage system on the engine's boxes.
--
-- Polished 3.2.3 keeps 20 boxes of 20 (constants/pokemon_data_constants.asm
-- NUM_BOXES, MONS_PER_BOX), shown as a 4x5 grid where a mon sits in any
-- cell and a cell may be empty.  The engine keeps 14 boxes, each a list with
-- no holes (src/core/gen2/Boxes.lua).  The cart keeps the engine's lists as
-- the storage, so everything else that reads or fills a box (a catch sent to
-- the PC, the Day Care, the Lucky Number) works unchanged, and:
--
--   * Boxes.NUM_BOXES is 20 (engine state written; docs/dev/
--     cart-seams.md), so the engine's catches and box functions see 20;
--   * a boxed mon's cell is `mon.boxSlot` (1-20, row by row); a mon without
--     one, or on a taken cell, goes to the first free cell, which is where
--     Polished puts a new mon (SwapStorageBoxSlots with slot 0);
--   * each box's theme is save.gleamingBoxThemes[box] (Polished's
--     sBoxThemes), BillsPC_DefaultBoxThemes when unset.
--
-- A location is { box = 0 (the party) or 1-20, slot = 1-6 or 1-20 }.  The
-- moves follow SwapStorageBoxSlots (engine/pc/bills_pc.asm): the party never
-- has holes, a mon going into a box is healed and its PP restored (a boxmon
-- is decoded with its HP at max, RestoreTempPP), a mon coming out heals too
-- (the engine's withdraw), Mail cannot go into a box, and the last healthy
-- mon of the party cannot leave it.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Storage = {}

Storage.NUM_BOXES = 20
Storage.MONS_PER_BOX = 20
Storage.PARTY_SIZE = 6
Storage.COLUMNS = 4

-- SwapStorageBoxSlots' answers, by name.
Storage.OK, Storage.PARTY_FULL, Storage.BOX_FULL = "ok", "party_full", "box_full"
Storage.LAST_HEALTHY, Storage.HOLDING_MAIL = "last_healthy", "holding_mail"

local function Boxes() return require("src.core.gen2.Boxes") end
local function Mail() return require("src.core.gen2.Mail") end

-- ------------------------------------------------------------ boxes

function Storage.list(save, box)
  save.boxes = save.boxes or {}
  save.boxes[box] = save.boxes[box] or {}
  return save.boxes[box]
end

-- The box as a grid: cells[1..20] = mon or nil.  Writes each mon's boxSlot
-- (the first free cell for a mon without one or on a taken cell).
function Storage.grid(save, box)
  local list = Storage.list(save, box)
  local cells, loose = {}, {}
  for _, mon in ipairs(list) do
    local slot = tonumber(mon.boxSlot)
    if slot and slot >= 1 and slot <= Storage.MONS_PER_BOX and slot % 1 == 0 and not cells[slot] then
      cells[slot] = mon
    else
      loose[#loose + 1] = mon
    end
  end
  for _, mon in ipairs(loose) do
    for slot = 1, Storage.MONS_PER_BOX do
      if not cells[slot] then
        cells[slot] = mon
        mon.boxSlot = slot
        break
      end
    end
  end
  return cells
end

function Storage.firstFree(save, box)
  local cells = Storage.grid(save, box)
  for slot = 1, Storage.MONS_PER_BOX do
    if not cells[slot] then return slot end
  end
  return nil
end

function Storage.get(save, loc)
  if not (loc and loc.slot) then return nil end
  if loc.box == 0 then return (save.party or {})[loc.slot] end
  return Storage.grid(save, loc.box)[loc.slot]
end

local function removeFromList(list, mon)
  for i, m in ipairs(list) do
    if m == mon then table.remove(list, i) return i end
  end
  return nil
end

-- ------------------------------------------------------------ the rules

local function healthy(mon)
  return type(mon) == "table" and not mon.isEgg and (tonumber(mon.hp) or 0) > 0
end

-- CheckCurPartyMonFainted: every OTHER party mon fainted or an egg.
function Storage.lastHealthy(save, index)
  for i, mon in ipairs(save.party or {}) do
    if i ~= index and healthy(mon) then return false end
  end
  return true
end

local function intoBox(mon, data)
  mon.boxSlot = nil
  Boxes().enterBox(mon, data)
  return mon
end

local function intoParty(mon)
  mon.boxSlot = nil
  mon.status, mon.statusTurns = nil, nil
  if mon.isEgg then mon.hp = 0 else mon.hp = mon.maxHp or mon.hp end
  return mon
end

-- A boxmon as the box hands it back: at full HP (the ROM decodes it so).
local function boxHealthy(mon)
  return type(mon) == "table" and not mon.isEgg
end

-- Moves the mon at `from` to `to`, swapping with what is there.  to.slot 0
-- (or nil) is "the first free place" of that party or box.  Returns OK and
-- the place it went, or an answer above.
function Storage.swap(save, from, to, data)
  save.party = save.party or {}
  local party = save.party
  if from.box == to.box and from.slot == to.slot then return Storage.OK, to end
  local target = { box = to.box, slot = to.slot }
  if not target.slot or target.slot == 0 then
    if target.box == 0 then
      if from.box == 0 then return Storage.OK, from end
      if #party >= Storage.PARTY_SIZE then return Storage.PARTY_FULL end
      target.slot = #party + 1
    else
      if from.box == target.box then return Storage.OK, from end
      target.slot = Storage.firstFree(save, target.box)
      if not target.slot then return Storage.BOX_FULL end
    end
  end
  local a, b = from, target
  -- Party with party: swap the entries (and their Mail); an empty slot
  -- past the end moves the mon to the end.
  if a.box == 0 and b.box == 0 then
    local i, j = a.slot, math.min(b.slot, #party)
    if not party[i] then return Storage.OK, a end
    party[i], party[j] = party[j], party[i]
    Mail().swapSlots(save, i, j)
    return Storage.OK, { box = 0, slot = j }
  end
  -- Box with box.
  if a.box ~= 0 and b.box ~= 0 then
    local ma, mb = Storage.get(save, a), Storage.get(save, b)
    if not ma then return Storage.OK, a end
    if a.box == b.box then
      ma.boxSlot = b.slot
      if mb then mb.boxSlot = a.slot end
      return Storage.OK, b
    end
    removeFromList(Storage.list(save, a.box), ma)
    if mb then removeFromList(Storage.list(save, b.box), mb) end
    local la, lb = Storage.list(save, a.box), Storage.list(save, b.box)
    lb[#lb + 1] = ma
    ma.boxSlot = b.slot
    if mb then
      la[#la + 1] = mb
      mb.boxSlot = a.slot
    end
    return Storage.OK, b
  end
  -- A party slot and a box slot.
  local p, bx = a, b
  if a.box ~= 0 then p, bx = b, a end
  local pm, bm = party[p.slot], Storage.get(save, bx)
  if pm then
    if Mail().monHoldsMail(pm) then return Storage.HOLDING_MAIL end
    -- The party keeps a mon that can fight: the one coming in, or another.
    if Storage.lastHealthy(save, p.slot) and not boxHealthy(bm) then return Storage.LAST_HEALTHY end
  end
  local list = Storage.list(save, bx.box)
  if bm then removeFromList(list, bm) end
  if pm then
    local index = p.slot
    if bm then
      party[index] = intoParty(bm)
    else
      table.remove(party, index)
      Mail().removeSlot(save, index)
    end
    list[#list + 1] = intoBox(pm, data)
    pm.boxSlot = bx.slot
  elseif bm then
    party[#party + 1] = intoParty(bm)
  end
  if a.box == 0 then return Storage.OK, bx end
  return Storage.OK, { box = 0, slot = math.min(p.slot, #party) }
end

-- BillsPC_CanReleaseMon: "ok", "last_healthy", "egg", "empty".
function Storage.canRelease(save, loc)
  local mon = Storage.get(save, loc)
  if not mon then return "empty" end
  if loc.box == 0 and Storage.lastHealthy(save, loc.slot) then return Storage.LAST_HEALTHY end
  if mon.isEgg and not tostring(mon.nickname or ""):match("^Bad") then return "egg" end
  return "ok"
end

function Storage.release(save, loc)
  local mon = Storage.get(save, loc)
  if not mon then return nil end
  if loc.box == 0 then
    table.remove(save.party, loc.slot)
    Mail().removeSlot(save, loc.slot)
  else
    removeFromList(Storage.list(save, loc.box), mon)
  end
  mon.boxSlot = nil
  return mon
end

-- ------------------------------------------------------------ items

-- The item mode's answers (BillsPC_SwapStorage's item arm).
Storage.ABORT, Storage.EGG_ITEM = "abort", "egg_item"
Storage.CANT_STORE_MAIL, Storage.CANT_POCKET_MAIL, Storage.BAG_FULL = "cant_store_mail", "cant_pocket_mail", "bag_full"

local function Bag() return require("src.inventory.Bag") end

-- The held item: { box, slot } (a mon's) or { bag = true, item = id } (from
-- the pack).
function Storage.heldItemId(save, held)
  if not held then return nil end
  if held.bag then return held.item end
  local mon = Storage.get(save, held)
  return mon and mon.item
end

-- Moves the held item to `to` (a location, or { bag = true }).  Returns an
-- answer above; OK and true when Mail went to a party mon from the pack
-- (the letter is written then, GivePartyItem's ComposeMailMessage).
function Storage.moveItem(save, held, to, data)
  local M = Mail()
  local item = Storage.heldItemId(save, held)
  if not item then return Storage.ABORT end
  if to.bag then
    -- A mon's item to the pack; the pack's own goes back where it was.
    if held.bag then return Storage.OK end
    if M.isMail(item) then return Storage.CANT_POCKET_MAIL end
    if not Bag().add(save, item, 1, data) then return Storage.BAG_FULL end
    Storage.get(save, held).item = nil
    return Storage.OK
  end
  if to.name or not to.slot then return Storage.ABORT end
  local target = Storage.get(save, to)
  if not target then return Storage.ABORT end
  if target.isEgg then return Storage.EGG_ITEM end
  if held.bag then
    if to.box ~= 0 and M.isMail(item) then return Storage.CANT_STORE_MAIL end
    local old = target.item
    if old then
      if M.isMail(old) then return Storage.CANT_POCKET_MAIL end
      if not Bag().add(save, old, 1, data) then return Storage.BAG_FULL end
    end
    Bag().remove(save, item, 1, data)
    target.item = item
    return Storage.OK, M.isMail(item) and to.box == 0
  end
  -- Between two mons: they swap items; Mail stays out of the boxes.
  local source = Storage.get(save, held)
  if source == target then return Storage.OK end
  local other = target.item
  if (to.box ~= 0 and M.isMail(item)) or (held.box ~= 0 and M.isMail(other)) then
    return Storage.CANT_STORE_MAIL
  end
  if held.box == 0 and to.box == 0 then M.swapSlots(save, held.slot, to.slot) end
  source.item, target.item = other, item
  return Storage.OK
end

-- ------------------------------------------------------------ themes

function Storage.theme(save, box, ui)
  local themes = save and save.gleamingBoxThemes
  local own = themes and tonumber(themes[box])
  if own then return own end
  local defaults = ui and ui.defaultThemes or {}
  return defaults[box] or 1
end

function Storage.setTheme(save, box, index)
  save.gleamingBoxThemes = save.gleamingBoxThemes or {}
  save.gleamingBoxThemes[box] = index
end

-- ------------------------------------------------------------ the engine

-- SetDefaultBoxNames' "Box " and the number (engine/pc/bills_pc.asm .Box).
function Storage.defaultName(index)
  return "Box " .. tostring(index)
end

-- 20 boxes: the engine's box functions read Boxes.NUM_BOXES; and Polished's
-- default names.
-- BOX in START (gpicart's, from his earlier port): from the Pokedex on, not in the
-- Bug-Catching Contest; it opens what BILL's PC opens.
function Storage.boxOffered(game)
  local save = game and game.save or {}
  local engine = save.engineFlags or {}
  if not (engine[11] == true or save.pokedexReceived == true) then return false end
  local ok, BugContest = pcall(require, "src.core.gen2.BugContest")
  if ok and BugContest.isActive(save) then return false end
  return true
end

function Storage.startRow()
  return {
    label = "Box", desc = { "Organize your", "Pok\xc3\xa9mon" }, icon = "box",
    onSelect = function(g)
      local Screens = require("src.ui.Screens")
      Screens.push(g, "Gen2PcMenu", { save = g.save, bills = true, onClose = function() g.stack:pop() end })
    end,
  }
end

-- Where BOX goes in the START list: under POKEGEAR (gpicart's playtest,
-- 2026-11-16); before the Pokegear, under POKEMON; else last.
function Storage.rowAt(items)
  local gear, mons
  for i, item in ipairs(items) do
    if item.value == "pokegear" then gear = i end
    if item.value == "pokemon" then mons = i end
  end
  return (gear or mons or #items) + 1
end

-- NewStorageBoxPointer: the active box, then the others in order (wrapping)
-- until one has room; nil when the whole storage is full.
function Storage.freeBox(save, from)
  local B = Boxes()
  local n = Storage.NUM_BOXES
  from = math.max(1, math.min(n, tonumber(from) or 1))
  for k = 0, n - 1 do
    local box = (from - 1 + k) % n + 1
    if not B.isFull(save, box) then return box end
  end
  return nil
end

-- A catch with a full party goes to the first box with room, as Polished's
-- .SendToPC does (NewStorageBoxPointer, then CurBoxFullCheck: "<Box> is
-- full." and the active box moves there), and "<Pokemon> was sent to <Box>."
-- names it.  Bill phones only when the whole storage is full (Polished's
-- BATTLERESULT_BOX_FULL is NewStorageBoxPointer's carry), not each time a
-- box fills (playtest, 2026-11-16).
function Storage.patchCatch(BattleState)
  if BattleState.cartStorageCatch then return end
  BattleState.cartStorageCatch = true
  local B = Boxes()
  local currentBox = Patch.original(BattleState, "currentBox")
  Patch.wrap(BattleState, "currentBox", function(self, ...)
    local box = currentBox(self, ...)
    local save = self.save
    if save and B.isFull(save, box) then return Storage.freeBox(save, box) or box end
    return box
  end)
  local pushCaught = Patch.original(BattleState, "pushCaught")
  Patch.wrap(BattleState, "pushCaught", function(self, enemy, itemId, ...)
    local save = self.save
    local active = save and currentBox(self)
    local target = save and self:currentBox()
    local previous = rawget(self, "push")
    local push = self.push
    local data = self.game and self.game.data
    local RomText = require("src.core.RomText")
    local TextBox = require("src.render.TextBox")
    self.push = function(s, item, ...)
      if type(item) == "table" and item.sentToPc and target then
        if target ~= active then
          push(s, { kind = "message",
            text = TextBox.strip(RomText(data, "_CurBoxFullText", nil, { STRBUF = B.name(save, active, data) })) })
        end
        local line = TextBox.strip(RomText(data, "_MonSentToPCText", nil, { STRBUF = "\1" }))
        local name = item.text and item.text:match("^(.-) was") or s:name(enemy)
        local box = B.name(save, target, data)
        local i = 0
        line = line:gsub("\1", function() i = i + 1; return i == 1 and name or box end)
        if line:find(box, 1, true) then item.text = line end
      end
      return push(s, item, ...)
    end
    local results = { pcall(pushCaught, self, enemy, itemId, ...) }
    self.push = previous
    if not results[1] then error(results[2], 0) end
    if save and target and #(save.party or {}) >= Storage.PARTY_SIZE then
      local boxed = false
      for _, mon in ipairs(B.box(save, target)) do if mon == enemy then boxed = true break end end
      if boxed then
        if target ~= active then B.setCurrent(save, target) end
        if self.battle then self.battle.boxFilled = Storage.freeBox(save, target) == nil end
      end
    end
    return unpack(results, 2)
  end)
end

function Storage.apply(mod, Log)
  local B = Boxes()
  B.NUM_BOXES = Storage.NUM_BOXES
  Patch.replace(B, "defaultName", Storage.defaultName)
  local okB, BattleState = pcall(require, "src.ui.gen2.BattleState")
  if okB and type(BattleState) == "table" and BattleState.pushCaught then Storage.patchCatch(BattleState) end
  if mod.hooks then
    mod.hooks:wrap("ui.start_menu.items", function(nextFn, game, items)
      local out = nextFn(game, items)
      if type(out) ~= "table" or not Storage.boxOffered(game) then return out end
      table.insert(out, Storage.rowAt(out), Storage.startRow())
      return out
    end, HookOrder.of("ui.start_menu.items", "Storage"))
  end
  if Log then Log.say("storage: %d boxes of %d", Storage.NUM_BOXES, Storage.MONS_PER_BOX) end
end

return Storage
