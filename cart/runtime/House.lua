-- The house.
--
-- Not Polished's: the cart's.  A house of the player's own:
--
--   * the house: a copy of the front of one of Cherrygrove's own houses (the
--     two blocks of the house west of the Mart) on the town's flower field,
--     with its door at (21, 13); the cherry tree below it becomes the
--     field's flowers, so the door is reached from the field.  Until the
--     house is bought the door is a wall and the sign beside it reads "FOR
--     SALE"; with EXTRAS Off the field's own blocks come back for that load
--     of the town (World:changeBlock, as Trial Isle's annex);
--   * the seller: an estate agent in Goldenrod's Dept. Store 1F, there from
--     the fourth badge.  ¥10,000 (House.PRICE; docs/dev/economy.md); since phase 30 Prof. Elm
--     calls about her at four badges (Announce.lua), and with CASUAL she
--     gives the house, its trainer with it;
--   * the room: CART_HOUSE_1F, made from that same house's room
--     (CHERRYGROVE_GYM_SPEECH_HOUSE: its warps, tileset and palettes) and,
--     since phase 25, drawn by the cart at 12 by 8 cells (6 by 4 blocks) from
--     the same tileset's blocks: the door on the south wall, the PC (the
--     Pokemon Center's: Bill's, the player's and Oak's) on the north wall,
--     the table with its four chairs by the door.  The bed is the bed
--     anchor's decoration (a block painted on each load, HouseDecor in PR 3;
--     the feathery bed by default): the "Sleep until…" bed of Bed.lua
--     answers only when one is set up.  Since phase 26 it heals the party
--     (the bedroom's still does not).  The table has a line of the cart's,
--     then a menu: DECORATE and GUEST BOOK;
--   * the basement: CART_HOUSE_B1F, 8 by 6 cells (4 by 3
--     blocks) of the same tileset, down the staircase in the room's
--     north-west block (the bedroom's own stairs-down block, its stairs at
--     (1, 0)).  Never decorated; three fixed places for the house's
--     services (HouseServices.lua, PRs 2 and 4), empty until they are
--     bought;
--   * the second basement: CART_HOUSE_B2F, the house's Day Care
--     (HouseDayCare.lua), 8 by 6 cells like the first.  gpicart
--     (2026-11-18): the Day Care is another basement, not a person on the
--     lot.  Its staircase is the first basement's north-east block, drawn
--     on each load once the DAY CARE upgrade is bought (a bare wall until
--     then, so the stairs' cell is not walkable);
--   * the yard: CART_HOUSE_YARD, behind the house (house-yard-plan.md),
--     only through a back door in the room's north wall: a fence all
--     round, the house's back with its door, the garden (Garden.lua), the
--     honey tree (HoneyTree.lua) and the lot's four Pokemon (HouseLot.lua);
--   * the PC's <PLAYER>'s PC has a DECORATION row (gpicart, 2026-11-18):
--     the same decorating mode as the table's DECORATE;
--   * the music: the template's (Audio.cartMapSongs; the three maps were
--     silent until 2026-11-18);
--   * save.gleamingHouse = { owned, plots, room, decor }.
--
-- It follows EXTRAS as Trial Isle does: with EXTRAS Off the agent is not
-- there and the house is not on the field.
--
-- Mechanisms: a new map from a template and a door on an existing map
-- (OrangeGyms.newMap and addDoor), the town's blocks written once in the
-- routed data and changed back per load with EXTRAS Off, the door cell's
-- collision answered per load (Map:cellCollision, as the annex's), the
-- agent through DailyObjects, one-command scripts.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.House"):gsub("House$", "")

local House = {}

House.KEY = "gleamingHouse"
House.OP = "cart_house"
House.PREFIX = "cart:house:"
House.TOWN = "CHERRYGROVE_CITY"
House.ROOM = "CART_HOUSE_1F"
House.TEMPLATE = "CHERRYGROVE_GYM_SPEECH_HOUSE"
House.GROUP, House.NUMBER = 26, 40
House.PRICE = 10000
House.BADGES = 4
-- The town's blocks (bx, by) w x h copied to (toX, toY): the house's
-- front, then the field's flowers over the cherry tree below it, so the
-- door is reached from the field (and the garden has its row, Garden.lua).
House.PASTES = {
  { x = 8, y = 3, w = 2, h = 1, toX = 10, toY = 6 },
  { x = 12, y = 7, w = 1, h = 1, toX = 10, toY = 7 },
}
House.FRONT = House.PASTES[1]
House.DOOR = { 21, 13 }
House.SIGN = { 20, 13 }
House.COLL_WALL = 0x07
-- The room: 6 by 4 blocks of TILESET_JOHTO_HOUSE.  0x04
-- the bare north wall, 0x69 the bedroom's PC and radio, 0x01 the floor,
-- 0x0c/0x0d and 0x10/0x11 the table and its chairs (the template's), 0x08
-- the door's mat.  The bed's anchor (0, 2) is bare floor here: the bed is
-- painted on it per load.
House.ROOM_W, House.ROOM_H = 6, 4
-- 0x6b in the north-west corner is the bedroom's
-- (PLAYERS_HOUSE_2F) stairs-down block: wall, its right column the stairs
-- (COLL_STAIRCASE), so the stairs are the cell (1, 0).
House.ROOM_BLOCKS = {
  0x6b, 0x69, 0x04, 0x9d, 0x04, 0x04,
  0x01, 0x01, 0x01, 0x01, 0x01, 0x01,
  0x01, 0x01, 0x01, 0x0c, 0x0d, 0x01,
  0x01, 0x08, 0x01, 0x10, 0x11, 0x01,
}
House.ROOM_VERSION = 2
House.PC = { 2, 1 }
House.DOOR_IN = { 2, 6 }
House.BED_ANCHOR = { 0, 2 }
House.STAIRS = { 1, 0 }
-- The back door (house-yard-plan.md): the north wall's block (3, 0) is the
-- cart's 0x9d (Tilesets.EXTRA_BLOCKS): a wooden door in its left cell,
-- (6, 0), with a mat under it.  Stepping up into it leads to the
-- yard.
House.BACK_DOOR = { 6, 0 }
-- The yard: CART_HOUSE_YARD, made from the town (its tileset, colours,
-- weather and song).  gpicart (2026-11-18): small, and the town round it
-- rather than a wood.  14 by 12 blocks: in the middle the yard, 8 by 6
-- blocks with the tileset's fence all round (0x40-0x42 north, 0x44 / 0x46
-- the sides, 0x49 south and the cart's corners 0x128 / 0x129), the
-- house's back on its north side (the same two blocks as its front in
-- town, 0x14 0x15, its door the yard's only warp at (13, 7)); round it, out of reach behind the fence, a
-- Cherrygrove of the cart's: the sea and its shore on the west (0x05,
-- 0x59), the Pokemon Center and the Mart on the north, streets with
-- footprints (0x01, 0x7b), houses, cherry trees (0x7f), the town's trees
-- at the edges.  Inside: grass and flowers (0x02, 0x04), a patch of ground
-- under the door, and the tilled field of the berry trees (the cart's
-- 0x100 and its west edge 0x101, Tilesets.EXTRA_BLOCKS), cells 9..19 by
-- 12..15.  The walkable yard is the
-- cells (7..20, 7..16).  The garden pen (garden-pen-plan.md, GardenPen.lua)
-- fences off its north-east corner, cells (15..20, 7..10): its fence the
-- cart's $102-$105 (Tilesets.PEN_BLOCKS), its gate (14, 9); its sign $106 at (13, 10).
House.YARD = "CART_HOUSE_YARD"
House.YARD_NUMBER = 43
House.YARD_W, House.YARD_H = 14, 12
House.YARD_BLOCKS = {
  0x05, 0x59, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x5b, 0x5f, 0x00, 0x63, 0x67, 0x00,
  0x05, 0x59, 0x14, 0x15, 0x01, 0x7f, 0x04, 0x01, 0x7c, 0x1b, 0x01, 0x7d, 0x17, 0x00,
  0x05, 0x59, 0x01, 0x7b, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x01, 0x45, 0x01, 0x00,
  0x05, 0x59, 0x01, 0x40, 0x41, 0x41, 0x14, 0x15, 0x41, 0x41, 0x42, 0x02, 0x04, 0x00,
  0x05, 0x59, 0x7f, 0x44, 0x02, 0x04, 0x01, 0x102, 0x02, 0x02, 0x46, 0x7f, 0x7f, 0x00,
  0x05, 0x59, 0x04, 0x44, 0x02, 0x02, 0x106, 0x103, 0x104, 0x104, 0x105, 0x02, 0x04, 0x00,
  0x05, 0x59, 0x01, 0x44, 0x101, 0x100, 0x100, 0x100, 0x100, 0x100, 0x46, 0x14, 0x15, 0x00,
  0x05, 0x59, 0x7b, 0x44, 0x101, 0x100, 0x100, 0x100, 0x100, 0x100, 0x46, 0x01, 0x7b, 0x00,
  0x05, 0x59, 0x01, 0x128, 0x49, 0x49, 0x49, 0x49, 0x49, 0x49, 0x129, 0x04, 0x02, 0x00,
  0x05, 0x59, 0x01, 0x14, 0x15, 0x04, 0x7f, 0x01, 0x14, 0x15, 0x04, 0x14, 0x15, 0x00,
  0x05, 0x59, 0x01, 0x01, 0x7b, 0x01, 0x01, 0x01, 0x01, 0x7b, 0x01, 0x01, 0x01, 0x00,
  0x05, 0x59, 0x7f, 0x00, 0x00, 0x00, 0x7f, 0x00, 0x00, 0x00, 0x00, 0x7f, 0x00, 0x00,
}
House.YARD_DOOR = { 13, 7 }
-- The fenced part's walkable cells, for the tests and the drivers.
House.YARD_INSIDE = { x1 = 7, y1 = 7, x2 = 20, y2 = 16 }
-- The basement: 4 by 3 blocks.  0x40 is Lyra's house's
-- stairs-up block (its left column the stairs, so the stairs are (0, 0)),
-- 0x04 the bare wall, 0x01 the floor; the service people stand on
-- House.SERVICE_PLACES (HouseServices.lua).
House.BASEMENT = "CART_HOUSE_B1F"
House.BASEMENT_NUMBER = 41
House.BASEMENT_W, House.BASEMENT_H = 4, 3
House.BASEMENT_BLOCKS = {
  0x40, 0x04, 0x04, 0x04,
  0x01, 0x01, 0x01, 0x01,
  0x01, 0x01, 0x01, 0x01,
}
House.BASEMENT_STAIRS = { 0, 0 }
-- The way down to the Day Care: the first basement's north-east block
-- becomes the room's staircase block (0x6b, its stairs the right column),
-- so the stairs are the cell (7, 0), reached from (7, 1).
House.BASEMENT_DOWN_BLOCK = { 3, 0, 0x6b }
House.BASEMENT_DOWN = { 7, 0 }
-- The Day Care's basement: the first basement's shape, its stairs up in
-- the same north-west corner.
House.DAYCARE = "CART_HOUSE_B2F"
House.DAYCARE_NUMBER = 42
House.DAYCARE_BLOCKS = {
  0x40, 0x04, 0x04, 0x04,
  0x01, 0x01, 0x01, 0x01,
  0x01, 0x01, 0x01, 0x01,
}
House.DAYCARE_STAIRS = { 0, 0 }
House.SERVICE_PLACES = {
  shop = { x = 6, y = 2, movement = "STANDING_DOWN" },
  trainer = { x = 3, y = 2, movement = "STANDING_DOWN" },
  tms = { x = 6, y = 4, movement = "STANDING_LEFT" },
  -- The practice dummy, on the free floor west of them.
  dummy = { x = 1, y = 2, movement = "STILL" },
  -- The Tutor Master (TutorMaster.lua): under the trainer, the middle of
  -- the floor; rows 3 and 5 stay free to walk.
  tutor = { x = 3, y = 4, movement = "STANDING_DOWN" },
}
-- The cells of the bed a new house starts with (the feathery bed, set up
-- on the block at BED_ANCHOR; since 2026-11-25 any bed may be moved).
House.BED = { { 0, 4 }, { 0, 5 } }
House.TABLE = { { 7, 5 }, { 8, 5 }, { 7, 6 }, { 8, 6 } }
-- The guest book on the table (playtest, 2026-11-25: the table's menu
-- opens a book nobody could see).  Polished's own open book
-- (SPRITE_BOOK_PAPER_POKEDEX, its first frame, facing down) on one of the
-- table's cells; A on it is the table's.  In 3D it stands on the table's
-- top as the dolls do (`cartOnTop`, compat/VoxelSeats.lua), standing up
-- like them: so it is on the table's left half, not in front of the
-- visitor at (8, 4), whom it hid in 3D.  Dolls are not set on its cell
-- (HouseDecor.TABLE_TOP).
House.BOOK = { x = 7, y = 5, sprite = "SPRITE_BOOK_PAPER_POKEDEX", movement = "STILL" }
-- DECO_FEATHERY_BED: the bed a house starts with.
House.DEFAULT_BED = 2
-- The agent: Dept. Store 1F, east of the service counter, behind her own
-- reception desk against the east wall (HouseAgentDesk.lua, gpicart
-- 2026-11-26), facing west over it; she is talked to across the desk
-- from (13, 5).  A Lady
-- (gpicart, 2026-11-24): as a Gentleman she was the twin of Polished's
-- own Gentleman beside her, easy to miss.  No one else in the cart wears
-- the Lady, and her hat and hair are purple, not the Lady's own red: on
-- the store's yellow floor purple stands out most, in 2D and in 3D.
-- `palette` is an object_event's palette override (8 + the OBJ palette,
-- Palettes.objectPaletteId): 11, the purple one.
House.AGENT = { map = "GOLDENROD_DEPT_STORE_1F", x = 15, y = 5, sprite = "SPRITE_LADY",
  palette = 11, movement = "STANDING_LEFT" }

House.TEXT = {
  agentEarly = "Looking for a\nhome? Come back\vonce you've made\na name for\vyourself.",
  agentAsk = "I sell houses!\nThere's a lovely\vone in CHERRYGROVE\nwith a garden.\vIt's ¥{PRICE}.\nWill you buy it?",
  agentPoor = "Come back with\n¥{PRICE}.",
  -- With CASUAL the house is given.
  agentGift = "I sell houses!\nThere's a lovely\vone in CHERRYGROVE\nwith a garden.\fIt's on the house!",
  agentNo = "Come back any\ntime!",
  agentSold = "Here's the key!\nThe house is\vyours. Enjoy it!",
  agentOwned = "How's the house?\nPlant some berries\vin the garden!",
  forSale = "FOR SALE.\nAsk in GOLDENROD.",
  yours = "%s's HOUSE",
  table = "A note: “Welcome\nhome!”",
  decorateAsk = "Decorate the\nroom?",
}

-- The table's menu once the guest book is there.
-- TROPHIES: the trophy case (docs/dev/house-life-plan.md, PR 5).
House.TABLE_MENU = { "DECORATE", "GUEST BOOK", "TROPHIES", "CANCEL" }
-- The PC's row (<PLAYER>'s PC, after MAIL BOX and MYSTERY GIFT): the
-- bedroom's own label, PlayersPCMenuData.Decoration.
House.PC_ENTRY = { id = "cart_house_decorate", label = "Decoration" }

