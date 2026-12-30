-- The cart's own post-import step: data the extractor writes in Polished's
-- shape that the engine needs in Crystal's: the tilesets (Tilesets.lua) and,
-- since phase 3, the songs and drumkits (Audio.lua, audio/Translate.lua).  It runs once per cache, after Import, and keeps its own
-- marker so that changing the conversion does not mean re-extracting the ROM.
local here = (...):match("^(.-)[^%.]+$")
local Log = require(here .. "Log")
local Tilesets = require(here .. "Tilesets")
local VoxelShapes = require(here .. "compat.VoxelShapes")
local Audio = require(here .. "Audio")
local FruitTrees = require(here .. "FruitTrees")
local FieldRocks = require(here .. "FieldRocks")
local RecordPlayerSprite = require(here .. "RecordPlayerSprite")
local TutorSprite = require(here .. "TutorSprite")
local HouseScan = require(here .. "voxel.HouseScan")

local Convert = {}

-- Bump when the conversion's output changes.
-- v2: the translated songs and drumkits.
-- v3: the translated sound effects and cries, and the
-- cart's own programs file.
-- v4 (gpicart's PC test): the fruit tree sheets (FruitTrees.lua).
-- v5: the tiles with a 3D shape numbered first, and each
-- tileset record's `sources` (compat/VoxelShapes.lua).
-- v6: the garden's three fruit tree sheets.
-- v7: Ecruteak's own copy of its tileset (Tilesets.SPLITS) and the shaped
-- tiles of each record's drawn blocks first.
-- v8: the blocks the cart adds to a tileset (Tilesets.EXTRA_BLOCKS: the
-- PokeCom Center's palms against the wall and its rugs).
-- v9: those blocks redone: big palms against the wall, one wide rug.
-- v10: the rug drawn four tiles high with composed tiles (Tilesets
-- COMPOSED_BASE: rows of the tileset's own tiles).
-- v11: the breakable rock's sheet (FieldRocks.lua).
-- v12: the house's record player's sheet (RecordPlayerSprite.lua).
-- v13: the house's back door block (Tilesets.EXTRA_BLOCKS, TILESET_JOHTO_HOUSE).
-- v14: the yard's tilled field block (TILESET_JOHTO_TRADITIONAL, 0xfd).
-- v15: the house's wall furniture blocks (Tilesets.EXTRA_BLOCKS,
-- TILESET_JOHTO_HOUSE $9e-$a3).
-- v16: the field's west edge block (0xfe), the trees spaced evenly.
-- v17-v20: the battlefields' Poke Balls on other tilesets' floors
--      (Tilesets.BALL).
-- v21: the garden's soft soil sheet for an empty plot (FruitTrees.SOIL).
-- v22: the house's poster blocks ($a4 $a5, TILESET_JOHTO_HOUSE) and the
--      bedroom PC's and radio's props.
-- v23: Olivine's lit lighthouse lamp blocks counted as drawn
-- (Tilesets.CHANGED_BLOCKS).
-- v24: Polished's tile animations on each record (`anim`, TileAnims.lua).
-- v25: the copied tiles' strips and `cartAnim` (TileAnims.lua, PR 2).
-- v26: the steady scrolls' and the gated tiles' strips (PR 3).
-- v27: the house's back door drawn as a door ($9d, TILESET_JOHTO_HOUSE).
-- v28: the house's one-column pieces' swapped blocks ($a6-$c1, HouseBlocks.lua).
-- v29: the one-cell plants' "v" copies moved down one tile row, the pot
--      under the leaves (HouseBlocks.lua); the Day Care basement's crib
--      blocks ($c2 $c3, TILESET_JOHTO_HOUSE).
-- v30: the estate agent's reception desk ($63 $64, TILESET_MART).
-- v31: the desk on its side, west of her ($63-$65).
-- v32: the desk against the east wall ($63 $64).
-- v33: the garden pen's fence in the yard ($ff-$102, TILESET_JOHTO_TRADITIONAL;
--      Tilesets.PEN_BLOCKS).
-- v34: the pen's sign ($103).
-- v35: the pen's looks per level ($104-$124, Tilesets.PEN_LEVELS).
-- v36: the champion's photo and the trophy case, drawn ($c4-$c6,
--      TILESET_JOHTO_HOUSE, HouseArt.lua).
-- v37: those drawn tiles shaped by the cart's props, by name (artNames).
-- v38: PEN III's stone fountain, drawn (HouseArt.FOUNTAIN), its blocks
--      counted as drawn in New Bark's record (Tilesets.CHANGED_BLOCKS).
-- v39: the Kanto homes' fridge shaped by the cart's props (its tiles had
--      ids past 255, TILESET_KANTO_HOUSE).
-- v40: the house's back door's tiles named ("door:<row>:<col>", $9d), its
--      3D model by them; the trophy case against the wall ($c7 $c8).
-- v41: Kanto's Mart and Center roofs shaped ($62-$68 $72 $73), each a house
--      of its own in the scan (HouseScan's houseStarts).
-- v42: Kanto's flat-roofed houses and gym roofs each a house in the scan
--      ($0c, $31); the gates drawn over two maps found (`top`, `roofMap`).
-- v43: buildings drawn over an east-west seam found (`full`, `part`).
-- v44: Kanto's two-storey houses whole in the scan (`houseBands`).
-- v45: the 2D vs 3D audit (2026-12-01): Cinnabar Volcano's lava and Navel
--      Rock's roof sky flat (voxel/cave.lua); the Safari Zone's, the park's
--      and the Noisy Forest's woods, Valencia's palms, Faraway's back crowns,
--      Shamouti's small pines and fallen logs as props.
-- v46: the audit's leftovers: Nugget Bridge's water and posts, Cycling
--      Road's water under the bridge mouths, the gates' 2F glass wall, Tin
--      Tower's roof sky, Shrine Ruins' grass, Stormy Beach's puddles (a pin
--      for one palette of a tile).
-- v47: audit round 3: Seafoam's north-south wall strips, the hotels'
--      room-number plates and the Game Corner's slot banks pinned.
-- v48: the other signboards (voxel/signs.lua) stand as thin boards.
-- v49: Route 10's Power Plant found as a house (the cliff columns beside
--      it are no longer taken as its edges).
-- v50: Cerulean's and Celadon's fountain redrawn and animated by the cart
--      (TownArt.lua, Tilesets.REDRAWN), its 3D model and the benches'.
-- v51: the Game Corner's display case (a prop with Y-flipped tiles).
-- v52: the Kanto homes' TV, sideboards, open shelf, cabinets and planters
--      pinned; Celadon Mansion's back door, bookshelves and name plate.
-- v53: the move tutors' sheet (TutorSprite.lua).
-- v54: Route 12's gate over a seam of two tilesets that share Kanto's sheet
--      (`sharesSheet`); the Safari Zone hub's gate roof, Oak's lab, the
--      burnt mansion on Cinnabar and the Pokemon Mansion's walls pinned.
-- v55: the burnt mansion on Cinnabar as a ruin (voxel/big.lua `ruin`).
-- v56: Rudy's gym of its own (TILESET_GYM's brown walkway, statues and door).
-- v57: Valencia Island's and Route 49's houses pinned (roof and wall: the
--      cart's house models); the Johto houses' stools on four legs.
-- v58: Mt. Silver's battlefield ball (TILESET_CAVE $fe over $ff, on the
--      summit's floor).
-- v59: two tall wall pieces in one slot of the house (TILESET_JOHTO_HOUSE
--      $c9-$f2, HouseBlocks.PAIR_LIST).
-- v60: the Battle Tower lobby's cushions (TILESET_BATTLE_TOWER_INSIDE
--      $0a-$1b), a prop people stand on (`support`).
-- v61: the reception desk a cell longer for the house advisor ($63-$65,
--      TILESET_MART), its top arm's edge drawn (Tilesets.DESK_ARM).
-- v62: Azalea's Charcoal Kiln one house (TILESET_JOHTO_OVERCAST's chimney
--      $18c pinned roof) and its charcoal sacks ($10a-$11b) round lumps.
-- v63: Magnet Tunnel's consoles ($62-$7c) and drills ($102-$11c) stand
--      as machines (TILESET_TUNNEL cabinets).
-- v64: the Battle Tower stands as a tower (voxel/big.lua: wings, shaft and
--      entrance on BATTLE_TOWER_OUTSIDE).
-- v65: the Ecruteak Shrine stands as a temple (voxel/big.lua gable on
--      ECRUTEAK_SHRINE_OUTSIDE; HouseScan's roof runs stop at big boxes).
-- v66: Johto's mailboxes a box on a post (voxel/signs.lua johto_mailbox),
--      the Johto homes' sideboards and potted palm (TILESET_JOHTO_HOUSE).
-- v67: the labs' healing machine ($42-$57, lab_heal_machine) and back
--      bookcases (lab_bookcase, _plinth) and Oak's table (oak_table) as
--      the cart's own props.
-- v68: Polished 3.3.0: its tile animations (TileAnims.lua), several tiles a
--      row and in both VRAM banks, and `fast` layers.
-- v69: the fruit trees and the field's rocks on Polished 3.3.0's sheets
--      (FruitTrees.lua, FieldRocks.lua).
-- v70: the cart's blocks of TILESET_JOHTO_TRADITIONAL and
--      TILESET_POKECOM_CENTER from $100 on, past Polished 3.3.0's.
-- v71: Rudy's lagoon on 3.3.0's wood (TILESET_GYM $100-$102).
-- v72: Cerulean's fountain on 3.3.0's TILESET_KANTO_NORTH; Kanto's sea
--      buoys and Route 12's pier keep their own tiles (Tilesets.REDRAWN).
Convert.VERSION = 72
Convert.MARKER = "cart-convert.complete"

function Convert.markerText(cache)
  -- Since phase 23 the 3D shapes' pins are part of it: they set the order
  -- of the tiles (Tilesets.plan).
  return ("cart-convert-v%d:shapes-%s:%s"):format(Convert.VERSION, VoxelShapes.signature(),
    cache:read(cache.markerPath) or "")
end

-- `fresh` is true when Import has just (re)written the cache, so an old
-- marker cannot be trusted even if its text matches.
-- The house drawings for the 3D models, found in the cache's maps and
-- tilesets (voxel/HouseScan.lua; about 0.2 s).  They decide which tiles get
-- a shape, so they are set before the marker is computed.
function Convert.houses(cache)
  local function loader(name) return require(here .. "voxel." .. name:match("([^%.]+)$")) end
  -- (as a list per tileset, the form VoxelShapes reads: the scan's own
  -- table is keyed by drawing)
  return HouseScan.list(HouseScan.build({ tilesets = cache:data("tilesets"), maps = cache:data("maps") },
    VoxelShapes, loader, require(here .. "voxel.big")))
end

-- Playtest (2026-11-18): record id ("TILESET_X" or "TILESET_X@ROOF") ->
-- the cache's maps drawing it, each as { w = tile columns, id = the map's
-- id, [i] = key }, a key per tile: source tile * 256 + its attributes without the bank
-- (voxel/HouseScan.lua's key; VoxelHouses.keys gives the record's id of
-- one).  The big models of his the cart reuses are only put on the records
-- whose maps draw them (VoxelShapes.drawn; reuse entries marked `drawn`).
function Convert.drawnMaps(cache)
  local tilesets = cache:data("tilesets") or {}
  local roofs = cache:data("roofs")
  local out = {}
  for mapId, def in pairs(cache:data("maps") or {}) do
    local ts = type(def) == "table" and def.tileset and tilesets[def.tileset]
    if ts and ts.blocks and def.blocks and def.width then
      local id = Tilesets.recordFor(def, tilesets, roofs)
      local w = def.width * 4
      local grid = { w = w, id = def.id or mapId }
      for n, b in ipairs(def.blocks) do
        local bx, by = (n - 1) % def.width, math.floor((n - 1) / def.width)
        local tiles, attrs = ts.blocks[b + 1] or {}, (ts.attributes or {})[b + 1] or {}
        for i = 1, 16 do
          local a = attrs[i] or 0
          local banked = math.floor(a / 8) % 2 == 1
          local x, y = bx * 4 + (i - 1) % 4, by * 4 + math.floor((i - 1) / 4)
          grid[y * w + x + 1] = ((tiles[i] or 0) + (banked and 256 or 0)) * 256 + a - (banked and 8 or 0)
        end
      end
      out[id] = out[id] or {}
      table.insert(out[id], grid)
    end
  end
  return out
