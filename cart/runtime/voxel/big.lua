-- The big buildings that voxel/HouseScan.lua cannot find on its own, by
-- hand (phase 28, PR 6; docs/dev/phase28-plan.md).  Each is a drawing
-- seen from the front: a narrow tower whose art is its whole elevation, not
-- a roof over a facade.  The scan takes each box's tiles off the map and
-- adds it to the drawings with `tower`, and
-- compat/VoxelHouses.lua stands the drawing up as a tall body filling the
-- box.  Playtest (2026-12-02): a body only `depth` tiles deep left the rest
-- of the box as ground that looked walkable and was not; gpicart chose
-- "blocks fill their box, slender towers stand on a base".
--
--   map       the map the drawing is read from
--   box       { x, y, w, h } in 8 px tiles (the map's 2 x 2 cells are 2 tiles)
--   roofRows  the drawing's top rows that lie flat on the body as its roof
--   depth     the body's depth in tiles with `slim`, `open`, `gable` or
--             `pagoda`; a block fills its whole box and its roof keeps the
--             drawing's scale over the front `depth` (VoxelHouses.roofRow)
--   slim      a slender tower (a shaft, not a block): the body stays
--             `depth` deep and the rest of the box behind is a low base
--   lid       { x, y }: one pixel of the drawing the whole top wears, for
--             a wall whose drawing has no roof rows (a plain lid, not the
--             drawing's top row stretched back)
--   gable     (with open) the roof rows lie on a gable roof this many
--             pixels high at the ridge, not stood up as an elevation
--
-- An automatic drawing of the same map lying mostly inside a box is replaced
-- by it, and no automatic house takes a column of a box as its side edge.
return {
  -- Goldenrod's Radio Tower: the tall shaft (its dish on top) and the lower
  -- wing beside it, each its own body.
  { name = "radio tower", map = "GOLDENROD_CITY", box = { 16, 8, 4, 24 }, roofRows = 1, depth = 4, slim = true },
  { name = "radio tower wing", map = "GOLDENROD_CITY", box = { 20, 20, 4, 12 }, roofRows = 1, depth = 4, slim = true },
  -- Olivine's lighthouse: its roof seen from above (4 rows) over the lamp
  -- gallery and the shaft; the generator found it but its 6 x 21 box was
  -- too big for a model.
  -- Playtest (2026-11-23): at night, once Jasmine is back at the Gym,
  -- Olivine's tile callback lights the lamp (changeblock 32,10 -> $92 and
  -- 34,10 -> $93) and the lighthouse stood as a one-storey box: `changed`
  -- adds that drawing too (Tilesets.CHANGED_BLOCKS numbers its tiles).
  { name = "lighthouse", map = "OLIVINE_CITY", box = { 64, 16, 8, 24 }, roofRows = 4, depth = 4, slim = true,
    changed = { { 16, 5, 0x92 }, { 17, 5, 0x93 } } },
  -- Playtest (2026-12-01): the penthouse on Celadon Mansion's roof.  Its roof
  -- is drawn with the roof floor's own tile inside an outline, so no pin
  -- could tell it from the floor and it stood as a ring of boxes round a
  -- pit: its three roof rows over the three rows of its front.
  { name = "celadon mansion penthouse", map = "CELADON_MANSION_ROOF", box = { 2, 6, 6, 6 }, roofRows = 3, depth = 6 },
  -- Phase 29's second pass, in gpicart's order.  The Indigo Plateau's League:
  -- its tileset pins none of it, so the generator never saw a house; its
  -- long roof (5 rows) over the facade with the entrance's canopy.
  -- gpicart (2026-11-30): the League's entrance canopy was paint on the
  -- flat front ("it's the way to the Elite Four, make it more
  -- impressive"): `porch` stands a vaulted arch out of the front, taller
  -- than the facade, between two columns (VoxelHouses.porch).  Its numbers
  -- are pixels of the drawing (x from the box's left, y from its top): the
  -- arch's middle `cx`; the ring's colours come from the canopy's band
  -- (column `bandX`, rows `bandTop`..`bandBot`), the vault's from the
  -- doorway's stripes, the columns' from the canopy's legs, their capitals
  -- from the band.
  { name = "indigo league", map = "INDIGO_PLATEAU", box = { 14, 0, 20, 10 }, roofRows = 5, depth = 5,
    porch = { cx = 79.5, outerHalf = 38, outerTop = 52, innerHalf = 22, innerTop = 34, out = 20,
      bandX = 78, bandTop = 60, bandBot = 68, vaultX = 64, vaultY = 76,
      columns = { { 37, 44, 88, 95, 64 }, { 115, 122, 88, 95, 64 } },
      columnX = 57, columnY = 76, columnW = 6, capRows = 6 } },
  -- Silph Co.: a skyscraper, the generator's 24 x 24 box took the street
  -- beside it (108 walkable tiles); its own 16 x 24, roof 7 rows.  Filling
  -- the box passes one model's cells: VoxelHouses.parts cuts it in two.
  { name = "silph co", map = "SAFFRON_CITY", box = { 32, 20, 16, 24 }, roofRows = 7, depth = 7 },
  -- Lavender's Radio Tower: 12 x 16, roof 4 rows; the generator's box took
  -- the cliff's column beside it.
  { name = "lavender radio tower", map = "LAVENDER_TOWN", box = { 24, 0, 12, 16 }, roofRows = 4, depth = 4 },
  -- Playtest (2026-11-17): Ecruteak.  The Burned Tower stood as loose
  -- boxes no higher than the rubble ring around it ("the height is wrong"):
  -- its burnt roof standing over the eave and the door, a tower 5 tiles
  -- deep.  Its tiles took Johto traditional past the mod's 256 shaped
  -- tiles; Ecruteak draws its own copy of the tileset (Tilesets.SPLITS).
  { name = "burned tower", map = "ECRUTEAK_CITY", box = { 8, 5, 8, 7 }, roofRows = 1, depth = 5 },
  -- The Dance Theatre: its tiered gables were roof boxes at three heights
  -- ("it has like 3 roofs"); then its front elevation pushed back read as
  -- a flat front pasted on (2026-11-18).  Its drawing is a gable seen from
  -- the front and above: the two facade rows stand up, the six roof rows
  -- lie on a gable roof rising `gable` pixels to the ridge
  -- (VoxelHouses.gable); `open` is the ground drawn around the outline.
  { name = "dance theatre", map = "ECRUTEAK_CITY", box = { 44, 36, 8, 8 }, roofRows = 6, depth = 6, gable = 24,
    open = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 0, 1 }, { 7, 1 },
      { 0, 6 }, { 7, 6 }, { 0, 7 }, { 7, 7 } } },
  -- gpicart (2026-12-07): the Ecruteak Shrine "looks wrong, the door and
  -- the house".  No house of the scan took it in: its roof stood as loose
  -- planks and its door was paint on a flat wall.  The same drawing as the
  -- Dance Theatre's, a gable seen from the front and above: six roof rows
  -- (the courtyard wall's top runs behind its ridge, `open`), two facade
  -- rows with the door.
  { name = "ecruteak shrine", map = "ECRUTEAK_SHRINE_OUTSIDE", box = { 8, 8, 8, 8 }, roofRows = 6, depth = 6, gable = 24,
    open = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 5, 0 }, { 6, 0 }, { 7, 0 }, { 0, 1 }, { 7, 1 },
      { 0, 6 }, { 7, 6 }, { 0, 7 }, { 7, 7 } } },
  -- Playtest (2026-11-30): Bellchime Trail's Bell Tower stood as a low house
  -- with its storeys painted flat on the ground behind it ("the bell tower
  -- is flat").  A pagoda (VoxelHouses.pagoda): a square tower 64 pixels a
  -- side, its pointed roof (the box's top 4 rows; trees beside the spire),
  -- six storeys whose eaves flare out to the drip edge, the ground storey.
  -- `base`: the box's rows behind the square stand as a low base (2026-12-02).
  { name = "bell tower", map = "BELLCHIME_TRAIL", box = { 40, 1, 8, 19 }, roofRows = 4, depth = 8,
    pagoda = { size = 64, base = true, door = { 19, 28, 13 }, profile = {
      { 8, 1, 8, 8 }, { 8, 8, 24, 24 }, { 8, 22, 22, 24 }, { 8, 22, 32 }, { 8, 26, 26 },
      { 8, 26, 26 }, { 8, 26, 32 }, { 8, 26, 26 }, { 8, 26, 32 }, { 8, 26, 26 }, { 8, 26, 32 },
      { 8, 26, 26 }, { 8, 26, 32 }, { 8, 26, 26 }, { 8, 26, 32 }, { 8, 26, 26 }, { 8, 26, 32 },
      { 16, 31, 31 } } } },
  -- The Sprout Tower is the same pagoda, two storeys high, drawn over two
  -- maps: its ground storey and first storey on Violet City's top rows, its
  -- top storey and roof on Violet Outskirts' bottom rows.  Each map stands
  -- its part, the square centred on the seam; the top part lifted over
  -- Violet's 32 pixels.
  { name = "sprout tower", map = "VIOLET_CITY", box = { 44, 0, 8, 4 }, roofRows = 0, depth = 4,
    pagoda = { size = 64, center = 0, door = { 19, 28, 13 }, profile = {
      { 8, 26, 26 }, { 8, 26, 32 }, { 16, 31, 31 } } } },
  { name = "sprout tower top", map = "VIOLET_OUTSKIRTS", box = { 44, 33, 8, 7 }, roofRows = 4, depth = 7,
    pagoda = { size = 64, center = 56, lift = 32, base = true, profile = {
      { 8, 1, 8, 8 }, { 8, 8, 24, 24 }, { 8, 22, 22, 24 }, { 8, 22, 32 }, { 8, 26, 26 },
      { 8, 26, 26 }, { 8, 26, 32 } } } },
  -- Playtest (2026-12-02): the PokeCom Center office's back wall draws its
  -- windows three rows tall ($46 $47 / $56 $57 / $66 $67), and each row stood
  -- as its own 16 px wall box: the back rows wore the window lying on their
  -- top and the front row stood it up, so the windows looked folded.  One
  -- wall, its whole drawing on its front, a plain lid of the frame's cream.
  { name = "pokecom office windows", map = "GOLDENROD_POKECOM_CENTER_OFFICE", box = { 0, 0, 24, 3 }, roofRows = 0, depth = 3,
    lid = { 0, 0 } },
  -- gpicart (2026-12-03): Cinnabar's burnt Pokemon Mansion, "make a half-broken
  -- house".  Its two gray stone blocks stood as clean cubes and its door
  -- lay flat on the ground.  What is left of the house (VoxelHouses.ruin):
  -- the stone blocks are its walls, broken off, round fallen stone; the
  -- burnt floor lies inside; the front wall stands beside the door with the
  -- door in it.  The west part (the left block, the floor, the front) and
  -- the east block, each its own box: the corner between them is the
  -- terrace's rim.
  { name = "burnt mansion", map = "CINNABAR_ISLAND", box = { 8, 8, 8, 8 }, roofRows = 0, depth = 8,
    ruin = { stone = { 8, 8 },
      walls = { { 0, 0, 5, 63, 40 }, { 0, 0, 31, 5, 40 }, { 0, 58, 31, 63, 30 } },
      rubble = { { 6, 6, 31, 57, 10 }, { 32, 32, 39, 47, 4 }, { 48, 32, 63, 39, 4 } },
      facade = { 32, 63, 48, 63, door = { 48, 63 }, h = 28 } } },
  { name = "burnt mansion east", map = "CINNABAR_ISLAND", box = { 16, 8, 4, 4 }, roofRows = 0, depth = 4,
    ruin = { stone = { 8, 8 },
      walls = { { 26, 0, 31, 31, 40 }, { 0, 0, 31, 5, 40 }, { 0, 26, 25, 31, 14 } },
      rubble = { { 0, 6, 25, 25, 10 } } } },
  -- gpicart (2026-12-07): the Battle Tower "is flat".  Its drawing is the
  -- tower seen from the front, but it lay on the ground as a low glass roof.
  -- Four blocks: the two wings and the glass shaft between them stand 128
  -- pixels tall (the shaft's drawing has no roof rows: a plain lid of its
  -- glass), and the entrance (the red canopy over the glass doors) is a
  -- block of its own in front of the shaft, its doors set into it ("the
  -- doors are still flat").
  { name = "battle tower west", map = "BATTLE_TOWER_OUTSIDE", box = { 8, 0, 6, 18 }, roofRows = 2, depth = 4 },
  { name = "battle tower east", map = "BATTLE_TOWER_OUTSIDE", box = { 22, 0, 6, 18 }, roofRows = 2, depth = 4 },
  { name = "battle tower shaft", map = "BATTLE_TOWER_OUTSIDE", box = { 14, 0, 8, 16 }, roofRows = 0, depth = 4, lid = { 24, 4 } },
  { name = "battle tower entrance", map = "BATTLE_TOWER_OUTSIDE", box = { 14, 16, 8, 4 }, roofRows = 1, depth = 4 },
}
