-- A gift with a full party goes to the PC (gpicart 2026-12-04: every gift
-- Pokemon that said "party full" goes to a box, and a line names the box).
--
-- Polished's GivePoke and GiveEgg do this themselves (wScriptVar 2: into the
-- box), and its scripts are written for it: `givepoke` then `iffalse` to a
-- "your party and Box are full" line.  The engine's givepoke and giveegg
-- only know the party, so with six Pokemon every gift answered 0 and the
-- giver said the boxes were full when they were not (and the Fossil Maniac
-- had already taken the fossil).  ScriptLink's `givepoke` and `giveegg`
-- call this module:
--
--   * the party full and a box with room (the active box first, then the
--     next ones, as a catch does; the active box moves there): the Pokemon
--     or the Egg goes there, the nickname question is asked as usual,
--     "<MON> was sent to <BOX>." (the catch's line, _MonSentToPCText) says
--     where, and the script reads 2.  A script that says so itself (Kirk's
--     "The Pokemon was sent to <BOX>.") keeps its own line instead;
--   * every box full too: nothing is built (no Pokedex entry for a Pokemon
--     not received) and the script reads 0, the giver's own refusal.
--
-- Two ROM scripts check the party themselves before `givepoke`, because the
-- Pokemon carries mail: Bill's Eevee and the guard's Kenya.  Bill's Eevee
-- is a gift, so its check passes while a box has room (GiftBox.marks) and
-- its letter goes to the PC's Mailbox.  Kenya is an errand (the letter must
-- be handed over on Route 31 by the Pokemon holding it), so its check
-- stands: the trainer arm of `givepoke` is never let through.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.GiftBox"):gsub("GiftBox$", "")

local GiftBox = {}

GiftBox.PARTY_SIZE = 6
-- Polished's VAR_PARTYCOUNT, and the check's operand.
GiftBox.VAR_PARTYCOUNT = 1

local function Storage() return require(ROOT .. "Storage") end

-- The box a gift would go to with this party: nil with room in the party
-- (or no save), false with no room anywhere, else the box's number.
function GiftBox.room(save)
  if type(save) ~= "table" then return nil end
  save.party = save.party or {}
  if #save.party < GiftBox.PARTY_SIZE then return nil end
  return Storage().freeBox(save, save.currentBox) or false
end

