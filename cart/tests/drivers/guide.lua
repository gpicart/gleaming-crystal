-- Phase 27, PR 4: the GUIDE in the running game
-- (docs/dev/phase27-plan.md, cart/runtime/Guide.lua, ui/Guide.lua).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/guide.lua
--
--   1. The player's PC in the bedroom: GUIDE before TURN OFF; A opens the
--      categories' grid (docs/dev/guide-pages-plan.md), every category a
--      card.  Every character of every title and page in the font.
--   2. The grid's cursor to House, A opens it on its first entry, marked
--      (always open?) or not; the cursor down to the lot (unmarked without a
--      house); its page with A, B back on the lot, B back on House's card.
--   3. Special trainers and Legendaries open, each with its first page;
--      Garden: its five entries; B, B closes the guide over the PC.
--
-- Stand-ins, all logged: the warp, the PC opened by World:openPc (as the
-- PC's script does), the row chosen by the menu's own call.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

local function cartModule(game, name) return require((L.cart(game).path:gsub("[/\\]", ".")) .. ".runtime." .. name) end

return function(game)
  L.open("guide")
  L.game = game
  L.U.wait(30)
  local save, world = game.save, game.world
  local Guide = cartModule(game, "Guide")
  local Screen = cartModule(game, "ui.Guide")
  local House = cartModule(game, "House")

  world:warpToMapId("PLAYERS_HOUSE_2F", 2, 2, "up")
  L.U.wait(90)
  if save.gleamingHouse then save.gleamingHouse.owned = nil end
  L.say("stand-in: in the bedroom, no house")
  L.check(not House.owned(save), "no house")

  -- ------------------------------------------------ 1: the PC's row
  world:openPc({ house = true })
  L.U.wait(10)
  local pc = game.stack:top()
  L.waitFor("the PC's boot line", function()
    if not pc.message then return true end
    L.U.tap(game, "a")
  end, 300)
  local ids, idx = {}, nil
  for i, e in ipairs(pc.entries) do
    ids[#ids + 1] = e.id
    if e.id == Guide.ENTRY.id then idx = i end
  end
  L.say("rows: %s", table.concat(ids, " "))
  L.check(idx and pc.entries[idx + 1].id == "turnoff", "GUIDE before TURN OFF")
  pc.index = idx
  pc:choose()
  L.U.wait(20)
  local screen = game.stack:top()
  L.check(screen and screen.screenId == "GleamingGuide", "the guide is open (%s)", tostring(screen and screen.screenId))
  L.check(screen.level == "grid", "on the categories")
  local names = {}
  for _, c in ipairs(screen.cats) do names[#names + 1] = c.name .. " " .. c.count end
  L.say("categories: %s", table.concat(names, ", "))
  L.check(#screen.cats == #Guide.CATEGORIES, "a card a category (%d)", #screen.cats)
  L.U.shot(game, L.out .. "/guide-1-grid.png")

  -- Every character of every title is in the game's font, of every page
  -- in the small font (extras plan, PR 2).
  local Gbc = cartModule(game, "ui.Gbc")
  local SmallFont = cartModule(game, "ui.SmallFont")
  local encode = Gbc.encoder(screen.ctx.font and screen.ctx.font.charmap)
  local missing = {}
  for _, e in ipairs(Guide.ENTRIES) do
    for ch in e.title:gmatch("[%z\1-\127\192-\255][\128-\191]*") do
      if ch ~= " " and encode(ch)[1] == Gbc.SPACE then missing[#missing + 1] = e.title .. ": " .. ch end
    end
    for _, line in ipairs(Screen.pageLines(e)) do
      for ch in line:gmatch("[%z\1-\127\192-\255][\128-\191]*") do
        if ch ~= " " and not SmallFont.GLYPHS[ch] then missing[#missing + 1] = e.title .. ": " .. ch end
      end
    end
  end
  L.check(#missing == 0, "every character in the font (%s)", table.concat(missing, ", "))

  -- ------------------------------------------------ 2: House, the lot
  -- The grid's cursor to the card named `name`, with the arrows.
  local function goTo(name)
    local at
    for i, c in ipairs(screen.cats) do if c.name == name then at = i end end
    local steps = 0
    while at and screen.catCursor ~= at and steps < 20 do
      local here = screen.catCursor
      local key
      if math.ceil(here / 2) < math.ceil(at / 2) then key = "down"
      elseif math.ceil(here / 2) > math.ceil(at / 2) then key = "up"
      else key = here < at and "right" or "left" end
      L.U.tap(game, key)
      L.U.wait(2)
      steps = steps + 1
    end
    return at, steps
  end
  local houseAt, steps = goTo("House")
  L.check(screen.catCursor == houseAt, "the grid's cursor on House in %d steps", steps)
  L.U.tap(game, "a")
  L.U.wait(10)
  L.check(screen.level == "list" and screen.cursor == 1, "A opens House on its first entry")
  L.check(screen.rowsList[1].entry.title == "Your house", "Your house first (%s)", screen.rowsList[1].entry.title)
  local target
  for i, r in ipairs(screen.rowsList) do if r.entry and r.entry.title == "The lot" then target = i end end
  L.check(target and not screen.rowsList[target].mark, "the lot is not marked without a house")
  steps = 0
  while screen.cursor < target and steps < 200 do
    L.U.tap(game, "down")
    L.U.wait(2)
    steps = steps + 1
  end
  L.check(screen.cursor == target, "the cursor reached the lot in %d steps", steps)
  local model = Screen.model(screen.rowsList, screen.cursor, screen.scroll, "House")
  local shown = false
  for _, item in ipairs(model.items) do if item.hot and item.label == "The lot" then shown = true end end
  L.check(shown, "the lot on screen")
  L.U.shot(game, L.out .. "/guide-2-house.png")
  L.U.tap(game, "a")
  L.U.wait(10)
  L.check(screen.page and screen.pageTitle == "The lot", "the lot's page (%s)", tostring(screen.pageTitle))
  L.say("page: %s", table.concat(screen.page or {}, " / "))
  L.U.shot(game, L.out .. "/guide-3-page.png")
  L.U.tap(game, "b")
  L.U.wait(10)
  L.check(not screen.page and screen.cursor == target, "B back to the list, on the lot")
  L.U.tap(game, "b")
  L.U.wait(10)
  L.check(screen.level == "grid" and screen.catCursor == houseAt, "B back to the grid, on House")

  -- ------------------------------------------------ 3: Garden, closed
  -- Special trainers and Legendaries (the plan's PR 2).
  for _, name in ipairs({ "Special trainers", "Legendaries" }) do
    local at = goTo(name)
    L.check(screen.catCursor == at, "the grid's cursor on %s", name)
    if name == "Legendaries" then L.U.shot(game, L.out .. "/guide-5-grid-legendaries.png") end
    L.U.tap(game, "a")
    L.U.wait(10)
    local c = screen:category()
    L.check(screen.level == "list" and c and c.name == name, "%s opens (%d entries)", name, #screen.rowsList)
    L.U.shot(game, L.out .. "/guide-" .. (name == "Legendaries" and "7-legendaries" or "6-special") .. ".png")
    L.U.tap(game, "a")
    L.U.wait(10)
    L.check(screen.page ~= nil, "%s's first page (%s)", name, tostring(screen.pageTitle))
    L.U.shot(game, L.out .. "/guide-" .. (name == "Legendaries" and "7-legendaries" or "6-special") .. "-page.png")
    L.U.tap(game, "b")
    L.U.wait(6)
    L.U.tap(game, "b")
    L.U.wait(6)
  end
  local gardenAt = goTo("Garden")
  L.check(screen.catCursor == gardenAt, "the grid's cursor on Garden")
  L.U.tap(game, "a")
  L.U.wait(10)
  local cat = screen:category()
  L.check(screen.level == "list" and cat and cat.name == "Garden" and #screen.rowsList == 5,
    "Garden opens with five entries (%s)", tostring(cat and cat.name))
  L.U.shot(game, L.out .. "/guide-4-garden.png")
  L.U.tap(game, "b")
  L.U.wait(10)

  -- ------------------------------------------------ 3: closed
  L.U.tap(game, "b")
  L.U.wait(20)
  L.check(game.stack:top() == pc, "B closes the guide over the PC")
  pc:close()
  L.U.wait(20)

  L.pass("the GUIDE: the PC's row, the grid, House and the lot, a page, back at each level, Garden, closed")
end