-- ------------------------------------------------------------ the state

local function options() return require(ROOT .. "Options") end

function House.record(save)
  if type(save) ~= "table" then return {} end
  if type(save[House.KEY]) ~= "table" then save[House.KEY] = { owned = false, plots = {} } end
  local rec = save[House.KEY]
  if type(rec.plots) ~= "table" then rec.plots = {} end
  return rec
end

-- The room's decorations (HouseDecor.lua): { pieces = { { id,
-- x, y }, ... } }.  A house bought before phase 25 starts with the
-- feathery bed set up on the bed's anchor.
function House.decor(save)
  local rec = House.record(save)
  if type(rec.decor) ~= "table" then
    rec.decor = { pieces = { { id = House.DEFAULT_BED, x = House.BED_ANCHOR[1] * 2, y = House.BED_ANCHOR[2] * 2 } } }
  end
  if type(rec.decor.pieces) ~= "table" then rec.decor.pieces = {} end
  return rec.decor
end

-- The bed set up in the house, or nil.
function House.bed(save)
  local HouseDecor = require(ROOT .. "HouseDecor")
  return HouseDecor.bed(House.decor(save), HouseDecor.attrOf)
end

-- A save made inside the room before it was redrawn: the player stands at
-- the new room's door instead.  Once (save.gleamingHouse.room).
function House.moveOut(save)
  if type(save) ~= "table" or type(save[House.KEY]) ~= "table" then return false end
  local rec = save[House.KEY]
  if rec.room == House.ROOM_VERSION then return false end
  rec.room = House.ROOM_VERSION
  local pos = save.position
  if type(pos) == "table" and pos.map == House.ROOM then
    pos.x, pos.y, pos.facing = House.DOOR_IN[1], House.DOOR_IN[2], "up"
    return true
  end
  return false
