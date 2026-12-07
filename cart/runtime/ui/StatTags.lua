-- The stat tags in the battle HUD.
--
-- Not Polished's: Polished 3.2.3 shows no stat stages.  For every stage that
-- is not 0 on a side (Attack, Defence, Sp. Atk, Sp. Def, Speed, accuracy,
-- evasion), a two-tile tag with the stat's two letters, an arrow and the
-- stage count: the arrow and the count in the HP bar's green for a raised
-- stat, in its red for a lowered one.  At most four tags a side, the largest
-- stages first.
--
-- Where they go (checked against Polished's battle screen, the cart's own
-- HUD in ui/Hud.lua and the engine's picture placement):
--   * the enemy's on row 3, from column 1: the row under its HUD (rows 0-2),
--     left of its picture (columns 12-18, rows 0-6).  The trainer battle's
--     party border uses the row only before the first send-out, when every
--     stage is 0.
--   * the player's on rows 6 and 5, columns 8-11: right above its name (row
--     7), between its back picture (columns 2-7, rows 6-11) and the enemy's
--     picture.  Row 7 itself, which the plan named, holds the name.
--
-- The tags are drawn with a small 3x5 pixel font of the cart's own (the
-- ROM's font is 8x8 and a tag is two tiles), in the HUD's black and its
-- green and red, over a white plate.
--
-- Option STAT TAGS (save.gleamingOptions.statTags), on by default.  Off draws
-- nothing.  Mechanism: Hud.lua's drawEnemyHud/drawPlayerHud patches call
-- StatTags.draw after the HUD.
local StatTags = {}

-- The order the tags are listed in when two stages are the same size.
StatTags.ORDER = { "attack", "defense", "specialAttack", "specialDefense", "speed", "accuracy", "evasion" }
StatTags.LETTERS = {
  attack = "AT", defense = "DF", specialAttack = "SA", specialDefense = "SD",
  speed = "SP", accuracy = "AC", evasion = "EV",
}
StatTags.MAX = 4

-- Tile cells, in order, for each side.
StatTags.CELLS = {
  enemy = { { 1, 3 }, { 3, 3 }, { 5, 3 }, { 7, 3 } },
  player = { { 8, 6 }, { 10, 6 }, { 8, 5 }, { 10, 5 } },
}

-- 3x5 glyphs, one string per row, "#" lit.
StatTags.GLYPHS = {
  A = { ".#.", "#.#", "###", "#.#", "#.#" },
  C = { ".##", "#..", "#..", "#..", ".##" },
  D = { "##.", "#.#", "#.#", "#.#", "##." },
  E = { "###", "#..", "##.", "#..", "###" },
  F = { "###", "#..", "##.", "#..", "#.." },
  P = { "##.", "#.#", "##.", "#..", "#.." },
  S = { ".##", "#..", ".#.", "..#", "##." },
  T = { "###", ".#.", ".#.", ".#.", ".#." },
  V = { "#.#", "#.#", "#.#", "#.#", ".#." },
  ["1"] = { ".#.", "##.", ".#.", ".#.", "###" },
  ["2"] = { "##.", "..#", ".#.", "#..", "###" },
  ["3"] = { "##.", "..#", ".#.", "..#", "##." },
  ["4"] = { "#.#", "#.#", "###", "..#", "..#" },
  ["5"] = { "###", "#..", "##.", "..#", "##." },
  ["6"] = { ".##", "#..", "###", "#.#", "###" },
  up = { ".#.", "###", ".#.", ".#.", ".#." },
  down = { ".#.", ".#.", ".#.", "###", ".#." },
}

