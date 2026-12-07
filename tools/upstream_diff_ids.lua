-- Every id the cart overrides through the `strings` registry, for
-- tools/upstream_diff.py (phase 35, PR 2).  Prints "<module>\t<id>\0" rows.
--
-- The ids are read from the cart's own tables, not from a boot: each module
-- that calls mod.content.strings:override keeps its ids in a table (listed
-- here).  A new caller of :override needs a row below; the unit test
-- tests/polished_cart_text_guard_test.lua fails until it has one.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local SOURCES = {
  { "BattleTexts", function(M)
    local out = {}
    for _, p in ipairs(M.LITERALS) do out[#out + 1] = p[1] end
    for _, e in ipairs(M.ENTRIES) do out[#out + 1] = e.id end
    return out
  end },
  { "MenuStrings", function(M)
    local out = {}
    for _, o in ipairs(M.OVERRIDES) do out[#out + 1] = o.id end
    return out
  end },
  { "Decorations", function(M)
    local out = {}
    for _, s in ipairs(M.STRINGS) do out[#out + 1] = s.id end
    return out
  end },
  -- Phase 36, PR 1: the field's copy of a `pick` line.
  { "RomTextFixes", function(M)
    local out = {}
    for _, s in ipairs(M.STRINGS) do out[#out + 1] = s.id end
    return out
  end },
}

local M = {}
M.SOURCES = SOURCES

function M.ids()
  local rows = {}
  for _, s in ipairs(SOURCES) do
    local mod = require("cart.runtime." .. s[1])
    for _, id in ipairs(s[2](mod)) do rows[#rows + 1] = { s[1], id } end
  end
  return rows
end

if not ... or ... == "tools/upstream_diff_ids.lua" then
  for _, r in ipairs(M.ids()) do io.write(r[1], "\t", r[2], "\0") end
end
return M
