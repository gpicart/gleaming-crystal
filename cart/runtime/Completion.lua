-- The completion page's numbers (docs/dev/phase28-plan.md).
-- Not Polished's: the cart's own count of how much of the game is done,
-- read from the save when the trainer card's COMPLETION page opens
-- (ui/TrainerCardScreen.lua's Stats card).  It writes nothing and gives nothing;
-- the prizes for each row and the total are CompletionPrizes.lua's.
--
-- One row per part, each a count of done over all:
--   POKéDEX   species caught, of the species RECORDS' POKéDEX mark counts
--   BADGES    Johto's and Kanto's sixteen, and with EXTRAS the four Orange
--   TRAINERS  the trainers of every landmark (MapMarks' lists), beaten
--   ITEMS     the visible item balls of every landmark, taken
--   DECOR     the decorations that can be owned (Decorations' registry)
--   RECORDS   the marks of RECORDS and RECORDS 2
--   FACILITY  the Tower's and the Factory's streaks of 21, and with EXTRAS
--             the Hall's and the Arcade's gold medals
--   STORY     the Hall of Fame and Red, and with EXTRAS the Orange
--             Islands' four badges and Cap and Laser's finale
-- With EXTRAS Off the extras' parts are left out of the rows (the marks of
-- RECORDS that only the extras give, too).  The total is the plain mean of
-- the rows' percentages, so no single long list drowns the rest.
local Completion = {}

-- A row's width in glyphs (columns 2 to 17 of the card; the ★ at 18).
Completion.WIDTH = 16

-- RECORDS marks that only the extras give.
Completion.EXTRAS_MARKS = { orange = true, hall = true, arcade = true, trial = true, rivals = true, summit = true,
  drake = true }

local function pct(done, all)
  if not all or all <= 0 then return 100 end
  return math.min(100, math.floor(100 * done / all))
end

local function count(list, f)
  local n = 0
  for _, x in ipairs(list or {}) do if f(x) then n = n + 1 end end
  return n
end

-- The rows: { { key, label, done, all }... } in the page's order.  `env`:
--   extras          EXTRAS on
--   caught, species the Pokedex's caught count and the species to catch
--   badges          Johto's and Kanto's badges (0-16)
--   orangeBadges    the Orange badges (0-4)
--   trainers, items { done, all } summed over the landmarks
--   decor           { done, all }
--   marks, marks2   Records.compute and Records.compute2's results
--   list, list2     Records.LIST and Records.LIST2
--   hof, red        the Hall of Fame entered, Red beaten
--   finale          Cap and Laser's finale won
function Completion.rows(env)
  local rows = {}
  local function add(key, label, done, all)
    rows[#rows + 1] = { key = key, label = label, done = done, all = all }
  end
  add("dex", "Pokédex", env.caught or 0, env.species or 0)
  add("badges", "Badges", math.min(16, env.badges or 0) + (env.extras and math.min(4, env.orangeBadges or 0) or 0),
    env.extras and 20 or 16)
  add("trainers", "Trainers", env.trainers and env.trainers[1] or 0, env.trainers and env.trainers[2] or 0)
  add("items", "Items", env.items and env.items[1] or 0, env.items and env.items[2] or 0)
  add("decor", "Decor", env.decor and env.decor[1] or 0, env.decor and env.decor[2] or 0)
  local marks, all = 0, 0
  local function tally(list, m)
    for _, entry in ipairs(list or {}) do
      if env.extras or not Completion.EXTRAS_MARKS[entry[1]] then
        all = all + 1
        if m and m[entry[1]] then marks = marks + 1 end
      end
    end
  end
  tally(env.list, env.marks)
  tally(env.list2, env.marks2)
  add("records", "Records", marks, all)
  local m = env.marks or {}
  local facilities = { m.tower, m.factory }
  if env.extras then facilities[#facilities + 1] = m.hall; facilities[#facilities + 1] = m.arcade end
  local fdone = 0
  for i = 1, (env.extras and 4 or 2) do if facilities[i] then fdone = fdone + 1 end end
  add("facility", "Facility", fdone, env.extras and 4 or 2)
  local story = { env.hof, env.red }
  if env.extras then story[3] = (env.orangeBadges or 0) >= 4; story[4] = env.finale end
  local sdone = 0
  for i = 1, (env.extras and 4 or 2) do if story[i] then sdone = sdone + 1 end end
  add("story", "Story", sdone, env.extras and 4 or 2)
  for _, row in ipairs(rows) do row.pct = pct(row.done, row.all) end
  return rows
end

-- The total: the mean of the rows' percentages, rounded down.
function Completion.total(rows)
  if #rows == 0 then return 0 end
  local sum = 0
  for _, row in ipairs(rows) do sum = sum + row.pct end
  return math.floor(sum / #rows)
end

-- A row's line, 16 glyphs: the label, the count right-aligned to its end;
-- the page draws a ★ after a full row.
function Completion.line(row)
  local value = ("%d/%d"):format(row.done, row.all)
  local label = row.label
  local glyphs = 0
  for _ in label:gmatch("[%z\1-\127\194-\244][\128-\191]*") do glyphs = glyphs + 1 end
  return label .. (" "):rep(math.max(1, Completion.WIDTH - glyphs - #value)) .. value
end

function Completion.full(row)
  return row.all > 0 and row.done >= row.all
end

-- Sums MapMarks' landmark lists: { trainers = { done, all }, items = {...} }.
function Completion.marks(totals, flag)
  local t, ti, i, ii = 0, 0, 0, 0
  for _, entry in pairs(totals or {}) do
    ti = ti + #entry.trainers
    t = t + count(entry.trainers, flag)
    ii = ii + #entry.items
    i = i + count(entry.items, flag)
  end
  return { t, ti }, { i, ii }
end

-- The env for a running game.
function Completion.env(game, root)
  local save = game and game.save or {}
  local events = game and game.world and game.world.events
  local function flag(n)
    if not events then return false end
    local ok, v = pcall(events.get, events, n)
    return ok and v and true or false
  end
  local Records = require(root .. "Records")
  local renv = Records.env(game)
  local okO, Options = pcall(require, root .. "Options")
  local env = {
    extras = not okO or Options.extrasOn(save),
    caught = renv.caught, species = renv.species,
    orangeBadges = renv.orangeBadges or 0,
    hof = renv.hofEntered, red = save.gleamingRedBeaten and true or false,
    finale = type(save.gleamingFinale) == "table" and save.gleamingFinale.won and true or false,
    list = Records.LIST, list2 = Records.LIST2,
  }
  local okM, m = pcall(Records.compute, save, renv)
  env.marks = okM and m or {}
  local okM2, m2 = pcall(Records.compute2, save)
  env.marks2 = okM2 and m2 or {}
  local badges = 0
  local player = save.player or {}
  for _, set in ipairs({ player.badges, player.kantoBadges }) do
    for _, v in pairs(type(set) == "table" and set or {}) do if v then badges = badges + 1 end end
  end
  env.badges = badges
  local MapMarks = require(root .. "MapMarks")
  env.trainers, env.items = Completion.marks(MapMarks.state.totals, flag)
  local okG, Gift = pcall(require, root .. "MysteryGift")
  local seen, all, owned = {}, 0, 0
  if okG and Gift.decoByFlag then
    local okD, byFlag = pcall(Gift.decoByFlag)
    for f in pairs(okD and byFlag or {}) do
      if not seen[f] then seen[f] = true; all = all + 1; if flag(f) then owned = owned + 1 end end
    end
    for f in pairs(Gift.NOT_GIFTED or {}) do
      if not seen[f] then seen[f] = true; all = all + 1; if flag(f) then owned = owned + 1 end end
    end
  end
  env.decor = { owned, all }
  return env
end

return Completion
