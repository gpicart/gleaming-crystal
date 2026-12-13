-- The Day-Care and the PC boxes (gpicart 2026-12-03: either Day-Care lets
-- you pick a Pokemon from the boxes too).
--
-- Both Day-Cares (Route 34's and the house's, HouseDayCare.lua) are the
-- engine's DayCareMenu, so one patch covers the two:
--
--   * leaving a Pokémon: after "What should I raise for you?" Bill's PC
--     opens in its pick mode (ui/BillsPC.lua: the boxes and the party row,
--     a "Day-Care" pill, no menus); A on a party mon is the engine's own
--     deposit, A on a boxed one takes it out of its box into the Day-Care.
--     The refusals are the Day-Care's lines, said on the PC, which stays
--     open (an egg, mail, the only Pokémon, the last healthy one).  With
--     nothing in any box the party list opens as before.  With one Pokémon
--     in the party and some in the boxes the Day-Care no longer refuses
--     ("You've got only one"): the PC opens on the boxes;
--   * taking one back with a full party: it goes to the first box with room
--     (the active box first, as a catch does) and "<MON> was sent to <BOX>."
--     says where.  With every box full too, the engine's refusal stands.
--
-- The egg handover is untouched (a full party still keeps the egg waiting).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.DayCareBox"):gsub("DayCareBox$", "")

local DayCareBox = {}

local function Storage() return require(ROOT .. "Storage") end

-- ------------------------------------------------------------ the model

-- Whether any box holds a Pokémon the Day-Care could take (not an egg).
function DayCareBox.boxed(save)
  local boxes = type(save) == "table" and save.boxes
  if type(boxes) ~= "table" then return false end
  for box = 1, Storage().NUM_BOXES do
    for _, mon in ipairs(type(boxes[box]) == "table" and boxes[box] or {}) do
      if type(mon) == "table" and not mon.isEgg then return true end
    end
  end
  return false
end

-- The refusal for `loc` (a party slot or a box cell), as the Day-Care's
-- reason key, or nil when it may stay.  `Breeding` is the engine's.
function DayCareBox.refusal(Breeding, data, save, side, loc, mon)
  if loc.box == 0 then
    local ok, reason = Breeding.canDeposit(data, save, side, loc.slot)
    if ok then return nil end
    return reason
  end
  if not mon then return Breeding.REFUSE_NO_MON end
  if Breeding.isEgg(mon) then return Breeding.REFUSE_EGG end
  if Breeding.holdsMail(data, mon) then return Breeding.REFUSE_MAIL end
  local slot = Breeding.side(save, side)
  if not slot then return Breeding.REFUSE_NO_MON end
  if slot.mon then return Breeding.REFUSE_OCCUPIED end
  return nil
end

-- A boxed Pokémon into the Day-Care's `side`: out of its box (its cell
-- empties), its level frozen there as the engine's deposit does.  Returns
-- ok, mon (or false, reason).
function DayCareBox.deposit(Breeding, data, save, side, loc, opts)
  local S = Storage()
  local mon = S.get(save, loc)
  local reason = DayCareBox.refusal(Breeding, data, save, side, loc, mon)
  if reason then return false, reason end
  local list = S.list(save, loc.box)
  for i, m in ipairs(list) do
    if m == mon then table.remove(list, i) break end
  end
  mon.boxSlot = nil
  Breeding.side(save, side).mon = mon
  Breeding.initBreeding(data, save, opts)
  return true, mon
end

