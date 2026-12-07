-- The Indigo Plateau's League rooms in 3D (compat/VoxelRooms.lua).  Tiles
-- are source tiles of Polished's sheets; coordinates are tiles (8 px).
--
-- Playtest (2026-11-30, "the floor is very flat here"): the mod drew every
-- room as one flat floor.  The 2D art draws a raised arena over a pool,
-- lava or the void, a landing up a flight of stairs in front of the door,
-- and Lance's dais.
return {
  rooms = {
    -- `pits`: the tiles sunk `depth` px more than the mod's own recess
    -- (his water's 2 px, his void's 16).  `faces`: the brick rows between the arena
    -- and a pit, stepped down from the arena to the pit, one step a row.
    WILLS_ROOM = { pits = { 0x0e, 0x5a, 0x5c, 0x5d }, faces = { 0x13, 0x29, 0x24 }, depth = 32, landing = true },
    KOGAS_ROOM = { landing = true },
    BRUNOS_ROOM = { pits = { 0x02, 0x38, 0x5b }, faces = { 0x6c }, depth = 16, landing = true },
    -- 16 px under the mod's 16: deeper, the void's stars faded out (gpicart).
    KARENS_ROOM = { pits = { 0x00, 0x4b, 0x6e, 0x6f, 0x70, 0x71 }, faces = { 0x12, 0x13 }, depth = 16, landing = true },
    -- The dais Lance stands on: its floor `steps` x `step` px, its gold
    -- frame (the outer columns and the front rows, the stairs among them)
    -- one step lower a ring.
    --
    -- `hall` (compat/VoxelHall.lua): the way into the Hall of Fame.  The
    -- back wall (`wall`) stands `h` px over the dais (`base`) with its art
    -- upright on its front; between the two dragons it is a taller `gate`
    -- (`cap`, `fill` and `foot`: its trim, its plain wall and its bottom
    -- row).  The `door` is the block the room's script swaps
    -- (`changeblock 6, 0, $b`): its tiles drawn `height` px tall, `closed`
    -- the shut leaves' tiles a row (the open door's leaves are drawn from
    -- them) and `passage` the open door's dark tile.  `columns`: the two
    -- dragons by the door (16 px wide, `rows` tile rows from `y0`), half
    -- columns in the wall, since the cell in front of each is walkable.
    -- `statues`: the hall's dragons (16 px wide, `tiles` rows from each of
    -- `rows`), round on a plinth over the two cells each blocks.
    LANCES_ROOM = {
      dais = { x0 = 6, y0 = 4, x1 = 21, y1 = 11, step = 8, steps = 3 },
      hall = {
        base = 24, top = 0x000, gold = 0x11f,
        wall = { x0 = 4, x1 = 23, y0 = 0, y1 = 3, h = 40, fill = 0x105 },
        gate = { x0 = 10, x1 = 17, h = 56, cap = 0x10f, fill = 0x105, foot = 0x115 },
        door = {
          x0 = 12, x1 = 15, y0 = 1, y1 = 3, height = 36, passage = 0x000,
          closed = { { 0x059, 0x05a, 0x05b, 0x05c }, { 0x069, 0x06a, 0x06b, 0x06c }, { 0x079, 0x07a, 0x07b, 0x07c } },
        },
        columns = { cols = { 10, 16 }, y0 = 0, rows = 5, height = 64, radius = 8, sides = 16 },
        statues = { cols = { 8, 18 }, rows = { 12, 20, 28, 36 }, tiles = 4, plinth = 6, height = 48, radius = 8, sides = 16 },
      },
    },
  },
  -- The four Elite Four rooms share their top: the door (cols 8-11, rows
  -- 4-5) in the back wall, the landing in front of it (rows up to
  -- `lastRow`), its brick face (the next `faceRows` rows) and the stairs
  -- down to the arena (`stairs`).  Everything from the landing back stands
  -- `h` px higher.
  landing = {
    h = 16, lastRow = 7, faceRows = 2,
    stairs = { x0 = 8, y0 = 8, x1 = 11, y1 = 11 },
    -- The door: its closed leaves' tiles (block $3c: $48 $49 over $4a,
    -- the second leaf mirrored).  Beaten, the room's script swaps the
    -- block for the landing's floor ($16): the door then stands open,
    -- its leaves against the opening's sides and a dark passage behind.
    door = { x0 = 8, y0 = 4, x1 = 11, y1 = 5, top = { 0x48, 0x49 }, bottom = 0x4a, height = 28 },
  },
}