end

function Convert.ensure(_mod, cache, fresh)
  local okD, drawn = pcall(Convert.drawnMaps, cache)
  if not okD then Log.say("3D: drawn tiles not found (%s)", tostring(drawn)) end
  VoxelShapes.setDrawn(okD and drawn or nil)
  local okH, houses = pcall(Convert.houses, cache)
  if not okH then Log.say("3D houses: not found (%s)", tostring(houses)) end
  VoxelShapes.setHouses(okH and houses or {})
  local want = Convert.markerText(cache)
  local have = cache:read(Convert.MARKER)
  if not fresh and have and have:gsub("%s+$", "") == want then
    return true
  end
  local started = love.timer.getTime()
  local LuaWriter = require("src.import.LuaWriter")
  local ok, err, count = pcall(Tilesets.convertAll, cache, LuaWriter.encode, VoxelShapes.sourcesFor)
  if not ok then
    Log.say("tileset conversion FAILED: %s", tostring(err))
    return false, "the tilesets: " .. tostring(err)
  end
  local tilesTime = love.timer.getTime() - started
  local audioStarted = love.timer.getTime()
  local okAudio, songs = pcall(Audio.convert, cache, LuaWriter.encode)
  if not okAudio then
    Log.say("audio conversion FAILED: %s", tostring(songs))
    return false, "the music: " .. tostring(songs)
  end
  local okFruit, sheets = pcall(FruitTrees.convert, cache)
  if not okFruit then
    Log.say("fruit tree sheets FAILED: %s", tostring(sheets))
    return false, "the fruit trees: " .. tostring(sheets)
  end
  local okRocks, rocks = pcall(FieldRocks.convert, cache)
  if not okRocks then
    Log.say("rock sheet FAILED: %s", tostring(rocks))
    return false, "the rocks: " .. tostring(rocks)
  end
  local okRecord, record = pcall(RecordPlayerSprite.convert, cache)
  if not okRecord then
    Log.say("record player sheet FAILED: %s", tostring(record))
    return false, "the record player: " .. tostring(record)
  end
  local okTutor, tutor = pcall(TutorSprite.convert, cache)
  if not okTutor then
    Log.say("move tutor sheet FAILED: %s", tostring(tutor))
    return false, "the move tutors: " .. tostring(tutor)
  end
  cache:write(Convert.MARKER, want)
  Log.say("converted %d tileset sheets in %.2f s; translated %d songs (%d commands, %d bytes, %d failed), %d sound effects and %d cries (%d banks, %d commands, %d bytes) in %.2f s",
    count or 0, tilesTime, songs.songs, songs.commands, songs.bytes, songs.failed,
    songs.sfx, songs.cries, songs.effectBanks, songs.effectCommands, songs.effectBytes,
    love.timer.getTime() - audioStarted)
  return true
end

return Convert
