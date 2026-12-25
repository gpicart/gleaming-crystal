-- The Pokemon Centers' second floor (POKECENTER_2F, the Cable Club) is
-- closed: gpicart, 2026-11-18.  It only holds the three link receptionists
-- (trade, battle, Time Capsule), which the cart never wired to the engine's
-- link, and nothing of the game needs it.
--
-- Applied when the data is routed, on every map with a warp to the second
-- floor (the 1F of each Center, Indigo Plateau's and Goldenrod's PokeCom
-- Center):
--
--   blocks  the stairs' block becomes the same block without the stairs
--           (NoCableClub.STAIRS, per tileset, from Polished's metatiles):
--           POKECENTER $29 (stairs on floor) -> $01 (floor), $39 (the
--           shadow row over the stairs, Indigo Plateau) -> $04 (the shadow
--           row over floor); POKECOM_CENTER $06 -> $01.
--   warps   the warp to the second floor is dropped; a warp of any map that
--           lands on one after it is renumbered (Indigo Plateau's warp 4 is
--           Will's room's way back).
--
--   texts   the NPC lines that send the player upstairs say something
--           else (NoCableClub.TEXTS).
--
-- POKECENTER_2F and its link rooms stay in the data, unreachable.
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local NoCableClub = {}

NoCableClub.FLOOR = "POKECENTER_2F"

-- tileset -> { [stairs block] = the block without them }
NoCableClub.STAIRS = {
  TILESET_POKECENTER = { [0x29] = 0x01, [0x39] = 0x04 },
  TILESET_POKECOM_CENTER = { [0x06] = 0x01 },
}

-- Writes the stairs' block at warp `w` of `def` over (a copy of the
-- blocks).  Returns true when the block was a known stairs block.
local function flatten(def, w)
  local swap = NoCableClub.STAIRS[(def.baseTileset or tostring(def.tileset)):match("^[^@]+")]
  if not (swap and def.blocks and def.width) then return false end
  local i = math.floor(w.y / 2) * def.width + math.floor(w.x / 2) + 1
  local to = swap[def.blocks[i]]
  if not to then return false end
  local blocks = {}
  for k, b in ipairs(def.blocks) do blocks[k] = b end
  blocks[i] = to
  def.blocks = blocks
  return true
end

-- Every map's stairs and warp up.  Returns how many maps lost them and how
-- many stairs blocks were rewritten.
function NoCableClub.install(maps)
  if type(maps) ~= "table" then return 0, 0 end
  local ids = {}
  for id, def in pairs(maps) do
    if id ~= NoCableClub.FLOOR and type(def) == "table" and def.warps then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local closed, flattened = 0, 0
  for _, id in ipairs(ids) do
    local def = maps[id]
    for i = #def.warps, 1, -1 do
      local w = def.warps[i]
      if w.destMap == NoCableClub.FLOOR then
        if flatten(def, w) then flattened = flattened + 1 end
        table.remove(def.warps, i)
        closed = closed + 1
        -- Warps elsewhere that land on a later warp of this map.
        for _, other in pairs(maps) do
          for _, o in ipairs(type(other) == "table" and other.warps or {}) do
            if o.destMap == id and type(o.destWarp) == "number" and o.destWarp > i then
              o.destWarp = o.destWarp - 1
            end
          end
        end
      end
    end
  end
  return closed, flattened
end

-- The NPC lines that name the rooms upstairs, in the cart's words.  Each
-- row is the ROM's text by label (RomPlaces.lua), the
-- words the ROM's line opens with, and the line the cart prints instead.
-- A line is only replaced while the ROM's still opens with `was`, so a ROM
-- that moved its text keeps its own words.  Bill's Time Capsule lines in
-- Ecruteak's Center ("totally fried") still hold and stay.
--
-- \n the second line, \11 a scroll (the ROM's `cont`), \12 a new box (`para`).
NoCableClub.TEXTS = {
  -- Cherrygrove's Center, the teacher before the Mystery Egg reaches Elm
  -- (CherrygrovePokeCenter1FTeacherScript's own text): the ROM's line says
  -- the Communication Center upstairs is new and not finished.
  {
    key = PLACE["CherrygrovePokeCenter1FTeacherScript#1"],
    was = "The Communication\nCenter upstairs",
    text = "The Communication\nCenter was built\11in Goldenrod, not\11here."
      .. "\12It's called the\nPokéCom Center.{DONE}",
  },
  -- The same teacher afterwards (CherrygrovePokeCenter1FTeacherScript.Text2):
  -- the ROM's line says she already traded there.
  {
    key = PLACE["CherrygrovePokeCenter1FTeacherScript.Text2"],
    was = "The Communication\nCenter upstairs",
    text = "The Communication\nCenter was built\11in Goldenrod, not\11here."
      .. "\12I traded Pokémon\nthere already!{DONE}",
  },
  -- Goldenrod's PokeCom Center, the boy with a Game Boy
  -- (GoldenrodPokecenter1FGameboyKidText): the ROM's line sends him to the
  -- Colosseum upstairs for link battles, with records on the wall.
  {
    key = PLACE["GoldenrodPokecenter1FGameboyKidText"],
    was = "The Colosseum\nupstairs",
    text = "I came here for\nlink battles, but\11there's no\11Colosseum!"
      .. "\12Now I train for\nthe Battle Tower.\11I can't afford to\11lose there!{DONE}",
  },
}

-- Puts the rows over the ROM's lines.  Answers how many lines changed.
function NoCableClub.patchTexts(text)
  local n = 0
  if type(text) ~= "table" then return 0 end
  for _, row in ipairs(NoCableClub.TEXTS) do
    local line = text[row.key]
    if type(line) == "string" and line:sub(1, #row.was) == row.was then
      text[row.key] = row.text
      n = n + 1
    end
  end
  return n
end

function NoCableClub.apply(mod, Log)
  local d = mod.game and mod.game.data
  local closed, flattened, lines = 0, 0, 0
  if d then
    closed, flattened = NoCableClub.install(d.gen2Maps)
    lines = NoCableClub.patchTexts(d.gen2Text)
  end
  if Log then
    Log.say("no cable club: %d stairs up closed, %d drawn as floor, %d of %d lines",
      closed, flattened, lines, #NoCableClub.TEXTS)
  end
  return closed
end

return NoCableClub
