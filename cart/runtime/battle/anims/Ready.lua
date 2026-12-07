-- Whether one of Polished's animation scripts can be played from Polished's
-- data (Polished's anims plan, decision 3: a move never loses its
-- animation).
--
-- A script is ready when every piece it reaches, through its calls, jumps
-- and branches, is in place: each command, the function of each object it
-- spawns, and each BG effect.  With `view` set, it must also be drawable:
-- `setbgpal` on some of the HUD's palettes counts as missing, since the
-- view tints the HUD only as part of the whole background (all eight BG
-- palettes on one custom palette, Play.wholeBgTint: Dazzling Gleam).
--
-- Love-free.
local AnimRunner = require("src.battle.gen2.AnimRunner")
local here = (...):match("^(.-)[^%.]+$")
local Functions = require(here .. "Functions")
local Effects = require(here .. "Effects")

local Ready = {}

-- The BG palettes of the HUD and the text box (PAL_BATTLE_BG_ENEMY_HP to
-- _TEXT): the view does not tint them one by one.  The battlers' pics (0,
-- 1, and the USER and TARGET sentinels 8 and 9) it does.
local HUD_SLOTS = { [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true }

-- What one row needs that is missing, through `add`; the BG slots set by
-- setbgpal go in `bgSlots` (slot -> palette).
local function checkRow(data, row, view, add, bgSlots)
  local constants = data.constants or {}
  local cmd = row[1]
  if cmd ~= "wait" and cmd ~= "ret" and not AnimRunner.COMMANDS[cmd] then add("command " .. cmd) end
  if cmd == "obj" then
    local name = (constants.battleAnimObjectOrder or {})[row[2] + 1]
    local object = name and data.objects and data.objects[name]
    local func = object and object.func
    if func and not Functions.lookup(func) then add(tostring(func)) end
  elseif cmd == "bgeffect" then
    local name = (constants.battleBgEffectOrder or {})[row[2] + 1]
    if name and not Effects.lookup(name) then add(name) end
  elseif view and cmd == "setbgpal" then
    bgSlots[row[2] or 0] = row[3]
  end
end

-- Whether the setbgpal rows put every BG palette (0 to 7) on the same
-- custom palette: the one HUD tint the view draws.
local function wholeBackground(bgSlots)
  local palette = bgSlots[0]
  if palette == nil or palette == 0xff then return false end
  for slot = 1, 7 do
    if bgSlots[slot] ~= palette then return false end
  end
  return true
end

-- What `key` reaches that is missing, sorted ("command x", function or BG
-- effect names, "setbgpal on the HUD").  Empty when ready.
function Ready.needs(data, key, opts)
  local view = opts and opts.view
  local out, list, seen, bgSlots = {}, {}, {}, {}
  local function add(what)
    if not out[what] then
      out[what] = true
      list[#list + 1] = what
    end
  end
  local function walk(k)
    if seen[k] then return end
    seen[k] = true
    local rows = data.scripts and data.scripts[k]
    if not rows then
      add("script " .. tostring(k))
      return
    end
    for _, row in ipairs(rows) do
      checkRow(data, row, view, add, bgSlots)
      for i = 2, #row do
        if type(row[i]) == "string" and data.scripts[row[i]] then walk(row[i]) end
      end
    end
  end
  walk(key)
  local hud = false
  for slot in pairs(bgSlots) do
    if HUD_SLOTS[slot] then hud = true end
  end
  if hud and not wholeBackground(bgSlots) then add("setbgpal on the HUD") end
  table.sort(list)
  return list
end

function Ready.ready(data, key, opts)
  return #Ready.needs(data, key, opts) == 0
end

return Ready