-- The engine's withdraw, the Pokémon landing in the first box with room
-- instead of the full party.  Returns ok, mon, box (or false, reason).
function DayCareBox.withdrawToBox(Breeding, data, save, side)
  local S = Storage()
  local box = S.freeBox(save, save.currentBox)
  if not box then return false, Breeding.REFUSE_PARTY_FULL end
  -- Breeding.withdraw on a stand-in whose party is empty: the money, the
  -- Day-Care's table and everything else are the real save's.
  local stand = setmetatable({ party = {} }, { __index = save, __newindex = save })
  local ok, mon = Breeding.withdraw(data, stand, side)
  if not ok then return false, mon end
  mon = rawget(stand, "party")[1]
  require("src.core.gen2.Boxes").enterBox(mon, data)
  mon.boxSlot = nil
  local list = S.list(save, box)
  list[#list + 1] = mon
  S.grid(save, box)
  return true, mon, box
end

-- "<MON> was sent to <BOX>." (_MonSentToPCText, as a catch says it).
function DayCareBox.sentLine(data, name, boxName)
  local ok, line = pcall(function()
    local RomText = require("src.core.RomText")
    local TextBox = require("src.render.TextBox")
    return TextBox.strip(RomText(data, "_MonSentToPCText", nil, { STRBUF = "\1" }))
  end)
  if not (ok and type(line) == "string" and line:find("\1", 1, true)) then
    return ("%s was\nsent to %s."):format(name, boxName)
  end
  local i = 0
  return (line:gsub("\1", function()
    i = i + 1
    return i == 1 and name or boxName
  end))
end

-- Speech-box pages (arrays of lines) as the PC's pages (strings).
function DayCareBox.pcPages(pages)
  if type(pages) ~= "table" then return pages end
  local out = {}
  for i, page in ipairs(pages) do
    out[i] = type(page) == "table" and table.concat(page, "\n") or tostring(page)
  end
  return out
end

-- Pages of lines from a string with \n between lines (two per page).
local function pagesOf(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
  local out = {}
  for i = 1, #lines, 2 do out[#out + 1] = { lines[i], lines[i + 1] } end
  return out
end

-- ------------------------------------------------------------ the patch

function DayCareBox.apply(Log)
  local okM, Menu = Patch.require("src.ui.gen2.DayCareMenu")
  if not (okM and type(Menu) == "table" and Menu.askDeposit and Menu.takeMon) then
    if Log then Log.say("day care box: no DayCareMenu in the engine") end
    return false
  end
  if Menu.cartDayCareBox then return true end
  Menu.cartDayCareBox = true
  local Breeding = require("src.core.gen2.Breeding")
  local Screens = require("src.ui.Screens")
  local BillsPC = require(ROOT .. "ui.BillsPC")
  local Boxes = require("src.core.gen2.Boxes")

  local function name(mon)
    if not mon then return "#MON" end
    return mon.nickname or mon.name or mon.species or "#MON"
  end

  local function openPc(self)
    local game = self.game
    local party = self.save.party or {}
    self.picking = true
    local function back()
      game.stack:pop()
      self.picking = false
    end
    Screens.push(game, "Gen2PcMenu", {
      bills = true,
      save = self.save,
      pick = {
        startParty = #party >= 2,
        check = function(loc, mon)
          local reason = DayCareBox.refusal(Breeding, self.data, self.save, self.side, loc, mon)
          if not reason then return nil end
          return DayCareBox.pcPages(self.TEXT[reason] or self.TEXT.ohFine)
        end,
        onChoose = function(loc)
          back()
          if loc.box == 0 then return self:chose(loc.slot) end
          local ok, mon = DayCareBox.deposit(Breeding, self.data, self.save, self.side, loc, { rng = self.rng })
          if not ok then return self:refuse(mon) end
          self:say(self.TEXT.deposit(name(mon)), function()
            self:playCry(mon and mon.species)
            self:say(self.TEXT.comeBackLater, function() self:close() end)
          end)
        end,
        onCancel = function()
          back()
          self:refuse("ohFine")
        end,
      },
    })
  end

  local askDeposit = Patch.original(Menu, "askDeposit")
  Patch.wrap(Menu, "askDeposit", function(self, ...)
    local game = self.game
    if not (BillsPC.registered and game and game.stack and DayCareBox.boxed(self.save)) then
      return askDeposit(self, ...)
    end
    self:say(self.TEXT.whichOne, function() openPc(self) end)
  end)

  local takeMon = Patch.original(Menu, "takeMon")
  Patch.wrap(Menu, "takeMon", function(self, ...)
    local ok, reason = Breeding.canWithdraw(self.data, self.save, self.side)
    if ok or reason ~= Breeding.REFUSE_PARTY_FULL or not Storage().freeBox(self.save, self.save.currentBox) then
      return takeMon(self, ...)
    end
    self:playSfx("Sfx_Transaction")
    local done, mon, box = DayCareBox.withdrawToBox(Breeding, self.data, self.save, self.side)
    if not done then return self:refuse(mon) end
    local player = (self.save.player and self.save.player.name) or "<PLAYER>"
    local boxName = Boxes.name(self.save, box, self.data)
    self:say(self.TEXT.withdraw, function()
      self:playCry(mon and mon.species)
      self:say(self.TEXT.gotBack(player, name(mon)), function()
        self:say(pagesOf(DayCareBox.sentLine(self.data, name(mon), boxName)), function()
          self:comeAgain()
        end)
      end)
    end)
  end)
  if Log then Log.say("day care box: leave a boxed Pokemon, take one back into a box") end
  return true
end

return DayCareBox
