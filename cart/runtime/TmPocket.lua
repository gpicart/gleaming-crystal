-- Polished's TM/HM pocket: the moves' descriptions, and no
-- count on a TM's row.
--
-- Polished's TMs are not used up (a TM is a flag in wTMsHMs, as an HM is),
-- so TMHM_DisplayPocketItems prints no "x NN" under any row (checked on the
-- ROM: TM01 and TM28 in the pocket, each one line and a blank one).  The
-- engine prints a TM's count like Crystal's; the cart's rows show none.
--
-- Polished's TM/HM pocket prints the move's description under the list
-- (engine/items/tmhm.asm, TMHM_DisplayPocketItems -> PrintMoveDesc), and so
-- do the TM marts.  The engine's PackMenu:description and MartMenu read
-- `game.data.moves[move].description`, but the moves registry has no
-- description field: Species.lua's records replace Crystal's moves whole, so
-- every TM showed the item's own description, "?".  The cache's moves.lua
-- carries Polished's descriptions (TmPocket in the ROM), and this
-- puts them back on the engine's records whenever a screen that reads them
-- opens, since the engine may rebuild game.data.moves when a registry is
-- applied again.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local TmPocket = {}

-- PackMenu:rebuild's rows: a TM/HM row carries no count.
function TmPocket.hideCounts(rows)
  local hidden = 0
  for _, row in ipairs(rows or {}) do
    if row.tmhmLabel and row.showCount then row.showCount = false; hidden = hidden + 1 end
  end
  return hidden
end

-- Fills `moves` (game.data.moves) from `source` (the cache's moves.lua).
-- Returns how many records got a description.
function TmPocket.fill(moves, source)
  local filled = 0
  if type(moves) ~= "table" or type(source) ~= "table" then return 0 end
  for id, row in pairs(source) do
    local record = type(row) == "table" and row.description and moves[id]
    if type(record) == "table" and record.description ~= row.description then
      record.description = row.description
      filled = filled + 1
    end
  end
  return filled
end

function TmPocket.apply(mod, cache, Log)
  local source = cache:data("moves") or {}
  -- Once per screen: a few hundred records, and the engine may have built
  -- its move table again since the last one.
  local function ensure(game)
    local data = game and game.data
    if data and type(data.moves) == "table" then TmPocket.fill(data.moves, source) end
  end
  TmPocket.ensure = function(game) ensure(game or mod.game) end
  for _, name in ipairs({ "src.ui.gen2.PackMenu", "src.ui.gen2.MartMenu" }) do
    local ok, Menu = pcall(require, name)
    if ok and type(Menu) == "table" and type(Menu.new) == "function" then
      local new = Patch.original(Menu, "new")
      Patch.wrap(Menu, "new", function(game, ...)
        ensure(game)
        return new(game, ...)
      end)
    end
  end
  local PackMenu = require("src.ui.gen2.PackMenu")
  local rebuild = Patch.original(PackMenu, "rebuild")
  Patch.wrap(PackMenu, "rebuild", function(self, ...)
    local a, b = rebuild(self, ...)
    TmPocket.hideCounts(self.rows)
    return a, b
  end)
  ensure(mod.game)
  if Log then Log.say("TM pocket: Polished's move descriptions (and the TM marts'), no counts") end
end

return TmPocket
