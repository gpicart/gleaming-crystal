-- Polished's own Pokedex in the running game (docs/dev/pokedex-plan.md).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/pokedex.lua
--
-- PR 1, the list: the dex the ROM comparison uses (the ROM run writes the
-- same flags: Johto's 152-174 and ten more seen, nine caught), the counts,
-- the card on a caught species, the scroll to the sixth row and on (the
-- restyle's six rows), a blank slot's question mark, national order, a variant form seen (Alolan
-- Rattata's mini in its slot), an older save's fill, and B out.
--
-- PR 2, Info (the restyle's PR 2: the five tabs): A on a caught species,
-- the text on one page, DOWN to the next species and to a seen one, B
-- back, metric units, START's form change, and the new entry after a catch.
--
-- PR 3: Bio, Stats and its three abilities, DOWN keeping the ability, LEFT
-- back to Bio, then the cart's Moves (A for the next rows) and Evolution
-- with the Met counter.
--
-- PR 4, Area: Hoothoot's nests at night and under Headbutt, A cycling the
-- lists, a species with none ("Area Unknown"), RIGHT back to Info.
--
-- PR 5: the mode menu, the Unown Dex, National order, and the search with
-- results, with none, cleared and by name, as the ROM runs them.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")
local Screens = require("src.ui.Screens")

return function(game)
  L.open("pokedex")
  L.U.wait(30)
  local save = game.save
  L.check(game.world and game.world.map, "the world is up")
  local runtime = "mods.gleaming_crystal.runtime."
  local Pokedex = require(runtime .. "ui.Pokedex")
  local DexForms = require(runtime .. "DexForms")
  local DexList = require(runtime .. "ui.pokedex.DexList")
  L.check(Pokedex.cache ~= nil, "main.lua handed the Pokedex its cache")
  local ctx = Pokedex.context(Pokedex.cache)
  L.check(ctx.ui ~= nil, "the cache has pokedex_ui")

  local function byId(id) return ctx.constants.speciesOrder[id] end
  save.pokedex = { seen = {}, caught = {} }
  save[DexForms.KEY], save[DexForms.FILLED] = nil, nil
  local seen = { 1, 4, 7, 25, 26, 129, 130, 201, 202, 203, 204 }
  for id = 152, 174 do seen[#seen + 1] = id end
  for _, id in ipairs(seen) do save.pokedex.seen[byId(id)] = true end
  for _, id in ipairs({ 152, 153, 155, 158, 161, 163, 25, 129, 201 }) do save.pokedex.caught[byId(id)] = true end
  save.gleamingDexMode = nil
  game.gleamingDexCursor = nil
  -- The whole entry: the Evo Chip and the Move Chip (InfoUnlocks.lua); the
  -- entry without them is infounlocks.lua's.
  save.inventory.EVO_CHIP, save.inventory.MOVE_CHIP = 1, 1

  local closed = false
  local function open()
    closed = false
    local opts = { onClose = function() closed = true; game.stack:pop() end }
    local screen = Screens.push(game, "Gen2PokedexMenu", opts)
    L.check(screen.list ~= nil, "the Pokedex is Polished's")
    return screen
  end
  local function shot(name)
    L.U.wait(12)
    L.U.still(game, L.out .. "/pokedex-" .. name .. ".png")
    L.say("shot %s", name)
  end
  local function tap(key, frames)
    L.U.tap(game, key)
    L.U.wait(frames or 6)
  end

  local screen = open()
  L.check(screen.list.seen == 34 and screen.list.owned == 9,
    "seen %d, own %d (34, 9 as the ROM)", screen.list.seen, screen.list.owned)
  L.check(screen.mode == DexList.REGIONAL, "regional order first")
  local mon = screen.list.mons[1]
  L.check(mon and mon.species == "CHIKORITA" and mon.caught, "slot 1 is a caught Chikorita")
  shot("list")

  local function info()
    -- Restyle PR 2, Info: A on Chikorita (the whole text on one page), A
    -- plays the cry, DOWN to Bayleef and to Meganium (seen only), B back to
    -- the list on Meganium.
    local Sound = require("src.core.Sound")
    local playCry, cries = Sound.playCry, {}
    Sound.playCry = function(data, species, ...)
      cries[#cries + 1] = species
      return playCry(data, species, ...)
    end
    tap("a", 12)
    L.check(screen.page == "info", "A opens Info")
    L.check(cries[#cries] == "CHIKORITA", "opening Chikorita plays its cry (%s)", tostring(cries[#cries]))
    L.check(screen.view and #(screen.view.lines or {}) >= 2, "the entry's text on one page (%d lines)",
      screen.view and #(screen.view.lines or {}) or 0)
    shot("info")
    local before = #cries
    tap("a")
    L.check(screen.page == "info", "A on Info stays on Info (the cry)")
    L.check(#cries == before + 1 and cries[#cries] == "CHIKORITA", "A on Info plays the cry again")
    tap("down", 12)
    L.check(DexList.cursorNumber(screen.cursor) == 2, "DOWN: Bayleef")
    L.check(cries[#cries] == "BAYLEEF", "DOWN plays Bayleef's cry (%s)", tostring(cries[#cries]))
    Sound.playCry = playCry
    shot("info-next")
    tap("down", 12)
    L.check(not screen.list.mons[3].caught, "Meganium is seen only")
    shot("info-seen")
    tap("right", 12)
    L.check(screen.page == "bio", "RIGHT on a seen species skips Stats: Bio")
    shot("bio-seen")
    tap("left", 12)
    tap("b", 12)
    L.check(screen.page == "main" and DexList.cursorNumber(screen.cursor) == 3, "B: the list, on Meganium")
    shot("back")
    screen.cursor = { pos = 0, offset = 0 }
  end
  info()

  -- DEX UNITS metric: Chikorita in metres and kilograms.
  save.gleamingOptions = save.gleamingOptions or {}
  local units = save.gleamingOptions.dexUnits
  save.gleamingOptions.dexUnits = "metric"
  screen.metric = Pokedex.metric(save)
  tap("a", 12)
  L.check(screen.view and screen.view.height == "0.9 m", "metric units (%s)", screen.view and screen.view.height)
  shot("info-metric")
  tap("b", 12)
  save.gleamingOptions.dexUnits = units
  screen.metric = Pokedex.metric(save)

  local function pages()
    -- Restyle PR 2: Stats (A through the abilities, DOWN keeps the slot),
    -- Bio with the evolution line and Met, Moves (A the next eleven).
    screen.cursor = { pos = 0, offset = 0 }
    tap("a", 12)
    tap("right", 12)
    L.check(screen.page == "stats" and screen.abilitySlot == 0, "RIGHT: Stats, the first ability")
    shot("stats")
    tap("a")
    L.check(screen.abilitySlot ~= 0, "A: the next ability (%d)", screen.abilitySlot)
    shot("stats-a")
    local slot = screen.abilitySlot
    tap("down", 12)
    L.check(DexList.cursorNumber(screen.cursor) == 2 and screen.abilitySlot == slot, "DOWN: Bayleef, the slot kept")
    shot("stats-next")
    tap("up", 12)
    tap("right", 12)
    L.check(screen.page == "bio", "RIGHT: Bio")
    local evo = screen.view and screen.view.evolution
    L.check(evo and evo.stages and #evo.stages == 3, "Chikorita's line: three stages across")
    L.check(screen.view and screen.view.met ~= nil, "the Met counter")
    shot("bio")
    tap("right", 12)
    L.check(screen.page == "moves", "RIGHT: Moves")
    L.check(screen.view and #(screen.view.moves or {}) > 0 and screen.view.moves[1].type ~= nil,
      "the moves with their types")
    shot("moves")
    if screen.view.moreMoves then
      tap("a", 12)
      L.check(screen.view.moveFirst == 12, "A: the next eleven (%s)", tostring(screen.view.moveFirst))
      shot("moves-a")
    end
    tap("left", 12)
    tap("left", 12)
    tap("left", 12)
    L.check(screen.page == "info", "LEFT three times: Info")
    tap("b", 12)
    L.check(screen.page == "main", "B: the list")
    screen.cursor = { pos = 0, offset = 0 }
    screen.dirty = true

    tap("right")
    L.check(screen.cursor.pos == 1, "right: the second slot")
    for _ = 1, 5 do tap("down") end
    L.check(screen.cursor.pos == 0x51 and screen.cursor.offset == 0, "down five times: the sixth row")
    tap("down")
    local rows = screen.list.rows
    if rows > DexList.ROWS then
      L.check(screen.cursor.offset == 1 and screen.cursor.pos == 0x51, "down again scrolls the list (%d rows)", rows)
    end
    shot("list-scrolled")
  end
  pages()

  local function area()
    -- PR 4, Area: Hoothoot (DOWN nine times from Chikorita's Info), LEFT
    -- to Area at night in Johto, A through its lists, UP to a species with
    -- no nests (as the ROM run).
    screen.cursor = { pos = 0, offset = 0 }
    screen.dirty = true
    tap("a", 12)
    for _ = 1, 9 do tap("down", 12) end
    local hoot = Pokedex.entryMon(screen)
    L.check(hoot and hoot.species == "HOOTHOOT", "DOWN nine times: Hoothoot (%s)", hoot and hoot.species)
    tap("left", 12)
    L.check(screen.page == "area", "Info LEFT: Area")
    -- The ROM run's hour and place: night, in Johto.
    screen.areaMode = { region = 1, type = 3, last = 3, unknown = false }
    screen.playerMap = nil
    screen:resetArea(hoot)
    L.U.wait(2)
    L.check(screen.view and #(screen.view.nests or {}) > 0, "Hoothoot has nests at night")
    shot("area")
    tap("a", 12)
    L.check(screen.areaMode.type == 8, "A: Headbutt (%d)", screen.areaMode.type)
    shot("area-a")
    tap("a", 12)
    L.check(screen.areaMode.type == 3, "A again: back to Night")
    shot("area-a2")
    tap("up", 12)
    L.check(screen.areaMode.unknown and not screen.view.showSel, "UP: Feraligatr, Area Unknown, no SEL")
    shot("area-up")
    tap("right", 12)
    L.check(screen.page == "info", "Area RIGHT: Info")
    tap("b", 12)
  end
  area()

  local function menus()
    -- PR 5, as the ROM runs: SELECT's mode menu, the Unown Dex (B, E and !
    -- caught besides A), National and back, then START's search: Grass,
    -- its two results, Ice with none, SELECT clearing, Normal by Name, and
    -- B twice out of search mode.
    local world = game.world
    world:setEngineFlag(world:engineFlagId("ENGINE_UNOWN_DEX"), true)
    for _, form in ipairs({ 2, 5, 27 }) do DexForms.mark(save, "UNOWN", form, "caught") end
    screen.cursor = { pos = 0, offset = 0 }
    screen.page, screen.dirty = "main", true
    tap("select", 12)
    L.check(screen.page == "mode" and screen.modeRow == 0, "SELECT: the mode menu, on Johto")
    shot("mode")
    tap("down", 12)
    shot("mode-down")
    tap("down", 12)
    L.check(screen.modeRow == 2, "Unown Mode is there")
    shot("mode-unown")
    tap("a", 12)
    L.check(screen.page == "unown", "A: the Unown Dex")
    shot("unown")
    tap("right", 12)
    L.check(screen.view.caught[2], "B caught")
    shot("unown-b")
    tap("down", 12)
    shot("unown-down")
    tap("b", 12)
    L.check(screen.page == "mode" and screen.modeRow == 2, "B: the menu, still on Unown Mode")
    shot("unown-back")
    tap("up", 12)
    tap("a", 12)
    L.check(screen.page == "main" and screen.mode == DexList.NATIONAL, "A on National: the national list")
    shot("mode-national")
    tap("select", 12)
    tap("up", 12)
    tap("a", 12)
    L.check(screen.mode == DexList.REGIONAL, "back to Johto")
    tap("start", 12)
    L.check(screen.page == "search", "START: the search")
    shot("search")
    tap("down")
    for _ = 1, 12 do tap("right", 4) end
    shot("search-grass")
    tap("start", 100)
    L.check(screen.page == "main" and screen.searchMode and screen.list.final == 2,
      "Grass: two results (%d)", screen.list.final)
    shot("search-results")
    tap("b", 12)
    L.check(screen.page == "search" and screen.searchFields[2] == 12, "B: the search, Grass kept")
    shot("search-again")
    tap("down")
    for _ = 1, 3 do tap("right", 4) end
    tap("start", 100)
    L.check(screen.page == "search" and screen.list.final == 0, "Ice: no results")
    L.check(screen.searchNone, "No results in the foot")
    shot("search-none")
    tap("select", 12)
    L.check(screen.searchFields[2] == 0 and screen.searchCursor == 1, "SELECT clears, the cursor stays")
    shot("search-reset")
    -- The restyle's decision 7: LEFT from Any reaches the last shape.
    for _ = 1, 5 do tap("down", 4) end
    tap("left", 4)
    local shapes = #((ctx.constants or {}).shapeOrder or {})
    L.check(screen.searchFields[7] == shapes, "the last shape in reach (%d of %d)", screen.searchFields[7], shapes)
    shot("search-shape")
    tap("select", 4)
    for _ = 1, 5 do tap("up", 4) end
    tap("right", 12)
    shot("search-name")
    tap("up")
    tap("right", 12)
    shot("search-name2")
    tap("start", 100)
    L.check(screen.page == "main" and screen.list.final == 2, "Normal by Name: two (%d)", screen.list.final)
    shot("search-alpha")
    tap("b", 12)
    shot("search-back")
    tap("b", 12)
    L.check(screen.page == "main" and not screen.searchMode, "B again: the whole list")
    shot("search-exit")
  end
  menus()

  -- A blank slot: national order, where Johto's starters leave gaps.
  screen.mode = DexList.NATIONAL
  screen:rebuild()
  screen.dirty = true
  L.check(screen.list.mons[2] == nil and screen.list.mons[1] ~= nil, "national: #2 is blank, #1 is Bulbasaur")
  tap("right")
  L.check(screen.view == nil or DexList.cursorNumber(screen.cursor) == 2, "the cursor on the blank #2")
  shot("blank")

  -- A variant form seen: Alolan Rattata takes Rattata's slot.
  local Forms = require(runtime .. "Forms")
  local alolan = Forms.numberOf("RATTATA", "ALOLAN_FORM")
  L.check(alolan ~= nil, "Alolan Rattata's form number: %s", tostring(alolan))
  save.pokedex.seen.RATTATA = true
  DexForms.mark(save, "RATTATA", alolan, "seen")
  screen:rebuild()
  local slot = screen.list.mons[ctx.national.RATTATA]
  L.check(slot and slot.form == alolan and not slot.caught, "Rattata's slot shows the Alolan form, seen")
  screen.cursor = DexList.cursorOn(screen.list, ctx.national.RATTATA)
  screen.dirty = true
  shot("form")

  -- START: the forms seen.  Plain Rattata seen too: START goes to it and back.
  DexForms.mark(save, "RATTATA", 1, "seen")
  screen:rebuild()
  screen.cursor = DexList.cursorOn(screen.list, ctx.national.RATTATA)
  tap("a", 12)
  L.check(screen.view and screen.view.otherForms, "Alolan Rattata: START▶FORM shows")
  tap("start", 12)
  L.check(screen.list.mons[ctx.national.RATTATA].form == 1, "START: plain Rattata")
  tap("start", 12)
  L.check(screen.list.mons[ctx.national.RATTATA].form == alolan, "START again: Alolan")
  shot("info-form")
  tap("b", 12)
  tap("b", 12)
  L.check(closed, "B leaves")
  L.check(save.gleamingDexMode == DexList.NATIONAL, "the mode is kept")

  -- An older save: no record yet, a variant caught in gleamingDexForms.
  save[DexForms.KEY], save[DexForms.FILLED] = nil, nil
  save.gleamingDexForms = { RATTATA = { ALOLAN_FORM = true } }
  save.pokedex.caught.RATTATA = true
  screen = open()
  L.check(save[DexForms.FILLED] == true, "the record is filled once")
  L.check(DexForms.status(save, "RATTATA", alolan) == "caught", "Alolan Rattata caught, from gleamingDexForms")
  L.check(DexForms.status(save, "RATTATA", 1) == "seen", "plain Rattata only seen (its catch was the Alolan)")
  slot = screen.list.mons[ctx.national.RATTATA]
  L.check(slot and slot.form == alolan and slot.caught, "the slot shows the caught Alolan form")
  tap("b", 12)
  L.check(closed, "B leaves again")

  -- The new entry after a catch: Info with a "New" pill, A leaves.
  closed = false
  local entry
  local entryOpts = { newEntry = true, entrySpecies = "TOTODILE",
    onClose = function() closed = true; game.stack:pop() end }
  entry = Screens.push(game, "Gen2PokedexMenu", entryOpts)
  L.check(entry.page == "info" and entry.newEntry, "the new entry opens on Info")
  L.U.wait(12)
  L.check(entry.view and entry.view.newEntry, "the New pill")
  shot("newentry")
  tap("a", 12)
  L.check(closed, "A: done")
  L.pass("the Pokedex list")
end
