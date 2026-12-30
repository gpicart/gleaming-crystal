-- What a Polished Crystal cache is made of (docs/dev/phase1-plan.md).
--
-- The stage list is the import's plan: the extractor runs the stages it
-- implements, in this order, and counts the rest as not done yet, which is
-- how a partial import reports "N of M stages" during phase 1.  Each stage
-- names the files it must leave behind; REQUIRED_FILES is their union, the
-- list CacheContract checks before it publishes the "ready" marker.
--
-- Neutral: a mod checks its own cache against the same list.

local CacheFormat = {}

-- The marker prefix (CacheContract.VERSION_FORMAT).  Bump it whenever a
-- stage changes what it writes, so an old cache asks to be imported again.
-- v2 (phase 2, PR 1): script commands carry Crystal's field names.
-- v3 (phase 2, PR 2): phone rows and special calls keep their bytes.
-- v4 (phase 2, PR 4): the decorations table (the bedroom's bed and poster).
-- v5 (phase 5, PR 2): the battle screen's colours (battle_ui.lua), and the
--     graphics under a `table_width` label (TypeIconGFX, CategoryIconGFX).
-- v6 (phase 5, PR 3): the summary screen's data (summary_ui.lua).
-- v7 (phase 5, PR 4): the characteristics and the egg page's hatch lines
--     in summary_ui.lua.
-- v8 (phase 6, PR 4b): `changemapblocks` carries its blocks, decompressed.
-- v9 (phase 7, PR 1b): the key items' and the TMs' icons and colours in
--     summary_ui.lua (the item's icon in the text box), and the hidden
--     grottoes in encounters.lua.
-- v10 (phase 7, PR 2): the contest's rivals (encounters.lua), their flags
--     (constants), and the RAM each text's {STRBUF}s read (text_buffers.lua).
-- v11 (phase 6, PR 7): the Judge Machine's texts, radar and colours
--     (judge_ui.lua).  Its stage was taken out with the machine
--     (pokecom-tables-plan.md) without a bump: nothing reads the file, and
--     a cache that still has it stays valid.
-- v12 (phase 7, PR 5a): the pack screen's palettes and left column
--     (pack_ui.lua).
-- v13 (phase 7, PR 5b): the Type Chart's screen (type_chart_ui.lua).
-- v14 (phase 7, PR 5b2): the Wing Case's strings and colours (wing_ui.lua).
-- v15 (phase 7, PR 5c): the Pokegear's maps, cards and colours
--     (pokegear_ui.lua).
-- v16 (phase 8, PR 1): the map name sign's palettes (font.lua signPals).
-- v17 (phase 7, PR 6): Wonder Trade's levels, trainer names and held items
--     (wonder_trade.lua).
-- v18 (phase 8, PR 4): the bridges' routines on their callasm rows
--     (scripts.lua, `bridge`), with four more labels in the manifest.
-- v19 (phase 9, PR 3): the badges' names and palettes (summary_ui.lua
--     badgeNames, badgeColors) for the badge in the text box.
-- v20 (phase 9, PR 4b): the Candy Jar's strings, exp table, icons and
--     colours and the candy shop's lines (candy_ui.lua).
-- v22 (phase 11, PR 1): the mart's buy screen (pack_ui.lua martPals,
--     martLeftColumn, martStrings).  v21 is phase 9's.
-- v23 (phase 11, PR 2): the copyright card from the decompressed CopyrightGFX
-- (title/copyright.png, title/copyright_splash.png).
-- v24 (phase 11, PR 3): the new game's gradient colours (title.lua introGradient).
-- v25 (phase 11, PR 3b): the naming screen's colours (title.lua naming).
-- v26 (phase 12, PR 1): the play style screen's palettes and descriptions
-- (title.lua initOptions).
-- v27 (phase 12, PR 6a): Bill's PC's themes, names and colours (pc_ui.lua).
-- v28 (phase 14, PR 6): the Battle Tower's trainers, sets, tiers, classes'
--     sprites and genders, lines and banned species (battle_tower.lua), with
--     the trainers' lines in rom_text.
-- v29 (phase 16, PR 1b): the lines next to the code that prints them (the
--     Tower's party selection and the Factory's hints, Mr. Hyper's training,
--     Bill's PC, the Move Reminder) in rom_text, for RomLines.
-- v30 (phase 25, PR 1): the decorations' names and Mom's shopping lists
--     (decorations.lua names, momItems1, momItems2).
-- v31 (phase 35, PR 2): the phone's non-trainer names (events.lua
--     phoneNames), which gen1recomp v0.4.7 reads from the cache.
-- v32 (Polished Pokedex plan, PR 1): Polished's own Pokedex screen
--     (pokedex_ui.lua: the tilemaps, palettes, VWF font and strings).
-- v33 (Polished's anims plan, PR 1): Polished's battle animations in a
--     file of their own (polished_battle_anims.lua and its sheets).
-- v34 (record player plan, PR 1): the music player's song titles
--     (audio.lua songTitles, from SongInfo).
-- v35 (auto-audits plan, PR 4): Polished's in-game trades
--     (npc_trades.lua, from NPCTrades).
-- v36 (classic pic loop plan, PR 1): the pic animations (pokemon.lua `anim`
--     on species and forms, battle/anim/<pic>.png sheets), with three more
--     labels in the manifest.
-- v37 (Kurt's Apricorn menu): the Apricorns' icon and colours
--     (summary_ui.lua apricornIcon, apricornColors), with one more label
--     in the manifest.
-- v38 (tile animations plan, PR 1): each tileset's animation program
--     (tilesets.lua `animProgram`), with its functions' labels in the
--     manifest.
-- v39 (tile animations plan, PR 2): the frames each row copies
--     (`dest`, `strip`, `count` on its row; tilesets/anim/polished_*.png),
--     with nine more labels in the manifest.
-- v40 (tile animations plan, PR 3): the spinner's and Ilex's trees' frames
--     on their rows, with five more labels in the manifest.
-- v41 (Polished 3.3.0 plan, PR 3): 3.3.0's maps and graphics.  Special BG
--     palettes name the slots they go over (palettes.lua), animation rows
--     keep what they write (tilesets.lua `writes`), grass has one rate and
--     fishing no time-of-day row (encounters.lua), and a trainer's palette
--     goes by class (trainers.lua).
-- v42 (Polished 3.3.0 plan, PR 3): the battle extras' sheets start with the
--     gender signs and the star the game draws before them.
-- v43 (Polished 3.3.0 plan, PR 6): the cable car's ride (cable_car.lua), the
--     four held item marks (icons.lua `heldItem.rows`), the fourth player's
--     colours on the Pokegear (pokegear_ui.lua `obPals`) and the scripts a
--     `memcall` runs.
-- v44 (Papermon's battles): the back pics keep the white of a body cut at
--     the waist (Pokemon.lua matteBack).
CacheFormat.VERSION = 44
CacheFormat.MARKER_FORMAT = "rom-cache-v" .. CacheFormat.VERSION .. "-polished:"

-- { key, label shown in the progress bar, extractor method, files }
CacheFormat.STAGES = {
  { key = "constants", label = "Game constants", method = "extractConstants",
    files = { "data/generated/constants.lua" } },
  { key = "font", label = "Fonts", method = "extractFont",
    files = { "data/generated/font.lua", "assets/generated/fonts/font.png" } },
  { key = "text", label = "Text", method = "extractText",
    files = { "data/generated/rom_text.lua", "data/generated/names.lua" } },
  -- PR 3: the world
  { key = "palettes", label = "Palettes", method = "extractPalettes",
    files = { "data/generated/palettes.lua" } },
  { key = "tilesets", label = "Tilesets", method = "extractTilesets",
    files = { "data/generated/tilesets.lua" } },
  { key = "maps", label = "Maps", method = "extractMaps",
    files = { "data/generated/maps.lua", "data/generated/roofs.lua" } },
  { key = "sprites", label = "Overworld sprites", method = "extractSprites",
    files = { "data/generated/sprites.lua" } },
  -- phase 2, PR 4: the bedroom's decorations
  { key = "decorations", label = "Decorations", method = "extractDecorations",
    files = { "data/generated/decorations.lua" } },
  -- PR 4: scripts
  { key = "stdScripts", label = "Standard scripts", method = "extractStdScripts",
    files = { "data/generated/std_scripts.lua" } },
  { key = "scripts", label = "Map scripts", method = "extractScripts",
    files = { "data/generated/scripts.lua", "data/generated/text.lua", "data/generated/text_buffers.lua",
      "data/generated/events.lua" } },
  { key = "initialEvents", label = "Initial events", method = "extractInitialEvents",
    files = { "data/generated/initial_events.lua" } },
  -- PR 5: Pokemon, moves and items
  { key = "pokemon", label = "Pokemon", method = "extractPokemon",
    files = { "data/generated/pokemon.lua" } },
  { key = "moves", label = "Moves", method = "extractMoves",
    files = { "data/generated/moves.lua", "data/generated/type_chart.lua" } },
  { key = "items", label = "Items", method = "extractItems",
    files = { "data/generated/items.lua" } },
  { key = "marts", label = "Marts", method = "extractMarts",
    files = { "data/generated/marts.lua" } },
  -- PR 6: encounters, trainers and the rest of the data
  { key = "encounters", label = "Wild Pokemon", method = "extractEncounters",
    files = { "data/generated/encounters.lua" } },
  { key = "trainers", label = "Trainers", method = "extractTrainers",
    files = { "data/generated/trainers.lua" } },
  { key = "pokedex", label = "Pokedex", method = "extractPokedex",
    files = { "data/generated/pokedex.lua" } },
  { key = "landmarks", label = "Landmarks", method = "extractLandmarks",
    files = { "data/generated/landmarks.lua" } },
  { key = "icons", label = "Icons", method = "extractIcons",
    files = { "data/generated/icons.lua" } },
  { key = "title", label = "Title screen", method = "extractTitle",
    files = { "data/generated/title.lua", "assets/generated/title/crystal_logo.png",
      "assets/generated/title/copyright_splash.png" } },
  { key = "intro", label = "Intro movie", method = "extractIntro",
    files = { "data/generated/intro.lua", "assets/generated/intro/unowns_tiles.png" } },
  { key = "credits", label = "Credits", method = "extractCredits",
    files = { "data/generated/credits.lua" } },
  { key = "menuGfx", label = "Graphics", method = "extractMenuGfx",
    files = { "data/generated/menu_gfx.lua" } },
  -- phase 5, PR 2: the battle screen's colours
  { key = "battleUi", label = "Battle screen colours", method = "extractBattleUi",
    files = { "data/generated/battle_ui.lua" } },
  -- Polished 3.3.0 plan, PR 6: the cable car between Route 3 and Mt. Moon
  { key = "cableCar", label = "Cable car", method = "extractCableCar",
    files = { "data/generated/cable_car.lua", "assets/generated/gfx/cable_car/tiles.png" } },
  -- Polished's anims plan, PR 1: Polished's battle animations, beside the
  -- engine's (Crystal's) battle_anims.lua
  { key = "polishedAnims", label = "Battle animations", method = "extractPolishedBattleAnims",
    files = { "data/generated/polished_battle_anims.lua" } },
  -- phase 5, PR 3: the summary screen's data
  { key = "summaryUi", label = "Summary screen data", method = "extractSummaryUi",
    files = { "data/generated/summary_ui.lua" } },
  -- Polished Pokedex plan, PR 1: Polished's own Pokedex screen
  { key = "pokedexUi", label = "Pokedex screen data", method = "extractPokedexUi",
    files = { "data/generated/pokedex_ui.lua" } },
  -- phase 7, PR 5a: the pack screen
  { key = "packUi", label = "Pack screen data", method = "extractPackUi",
    files = { "data/generated/pack_ui.lua" } },
  -- phase 7, PR 5b: the Type Chart
  { key = "typeChartUi", label = "Type Chart data", method = "extractTypeChartUi",
    files = { "data/generated/type_chart_ui.lua", "assets/generated/gfx/type_chart/vram_bg0.png",
      "assets/generated/gfx/type_chart/vram_bg1.png", "assets/generated/gfx/type_chart/vram_ob.png" } },
  -- phase 7, PR 5b2: the Wing Case
  { key = "wingUi", label = "Wing Case data", method = "extractWingUi",
    files = { "data/generated/wing_ui.lua" } },
  -- phase 9, PR 4b: the Candy Jar
  { key = "candyUi", label = "Candy Jar data", method = "extractCandyUi",
    files = { "data/generated/candy_ui.lua" } },
  -- phase 7, PR 5c: the Pokegear
  { key = "pokegearUi", label = "Pokegear data", method = "extractPokegearUi",
    files = { "data/generated/pokegear_ui.lua" } },
  -- phase 12, PR 6a: Bill's PC
  { key = "pcUi", label = "Bill's PC data", method = "extractPcUi",
    files = { "data/generated/pc_ui.lua" } },
  -- phase 14, PR 6: the Battle Tower
  { key = "battleTower", label = "Battle Tower data", method = "extractBattleTower",
    files = { "data/generated/battle_tower.lua" } },
  -- phase 7, PR 6: Wonder Trade
  { key = "wonderTrade", label = "Wonder Trade data", method = "extractWonderTrade",
    files = { "data/generated/wonder_trade.lua" } },
  -- auto-audits plan, PR 4: the in-game trades
  { key = "npcTrades", label = "In-game trades", method = "extractNpcTrades",
    files = { "data/generated/npc_trades.lua" } },
  { key = "audio", label = "Audio", method = "extractAudio",
    files = { "data/generated/audio.lua", "assets/generated/audio/programs.bin" } },
  { key = "stubs", label = "Remaining data (stubs)", method = "extractStubs",
    files = { "data/generated/field.lua" } },
}

local function union()
  local seen, out = {}, {}
  for _, stage in ipairs(CacheFormat.STAGES) do
    for _, path in ipairs(stage.files or {}) do
      if not seen[path] then
        seen[path] = true
        out[#out + 1] = path
      end
    end
  end
  return out
end

CacheFormat.REQUIRED_FILES = union()

function CacheFormat.stage(key)
  for index, stage in ipairs(CacheFormat.STAGES) do
    if stage.key == key then return stage, index end
  end
end

return CacheFormat