end

-- A layout with pieces where the staircase and its way now are (a house
-- decorated before phase 26): they are put away, once per load that finds
-- any; the decorations stay owned.  Answers the ids put away.
function House.clearStairs(save)
  if not House.owned(save) then return {} end
  local HouseDecor = require(ROOT .. "HouseDecor")
  return HouseDecor.putAway(House.decor(save), HouseDecor.attrOf)
end

-- The room as loaded: the block pieces painted (the bed, the plants, the
-- posters, the carpet).  Returns how many blocks.
function House.onRoom(world)
  local game = world and world.game
  local map = world and world.map
  if not (map and map.id == House.ROOM) then return nil end
  local save = game and game.save
  if not House.owned(save) then return nil end
  return require(ROOT .. "HouseDecor").paint(world, House.decor(save))
end

-- The room redrawn in place while the decorating mode is up (phase 25,
-- PR 4): every block back to the drawing, the layout painted
-- again, the objects rebuilt from the providers.  A map load does the same
-- (B in the mode still reloads the room); this is so a piece shows as soon
-- as it is set up.
-- The engine's seamless rebuild keeps a person per "<map>_obj_<index>"
-- (World:pooledNpc).  A redraw that changes the room's objects moves their
-- indices (a doll set up before the visitor's place), so a kept person would
-- stand for another object: those whose object is no longer at their index
-- are dropped from the pool, and the rebuild makes them again.
function House.dropStalePeople(world, mapId)
  local pool = world and world.npcPool
  local def = world and world.maps and world.maps[mapId]
  if not (pool and def) then return 0 end
  local objects, n = def.objects or {}, 0
  local prefix = mapId .. "_obj_"
  for key, npc in pairs(pool) do
    if type(key) == "string" and key:sub(1, #prefix) == prefix then
      local i = tonumber(key:sub(#prefix + 1))
      if not (npc and i and objects[i] == npc.def) then
        pool[key] = nil
        n = n + 1
      end
    end
  end
  return n
end

function House.refreshRoom(world)
  local map = world and world.map
  if not (map and map.id == House.ROOM and world.game) then return false end
  -- Every block back to the drawing: furniture (HouseFurniture.lua) stands
  -- on any floor block, not only on the anchors, so a piece moved or put
  -- away leaves no copy behind.
  local W = House.ROOM_W
  for y = 0, House.ROOM_H - 1 do
    for x = 0, W - 1 do
      local base = House.ROOM_BLOCKS[y * W + x + 1]
      if base and map.blocks[y * map.width + x + 1] ~= base then world:changeBlock(x, y, base) end
    end
  end
  House.onRoom(world)
  require(ROOT .. "DailyObjects").sync(world, House.ROOM)
  House.dropStalePeople(world, House.ROOM)
  world:rebuildPeople({ seamless = true })
  world:applyPalettes()
  return true
end

function House.owned(save)
  return type(save) == "table" and type(save[House.KEY]) == "table" and save[House.KEY].owned == true
end

-- Whether the house is on the map for this save (EXTRAS).
function House.on(save) return options().extrasOn(save) end

local function badges(save)
  local ok, Whiteout = pcall(require, ROOT .. "battle.Whiteout")
  return ok and Whiteout.badgeCount and Whiteout.badgeCount(save) or 0
end

-- Whether the agent is in the store for `save`: EXTRAS, and the fourth
-- badge or the house already hers to sell no more.
function House.agentHere(save)
  if not (save and House.on(save)) then return false end
  return badges(save) >= House.BADGES or House.owned(save)
end

-- The house's price for `save` (phase 30: free with CASUAL, so nothing
-- to halve).
function House.price(save)
  if options().casual(save) then return 0 end
  return House.PRICE
end

-- What the agent says to `save` with `money`: "early", "gift" (CASUAL),
-- "poor", "ask" or "owned".
function House.offer(save, money)
  if House.owned(save) then return "owned" end
  if badges(save) < House.BADGES then return "early" end
  if House.price(save) == 0 then return "gift" end
  if (money or 0) < House.price(save) then return "poor" end
  return "ask"
end

-- The purchase: takes the money, writes the record.  `env.money()`,
-- `env.spend(n)`.  Returns true when bought (or given, with CASUAL: the
-- trainer goes in with it, HouseServices.casualTrainer).
function House.buy(save, env)
  local offer = House.offer(save, env.money())
  if offer ~= "ask" and offer ~= "gift" then return false end
  if offer == "ask" then env.spend(House.price(save)) end
  House.record(save).owned = true
  if offer == "gift" then require(ROOT .. "HouseServices").casualTrainer(save) end
  return true
end

-- ------------------------------------------------------------ the maps

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end

-- The house on the town, the room, the door and the events, once.
-- Returns the room's def or nil.  `tilesets`: unused, kept for the shape
-- of the other installers.
function House.makeMaps(maps, scripts)
  if type(maps) ~= "table" then return nil end
  local town = maps[House.TOWN]
  if not (town and maps[House.TEMPLATE]) then return nil end
  if maps[House.ROOM] then return maps[House.ROOM] end
  local OrangeGyms = require(ROOT .. "OrangeGyms")
  -- The town: the field's blocks kept for EXTRAS Off, the pastes.
  town.blocks = deepcopy(town.blocks)
  House.fieldBlocks = {}
  for _, f in ipairs(House.PASTES) do
    for y = 0, f.h - 1 do
      for x = 0, f.w - 1 do
        local to = (f.toY + y) * town.width + (f.toX + x) + 1
        House.fieldBlocks[#House.fieldBlocks + 1] = { f.toX + x, f.toY + y, town.blocks[to] }
        town.blocks[to] = town.blocks[(f.y + y) * town.width + (f.x + x) + 1]
      end
    end
  end
  -- The room.
  local room = OrangeGyms.newMap(maps, { id = House.ROOM, template = House.TEMPLATE,
    group = House.GROUP, map = House.NUMBER, landmark = town.landmark,
    exit = { map = House.TOWN, warp = 1 } })
  room.width, room.height = House.ROOM_W, House.ROOM_H
  room.blocks = deepcopy(House.ROOM_BLOCKS)
  maps[House.ROOM] = room
  local n = OrangeGyms.addDoor(maps, House.TOWN, House.DOOR[1], House.DOOR[2], room)
  for _, w in ipairs(room.warps or {}) do w.destWarp = n end
  -- The basement: the room's staircase is its last warp,
  -- the basement's one warp leads back to it.
  local basement = OrangeGyms.newMap(maps, { id = House.BASEMENT, template = House.TEMPLATE,
    group = House.GROUP, map = House.BASEMENT_NUMBER, landmark = town.landmark,
    exit = { map = House.ROOM, warp = 1 } })
  basement.width, basement.height = House.BASEMENT_W, House.BASEMENT_H
  basement.blocks = deepcopy(House.BASEMENT_BLOCKS)
  maps[House.BASEMENT] = basement
  room.warps[#room.warps + 1] = { x = House.STAIRS[1], y = House.STAIRS[2], destMap = House.BASEMENT,
    destWarp = 1, destGroup = basement.group, destMapNum = basement.map }
  basement.warps = { { x = House.BASEMENT_STAIRS[1], y = House.BASEMENT_STAIRS[2], destMap = House.ROOM,
    destWarp = #room.warps, destGroup = room.group, destMapNum = room.map } }
  House.basementDef = basement
  -- The Day Care's basement, under the first: the first's second warp
  -- (its north-east stairs) and the Day Care's one warp lead to each other.
  local daycare = OrangeGyms.newMap(maps, { id = House.DAYCARE, template = House.TEMPLATE,
    group = House.GROUP, map = House.DAYCARE_NUMBER, landmark = town.landmark,
    exit = { map = House.BASEMENT, warp = 2 } })
  daycare.width, daycare.height = House.BASEMENT_W, House.BASEMENT_H
  daycare.blocks = deepcopy(House.DAYCARE_BLOCKS)
  maps[House.DAYCARE] = daycare
  basement.warps[2] = { x = House.BASEMENT_DOWN[1], y = House.BASEMENT_DOWN[2], destMap = House.DAYCARE,
    destWarp = 1, destGroup = daycare.group, destMapNum = daycare.map }
  daycare.warps = { { x = House.DAYCARE_STAIRS[1], y = House.DAYCARE_STAIRS[2], destMap = House.BASEMENT,
    destWarp = 2, destGroup = basement.group, destMapNum = basement.map } }
  -- The yard, behind the room: the room's back door (its last warp) and
  -- the yard's one warp, the house's door on its north side, lead to each
  -- other.  Made from the town: no objects, events or connections
  -- (OrangeGyms.newMap), the town's border block (its trees).
  local yard = OrangeGyms.newMap(maps, { id = House.YARD, template = House.TOWN,
    group = House.GROUP, map = House.YARD_NUMBER, landmark = town.landmark,
    exit = { map = House.ROOM, warp = 1 } })
  yard.width, yard.height = House.YARD_W, House.YARD_H
  yard.blocks = deepcopy(House.YARD_BLOCKS)
  maps[House.YARD] = yard
  room.warps[#room.warps + 1] = { x = House.BACK_DOOR[1], y = House.BACK_DOOR[2], destMap = House.YARD,
    destWarp = 1, destGroup = yard.group, destMapNum = yard.map }
  yard.warps = { { x = House.YARD_DOOR[1], y = House.YARD_DOOR[2], destMap = House.ROOM,
    destWarp = #room.warps, destGroup = room.group, destMapNum = room.map } }
  House.yardDef = yard
  -- The events: the sign and the door's line in town; the table in the
  -- room.  The PC is its block's own COLL_PC tile (PCScript), the bed
  -- Bed.lua's.
  local function bg(def, x, y, key, extra)
    def.bgEvents = def.bgEvents or {}
    local e = { x = x, y = y, event = "BGEVENT_READ", kind = 0, scriptKey = key, cartHouse = true }
    for k, v in pairs(extra or {}) do e[k] = v end
    def.bgEvents[#def.bgEvents + 1] = e
  end
  bg(town, House.SIGN[1], House.SIGN[2], House.PREFIX .. "sign")
  bg(town, House.DOOR[1], House.DOOR[2], House.PREFIX .. "door")
  for _, c in ipairs(House.TABLE) do bg(room, c[1], c[2], House.PREFIX .. "table") end
  if scripts then
    for _, what in ipairs({ "sign", "door", "table", "agent" }) do
      scripts[House.PREFIX .. what] = { { op = "opentext" }, { op = House.OP, what = what }, { op = "closetext" }, { op = "end" } }
    end
  end
  return room
end

-- The town as loaded: the door shut until the house is owned, the field's
-- blocks back with EXTRAS Off.  Returns what it did.
function House.onTown(world)
  local game = world and world.game
  local save = game and game.save
  local map = world and world.map
  if not (map and map.id == House.TOWN) then return nil end
  if not House.on(save) then
    for _, b in ipairs(House.fieldBlocks or {}) do world:changeBlock(b[1], b[2], b[3]) end
    return "field"
  end
  if House.owned(save) then return "open" end
  if not map.cartHouseShut then
    local cellCollision = Patch.original(map, "cellCollision")
    Patch.wrap(map, "cellCollision", function(self, cx, cy)
      if cx == House.DOOR[1] and cy == House.DOOR[2] then return House.COLL_WALL end
      return cellCollision(self, cx, cy)
    end)
    map.cartHouseShut = true
  end
  return "shut"
end

-- The first basement as loaded: the Day Care's staircase drawn once the
-- upgrade is bought.  Returns "stairs", "wall" or nil.
function House.onBasement(world)
  local game = world and world.game
  local map = world and world.map
  if not (map and map.id == House.BASEMENT) then return nil end
  local HDC = require(ROOT .. "HouseDayCare")
  local b = House.BASEMENT_DOWN_BLOCK
  local want = HDC.bought(game and game.save) and b[3] or House.BASEMENT_BLOCKS[b[2] * House.BASEMENT_W + b[1] + 1]
  if map.blocks[b[2] * map.width + b[1] + 1] ~= want then world:changeBlock(b[1], b[2], want) end
  return want == b[3] and "stairs" or "wall"
end

-- <PLAYER>'s PC in the room: the DECORATION row after MAIL BOX (and the
-- Mystery Gift, which goes right after MAIL BOX too).
function House.pcRows(game, entries)
  local world = game and game.world
  local map = world and world.map
  if not (map and map.id == House.ROOM and House.owned(game.save)) then return entries end
  local isItemPc = false
  for _, e in ipairs(entries or {}) do
    if e.id == House.PC_ENTRY.id then return entries end
    if e.id == "toss" then isItemPc = true end
  end
  if not isItemPc then return entries end
  local out, at = {}, nil
  for i, e in ipairs(entries) do
    out[#out + 1] = e
    if e.id == "mailbox" or e.id == "cart_gift" then at = #out end
    if i == #entries and not at then at = #out end
  end
  table.insert(out, (at or #out) + 1, House.PC_ENTRY)
  return out
end

-- The record player set up or put away: the house's songs written again
-- (HouseMusic.lua) and the room's played now: the room's reload after the
-- mode (MAPSETUP_BADWARP) keeps the music that plays.
function House.musicAfterDecor(world)
  local HouseMusic = require(ROOT .. "HouseMusic")
  if HouseMusic.refresh then HouseMusic.refresh() end
  if world and world.map and world.map.id == House.ROOM and world.playMapMusic then
    pcall(world.playMapMusic, world)
  end
end

-- The PC's DECORATION: the PC goes off (the item PC, then the whose-PC
-- menu, so the PC's script runs on to its end) and the decorating mode
-- opens over the room, as the table's does.  The room loads again when
-- anything changed.
function House.decorateFromPc(menu)
  local g = menu and menu.game
  local world = g and g.world
  local p = world and world.player
  if not (g and g.stack and g.save and p) then return false end
  if menu.close then menu:close() end
  local ok, Center = pcall(require, "src.ui.gen2.CenterPcMenu")
  local top = g.stack:top()
  if ok and top and getmetatable(top) == Center and top.close then top:close() end
  local Engine = require("src.core.gen2.Decorations")
  local HouseDecor = require(ROOT .. "HouseDecor")
  local Mode = require(ROOT .. "ui.HouseDecorMode")
  local face = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.facing] or { 0, -1 }
  local penv = House.state.penv
  House.state.mode = Mode.push(g, {
    layout = House.decor(g.save),
    attrOf = HouseDecor.attrOf,
    name = HouseDecor.name,
    owns = function(id) return HouseDecor.owns(world.events, g.save, id) end,
    categories = HouseDecor.categories(Engine.CATEGORIES),
    player = { p.cellX, p.cellY },
    cursor = { p.cellX + face[1], p.cellY + face[2] },
    sfx = penv and penv.sfx,
    refresh = function() House.refreshRoom(world) end,
    onClose = function(c)
      House.state.pcDecorated = c and true or false
      if c then
        House.musicAfterDecor(world)
        world:reloadMapBadWarp("housedecor")
      end
    end,
  })
  return true
end

-- The agent, through DailyObjects.
function House.agent(world, mapId)
  if mapId ~= House.AGENT.map then return nil end
  local game = world and world.game
  local save = game and game.save
  if not House.agentHere(save) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local a = House.AGENT
  return DailyObjects.object({ x = a.x, y = a.y, sprite = a.sprite, movement = a.movement,
    palette = a.palette, paletteId = a.paletteId, scriptKey = House.PREFIX .. "agent", tag = "house" }, sprites)
end

-- The guest book on the room's table, through DailyObjects.
function House.book(world, mapId)
  if mapId ~= House.ROOM then return nil end
  local game = world and world.game
  local save = game and game.save
  if not (save and House.owned(save)) then return nil end
  local DailyObjects = require(ROOT .. "DailyObjects")
  local data = game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  local b = House.BOOK
  local o = DailyObjects.object({ x = b.x, y = b.y, sprite = b.sprite, movement = b.movement,
    scriptKey = House.PREFIX .. "table", tag = "house" }, sprites)
  o.cartOnTop = true
  return o
end

-- ------------------------------------------------------------ the scenes

-- `env`: save, money(), spend(n), yesNo(text), playerName().
function House.scene(vm, run, env, what)
  local T = House.TEXT
  local save = env.save
  if what == "agent" then
    run("faceplayer", {})
    local offer = House.offer(save, env.money())
    if offer == "owned" then
      -- The upgrades (HouseServices.lua).
      if env.services then
        local _, what = env.services(T.agentOwned)
        return nil, what or "owned"
      end
      return vm:showRaw(T.agentOwned), "owned"
    end
    if offer == "early" then return vm:showRaw(T.agentEarly), "early" end
    if offer == "gift" then
      vm:showRaw(T.agentGift)
      House.buy(save, env)
      if env.sfx then env.sfx("Sfx_Item") end
      vm:showRaw(T.agentSold)
      vm:showRaw(require(ROOT .. "HouseServices").TEXT.agentCasual)
      -- Her number (HouseAgentPhone.lua).
      if env.agentNumber then env.agentNumber() end
      return nil, "gift"
    end
    local People = require(ROOT .. "GoldenrodPeople")
    local price = House.price(save)
    if not env.yesNo(People.priced(T.agentAsk, price)) then return vm:showRaw(T.agentNo), "no" end
    if offer == "poor" then return vm:showRaw(People.priced(T.agentPoor, price)), "poor" end
    House.buy(save, env)
    if env.sfx then env.sfx("Sfx_Transaction") end
    vm:showRaw(T.agentSold)
    if env.agentNumber then env.agentNumber() end
    return nil, "sold"
  elseif what == "sign" then
    if House.owned(save) then return vm:showRaw(T.yours:format(env.playerName())), "yours" end
    return vm:showRaw(T.forSale), "forSale"
  elseif what == "door" then
    if House.owned(save) then return nil, "open" end
    return vm:showRaw(T.forSale), "locked"
  elseif what == "table" then
    -- The note, then the decorating mode.
    if not env.decorate then return vm:showRaw(T.table), "table" end
    if env.tableMenu and env.guestBook then
      -- DECORATE / GUEST BOOK / TROPHIES / CANCEL.
      local c = env.tableMenu(T.table, House.TABLE_MENU)
      if c == 1 then return nil, env.decorate() and "decorated" or "unchanged" end
      if c == 2 then
        env.guestBook()
        return nil, "guestbook"
      end
      if c == 3 and env.trophies then
        env.trophies()
        return nil, "trophies"
      end
      return nil, "table"
    end
    if not env.yesNo(T.table .. "\v" .. T.decorateAsk) then return nil, "table" end
    return nil, env.decorate() and "decorated" or "unchanged"
  end
  return nil, "none"
end

House.state = {}

-- The decorating mode, from the table's script: the mode
-- over the room until B, then the room loads again if anything changed
-- (MAPSETUP_BADWARP, as the bedroom's PC does), with the player where they
-- stand.  Answers whether anything changed.  The game is not saved here.
function House.decorate(g, vm, run, S, penv)
  local world = g and g.world
  local p = world and world.player
  if not (p and g.save) then return false end
  local Engine = require("src.core.gen2.Decorations")
  local HouseDecor = require(ROOT .. "HouseDecor")
  local Mode = require(ROOT .. "ui.HouseDecorMode")
  local face = ({ up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } })[p.facing] or { 0, -1 }
  run("closetext", {})
  local changed = S.block(vm, function(done)
    House.state.mode = Mode.push(g, {
      layout = House.decor(g.save),
      attrOf = HouseDecor.attrOf,
      name = HouseDecor.name,
      owns = function(id) return HouseDecor.owns(world.events, g.save, id) end,
      categories = HouseDecor.categories(Engine.CATEGORIES),
      player = { p.cellX, p.cellY },
      cursor = { p.cellX + face[1], p.cellY + face[2] },
      sfx = penv and penv.sfx,
      refresh = function() House.refreshRoom(world) end,
      onClose = function(c) done(c and true or false) end,
    })
  end)
  if changed then
    House.musicAfterDecor(world)
    world:reloadMapBadWarp("housedecor")
  end
  return changed and true or false
end

-- The guest book, from the table's menu: the list of who
-- has visited, over the room until A or B.
function House.guestBook(g, vm, run, S, cache)
  if not (g and g.stack and g.save and cache) then return false end
  local Book = require(ROOT .. "ui.GuestBook")
  local Visitors = require(ROOT .. "HouseVisitors")
  House.state.bookCtx = House.state.bookCtx or require(ROOT .. "ui.Party").context(cache)
  local rows = Book.rows(Visitors.PEOPLE, House.record(g.save).guests)
  run("closetext", {})
  S.block(vm, function(done)
    local book
    book = Book.new(House.state.bookCtx, g, {
      rows = rows,
      total = #Visitors.PEOPLE,
      onClose = function()
        if g.stack:top() == book then g.stack:pop() end
        House.state.book = nil
        done(true)
      end,
    })
    House.state.book = book
    g.stack:push(book)
  end)
  return true
end

-- The trophy case, from the table's menu (ui/TrophyCase.lua), over the
-- room until A or B.
function House.trophies(g, vm, run, S)
  if not (g and g.stack and g.save) then return false end
  local Trophies = require(ROOT .. "Trophies")
  local Records = require(ROOT .. "Records")
  local TrophyCase = require(ROOT .. "ui.TrophyCase")
  local states = Trophies.state(g.save, Records.env(g))
  run("closetext", {})
  S.block(vm, function(done)
    local case
    case = TrophyCase.new(g, {
      states = states,
      onClose = function()
        if g.stack:top() == case then g.stack:pop() end
        House.state.trophyCase = nil
        done(true)
      end,
    })
    House.state.trophyCase = case
    g.stack:push(case)
  end)
  return true
end

function House.apply(mod, link, Log, cache)
  local game = mod.game
  local data = game and game.data
  local room = data and House.makeMaps(data.gen2Maps, data.gen2Scripts)
  if room and data then
    local Bed = require(ROOT .. "Bed")
    -- No fixed cells (playtest 2026-11-25): every bed, the decorations'
    -- too, stands on any floor block and is found where it stands
    -- (HouseFurniture.bedAt, through World:bgEventAt).
    Bed.install(data.gen2Maps, data.gen2Scripts, { map = House.ROOM, cells = {}, heal = true })
  end
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register("house", House.agent)
  DailyObjects.register("housebook", House.book)
  mod.events:on("map.entered", function()
    local g = mod.game
    House.state.town = House.onTown(g and g.world)
    House.state.bed = House.onRoom(g and g.world)
    House.state.basement = House.onBasement(g and g.world)
  end)
  -- The PC's DECORATION row.
  local HookOrder = require(ROOT .. "HookOrder")
  mod.hooks:wrap("ui.pc.items", function(nextFn, g, entries)
    return House.pcRows(g, nextFn(g, entries))
  end, HookOrder.of("ui.pc.items", "House"))
  local ItemPcMenu = require("src.ui.gen2.ItemPcMenu")
  local choose = Patch.original(ItemPcMenu, "choose")
  Patch.wrap(ItemPcMenu, "choose", function(self, ...)
    local entry = self.entries and self.entries[self.index]
    if not (entry and entry.id == House.PC_ENTRY.id) then return choose(self, ...) end
    House.decorateFromPc(self)
    return nil
  end)
  -- Pieces where the staircase now is go away once.
  local function clearStairs()
    local g = mod.game
    local gone = House.clearStairs(g and g.save)
    if #gone > 0 then
      House.state.putAway = gone
      if Log then Log.say("house: %d decoration(s) put away from the staircase's cells", #gone) end
    end
  end
  mod.events:on("save.loaded", clearStairs)
  mod.events:on("game.ready", clearStairs)
  require(ROOT .. "HouseFurniture").install(mod, link, Log)
  require(ROOT .. "HouseDecor").apply(mod, link, House, Log)
  require(ROOT .. "HouseMusic").install(mod, cache, Log)
  mod.events:on("save.loaded", function(p)
    local save = (p and p.save) or (mod.game and mod.game.save)
    if House.moveOut(save) and Log then Log.say("house: a save inside the old room starts at the door") end
  end)
  local People = require(ROOT .. "GoldenrodPeople")
  local penv = People.env(mod)
  House.state.penv = penv
  if link and link.OWN then
    link.OWN[House.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g and g.save and cmd and cmd.what) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local S = require("src.script.gen2.Specials").shared
      local _, result = House.scene(vm, run, {
        save = g.save,
        money = function() return penv.money() end,
        spend = function(n) penv.pay(n) end,
        yesNo = function(text)
          S.showRawHeld(vm, text)
          return coroutine.yield({ kind = "yesorno" }) and true or false
        end,
        playerName = function() return tostring((g.save.player or {}).name or "") end,
        decorate = function() return House.decorate(g, vm, run, S, penv) end,
        tableMenu = cache and function(text, labels)
          return S.block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
        end or nil,
        guestBook = cache and function() return House.guestBook(g, vm, run, S, cache) end or nil,
        trophies = function() return House.trophies(g, vm, run, S) end,
        -- The agent's number after the sale (HouseAgentPhone.lua).
        agentNumber = function()
          local AgentPhone = require(ROOT .. "HouseAgentPhone")
          return AgentPhone.give({
            save = g.save,
            show = function(text) vm:showRaw(text) end,
            jingle = AgentPhone.state.sfx and function()
              local id = AgentPhone.state.sfx
              run("playsound", { id = id, args = { id } })
              run("waitsfx", {})
            end or nil,
            playerName = function() return require(ROOT .. "HouseVisitors").playerName(g.save) end,
          })
        end,
        services = function(ownedLine)
          local Services = require(ROOT .. "HouseServices")
          return Services.talkAgent(vm, {
            save = g.save,
            progress = function() return Services.progress(g.save) end,
            money = function() return penv.money() end,
            spend = function(n) penv.pay(n) end,
            sfx = penv.sfx,
            yesNo = function(text)
              S.showRawHeld(vm, text)
              return coroutine.yield({ kind = "yesorno" }) and true or false
            end,
            menu = function(text, labels)
              return S.block(vm, function(done) penv.menu(text, People.menuHeader(labels), done) end) or 0
            end,
            furniture = function()
              run("closetext", {})
              require(ROOT .. "HouseFurniture").shop(g, vm, penv)
              run("opentext", {})
            end,
          }, ownedLine)
        end,
      }, cmd.what)
      House.state.last = result
      return nil
    end
  end
  if Log then Log.say("house: %s in Cherrygrove, the agent in Goldenrod's Dept. Store", room and "a house" or "no house") end
  return room ~= nil
end

return House
