-- Polished's own rows on their weaker side, on Hard
-- (cart/runtime/battle/challenge/SideRows.lua, physical-special plan PR 3).
-- With POKEPORT_POLISHED_CACHE set, the table is checked against the ROM:
-- species, legal moves, no row left mostly off-side, and every judged row
-- with mostly off-side attacks either replaced or kept with a reason.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Rows = require("cart.runtime.battle.challenge.SideRows")
local Sets = require("cart.runtime.battle.challenge.Sets")

local passed, total = 0, 0
local function ok(cond, label)
  total = total + 1
  if cond then passed = passed + 1 else print("FAIL: " .. label) end
end
local function eq(a, b, label)
  ok(a == b, ("%s (got %s, want %s)"):format(label, tostring(a), tostring(b)))
end

-- ------------------------------------------------------------ the table
local count = 0
for key, slots in pairs(Rows.TABLE) do
  ok(key:match("^[%u%d_]+:%d+$") ~= nil, "a key is CLASS:member: " .. key)
  for slot, want in pairs(slots) do
    count = count + 1
    eq(#want[2], 4, key .. " " .. slot .. ": four moves")
    local seen = {}
    for _, id in ipairs(want[2]) do
      ok(not seen[id], key .. " " .. slot .. ": no move twice (" .. id .. ")")
      seen[id] = true
    end
    ok(Rows.KEPT[key .. " " .. slot] == nil, key .. " " .. slot .. ": not also kept")
  end
end
ok(count >= 13, "the table has its rows (" .. count .. ")")
for key, why in pairs(Rows.KEPT) do
  ok(key:match("^[%u%d_]+:%d+ %d+$") ~= nil and #why > 10, "a kept row has its key and reason: " .. key)
end

-- ------------------------------------------------------------ apply
local data = { moves = { SMOKESCREEN = { pp = 20 }, WATER_PULSE = { pp = 20 }, OUTRAGE = { pp = 10 },
  SCALD = { pp = 15 } } }
local entry = { class = { id = "ACE_DUO" }, member = 11 }
eq(Rows.key(entry), "ACE_DUO:11", "the key")
local function party()
  local out = {}
  for i = 1, 6 do out[i] = { species = "GOLEM", moves = { { id = "TACKLE" } } } end
  out[1] = { species = "SEADRA", moves = { { id = "WATERFALL" } } }
  return out
end
local p = party()
eq(Rows.apply(entry, p, data), 1, "the Ace Duo: one row of this test's party matches")
eq(p[1].moves[4].id, "SCALD", "Seadra gets Scald")
eq(p[1].moves[4].pp, 15, "with its PP")
eq(p[2].moves[1].id, "TACKLE", "another species keeps its moves")
p = party()
p[1] = { species = "HORSEA", moves = { { id = "WATERFALL" } } }
eq(Rows.apply(entry, p, data), 0, "a slot of another species is left alone")
p[1] = { species = "KINGDRA", cartScaledEvolved = "SEADRA", moves = { { id = "WATERFALL" } } }
eq(Rows.apply(entry, p, data), 1, "an evolved slot keeps its row")
eq(Rows.apply({ class = { id = "ACE_DUO" }, member = 99 }, party(), data), 0, "another trainer: nothing")
eq(Rows.apply({ class = { id = "ACE_DUO" } }, party(), data), 0, "no member: nothing")

-- ------------------------------------------------------------ the cache
local root = os.getenv("POKEPORT_POLISHED_CACHE")
local f = root and io.open(root .. "/data/generated/pokemon.lua")
if f then
  f:close()
  local P = dofile(root .. "/data/generated/pokemon.lua")
  local M = dofile(root .. "/data/generated/moves.lua")
  local T = dofile(root .. "/data/generated/trainers.lua")
  local NO_SIDE = { EFFECT_LEVEL_DAMAGE = true, EFFECT_SUPER_FANG = true, EFFECT_STATIC_DAMAGE = true,
    EFFECT_COUNTER = true, EFFECT_MIRROR_COAT = true, EFFECT_FOUL_PLAY = true, EFFECT_BODY_PRESS = true }
  local function sided(m)
    if not m or (m.power or 0) <= 1 or NO_SIDE[m.effect or ""] then return nil end
    local c = tostring(m.category):upper()
    return c == "PHYSICAL" and "physical" or c == "SPECIAL" and "special" or nil
  end
  local function pre(sp)
    for k, d in pairs(P) do
      if type(d) == "table" and d.evolutions then
        for _, e in ipairs(d.evolutions) do if e.into == sp then return k end end
      end
    end
  end
  local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end
  -- Level moves of the line at the level (a badge-levelled row: any), the
  -- species' TMs and tutors; egg moves are never the picker's.
  local function legal(sp, move, level)
    local s = sp
    while s do
      for _, m in ipairs(P[s].levelMoves or {}) do if m.move == move and m.level <= level then return true end end
      s = pre(s)
    end
    return has(P[sp].tmhm, move) or has(P[sp].tutorMoves, move)
  end
  -- The row's side after its ability (Stats.trainerMon's slot rule), and
  -- whether most of its attacks are on the other side.
  local function judge(def, row, j, member, moves)
    local slot = (row.personality and row.personality.abilitySlot) or (((def.index or 0) + j + member) % 2 + 1)
    local ability = def.abilities and (def.abilities[slot] or def.abilities[1])
    if not Sets.judged(def.baseStats, ability) then return false end
    local better = Sets.physical(def.baseStats, ability) and "physical" or "special"
    local att, off = 0, 0
    for _, id in ipairs(moves) do
      local s = sided(M[id])
      if s then
        att = att + 1
        if s ~= better then off = off + 1 end
      end
    end
    return off * 2 > att
  end
  -- The bosses fight with teams of ours (BossSets.lua): no row of theirs
  -- here, and none judged.
  local Scaling = require("cart.runtime.battle.Scaling")
  local function boss(cname) local c = T.classes[cname] return c and Scaling.isBoss({ id = cname, index = c.index }) end
  for key in pairs(Rows.TABLE) do ok(not boss(key:match("^[^:]+")), "not a boss's row: " .. key) end
  for key in pairs(Rows.KEPT) do ok(not boss(key:match("^[^:]+")), "not a boss's kept row: " .. key) end
  local found, kept = {}, {}
  for cname, class in pairs(T.classes) do
    for member, tr in ipairs(boss(cname) and {} or class.trainers or {}) do
      local prebuilt = false
      for _, r in ipairs(tr.party or {}) do if r.stats then prebuilt = true end end
      local key = cname .. ":" .. member
      local tbl = Rows.TABLE[key]
      for j, r in ipairs(tr.party or {}) do
        local def = P[r.species]
        if not prebuilt and def and type(r.moves) == "table" and #r.moves > 0 then
          local want = tbl and tbl[j]
          if want then
            found[key .. " " .. j] = true
            eq(r.species, want[1], key .. " " .. j .. ": the ROM's species")
            local level = math.min(r.level or 1, 100)
            if (r.level or 0) > 100 then level = 100 end
            for _, id in ipairs(want[2]) do
              ok(M[id] ~= nil, key .. " " .. j .. ": a move of the ROM: " .. id)
              -- A move the ROM's row already has stays legal (Hi Jump Kick
              -- on Kiyo's Hitmonlee, plan B's rows keep three of four).
              ok(legal(r.species, id, level) or has(r.moves, id), ("%s %d: %s learns %s"):format(key, j, r.species, id))
            end
            ok(not judge(def, r, j, member, want[2]), key .. " " .. j .. ": no longer mostly off-side")
          elseif judge(def, r, j, member, r.moves) then
            local k = key .. " " .. j
            ok(Rows.KEPT[k] ~= nil, "a judged row mostly off-side, neither replaced nor kept: " .. k
              .. " " .. r.species .. " " .. table.concat(r.moves, ","))
            kept[k] = true
          end
        end
      end
    end
  end
  for key, slots in pairs(Rows.TABLE) do
    for slot in pairs(slots) do
      ok(found[key .. " " .. slot], "a table row found in the ROM: " .. key .. " " .. slot)
    end
  end
  for key in pairs(Rows.KEPT) do ok(kept[key], "a kept row is still judged and mostly off-side: " .. key) end
else
  print("(no POKEPORT_POLISHED_CACHE: the table is not checked against the ROM)")
end

print(("polished_cart_challenge_siderows_test: %d/%d"):format(passed, total))
if passed ~= total then os.exit(1) end
