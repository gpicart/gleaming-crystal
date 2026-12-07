-- QUICK HEAL.
--
-- Not Polished's.  An option on the GLEAMING page, off by default (gpicart:
-- "as an option").  On, a Pokemon Center's nurse heals in one press: the
-- heal, the machine's jingle, the Pokerus check as Polished's script does
-- them, then one line, "Your Pokémon are fully healed!", closed by A.  No
-- greeting, no Yes/No, no "We hope to see you again".  Off, the nurse is
-- Polished's std script untouched.
--
-- Polished's nurse is a std script (PokeCenterNurseScript, the cache's
-- std_scripts.lua names its script key).  Every Center's nurse reaches it
-- through `jumpstd pokecenternurse`, whose row carries that key, so the
-- cart swaps the list under the key for a dispatcher:
--
--   cart_quick_heal          wScriptVar = QUICK HEAL on
--   iftrue  cart:nurse:quick the short list (built from Polished's own rows)
--   sjump   cart:nurse:polished   Polished's list, as it was
--
-- The short list is made of the cache's own rows (the turn to the machine,
-- HealParty, the jingle, the turn back, SpecialCheckPokerus and its branch),
-- found by walking Polished's list from the key, so the specials and the
-- music are the ROM's.  The Battle Tower's, Trial Isle's and the annex's
-- nurses are the cart's own scenes and do not change.
--
-- Mechanisms: the `scripts` table (data.gen2Scripts, as EggTutor.lua adds its
-- list) and a ScriptLink OWN command.
local QuickHeal = {}

QuickHeal.OP = "cart_quick_heal"
QuickHeal.QUICK = "cart:nurse:quick"
QuickHeal.POLISHED = "cart:nurse:polished"
QuickHeal.STD = "PokeCenterNurseScript"
QuickHeal.LINE = "Your Pokémon are\nfully healed!"

local function isSpecial(cmd, name) return type(cmd) == "table" and cmd.op == "special" and cmd.special == name end

-- The list that heals: the first list reachable from `key` (following the
-- rows' `script` keys) with a HealParty row.  Returns the list and the row.
function QuickHeal.findHeal(scripts, key)
  local seen, queue = {}, { key }
  while #queue > 0 do
    local k = table.remove(queue, 1)
    local list = scripts[k]
    if type(list) == "table" and not seen[k] then
      seen[k] = true
      for i, cmd in ipairs(list) do
        if isSpecial(cmd, "HealParty") then return list, i end
        if type(cmd) == "table" and type(cmd.script) == "string" then queue[#queue + 1] = cmd.script end
      end
    end
  end
  return nil
end

local function copy(cmd)
  local out = {}
  for k, v in pairs(cmd) do out[k] = v end
  return out
end

-- The short list from Polished's heal list: from the turn to the machine
-- (the `turnobject` before HealParty) through the turn back (the first
-- `turnobject` after RestoreMusic) and its pause, then the Pokerus check and
-- its branch, then the line.  nil when the list is not shaped as expected.
function QuickHeal.build(scripts, key)
  local list, at = QuickHeal.findHeal(scripts, key)
  if not list then return nil end
  local first = at
  for i = at - 1, 1, -1 do
    if list[i].op == "turnobject" then first = i break end
  end
  local last
  local restored = false
  for i = at + 1, #list do
    if isSpecial(list[i], "RestoreMusic") then restored = true end
    if restored and list[i].op == "turnobject" then
      last = i
      if list[i + 1] and list[i + 1].op == "pause" then last = i + 1 end
      break
    end
  end
  if not (restored and last) then return nil end
  local out = { { op = "opentext" } }
  for i = first, last do out[#out + 1] = copy(list[i]) end
  for i = last + 1, #list do
    if isSpecial(list[i], "SpecialCheckPokerus") then
      out[#out + 1] = copy(list[i])
      if list[i + 1] and list[i + 1].op and list[i + 1].op:match("^iftrue") then out[#out + 1] = copy(list[i + 1]) end
      break
    end
  end
  out[#out + 1] = { op = "rawtext", text = QuickHeal.LINE }
  out[#out + 1] = { op = "waitbutton" }
  out[#out + 1] = { op = "closetext" }
  out[#out + 1] = { op = "end" }
  return out
end

-- Swaps the std script's list for the dispatcher.  Returns true when done.
function QuickHeal.install(scripts, key)
  if type(scripts) ~= "table" or not key or type(scripts[key]) ~= "table" then return false end
  if scripts[QuickHeal.POLISHED] then return true end
  local quick = QuickHeal.build(scripts, key)
  if not quick then return false end
  scripts[QuickHeal.POLISHED] = scripts[key]
  scripts[QuickHeal.QUICK] = quick
  scripts[key] = {
    { op = QuickHeal.OP },
    { op = "iftrue", script = QuickHeal.QUICK },
    { op = "sjump", script = QuickHeal.POLISHED },
  }
  return true
end

function QuickHeal.apply(mod, link, Options, Log)
  local game = mod.game
  local data = game and game.data
  local std = data and data.gen2StdScripts
  local entry = std and std.scripts and std.scripts[QuickHeal.STD]
  local ok = data and entry and QuickHeal.install(data.gen2Scripts, entry.key)
  if link and link.OWN then
    link.OWN[QuickHeal.OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      if vm then vm.scriptVar = Options.get(g and g.save, "quickHeal") and 1 or 0 end
      return nil
    end
  end
  if Log then Log.say("quick heal: the nurse's std script %s", ok and "has its short list (QUICK HEAL)" or "NOT found") end
  return ok
end

return QuickHeal
