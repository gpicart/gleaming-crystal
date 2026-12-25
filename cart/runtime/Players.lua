-- Polished's four players (constants/ram_constants.asm, PLAYER_*): Chris,
-- Kris, Crys and, since 3.3.0, Krys.
--
-- The save keeps the player as `player.gender`: "male" and "female" (the
-- engine's own two), "enby" and "beta".  Everything that depends on who the
-- player is reads the row here, by that key: the photo menu, the new game,
-- the sprites, the pics, the naming screen, the Pokegear, the scripts.
local Players = {}

-- wPlayerGender's order: `number` is the index here less one.
Players.ORDER = { "male", "female", "enby", "beta" }

--   name     data/player/default_names.asm
--   class    the trainer class whose front pic and colours are the player's
--            (data/player/graphics.asm: CalPic, CarriePic, JackyPic, EunaPic)
--   file     the name of the player's sheets under gfx/player and
--            gfx/overworld (<file>_back, <file>_fish, <file>_surf_fish)
--   obj      the row of the menus' OBJ palettes (PokegearOBPals' red, blue,
--            green and purple walk)
--   palette  the world's object palette, PAL_NPC_* as the engine's object
--            rows carry it (8 is red)
--   sprites  data/player/state_sprites.asm; PLAYER_SKATE walks as normal
local ROWS = {
  male = { name = "Chris", class = "CAL", file = "chris", obj = 1, palette = 8 },
  female = { name = "Kris", class = "CARRIE", file = "kris", obj = 2, palette = 9 },
  enby = { name = "Crys", class = "JACKY", file = "crys", obj = 3, palette = 10 },
  beta = { name = "Krys", class = "EUNA", file = "beta", obj = 4, palette = 11 },
}
for index, key in ipairs(Players.ORDER) do
  local row = ROWS[key]
  local sheet = "SPRITE_" .. row.file:upper()
  row.key, row.number = key, index - 1
  row.sprites = { normal = sheet, run = sheet .. "_RUN", bike = sheet .. "_BIKE", surf = sheet .. "_SURF" }
end
Players.ROWS = ROWS

-- A save's player key; anything unknown is Chris, as a zero byte is.
function Players.key(save)
  local player = type(save) == "table" and save.player
  local key = type(player) == "table" and player.gender
  return ROWS[key] and key or "male"
end

function Players.of(save) return ROWS[Players.key(save)] end

-- The row of a key (or of an unknown one: Chris's).
function Players.row(key) return ROWS[key] or ROWS.male end

-- { key = row[field] } for every player.
function Players.map(field)
  local out = {}
  for key, row in pairs(ROWS) do out[key] = row[field] end
  return out
end

-- UpdatePlayerSprite's sheet for a player and a state, or nil for a state
-- the table does not name (the engine's own answers it).
function Players.sprite(key, state) return Players.row(key).sprites[state] end

-- .GetPlayerPronouns (maps/DayCare.asm): the byte's low bit, so Krys is a
-- girl like Kris, and Crys a boy like Chris.
function Players.isGirl(key) return Players.row(key).number % 2 == 1 end

return Players
