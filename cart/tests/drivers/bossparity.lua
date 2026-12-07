-- Phase 33, PR 2: the bosses' parties the cart builds against the ROM's
-- (docs/dev/phase33.md, "The bosses against the ROM").
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/bossparity.lua
--
-- For every party of the boss classes of phase 32's balance table (the
-- gym leaders, the Elite Four, the Champion, Red, the rival and Lyra): the
-- class and member as the battle reads them (Trainers.lookup), the party
-- the battle gets (Trainers.party, then the cart's trainer.party hook),
-- with the cart's rows at their defaults (DIFFICULTY Normal, LEVEL SCALING
-- off), and the species and levels compared with
-- tests/fixtures/boss_parties_rom.lua: the same parties read from the ROM
-- after loadtrainer and startbattle (tools/rom/boss_parties.py).
--
-- BOSSPARITY_DUMP=<file>: also write the list of (class, member) pairs the
-- ROM tool reads.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Trainers = require("src.world.gen2.Trainers")
local Runtime = require("src.mods.Runtime")

local CLASSES = { "FALKNER", "BUGSY", "WHITNEY", "MORTY", "CHUCK", "JASMINE", "PRYCE", "CLAIR",
  "WILL", "KOGA", "BRUNO", "KAREN", "CHAMPION", "LT_SURGE", "MISTY", "SABRINA", "ERIKA", "JANINE",
  "BLAINE", "BROCK", "BLUE", "RED", "RIVAL1", "RIVAL2", "LYRA1", "LYRA2" }

local function built(game, classIndex, member)
  local rec = Trainers.lookup(game.data.trainers, classIndex, member)
  if not rec then return nil end
  local party = Trainers.party(game.data, rec)
  if Runtime.wantsHook("trainer.party") then
    party = Runtime.call("trainer.party", function(_, _, p) return p end, rec.classId, rec.id, party) or party
  end
  local out = {}
  for _, mon in ipairs(party) do
    local def = game.data.pokemon[mon.species] or {}
    out[#out + 1] = { species = def.index or -1, name = tostring(mon.species), level = mon.level }
  end
  return out
end

return function(game)
  L.open("bossparity")
  L.game = game
  L.U.wait(30)
  local classes = game.data.trainers.classes
  local pairs_ = {}
  for _, name in ipairs(CLASSES) do
    local c = classes[name]
    L.check(c ~= nil and c.index ~= nil, "the class %s is in the cart's data", name)
    for member = 1, #(c.trainers or {}) do
      pairs_[#pairs_ + 1] = { name = name, class = c.index, member = member }
    end
  end
  local dump = os.getenv("BOSSPARITY_DUMP")
  if dump and dump ~= "" then
    local f = assert(io.open(dump, "w"))
    for _, p in ipairs(pairs_) do f:write(("%s %d %d\n"):format(p.name, p.class, p.member)) end
    f:close()
    L.say("%d parties listed in %s", #pairs_, dump)
  end
  local ok, rom = pcall(dofile, "tests/fixtures/boss_parties_rom.lua")
  if not ok then
    ok, rom = pcall(dofile, os.getenv("POLISHED_CART_DIR") .. "/../tests/fixtures/boss_parties_rom.lua")
  end
  -- The fixture is the ROM's data and is not in the public tree (phase 38,
  -- M5): there the comparison is skipped.
  if not ok then return L.pass("no tests/fixtures/boss_parties_rom.lua: the comparison is skipped") end
  L.check(type(rom) == "table", "the ROM's parties (tests/fixtures/boss_parties_rom.lua)")
  local byKey = {}
  for _, row in ipairs(rom) do byKey[row.class .. ":" .. row.member] = row end
  local same, differ, checked = 0, {}, 0
  for _, p in ipairs(pairs_) do
    local want = byKey[p.class .. ":" .. p.member]
    if want then
      checked = checked + 1
      local got = built(game, p.class, p.member) or {}
      local a, b = {}, {}
      for _, m in ipairs(got) do a[#a + 1] = m.species .. "/L" .. m.level end
      for _, m in ipairs(want.party) do b[#b + 1] = m.species .. "/L" .. m.level end
      local sa, sb = table.concat(a, " "), table.concat(b, " ")
      if sa == sb then same = same + 1
      else
        local names = {}
        for _, m in ipairs(got) do names[#names + 1] = m.name .. " L" .. m.level end
        differ[#differ + 1] = ("%s %d: cart %s (%s), ROM %s"):format(p.name, p.member, sa, table.concat(names, ", "), sb)
      end
    end
  end
  for _, line in ipairs(differ) do L.say("differs: %s", line) end
  L.check(checked == #rom, "every ROM party has its cart party (%d of %d)", checked, #rom)
  L.check(#differ == 0, "the cart builds the ROM's parties (%d the same, %d differ)", same, #differ)
  L.pass("the bosses' parties: %d the same as the ROM's", same)
end
