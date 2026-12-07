-- Polished's Apricorn Box, its fruit trees and Kurt's Apricorn menu.
--
-- Polished keeps Apricorns out of the bag: wApricorns holds a count, at most
-- 99, of each of the seven (constants/item_constants.asm, RED_APRICORN 1 to
-- PNK_APRICORN 7), behind the Apricorn Box key item Kurt gives once Slowpoke
-- Well is clear.  The engine's Apricorns are Crystal's bag items, so the
-- cart keeps the box in the save (save.polishedApricorns) and answers the
-- three places that read it:
--
--   * `fruittree`: Polished's FruitTreeScript (engine/events/fruit_trees.asm).
--     A tree's fruit up to NUM_APRICORNS is an Apricorn and goes to the box,
--     or "there's nothing to put it in" without the box; any other is a
--     Berry and goes to the bag.  One to three at a time (GetFruitTreeCount),
--     fewer when the box or the bag has no room; a picked tree offers Mulch.
--   * `special Special_SelectApricornForKurt` (engine/events/kurt.asm): the
--     box's Apricorns with their counts in Polished's scrolling menu
--     (ui/ApricornMenu.lua), then how many in the engine's quantity box.
--     wScriptVar is the Apricorn's number, which KurtsHouse.asm's `ifequal BLU_APRICORN` ladder reads, and the
--     count is VAR_KURT_APRICORNS, the number of balls `verbosegiveitemvar`
--     hands over after the fade.  Polished's Kurt has no next-day wait for
--     Apricorns (ENGINE_KURT_MAKING_BALLS is only the GS Ball's).
--   * `callasm Kurt1.CheckHaveAnyApricorns`: TRUE when the box holds any.
local ApricornBox = {}

ApricornBox.COUNT = 7
ApricornBox.CAP = 99
ApricornBox.BALLS = { "LEVEL_BALL", "LURE_BALL", "MOON_BALL", "FRIEND_BALL",
  "FAST_BALL", "HEAVY_BALL", "LOVE_BALL" }

-- The short names (ApricornBox's .Text in engine/items/item_effects.asm):
-- the fallback names of the bag's screen (ui/ApricornBoxView.lua).
ApricornBox.SHORT = { "Red", "Blu", "Ylw", "Grn", "Wht", "Blk", "Pnk" }

-- The box in the save: seven counts.
function ApricornBox.box(save)
  if not save then return nil end
  local box = save.polishedApricorns
  if type(box) ~= "table" then
    box = {}
    save.polishedApricorns = box
  end
  for i = 1, ApricornBox.COUNT do box[i] = tonumber(box[i]) or 0 end
  return box
end

-- Script_giveapricorn: false (and nothing added) past 99.
function ApricornBox.add(save, n, quantity)
  local box = ApricornBox.box(save)
  if not (box and box[n]) then return false end
  local total = box[n] + (quantity or 1)
  if total >= ApricornBox.CAP + 1 then return false end
  box[n] = total
  return true
end

function ApricornBox.take(save, n, quantity)
  local box = ApricornBox.box(save)
  if not (box and box[n]) or box[n] < quantity then return false end
  box[n] = box[n] - quantity
  return true
end

function ApricornBox.any(save)
  local box = ApricornBox.box(save)
  for i = 1, ApricornBox.COUNT do
    if box and box[i] > 0 then return true end
  end
  return false
end

-- Kurt_FindApricornsInBag: the Apricorns the box holds, in number order.
function ApricornBox.list(save)
  local out, box = {}, ApricornBox.box(save)
  for i = 1, ApricornBox.COUNT do
    if box and box[i] > 0 then out[#out + 1] = { n = i, count = box[i] } end
  end
  return out
end

-- data/text/plural_table.asm, in its order (the first ending that matches
-- wins); the FAITHFUL rows are left out, as in the regular build.
ApricornBox.PLURALS = {
  { "e of Rage", "es of Rage" }, { "Honey", "Honey" }, { "ay", "ays" },
  { "y", "ies" }, { "x", "xes" }, { "lk", "lk" }, { "runch", "runchies" },
  { "h", "hes" }, { "der", "der" }, { "ts", "ts" }, { "ef", "efs" },
  { "f", "ves" }, { "Sand", "Sand" }, { "es", "es" }, { "rs", "rs" },
  { "ds", "ds" }, { "Dice", "Dice" }, { "ns", "nses" }, { "s", "s" },
  { "", "s" },
}

-- TextCommand_PLURAL: the name for `quantity` of the item (unchanged for 1).
function ApricornBox.plural(name, quantity)
  if quantity == 1 or type(name) ~= "string" then return name end
  for _, row in ipairs(ApricornBox.PLURALS) do
    local from, to = row[1], row[2]
    if from == "" or name:sub(-#from) == from then
      return name:sub(1, #name - #from) .. to
    end
  end
  return name
end

-- GetFruitTreeCount: RandomRange(3) + 1.
function ApricornBox.treeCount(random)
  return (random or math.random)(1, 3)
end

local COUNT_TEXT = { "_ObtainedOneFruitText", "_ObtainedTwoFruitText", "_ObtainedThreeFruitText" }

-- FruitTreeScript, for the tree `tree` bearing Polished's fruit `fruit` (an
-- Apricorn's number, or an item's).  `io` is what it needs from the VM and
-- the cart:
--   show(text, stay)     a text box (rom_text's body), then the next
--   yesNo()              the yes/no menu's answer
--   picked(), pick(), unpick(), reset()   the tree's flag (CheckFruitTree,
--                        PickedFruitTree, FertilizedFruitTree) and the daily
--                        refill the engine runs before the check
--   hasBox(), save       the Apricorn Box key item and the save
--   fruitName(), apricornName()   the names
--   giveItem(qty), hasMulch(), takeMulch(), sound(), notify(name)
--   random               for the count (tests)
function ApricornBox.fruitTree(io, _tree, fruit)
  local T = io.text
  io.show(T._FruitBearingTreeText)
  if io.reset then io.reset() end
  if io.picked() then
    io.show(T._NothingHereText)
    if not io.hasMulch() then return "nothing" end
    io.show(T._WantToUseMulchText, true)
    if not io.yesNo() then return "nothing" end
    io.takeMulch()
    io.unpick()
    io.show(T._UsedMulchText)
    return "mulch"
  end
  local count = ApricornBox.treeCount(io.random)
  if fruit <= ApricornBox.COUNT then
    if not io.hasBox() then
      io.show(T._NoApricornBoxText)
      return "nobox"
    end
    io.buffer(io.apricornName(fruit))
    io.show(T._HeyItsFruitText)
    local given = 0
    for q = count, 1, -1 do
      if ApricornBox.add(io.save, fruit, q) then given = q break end
    end
    if given == 0 then
      io.show(T._ApricornBoxIsFullText)
      return "full"
    end
    io.show(T[COUNT_TEXT[given]])
    io.pick()
    io.sound()
    io.show(T._PutAwayTheApricornText)
    return "apricorn", given
  end
  local name = io.fruitName()
  io.buffer(name)
  io.show(T._HeyItsFruitText)
  -- setquantity / pluralize wStringBuffer3: the name the next lines print.
  local given = 0
  for q = count, 1, -1 do
    if io.giveItem(q) then given = q break end
  end
  if given == 0 then
    io.show(T._FruitPackIsFullText)
    return "full"
  end
  -- Pluralized by the roll, as Polished does (before the gives).
  io.buffer(ApricornBox.plural(name, count))
  io.show(T[COUNT_TEXT[given]])
  io.pick()
  io.sound()
  io.notify(given)
  return "berry", given
end

-- Special_SelectApricornForKurt.  `pick(rows, cursor)` is the scroll menu
-- (rows are { n, name, count }; it answers the row, or nil on B or Cancel),
-- `howMany(max)` the quantity box (the count, or nil on B, which goes back
-- to the menu on the same row, as .loop does).  Answers the Apricorn's
-- number, or 0, and the count Kurt takes; the Apricorns leave the box here
-- (Kurt_GiveUpSelectedQuantityOfSelectedApricorn).
function ApricornBox.selectForKurt(save, names, pick, howMany)
  local list = ApricornBox.list(save)
  if #list == 0 then return 0, 0 end
  local rows = {}
  for i, entry in ipairs(list) do
    rows[i] = { n = entry.n, name = names[entry.n] or "?", count = entry.count }
  end
  local cursor = 1
  while true do
    local row = pick(rows, cursor)
    local entry = row and list[row]
    if not entry then return 0, 0 end
    local quantity = howMany(entry.count)
    if quantity and quantity >= 1 then
      ApricornBox.take(save, entry.n, quantity)
      return entry.n, quantity
    end
    cursor = row
  end
end

return ApricornBox
