-- Whether a boss's move is legal, under the lists the game has with MOVESETS
-- GLEAMING (docs/dev/boss-sets-touchup-plan.md, decision 2): the level-up
-- lists of Learnsets.lua and the TM, tutor and egg lists of Teachables.lua,
-- a regional form its own.  The boss sets test and tools/boss_sets_dump.lua
-- read it.
--
--   local legal = require("tools.boss_legal").new(pokemon, moves)
--   legal.how(species, move, level, form)  -> "level", "tm", "tutor", "egg" or nil
--   legal.later(species, move, form)       -> the level the line learns it at, or nil
--
-- `pokemon` and `moves` are the cache's tables (data/generated); `form` is a
-- form of its own types (Alolan, Galarian...), nil for the plain species.
local Learnsets = require("cart.runtime.Learnsets")
local Teachables = require("cart.runtime.Teachables")

local BossLegal = {}

local function has(list, x)
  for _, v in ipairs(list or {}) do if v == x then return true end end
  return false
end

function BossLegal.new(P, M)
  local function known(m) return M == nil or M[m] ~= nil end
  local preOf = {}
  for k, d in pairs(P) do
    if type(d) == "table" then
      for _, e in ipairs(d.evolutions or {}) do preOf[e.into] = preOf[e.into] or k end
    end
  end
  local function base(sp) while preOf[sp] do sp = preOf[sp] end return sp end

  -- The GLEAMING lists of `sp` (or its `form`), built once each.
  local cache = {}
  local function lists(sp, form)
    local key = sp .. "/" .. (form or "")
    if cache[key] ~= nil then return cache[key] end
    local d = P[sp]
    local def = d and (form and d.forms and d.forms[form] or (not form and d))
    local out = false
    if def then
      out = { lv = Learnsets.listFor(sp, form, M) or def.levelMoves or {} }
      for _, kind in ipairs(Teachables.KINDS) do
        local field = Teachables.FIELD[kind]
        out[field] = Teachables.listFor(kind, sp, def[field], "gleaming", known, form)
      end
    end
    cache[key] = out
    return out
  end

  local self = {}
  -- Level moves of the line at the level, TMs and HMs, tutors, egg moves of
  -- the line's first stage (a boss bred its team) or its own.
  function self.how(sp, move, level, form)
    local s = sp
    while s do
      local l = lists(s, form)
      for _, m in ipairs(l and l.lv or {}) do if m.move == move and m.level <= level then return "level" end end
      s = preOf[s]
    end
    local own, first = lists(sp, form), lists(base(sp), form)
    if not own then return nil end
    if has(own.tmhm, move) then return "tm" end
    if has(own.tutorMoves, move) then return "tutor" end
    if has(own.eggMoves, move) or has(first and first.eggMoves, move) then return "egg" end
    return nil
  end
  function self.later(sp, move, form)
    local best
    local s = sp
    while s do
      local l = lists(s, form)
      for _, m in ipairs(l and l.lv or {}) do
        if m.move == move and (not best or m.level < best) then best = m.level end
      end
      s = preOf[s]
    end
    return best
  end
  self.preOf, self.base = preOf, base
  return self
end

return BossLegal