-- The tags for one side's stages: { stat, stage, letters } with the
-- largest |stage| first, ties in ORDER, at most MAX.
function StatTags.select(stages)
  local out = {}
  if type(stages) ~= "table" then return out end
  for i, stat in ipairs(StatTags.ORDER) do
    local stage = tonumber(stages[stat]) or 0
    if stage ~= 0 then
      out[#out + 1] = { stat = stat, stage = stage, letters = StatTags.LETTERS[stat], order = i }
    end
  end
  table.sort(out, function(a, b)
    local sa, sb = math.abs(a.stage), math.abs(b.stage)
    if sa ~= sb then return sa > sb end
    return a.order < b.order
  end)
  while #out > StatTags.MAX do table.remove(out) end
  for _, tag in ipairs(out) do tag.order = nil end
  return out
end

-- The pixels of one tag at tile (tx, ty): a list of { x, y, ink } where
-- ink is "plate", "text" or "up"/"down".  Pure, so the layout is tested
-- without LOVE.  The plate is 15x7 (a pixel of air on the right and below
-- keeps two tags apart); the letters at x 0 and 4, the arrow at 8, the
-- count at 12 (the count tops out at 6).
function StatTags.pixels(tag, tx, ty)
  local out = {}
  local ox, oy = tx * 8, ty * 8
  out[#out + 1] = { rect = true, x = ox, y = oy, w = 15, h = 7, ink = "plate" }
  local function glyph(name, gx, ink)
    local rows = StatTags.GLYPHS[name]
    if not rows then return end
    for r, line in ipairs(rows) do
      for c = 1, #line do
        if line:sub(c, c) == "#" then
          out[#out + 1] = { x = ox + gx + c - 1, y = oy + 1 + r - 1, ink = ink }
        end
      end
    end
  end
  local letters = tag.letters or "??"
  glyph(letters:sub(1, 1), 0, "text")
  glyph(letters:sub(2, 2), 4, "text")
  local dir = tag.stage > 0 and "up" or "down"
  glyph(dir, 8, dir)
  glyph(tostring(math.min(6, math.abs(tag.stage))), 12, dir)
  return out
end

-- Every tag of a side, placed: { tag, x, y } in tile cells.  `cells`
-- replaces the side's own (the battle cards put them by their cards,
-- ui/BattleCards.lua; fractions of a tile are pixels).
function StatTags.layout(side, stages, cells)
  cells = cells or StatTags.CELLS[side] or {}
  local out = {}
  for i, tag in ipairs(StatTags.select(stages)) do
    local cell = cells[i]
    if not cell then break end
    out[#out + 1] = { tag = tag, x = cell[1], y = cell[2] }
  end
  return out
end

StatTags.state = { options = nil }

function StatTags.enabled(save)
  local Options = StatTags.state.options
  if not Options then return true end
  return Options.get(save, "statTags") ~= false
end

local function rgb(c, fallback)
  c = c or fallback
  return c[1] / 255, c[2] / 255, c[3] / 255
end

-- Draws a side's tags.  `ui` is the cache's battle_ui (for the HP bar's
-- green and red); `cells` as in StatTags.layout.
function StatTags.draw(state, side, ui, cells)
  local battle = state and state.battle
  local stages = battle and battle.stages and battle.stages[side]
  if not stages then return end
  local save = state.game and state.game.save
  if not StatTags.enabled(save) then return end
  local placed = StatTags.layout(side, stages, cells)
  if #placed == 0 then return end
  local G = love.graphics
  -- The bar's own colour is the palette's second (the first is the badge's).
  local green = ui and ui.hpBar and ui.hpBar.green and ui.hpBar.green[2]
  local red = ui and ui.hpBar and ui.hpBar.red and ui.hpBar.red[2]
  local inks = {
    plate = { rgb(nil, { 255, 255, 255 }) },
    text = { rgb(nil, { 0, 0, 0 }) },
    up = { rgb(green, { 0, 184, 0 }) },
    down = { rgb(red, { 248, 0, 0 }) },
  }
  local r0, g0, b0, a0 = G.getColor()
  for _, p in ipairs(placed) do
    for _, px in ipairs(StatTags.pixels(p.tag, p.x, p.y)) do
      local ink = inks[px.ink]
      G.setColor(ink[1], ink[2], ink[3], 1)
      if px.rect then
        G.rectangle("fill", px.x, px.y, px.w, px.h)
      else
        G.rectangle("fill", px.x, px.y, 1, 1)
      end
    end
  end
  G.setColor(r0, g0, b0, a0)
end

return StatTags
