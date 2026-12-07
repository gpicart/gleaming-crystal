-- Phase 9, PR 4: the Radio Tower, without the ROM.  Polished's daily Lucky
-- Number (cart/runtime/LuckyNumber.lua): the draw kept all day, the
-- trailing digits, the walk's order and its ties, the eggs.  The real run is
-- cart/tests/drivers/radiotower.lua.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local LuckyNumber = dofile("cart/runtime/LuckyNumber.lua")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1 else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

-- PrintNum's five digits with leading zeros.
eq(LuckyNumber.digits(42), "00042", "leading zeros")
eq(LuckyNumber.digits(65535), "65535", "the largest number")

-- The trailing digits, from the right, stopping at the first difference.
eq(LuckyNumber.shared(12345, 12345), 5, "all five")
eq(LuckyNumber.shared(99345, 12345), 3, "the last three")
eq(LuckyNumber.shared(12344, 12345), 0, "the last differs: none")
eq(LuckyNumber.shared(5, 10005), 4, "00005 and 10005")

-- The draw: once a day, kept all day.
local draws = 0
local function random() draws = draws + 1 return 70000 + draws end
local save = {}
eq(LuckyNumber.refresh(save, 10, random), true, "the first day draws")
eq(save.luckyNumber, 70001 % 65536, "two Random bytes")
eq(LuckyNumber.refresh(save, 10, random), false, "the same day keeps it")
eq(save.luckyNumber, 70001 % 65536, "kept")
eq(LuckyNumber.refresh(save, 11, random), true, "the next day draws again")
eq(draws, 2, "two draws in two days")
eq(LuckyNumber.refresh(nil, 11, random), false, "no save")

-- The winner: the most digits; on a tie, the first walked (the last box
-- down to box 1, then the party, each from its last slot); eggs never.
local function isEgg(mon) return mon.egg end
local party = { { otId = 11345, name = "first" }, { otId = 22345, name = "second" } }
local n, mon, box = LuckyNumber.best(12345, party, {}, isEgg)
eq(n, 4, "the party's best")
eq(mon.name, "second", "a tie goes to the later slot")
eq(box, nil, "in the party")
local boxes = { [1] = { { otId = 99945, name = "box1" } }, [3] = { { otId = 99345, name = "box3" } } }
n, mon, box = LuckyNumber.best(12345, { { otId = 99345, name = "party" } }, boxes, isEgg)
eq(n, 3, "three digits")
eq(mon.name, "box3", "the last box is walked first")
eq(box, 3, "its box")
n, mon = LuckyNumber.best(12345, { { otId = 12345, name = "egg", egg = true } }, {}, isEgg)
eq(n, 0, "an egg does not count")
eq(mon, nil, "no winner")
n, mon, box = LuckyNumber.best(12345, { { otId = 12345, name = "party" } }, { [2] = { { otId = 12345, name = "box" } } }, isEgg)
eq(mon.name, "box", "five in a box stops the walk before the party")
eq(box, 2, "box 2")

-- The match's line: the ID, then the box's name.
eq(LuckyNumber.fill("of {STRBUF} in Box\n“{STRBUF}”.", { "12345", "Box 3" }), "of 12345 in Box\n“Box 3”.",
  "the box's line")

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