-- Puts `mon` in `box` (out of the party when the engine added it there).
function GiftBox.store(save, data, mon, box)
  local S = Storage()
  for i = #save.party, 1, -1 do
    if save.party[i] == mon then table.remove(save.party, i) end
  end
  mon.boxSlot = nil
  require("src.core.gen2.Boxes").enterBox(mon, data)
  local list = S.list(save, box)
  list[#list + 1] = mon
  S.grid(save, box)
  -- The active box moves to the one that took it, as after a catch.
  save.currentBox = box
  return mon
end

-- The box's name as the line says it: the player's, or "Box N".
function GiftBox.boxName(save, box)
  return require(ROOT .. "Specials").boxName(save, box)
end

-- "<MON> was sent to <BOX>." for `mon` (its nickname, "Egg", or its
-- species' name).
function GiftBox.line(data, save, mon, box)
  local def = data and data.pokemon and data.pokemon[mon.species]
  local name = (mon.isEgg and "Egg") or mon.nickname or (def and def.name) or tostring(mon.species)
  return require(ROOT .. "DayCareBox").sentLine(data, name, GiftBox.boxName(save, box))
end

-- The same line for a Pokemon one of the cart's own gifts already boxed
-- (the prize corners, the trainers' Pikachu, the heist's rescue, the
-- isle's prize): the box is the one that holds it.  nil when none does.
function GiftBox.lineOf(data, save, mon)
  if type(save) ~= "table" or type(mon) ~= "table" then return nil end
  for box, list in pairs(save.boxes or {}) do
    if type(list) == "table" then
      for _, m in ipairs(list) do
        if m == mon then return GiftBox.line(data, save, mon, box) end
      end
    end
  end
  return nil
end

-- Runs `give()` (the engine's giveegg, which refuses a full party) with the
-- last party member held aside, then moves what it added to `box`.  Returns
-- the egg, or nil when nothing was added.
function GiftBox.eggToBox(save, data, box, give)
  local party = save.party
  local held = table.remove(party)
  local before = #party
  local ok, err = pcall(give)
  local egg = #party > before and table.remove(party) or nil
  party[#party + 1] = held
  if not ok then error(err, 0) end
  if egg then GiftBox.store(save, data, egg, box) end
  return egg
end

-- The rows whose party check a gift's box answers: `readvar
-- VAR_PARTYCOUNT`, `ifequal PARTY_LENGTH`, then a `givepoke` without the
-- trainer arm (Bill's Eevee; not Kenya).  A set keyed by the readvar row.
function GiftBox.marks(scripts)
  local set = {}
  for _, list in pairs(scripts or {}) do
    if type(list) == "table" then
      for i, row in ipairs(list) do
        local test, give = list[i + 1], list[i + 2]
        if type(row) == "table" and row.op == "readvar" and row.var == GiftBox.VAR_PARTYCOUNT
            and type(test) == "table" and (test.op == "ifequal" or test.op == "ifequalfwd")
            and test.value == GiftBox.PARTY_SIZE
            and type(give) == "table" and give.op == "givepoke" and (give.trainer or 0) == 0 then
          set[row] = true
        end
      end
    end
  end
  return set
end

-- Whether `row` is such a check and a box has room: the script then reads
-- a party with room.  `state` keeps the marks (built once from `scripts`).
function GiftBox.passes(state, scripts, row, save)
  if type(row) ~= "table" or type(scripts) ~= "table" then return false end
  if state.scripts ~= scripts then
    state.scripts, state.set = scripts, GiftBox.marks(scripts)
  end
  return state.set[row] == true and (GiftBox.room(save) or false) ~= false
end

-- Whether the script says where the gift went by itself: a branch within
-- the rows after `row` that opens with `special GetCurBoxName` (Kirk's
-- Shuckie: "The Pokemon was sent to <BOX>.").  The cart's line is left out
-- there.  `state` keeps the gifts' places in `scripts` (built once).
GiftBox.LOOKAHEAD = 16
function GiftBox.saysItself(state, scripts, row)
  if type(row) ~= "table" or type(scripts) ~= "table" then return false end
  if state.giftScripts ~= scripts then
    state.giftScripts, state.places = scripts, {}
    for _, list in pairs(scripts) do
      if type(list) == "table" then
        for i, r in ipairs(list) do
          if type(r) == "table" and (r.op == "givepoke" or r.op == "giveegg") then
            state.places[r] = { list = list, index = i }
          end
        end
      end
    end
  end
  local place = state.places[row]
  if not place then return false end
  local function names(r)
    return type(r) == "table" and r.op == "special" and tostring(r.special):find("GetCurBoxName", 1, true) ~= nil
  end
  for i = place.index + 1, math.min(#place.list, place.index + GiftBox.LOOKAHEAD) do
    local r = place.list[i]
    if names(r) then return true end
    local target = type(r) == "table" and r.script and scripts[r.script]
    if type(target) == "table" and names(target[1]) then return true end
  end
  return false
end

-- The letter of a gift that went to a box: into the PC's Mailbox (dropped
-- when the Mailbox is full or the letter was not read from the ROM).
function GiftBox.mailToPc(save, mon, mail)
  local Mail = require("src.core.gen2.Mail")
  if not (type(mail) == "table" and mail.item and Mail.isMail(mail.item)) then return false end
  if Mail.mailboxFull(save) then return false end
  local entry = Mail.entry(mail.item, Mail.trim(mail.message),
    tostring(mon.otName or mon.ot or ""):sub(1, Mail.AUTHOR_LENGTH), mon.otId or 0, mon.species)
  local box = Mail.mailbox(save)
  box[#box + 1] = entry
  return true
end

return GiftBox
