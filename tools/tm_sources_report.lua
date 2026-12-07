-- Every TM and where it comes from (docs/dev/tm-finder-plan.md, PR 1):
-- one line a TM, its sources best first (cart/runtime/TmSources.lua),
-- read from a Polished cache.
--
--   luajit tools/tm_sources_report.lua <cache>/data/generated
--
-- <cache> is the cart's mod_cache/gleaming_crystal/polished-vNN.  The
-- engine checkout (.upstream) must be on LUA_PATH for the cart's modules.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local TmSources = require("cart.runtime.TmSources")

local M = {}

-- The build's input from a cache directory.
function M.context(dir)
  local function load(name) return dofile(dir .. "/" .. name .. ".lua") end
  local Items = require("cart.runtime.Items")
  local Services = require("cart.runtime.HouseServices")
  local items, moves, marts = load("items"), load("moves"), load("marts")
  local scripts = load("scripts")
  local machines = {}
  for _, m in pairs(items.machines or {}) do machines[#machines + 1] = m end
  -- The cart's new TMs (Teachables.lua), TM76 on.
  for _, m in ipairs(require("cart.runtime.Teachables").machines()) do machines[#machines + 1] = m end
  return {
    maps = load("maps"), scripts = scripts.scripts or scripts, marts = marts,
    machines = machines, numbering = Items.numbering(items),
    orangeGyms = require("cart.runtime.orange.Gyms").gyms,
    places = require("cart.runtime.TmPlaces").sources(),
    counter = Services.tmRows(machines, function(move)
      local def = moves[move]
      return def and def.power or 0
    end, marts),
  }, machines
end

-- The report's lines, TM01 first.
function M.lines(dir)
  local ctx, machines = M.context(dir)
  local sources = TmSources.build(ctx)
  local tms = {}
  for _, m in ipairs(machines) do
    if type(m.id) == "string" and m.id:find("^TM_") then tms[#tms + 1] = m end
  end
  table.sort(tms, function(a, b) return a.number < b.number end)
  local out = {}
  for _, m in ipairs(tms) do
    local parts = {}
    for _, s in ipairs(TmSources.of(sources, m.id)) do parts[#parts + 1] = TmSources.line(s) end
    out[#out + 1] = ("%s %-14s %s"):format(m.label or "TM??", m.move or "?", table.concat(parts, "; "))
  end
  return out, sources, tms
end

if arg and arg[0] and arg[0]:find("tm_sources_report") then
  local dir = arg[1] or error("usage: luajit tools/tm_sources_report.lua <cache>/data/generated")
  for _, line in ipairs(M.lines(dir)) do print(line) end
end

return M
