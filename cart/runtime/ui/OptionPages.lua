-- The cart's four OPTIONS pages (Rules, Exp., Modes, Comfort): the
-- engine's OPTIONS screen (src/ui/gen2/OptionsMenu.lua, whose input and
-- value steps they inherit) with the cart's rows and BACK under them.  They
-- are drawn like every OPTIONS screen by ui/OptionsView.lua (Options.apply
-- patches the engine's class), with the row's description in the footer.
local OptionsMenu = require("src.ui.gen2.OptionsMenu")

local Pages = setmetatable({}, { __index = OptionsMenu })
Pages.__index = Pages

-- `rows`: the page's rows (Options.groupRows); BACK is added at the bottom.
function Pages.new(game, rows)
  local self = setmetatable({}, Pages)
  self.game = game
  self.rows = rows
  self.options = (game and game.save and game.save.options) or {}
  self.index, self.scroll, self.sub = 1, 0, true
  self.view = {}
  for i, row in ipairs(rows) do self.view[i] = row end
  self.view[#self.view + 1] = { label = "Back", cancel = true, id = "cancel" }
  self.screenId = "GleamingOptions"
  return self
end

return Pages
