-- gpicart's extra rivals: one engine, one data table per rival
-- (cart/runtime/rivals/<Name>.lua).  Not in Polished Crystal 3.2.3: this is
-- gpicart's addition (his earlier port's plan for Cap and
-- rival-laser-plan.md; docs/dev/phase15-plan.md), and a player meets
-- none of it unless they walk into one of the new people.
--
-- A rival's record:
--   key, class, index      the save's key, the class id, the class index
--                          (from Rivals.FIRST_INDEX, past Polished's 147)
--   className, trainerName "Rival", "Cap"
--   pic, palette           the class whose picture it borrows; its battle
--                          palette ({ light, dark }, 8-bit RGB)
--   base                   the class whose AI layers, item use, DVs, EVs and
--                          money it takes (RIVAL1)
--   sprite, spritePalette  the map sprite and its PAL_OW_ row
--   music                  { encounter, departure, battle } song labels
--   walkUp                 true: he waits off screen; the encounter music
--                          starts first and the "!" is over the player
--                          (Silver's way in Cherrygrove), then he walks up
--   battles[n].hidden      true: he waits out of sight at `at` (a road's
--                          edge, the next route beyond it) and shows up
--                          there when the scene starts, then walks in
--   battles[n].also        a second place where he waits for the same
--                          battle, as long as it waits at the first (map,
--                          at, facing, triggers, leave, hidden): Laser's
--                          Blackthorn battle on Route 26 too, past the
--                          heal house, for a player who flew off with the
--                          badge (gpicart, 2026-11-30)
--   battles[n]             map, at {x, y}, facing, triggers {{x, y}...},
--                          leave {x, y}, when, lapse, canLose, items, party,
--                          evs (the rows' EV total when they name none)
--   lines[n]               before, win, loss, after, afterLoss (the
--                          goodbye when the player lost a can-lose battle)
--   late                   his opening line when he catches up with a
--                          battle the player missed
--
-- The battle that is active (the one whose object stands on its map):
-- its flag is clear, its `when` holds, its `lapse` does not, no later
-- battle has been fought, and no earlier one is still to be fought (open
-- at its place or owed): Cap's Lighthouse waits for Route 36.
--
-- No story battle is skipped (gpicart, 2026-11-17; rival-phone-plan.md):
--   * the trigger cells close the way on foot (the chokepoint test in
--     tests/polished_cart_rivals_test.lua walks each map's collision);
--   * a battle whose `lapse` came before it was fought is owed
--     (Rivals.owed: the latest such, with no later one fought).  On the
--     next town or route, a few steps in, he comes in from a cell off
--     screen with his music, says his `late` line in place of the
--     battle's opening, and the missed battle is fought there, its team
--     raised as the house visitors' are (the highest equal to the
--     player's highest, never lowered; gpicart chose it, 2026-11-17).  Then
--     he walks back the way he came and vanishes;
--   * a trigger cell he cannot walk to from his own cell (Blackthorn's
--     way out of the Dragon's Den) brings him in the same way, from a
--     cell he can walk from.
--
-- The scene, when the player steps on a trigger cell (or talks to him
-- first, the same without the "!"): the "!", the encounter music, the walk
-- to the free cell next to the player, both face, his line, the battle
-- with his battle music, the flag, the departure music, his line after,
-- the walk off and the vanish, the map's music back.  The first battle of
-- a rival can be lost (BATTLETYPE_CANLOSE, as Silver's in Cherrygrove):
-- win or lose the story goes on and the party is healed.  The others are
-- a normal trainer's: losing whites out and he stays.
--
-- The scenes: two rivals together, no battle.  Their records
-- are rivals/Scenes.lua's `places` (map, each actor's cell, facing and
-- leaving cells, triggers, `when`, `lapse`, the line they notice the
-- player at) and their lines its lists.  A scene stands while it has not
-- been seen, its `when` holds and its `lapse` does not; stepping on a
-- trigger or talking to either actor plays it: the lines in order, the
-- speaker shown by the turns (he faces the other, who looks away; from
-- the `notice` line, where a "!" goes over him, he faces the player and
-- the other faces him), each one walking off after his own last line and
-- vanishing.  Then it is
-- seen for good (save.gleamingRivals.scenes[key]).
--
-- Mechanisms: the class and its parties go into the cache's trainer table
-- before Trainers.apply (so the `trainers` registry, the AI, the dressing
-- and the scaling see a Polished class), the objects, scripts and lines
-- into the routed map, script and text tables, the scene through
-- ScriptLink's own ops (`cart_rival`), and two patches on World (the
-- objects' visibility, the trigger cells), listed in cart-seams.md.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or ""):gsub("Rivals$", "")

local Rivals = {}

Rivals.FIRST_INDEX = 0xE8
Rivals.OP = "cart_rival"
Rivals.SCRIPT_PREFIX = "cart:rival:"
Rivals.NAMES = { "Cap", "Laser" }
-- Polished's VAR_BATTLETYPE and BATTLETYPE_CANLOSE (Cherrygrove's loadvar).
Rivals.VAR_BATTLETYPE, Rivals.BATTLETYPE_CANLOSE = 3, 1
-- Crystal's movement bytes: step <dir>, step_end.
Rivals.STEP, Rivals.STEP_END = 0x0c, 0x47
Rivals.DIRS = { down = 0, up = 1, left = 2, right = 3 }
Rivals.DELTA = { down = { 0, 1 }, up = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }
Rivals.OPPOSITE = { down = "up", up = "down", left = "right", right = "left" }
Rivals.MAX_LINE = 18
-- The PAL_OW_ rows a rival's map sprite may take (Polished's numbers, as the
-- maps' objects carry them).
Rivals.PAL_OW = { PAL_OW_RED = 0, PAL_OW_BLUE = 1, PAL_OW_GREEN = 2, PAL_OW_BROWN = 3, PAL_OW_PURPLE = 4 }

Rivals.state = {}

function Rivals.load()
  local out = {}
  for _, name in ipairs(Rivals.NAMES) do
    out[#out + 1] = require(ROOT .. "rivals." .. name)
  end
  return out
end

function Rivals.list()
  Rivals.state.list = Rivals.state.list or Rivals.load()
  return Rivals.state.list
end

function Rivals.byKey(key)
  for _, rival in ipairs(Rivals.list()) do if rival.key == key then return rival end end
end

-- A rival's battle song for one of his parties, or nil for the class's own
-- (`battleTheme`): his summit song from battle `music.summitFrom` on (the
-- last story battle before the League; gpicart, 2026-11-30).  `classId`
-- is his class ("CAP"), `memberId` the party's id ("CAP_5"); the Cup's
-- and the other cart fights' ids carry no number and keep the class's.
function Rivals.battleSong(classId, memberId)
  if type(classId) ~= "string" or type(memberId) ~= "string" then return nil end
  local n = memberId:sub(1, #classId + 1) == classId .. "_" and tonumber(memberId:sub(#classId + 2))
  if not n then return nil end
  for _, rival in ipairs(Rivals.list()) do
    local m = rival.class == classId and rival.music
    if m and m.summit and m.summitFrom and n >= m.summitFrom then return m.summit end
  end
end

-- The text box's name tab (ui/SpeakerTab.lua): who says a line, by the
-- rival's key ("cap", or "cap:first" at the summit).
local function speakerTab() return require(ROOT .. "ui.SpeakerTab") end
function Rivals.speaker(who)
  local rival = Rivals.byKey((tostring(who or "")):match("^[^:]+"))
  return rival and (rival.trainerName or rival.key) or nil
end

-- ------------------------------------------------------------ the rule

-- `env.event(n)`: the ROM's event flag; `env.badge(name)`: the badge on
-- the trainer card (save.player.badges, "RISING"); `env.won(rival, n)`: the
-- battle's own flag; `env.cart(name)`: one of Rivals.CART's tests of the
-- save (phase 28: "finaleWon").  A condition is { always = true },
-- { event = n }, { notEvent = n }, { badge = name }, { cart = name },
-- { won = key } (that rival's last battle won; `n = i` for his i-th) or
-- { all = { cond... } }; a missing `lapse` never lapses.
Rivals.CART = {}
function Rivals.holds(cond, env)
  if cond == nil then return false end
  if cond.always then return true end
  if cond.all then
    for _, c in ipairs(cond.all) do if not Rivals.holds(c, env) then return false end end
    return true
  end
  if cond.event then return env.event(cond.event) and true or false end
  if cond.notEvent then return not env.event(cond.notEvent) end
  if cond.badge then return env.badge and env.badge(cond.badge) and true or false end
  if cond.cart then return env.cart and env.cart(cond.cart) and true or false end
  if cond.won then
    local rival = Rivals.byKey(cond.won)
    return rival and env.won and env.won(rival, cond.n or #rival.battles) and true or false
  end
  return false
end

-- A battle still to be fought: its flag clear, its `when` holding and no
-- later battle fought.  At its place while its `lapse` does not hold,
-- owed after.
function Rivals.pending(rival, n, env)
  local b = rival.battles[n]
  if not b or env.won(rival, n) then return false end
  for m = n + 1, #rival.battles do
    if env.won(rival, m) then return false end
  end
  return Rivals.holds(b.when, env)
end

function Rivals.active(rival, n, env)
  if not Rivals.pending(rival, n, env) then return false end
  local b = rival.battles[n]
  if b.lapse and Rivals.holds(b.lapse, env) then return false end
  for m = 1, n - 1 do
    if Rivals.pending(rival, m, env) then return false end
  end
  return true
end

-- The battle he owes the player: the latest one still to be fought whose
-- `lapse` holds, or nil.  The two without a `lapse` are never owed.
function Rivals.owed(rival, env)
  for n = #rival.battles, 1, -1 do
    local b = rival.battles[n]
    if b.lapse and Rivals.pending(rival, n, env) and Rivals.holds(b.lapse, env) then return n end
  end
end

-- The first rival who owes a battle, and which.
function Rivals.anyOwed(env)
  for _, rival in ipairs(Rivals.list()) do
    local n = Rivals.owed(rival, env)
    if n then return rival, n end
  end
end

-- A battle's places: the battle itself, then its `also`.  Each is
-- { place, id }: the object's id in Rivals.state.objects ("laser:4", the
-- second "laser:4:also").
function Rivals.places(rival, n)
  local b = rival.battles[n]
  if not b then return {} end
  local out = { { b, rival.key .. ":" .. n } }
  if b.also then out[2] = { b.also, rival.key .. ":" .. n .. ":also" } end
  return out
end

-- The battle's place on a map and its object id, or nil.
function Rivals.placeOn(rival, n, mapId)
  for _, p in ipairs(Rivals.places(rival, n)) do
    if p[1].map == mapId then return p[1], p[2] end
  end
end

-- The active battle on a map, or nil.
function Rivals.activeOn(mapId, env)
  for _, rival in ipairs(Rivals.list()) do
    for n in ipairs(rival.battles) do
      if Rivals.placeOn(rival, n, mapId) and Rivals.active(rival, n, env) then return rival, n end
    end
  end
end

-- The rival and battle whose trigger cell is (x, y) on the map, if active.
function Rivals.triggerAt(mapId, x, y, env)
  for _, rival in ipairs(Rivals.list()) do
    for n in ipairs(rival.battles) do
      local b = Rivals.placeOn(rival, n, mapId)
      for _, cell in ipairs(b and b.triggers or {}) do
        if cell[1] == x and cell[2] == y and Rivals.active(rival, n, env) then return rival, n end
      end
    end
  end
end

-- The save's flags: save.gleamingRivals[key][n] = true once fought.
function Rivals.flags(save)
  if type(save) ~= "table" then return {} end
  save.gleamingRivals = save.gleamingRivals or {}
  return save.gleamingRivals
end

function Rivals.won(save, rival, n)
  local f = Rivals.flags(save)[rival.key]
  return f and f[n] and true or false
end

function Rivals.setWon(save, rival, n)
  local flags = Rivals.flags(save)
  flags[rival.key] = flags[rival.key] or {}
  flags[rival.key][n] = true
end

-- ------------------------------------------------------------ the scenes

function Rivals.scenes()
  if not Rivals.state.scenes then
    local ok, Scenes = pcall(require, ROOT .. "rivals.Scenes")
    Rivals.state.scenes = ok and Scenes.places or {}
    Rivals.state.sceneLines = ok and Scenes or {}
  end
  return Rivals.state.scenes
end

function Rivals.sceneByKey(key)
  for _, scene in ipairs(Rivals.scenes()) do if scene.key == key then return scene end end
end

-- A scene's lines: { { who, text }... }.
function Rivals.sceneLines(scene)
  Rivals.scenes()
  return Rivals.state.sceneLines[scene.key] or {}
end

function Rivals.sceneSeen(save, scene)
  local f = Rivals.flags(save).scenes
  return f and f[scene.key] and true or false
end

function Rivals.setSceneSeen(save, scene)
  local flags = Rivals.flags(save)
  flags.scenes = flags.scenes or {}
  flags.scenes[scene.key] = true
end

-- A scene with `anywhere` starts on the player's first step anywhere on
-- its map, however he came in (gpicart, 2026-12-02: Saffron is reached
-- from every side, Fly included).  Answers the scene that starts.
function Rivals.sceneAnywhere(mapId, env)
  for _, scene in ipairs(Rivals.scenes()) do
    if scene.map == mapId and scene.anywhere and Rivals.sceneActive(scene, env) then return scene end
  end
  return nil
end

-- `env.seen(scene)`: the scene's flag.
function Rivals.sceneActive(scene, env)
  if not scene or (env.seen and env.seen(scene)) then return false end
  if not Rivals.holds(scene.when, env) then return false end
  if scene.lapse and Rivals.holds(scene.lapse, env) then return false end
  return true
end

function Rivals.sceneTriggerAt(mapId, x, y, env)
  for _, scene in ipairs(Rivals.scenes()) do
    if scene.map == mapId then
      for _, cell in ipairs(scene.triggers or {}) do
        if cell[1] == x and cell[2] == y and Rivals.sceneActive(scene, env) then return scene end
      end
    end
  end
end

-- ------------------------------------------------------------ paths

-- A walk from `from` to the free cell next to `target`, nearest first,
-- over the cells `free(x, y)` allows (the target's own cell is never
-- free).  Returns the list of directions and the cell it ends on, or nil
-- when no neighbour can be reached.  Breadth first, so the walk is a
-- shortest one; ties go down, up, left, right.
local ORDER = { "down", "up", "left", "right" }

function Rivals.path(from, goals, free, limit)
  limit = limit or 400
  local function key(x, y) return x .. "," .. y end
  local goal = {}
  for _, g in ipairs(goals) do goal[key(g[1], g[2])] = true end
  if goal[key(from[1], from[2])] then return {}, { from[1], from[2] } end
  local seen = { [key(from[1], from[2])] = true }
  local queue = { { x = from[1], y = from[2], dirs = {} } }
  local head = 1
  while queue[head] and head <= limit do
    local cur = queue[head]
    head = head + 1
    for _, dir in ipairs(ORDER) do
      local d = Rivals.DELTA[dir]
      local nx, ny = cur.x + d[1], cur.y + d[2]
      local k = key(nx, ny)
      if not seen[k] and free(nx, ny, dir) then
        seen[k] = true
        local dirs = {}
        for i, v in ipairs(cur.dirs) do dirs[i] = v end
        dirs[#dirs + 1] = dir
        if goal[k] then return dirs, { nx, ny } end
        queue[#queue + 1] = { x = nx, y = ny, dirs = dirs }
      end
    end
  end
  return nil
end

-- Where he comes in from when he is not already on the map's path (a
-- catch-up, a trigger he cannot walk to): a cell LATE_MIN to LATE_MAX
-- steps' walk from the player over the cells `free` allows, off screen if
-- one is (the screen shows SCREEN cells either side of the player), the
-- farthest first, ties by row then column.  Answers the cell or nil.
Rivals.LATE_MIN, Rivals.LATE_MAX = 5, 8
Rivals.SCREEN = { 5, 4 }
function Rivals.dropCell(player, free)
  local function key(x, y) return x .. "," .. y end
  local dist = { [key(player[1], player[2])] = 0 }
  local queue, head = { { player[1], player[2], 0 } }, 1
  local best, bestScore
  while queue[head] do
    local c = queue[head]
    head = head + 1
    if c[3] < Rivals.LATE_MAX then
      for _, dir in ipairs(ORDER) do
        local d = Rivals.DELTA[dir]
        local x, y = c[1] + d[1], c[2] + d[2]
        local k = key(x, y)
        if not dist[k] and free(x, y) then
          dist[k] = c[3] + 1
          queue[#queue + 1] = { x, y, c[3] + 1 }
          if c[3] + 1 >= Rivals.LATE_MIN then
            local off = math.abs(x - player[1]) > Rivals.SCREEN[1] or math.abs(y - player[2]) > Rivals.SCREEN[2]
            local score = (off and 100 or 0) + c[3] + 1
            if not bestScore or score > bestScore
                or (score == bestScore and (y < best[2] or (y == best[2] and x < best[1]))) then
              best, bestScore = { x, y }, score
            end
          end
        end
      end
    end
  end
  return best
end

-- The four cells next to the player, the one facing the rival first.
function Rivals.neighbours(player, rival)
  local out = {}
  local dx, dy = rival[1] - player[1], rival[2] - player[2]
  local first
  if math.abs(dx) >= math.abs(dy) then first = dx < 0 and "left" or "right"
  else first = dy < 0 and "up" or "down" end
  local d = Rivals.DELTA[first]
  out[1] = { player[1] + d[1], player[2] + d[2] }
  for _, dir in ipairs(ORDER) do
    if dir ~= first then
      d = Rivals.DELTA[dir]
      out[#out + 1] = { player[1] + d[1], player[2] + d[2] }
    end
  end
  return out
end

-- The facing from cell a toward the next cell b.
function Rivals.facing(a, b)
  local dx, dy = b[1] - a[1], b[2] - a[2]
  if math.abs(dx) >= math.abs(dy) then return dx < 0 and "left" or "right" end
  return dy < 0 and "up" or "down"
end

function Rivals.bytes(dirs)
  local out = {}
  for i, dir in ipairs(dirs) do out[i] = Rivals.STEP + Rivals.DIRS[dir] end
  out[#out + 1] = Rivals.STEP_END
  return out
end

-- ------------------------------------------------------------ lines

-- Every line of every box at most 18 glyphs, {PLAYER} counted as 7.
function Rivals.lineErrors(text)
  local errs = {}
  local body = tostring(text or ""):gsub("{PLAYER}", "PPPPPPP"):gsub("{RIVAL}", "RRRRRRR")
  for line in (body .. "\n"):gmatch("([^\n\f\v]*)[\n\f\v]") do
    local glyphs = 0
    for _ in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do glyphs = glyphs + 1 end
    if glyphs > Rivals.MAX_LINE then errs[#errs + 1] = line end
  end
  return errs
end

-- The text table's form: \f is \012 (a new box), \v is \011 (scroll).
function Rivals.romText(text)
  return text .. "{DONE}"
end

-- ------------------------------------------------------------ the class

-- `total` EVs over the six stats, HP first for the remainder (a battle's
-- `evs`: what a player has by then, about 40 at the first battle).
Rivals.EV_KEYS = { "hp", "atk", "def", "spe", "sat", "sdf" }
function Rivals.evenEVs(total)
  local out, each = {}, math.floor(total / 6)
  local left = total - each * 6
  for i, k in ipairs(Rivals.EV_KEYS) do out[k] = each + (i <= left and 1 or 0) end
  return out
end

-- The class record in the cache's shape (Trainers.record reads it), from
-- the base class's: its AI, item use, DVs, EVs, money and gender.
function Rivals.classRecord(rival, base, picPath)
  base = base or {}
  local record = {
    id = rival.class, index = rival.index, name = rival.className,
    ai = base.ai, attributes = base.attributes, itemSwitch = base.itemSwitch,
    dvs = base.dvs, evs = base.evs, baseMoney = base.baseMoney, gender = base.gender or "MALE",
    items = base.items, encounterMusic = rival.music and rival.music.encounter,
    palette = rival.palette, pic = picPath,
    battleTheme = rival.music and rival.music.battle,
    boss = true, cartRival = rival.key,
    trainers = {},
  }
  for n, b in ipairs(rival.battles) do
    local party = {}
    for i, row in ipairs(b.party) do
      local copy = { level = row.level, species = row.species, item = row.item, formId = 0 }
      local moves = {}
      for j, m in ipairs(row.moves or {}) do moves[j] = m end
      copy.moves = moves
      if row.evs then
        copy.evs = { hp = 0, atk = 0, def = 0, spe = 0, sat = 0, sdf = 0 }
        for k, v in pairs(row.evs) do copy.evs[k] = v end
      elseif b.evs then
        copy.evs = Rivals.evenEVs(b.evs)
      end
      if row.nature then copy.personality = { nature = row.nature, abilitySlot = row.abilitySlot or 1, raw = 0 } end
      party[i] = copy
    end
    record.trainers[n] = {
      id = rival.class .. "_" .. n, index = n, name = rival.trainerName, party = party,
    }
  end
  return record
end

-- Into the cache's trainer table, before Trainers.apply and Identity read
-- it.  The picture is the borrowed class's (`pic`); the palette is the
-- rival's own row.  Returns how many classes went in.
function Rivals.prepare(trainers)
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return 0 end
  local n = 0
  for _, rival in ipairs(Rivals.list()) do
    local base = trainers.classes[rival.base]
    local picClass = trainers.classes[rival.pic]
    local record = Rivals.classRecord(rival, base, picClass and picClass.pic)
    trainers.classes[rival.class] = record
    trainers.palettes = trainers.palettes or {}
    trainers.palettes[rival.class] = rival.palette
    n = n + 1
  end
  return n
end

-- ------------------------------------------------------------ the maps

function Rivals.scriptKey(rival, n, how)
  return Rivals.SCRIPT_PREFIX .. rival.key .. ":" .. n .. (how and (":" .. how) or "")
end

function Rivals.textKey(rival, n, which)
  return Rivals.SCRIPT_PREFIX .. rival.key .. ":" .. n .. ":" .. which
end

function Rivals.sceneScriptKey(scene, how)
  return Rivals.SCRIPT_PREFIX .. "scene:" .. scene.key .. (how and (":" .. how) or "")
end

function Rivals.sceneTextKey(scene, i)
  return Rivals.SCRIPT_PREFIX .. "scene:" .. scene.key .. ":" .. i
end

function Rivals.sceneObjectId(scene, who)
  return "scene:" .. scene.key .. ":" .. who
end

-- `b` is the battle (or a scene's actor): at, facing.
function Rivals.object(rival, n, index, sprites, b)
  local Objects = require(ROOT .. "Objects")
  b = b or rival.battles[n]
  local sprite = sprites and sprites[rival.sprite]
  local movement = "STANDING_" .. string.upper(b.facing or "down")
  return {
    index = index,
    x = b.at[1], y = b.at[2],
    sprite = rival.sprite,
    spriteId = sprite and sprite.index or nil,
    palette = rival.spritePalette or (sprite and sprite.palette) or "PAL_OW_RED",
    paletteId = Rivals.PAL_OW[rival.spritePalette] or (sprite and sprite.paletteId) or 0,
    movement = Objects.CRYSTAL_MOVEMENT[movement],
    polishedMovement = "SPRITEMOVEDATA_" .. movement,
    hours = { -1, -1 }, timeOfDay = 255, polishedTimeOfDay = 255,
    radius = { x = 0, y = 0 }, sight = 0,
    type = "OBJECTTYPE_SCRIPT", typeId = 0,
    scriptKey = n and Rivals.scriptKey(rival, n, "talk") or nil,
    cartRival = n and { key = rival.key, n = n } or nil,
  }
end

-- The objects, scripts and lines, once.  Returns how many objects.
function Rivals.install(maps, scripts, text, sprites)
  local added = 0
  Rivals.state.objects = Rivals.state.objects or {}
  local Calls = require(ROOT .. "rivals.Calls")
  for _, rival in ipairs(Rivals.list()) do
    local calls = Calls[rival.key]
    local tab = speakerTab()
    local me = Rivals.speaker(rival.key)
    if text and calls and calls.number then
      text[Rivals.textKey(rival, 0, "number")] = Rivals.romText(calls.number)
      text[Rivals.textKey(rival, 0, "registered")] = Rivals.romText(calls.registered)
      tab.register(Rivals.textKey(rival, 0, "number"), me)
    end
    for n in ipairs(rival.battles) do
      local first = true
      for _, p in ipairs(Rivals.places(rival, n)) do
        local b, id = p[1], p[2]
        local def = maps and maps[b.map]
        if type(def) == "table" and not Rivals.state.objects[id] then
          def.objects = def.objects or {}
          local present
          for _, obj in ipairs(def.objects) do
            if type(obj.cartRival) == "table" and obj.cartRival.key == rival.key and obj.cartRival.n == n then
              present = obj
            end
          end
          if not present then
            present = Rivals.object(rival, n, #def.objects + 1, sprites, b)
            def.objects[#def.objects + 1] = present
            added = added + 1
          end
          Rivals.state.objects[id] = present.index
        end
        if first and type(def) == "table" then
          first = false
          if scripts then
            scripts[Rivals.scriptKey(rival, n)] = { { op = Rivals.OP, who = rival.key, n = n, seen = true } }
            scripts[Rivals.scriptKey(rival, n, "talk")] = { { op = Rivals.OP, who = rival.key, n = n } }
            scripts[Rivals.scriptKey(rival, n, "late")] = { { op = Rivals.OP, who = rival.key, n = n, late = true } }
          end
          if text then
            for _, which in ipairs({ "before", "win", "loss", "after", "afterLoss" }) do
              local line = rival.lines[n] and rival.lines[n][which]
              if line then text[Rivals.textKey(rival, n, which)] = Rivals.romText(line) end
            end
            if rival.late then text[Rivals.textKey(rival, n, "late")] = Rivals.romText(rival.late) end
            -- The win and loss lines are the battle's: no tab there.
            for _, which in ipairs({ "before", "after", "afterLoss", "late" }) do
              tab.register(Rivals.textKey(rival, n, which), me)
            end
          end
        end
      end
    end
  end
  for _, scene in ipairs(Rivals.scenes()) do
    local def = maps and maps[scene.map]
    if type(def) == "table" then
      def.objects = def.objects or {}
      for _, actor in ipairs(scene.actors) do
        local rival = Rivals.byKey(actor.who)
        local id = Rivals.sceneObjectId(scene, actor.who)
        if rival and not Rivals.state.objects[id] then
          local present
          for _, obj in ipairs(def.objects) do
            local tag = obj.cartRivalScene
            if type(tag) == "table" and tag.scene == scene.key and tag.who == actor.who then present = obj end
          end
          if not present then
            present = Rivals.object(rival, nil, #def.objects + 1, sprites, actor)
            present.cartRivalScene = { scene = scene.key, who = actor.who }
            present.scriptKey = Rivals.sceneScriptKey(scene, "talk")
            def.objects[#def.objects + 1] = present
            added = added + 1
          end
          Rivals.state.objects[id] = present.index
        end
      end
      if scripts then
        scripts[Rivals.sceneScriptKey(scene)] = { { op = Rivals.OP, scene = scene.key, seen = true } }
        scripts[Rivals.sceneScriptKey(scene, "talk")] = { { op = Rivals.OP, scene = scene.key } }
      end
      if text then
        for i, line in ipairs(Rivals.sceneLines(scene)) do
          text[Rivals.sceneTextKey(scene, i)] = Rivals.romText(line[2])
          speakerTab().register(Rivals.sceneTextKey(scene, i), Rivals.speaker(line[1]))
        end
      end
    end
  end
  return added
end

-- ------------------------------------------------------------ the scene

-- `run(op, row)` runs one script row through ScriptLink and the VM;
-- `world` is the engine's World.  The objects are Polished's numbers (the
-- map's list, from 1), which ScriptLink renumbers.
--
-- `opts.late`: the catch-up.  `opts.obj` is his object (the one put on
-- this map for it), `opts.from` the cell he came in from (he walks back
-- there to leave), his opening is the `late` line and the team is raised
-- (`env.raise(true)` before the battle, `env.raise(false)` after).
-- A walk that cannot reach the player brings him in from a drop cell
-- first (`env.moveTo(obj, cell)`), the way a catch-up does.
function Rivals.scene(rival, n, seen, run, world, env, opts)
  opts = opts or {}
  local b = rival.battles[n]
  -- Where he waits on this map: the battle's place or its `also`.
  local place, id = Rivals.placeOn(rival, n, world and world.map and world.map.id)
  place, id = place or b, id or (rival.key .. ":" .. n)
  local obj = opts.obj or (Rivals.state.objects and Rivals.state.objects[id])
  if not (b and obj and world) then return end
  -- A hidden wait: he shows up at his cell (the map's edge, coming in from
  -- the next route) as the scene starts (gpicart, 2026-11-26).  Before the
  -- entity is looked up: a hidden object has none.
  if place.hidden and not opts.late and env.appear then
    Rivals.state.entering = id
    env.appear(obj)
  end
  local npc = world:objectEntity(obj + 1)
  local player = world.player
  if not (npc and player) then return end
  if place.hidden and env.freeFor then env.free = env.freeFor(npc) end
  local leave = opts.from or place.leave
  if rival.walkUp then
    -- From off screen: the music first, the "!" over the player.
    env.music(rival.music.encounter)
    if seen then run("showemote", { emote = 0, object = 0, frames = 15, args = { 0, 0, 15 } }) end
  else
    if seen then
      run("showemote", { emote = 0, object = obj, frames = 15, args = { 0, obj, 15 } })
    end
    env.music(rival.music.encounter)
  end
  -- The walk up to the player.
  local here = { npc.cellX, npc.cellY }
  local me = { player.cellX, player.cellY }
  local dirs, stop = Rivals.path(here, Rivals.neighbours(me, here), env.free)
  if not dirs and env.moveTo then
    local cell = Rivals.dropCell(me, env.free)
    if cell then
      env.moveTo(obj, cell)
      npc = world:objectEntity(obj + 1) or npc
      here = { cell[1], cell[2] }
      leave = here
      dirs, stop = Rivals.path(here, Rivals.neighbours(me, here), env.free)
    end
  end
  if dirs and #dirs > 0 then
    local key = Rivals.scriptKey(rival, n, "approach")
    env.movements[key] = Rivals.bytes(dirs)
    run("applymovement", { object = obj, movement = key, args = { obj } })
  end
  stop = stop or here
  local toPlayer = Rivals.facing(stop, me)
  run("turnobject", { object = obj, facing = Rivals.DIRS[toPlayer], args = { obj, Rivals.DIRS[toPlayer] } })
  run("turnobject", { object = 0, facing = Rivals.DIRS[Rivals.OPPOSITE[toPlayer]],
    args = { 0, Rivals.DIRS[Rivals.OPPOSITE[toPlayer]] } })
  run("showtext", { text = Rivals.textKey(rival, n, (opts.late and rival.late) and "late" or "before") })
  -- The battle.
  env.classItems(rival, b.items)
  run("winlosstext", { winText = Rivals.textKey(rival, n, "win"),
    lossText = b.canLose and Rivals.textKey(rival, n, "loss") or nil })
  run("setlasttalked", { object = obj, args = { obj } })
  run("loadtrainer", { class = rival.index, member = n, args = { rival.index, n } })
  if b.canLose then
    run("loadvar", { args = { Rivals.VAR_BATTLETYPE, Rivals.BATTLETYPE_CANLOSE } })
  end
  if opts.late and env.raise then env.raise(true) end
  run("startbattle", {})
  if opts.late and env.raise then env.raise(false) end
  if env.aborted() then return end
  run(b.canLose and "reloadmap" or "reloadmapafterbattle", {})
  if env.aborted() then return end
  env.setWon(rival, n)
  -- The goodbye: `afterLoss` when he won the can-lose battle (gpicart's
  -- playtest: Cap said "You've got some fire" after beating the player).
  env.music(rival.music.departure)
  local lost = b.canLose and env.lost and env.lost()
  local which = (lost and rival.lines[n] and rival.lines[n].afterLoss) and "afterLoss" or "after"
  run("showtext", { text = Rivals.textKey(rival, n, which) })
  -- After the first battle fought, his number (RivalPhone.lua): his box,
  -- the register jingle, the ROM's register line.
  if env.register and env.register(rival) then
    run("showtext", { text = Rivals.textKey(rival, 0, "number") })
    if env.registerSfx then
      run("playsound", { id = env.registerSfx, args = { env.registerSfx } })
      run("waitsfx", {})
    end
    run("showtext", { text = Rivals.textKey(rival, 0, "registered") })
  end
  npc = world:objectEntity(obj + 1) or npc
  local from = { npc.cellX, npc.cellY }
  local away = Rivals.path(from, { leave }, env.free)
  if away and #away > 0 then
    local key = Rivals.scriptKey(rival, n, "leave")
    env.movements[key] = Rivals.bytes(away)
    run("applymovement", { object = obj, movement = key, args = { obj } })
  end
  run("disappear", { object = obj, args = { obj } })
  if b.canLose then run("special", { special = "HealParty", id = 20, args = { 20 } }) end
  env.mapMusic()
end

-- Lines said by several actors, with the turns that show who speaks.
-- `actors`: { { who, obj, facing, leave }... } (obj: the map's object
-- number; leave: the cells he walks off to, the first reachable).  `opts`:
--   notice   the line at which they see the player (a "!" over its
--            speaker; before it the speaker faces the other, who looks
--            away; from it the speaker faces the player and the other
--            faces him)
--   noticed  true: they see the player from the first line, no "!"
--   stay     true: nobody walks off or vanishes
-- `lines`: { { who, text }... }; `textKey(i)` names line i's text (or
-- `env.say(text)` shows it, when given).  `env.freeFor(npc)`,
-- `env.movements`, `env.aborted()`.  Answers false when aborted.
function Rivals.playLines(lines, actors, opts, run, world, env)
  opts = opts or {}
  local player = world and world.player
  if not player then return false end
  local objs, last, gone, byWho = {}, {}, {}, {}
  for _, actor in ipairs(actors) do
    if not actor.obj then return false end
    objs[actor.who] = actor.obj
    byWho[actor.who] = actor
  end
  for i, line in ipairs(lines) do last[line[1]] = i end
  local facing, noticed = {}, opts.noticed and true or false
  for _, actor in ipairs(actors) do facing[actor.who] = actor.facing end
  local function cell(who)
    local npc = objs[who] and not gone[who] and world:objectEntity(objs[who] + 1)
    return npc and { npc.cellX, npc.cellY }
  end
  local function face(who, dir)
    if dir and facing[who] ~= dir then
      facing[who] = dir
      run("turnobject", { object = objs[who], facing = Rivals.DIRS[dir], args = { objs[who], Rivals.DIRS[dir] } })
    end
  end
  for i, line in ipairs(lines) do
    local who = line[1]
    local obj = objs[who]
    local me = { player.cellX, player.cellY }
    local here = cell(who)
    if i == opts.notice then
      noticed = true
      run("showemote", { emote = 0, object = obj, frames = 15, args = { 0, obj, 15 } })
      if here then
        local f = Rivals.facing(me, here)
        run("turnobject", { object = 0, facing = Rivals.DIRS[f], args = { 0, Rivals.DIRS[f] } })
      end
    end
    if here then
      for _, actor in ipairs(actors) do
        local there = actor.who ~= who and cell(actor.who)
        if there then
          if noticed then
            face(actor.who, Rivals.facing(there, here))
          else
            face(who, Rivals.facing(here, there))
            face(actor.who, opts.idle or "down")
          end
        end
      end
      if noticed then face(who, Rivals.facing(here, me)) end
    end
    if env.say then speakerTab().as(Rivals.speaker(who), env.say, line[2])
    else run("showtext", { text = opts.textKey(i) }) end
    if env.aborted() then return false end
    if last[who] == i and not opts.stay then
      local npc = world:objectEntity(obj + 1)
      local actor = byWho[who]
      if npc and actor and actor.leave and #actor.leave > 0 then
        local away = Rivals.path({ npc.cellX, npc.cellY }, actor.leave, env.freeFor(npc))
        if away and #away > 0 then
          local key = (opts.moveKey or Rivals.SCRIPT_PREFIX .. "lines") .. ":" .. who .. ":leave"
          env.movements[key] = Rivals.bytes(away)
          run("applymovement", { object = obj, movement = key, args = { obj } })
        end
      end
      run("disappear", { object = obj, args = { obj } })
      gone[who] = true
    end
  end
  if not opts.stay then
    for _, actor in ipairs(actors) do
      if not gone[actor.who] then run("disappear", { object = actor.obj, args = { actor.obj } }) end
    end
  end
  return true
end

-- A cell on the screen around the player's (Rivals.SCREEN cells each way).
function Rivals.onScreen(cell, me)
  return math.abs(cell[1] - me[1]) <= Rivals.SCREEN[1] and math.abs(cell[2] - me[2]) <= Rivals.SCREEN[2]
end

-- A scene started where neither actor is on screen (Saffron's square,
-- with the triggers at the city's ways in: gpicart's playtest, 2026-12-02,
-- the lines with nobody there) is walked in: both are moved to a cell off
-- screen near the player (Rivals.dropCell, as a catch-up), and come up one
-- after the other, the first speaker first, to two cells from the player,
-- the other beside him.  Then they argue there, and see the player at the
-- scene's notice as always.  Each leaves back the way he came.  Answers
-- true when they walked in.
function Rivals.sceneWalkIn(actors, lines, run, world, env, moveKey)
  local player = world.player
  local me = { player.cellX, player.cellY }
  for _, a in ipairs(actors) do
    local npc = world:objectEntity(a.obj + 1)
    if not npc or Rivals.onScreen({ npc.cellX, npc.cellY }, me) then return false end
  end
  local order = {}
  for _, a in ipairs(actors) do
    if lines[1] and a.who == lines[1][1] then table.insert(order, 1, a) else order[#order + 1] = a end
  end
  local function noWarp(free)
    local map = world.map
    return function(x, y, dir)
      if map and map.isWarpTileCell and map:isWarpTileCell(x, y) then return false end
      return free(x, y, dir)
    end
  end
  local drop = Rivals.dropCell(me, noWarp(env.freeFor(world:objectEntity(order[1].obj + 1))))
  if not drop then return false end
  local back = { drop }
  for _, dir in ipairs(ORDER) do
    local d = Rivals.DELTA[dir]
    back[#back + 1] = { drop[1] + d[1], drop[2] + d[2] }
  end
  local function far(c) return math.abs(c[1] - me[1]) + math.abs(c[2] - me[2]) >= 2 end
  local lead
  for _, a in ipairs(actors) do a.leave = back end
  for _, a in ipairs(order) do
    env.moveTo(a.obj, drop)
    local npc = world:objectEntity(a.obj + 1)
    local goals = {}
    if not lead then
      -- Two cells from the player, the straight ones first.
      for _, dir in ipairs(ORDER) do
        local d = Rivals.DELTA[dir]
        goals[#goals + 1] = { me[1] + 2 * d[1], me[2] + 2 * d[2] }
      end
      for _, dx in ipairs({ -1, 1 }) do
        for _, dy in ipairs({ -1, 1 }) do goals[#goals + 1] = { me[1] + dx, me[2] + dy } end
      end
    else
      -- Beside the first, not between him and the player.
      for _, dir in ipairs(ORDER) do
        local d = Rivals.DELTA[dir]
        local c = { lead[1] + d[1], lead[2] + d[2] }
        if far(c) then goals[#goals + 1] = c end
      end
    end
    local dirs, stop = Rivals.path(drop, goals, noWarp(env.freeFor(npc)))
    if dirs and #dirs > 0 then
      local key = moveKey .. ":" .. a.who .. ":in"
      env.movements[key] = Rivals.bytes(dirs)
      run("applymovement", { object = a.obj, movement = key, args = { a.obj } })
    end
    lead = lead or stop or drop
  end
  return true
end

-- A two-actor scene of Scenes.places.  `env.freeFor(npc)` gives the cells
-- that npc may walk on; `env.setSeen(scene)` sets its flag.  A scene with
-- `music` plays the first actor's encounter song from its start (phase 29,
-- gpicart: their music) and the map's own after; `env.music(label)`,
-- `env.mapMusic()`.
function Rivals.playScene(scene, run, world, env)
  if not (scene and world and world.player) then return end
  local song = scene.music and Rivals.byKey(scene.actors[1].who)
  song = song and song.music and song.music.encounter
  if song and env.music then env.music(song) end
  local actors = {}
  for _, actor in ipairs(scene.actors) do
    local obj = Rivals.state.objects and Rivals.state.objects[Rivals.sceneObjectId(scene, actor.who)]
    if not obj then return end
    actors[#actors + 1] = { who = actor.who, obj = obj, facing = actor.facing, leave = actor.leave }
  end
  if env.moveTo then Rivals.sceneWalkIn(actors, Rivals.sceneLines(scene), run, world, env, Rivals.sceneScriptKey(scene)) end
  local done = Rivals.playLines(Rivals.sceneLines(scene), actors, {
    notice = scene.notice, idle = scene.idle, moveKey = Rivals.sceneScriptKey(scene),
    textKey = function(i) return Rivals.sceneTextKey(scene, i) end,
  }, run, world, env)
  if song and env.mapMusic then env.mapMusic() end
  if done then env.setSeen(scene) end
end

-- ------------------------------------------------------------ the wiring

-- The cells a rival may walk on: the map's floor, inside it, with nobody
-- standing there and the player's cell excepted.
function Rivals.freeFn(world, selfNpc)
  local map = world.map
  return function(x, y)
    if not map or not map:inBounds(x, y) then return false end
    if not map:isWalkableCell(x, y) then return false end
    if map.isWaterCell and map:isWaterCell(x, y) then return false end
    local p = world.player
    if p and p.cellX == x and p.cellY == y then return false end
    for _, npc in ipairs(world.npcs or {}) do
      if npc ~= selfNpc and npc.cellX == x and npc.cellY == y then return false end
    end
    return true
  end
end

function Rivals.envFor(world, save)
  return {
    event = function(nEv) return world and world.events and world.events:get(nEv) and true or false end,
    badge = function(name)
      local badges = save and save.player and save.player.badges
      return badges and badges[name] and true or false
    end,
    won = function(rival, n) return Rivals.won(save, rival, n) end,
    seen = function(scene) return Rivals.sceneSeen(save, scene) end,
    cart = function(name) local f = Rivals.CART[name] return f and f(save) or false end,
  }
end

-- ------------------------------------------------------------ the catch-up

-- The map takes a catch-up: a town or a route (the ROM's environment), no
-- battle or scene of the rivals' standing on it.
function Rivals.lateMap(def, mapId, env)
  local e = type(def) == "table" and def.environment
  if e ~= "TOWN" and e ~= "ROUTE" then return false end
  if Rivals.activeOn(mapId, env) then return false end
  for _, scene in ipairs(Rivals.scenes()) do
    if scene.map == mapId and Rivals.sceneActive(scene, env) then return false end
  end
  return true
end

-- Rivals.state.late: { map, key, n, obj (the object table), shown, from,
-- inScene } while a catch-up is on the loaded map.
Rivals.LATE_STEPS = 3

-- DailyObjects' provider: his object, hidden, on a map that takes a
-- catch-up while he owes one.  Kept through the battle's reload.
function Rivals.lateObject(world, mapId, off)
  local late = Rivals.state.late
  if late and late.inScene and late.map == mapId then return late.obj end
  Rivals.state.late = nil
  if off then return nil end
  local save = world and world.game and world.game.save
  local def = world and world.maps and world.maps[mapId]
  local env = Rivals.envFor(world, save)
  if not Rivals.lateMap(def, mapId, env) then return nil end
  local rival, n = Rivals.anyOwed(env)
  if not rival then return nil end
  local data = world.game and world.game.data
  local sprites = data and (rawget(data, "gen2Sprites") or data.sprites)
  -- Any cell will do: the object is hidden until he comes in, and moved
  -- to his drop cell first.
  local spot
  for _, o in ipairs(def.objects or {}) do
    if not spot and o.x and o.y then spot = { o.x, o.y } end
  end
  spot = spot or { 0, 0 }
  local obj = Rivals.object(rival, n, nil, sprites, { at = spot, facing = "down" })
  obj.cartRival = nil
  obj.cartRivalLate = { key = rival.key, n = n }
  obj.scriptKey = Rivals.scriptKey(rival, n, "late")
  Rivals.state.late = { map = mapId, key = rival.key, n = n, obj = obj }
  return obj
end

-- A step on the map: once he owes a battle and the player has walked a
-- few steps, he comes in.  Answers true when the scene started.
function Rivals.lateStep(world, steps)
  local late = Rivals.state.late
  if not late or late.shown or late.none or late.map ~= (world.map and world.map.id) then return false end
  if steps < Rivals.LATE_STEPS then return false end
  local obj = late.obj
  local p = world.player
  local map = world.map
  local base = Rivals.freeFn(world, nil)
  local function free(x, y)
    if map.isWarpTileCell and map:isWarpTileCell(x, y) then return false end
    return base(x, y)
  end
  local cell = Rivals.dropCell({ p.cellX, p.cellY }, free)
  if not (cell and obj.index) then
    late.none = true
    return false
  end
  late.shown, late.inScene, late.from = true, true, cell
  world:moveObject(obj.index + 1, cell[1], cell[2])
  world:appearObject(obj.index + 1)
  world.talkNpc = nil
  return world.vm:start(obj.scriptKey) and true or false
end

-- The rematches that wait in a room start on the player's first step
-- there (StepEvents): `obj` (the map's object number) is the one who
-- notices the player; with `walk` he walks up to the player first.  Then
-- `script` runs as if the player had talked to him.
Rivals.WALKIN_SCRIPT = Rivals.SCRIPT_PREFIX .. "walkin"
function Rivals.startWalkIn(world, obj, script, walk)
  local npc = world:objectEntity(obj + 1)
  local scripts = world.game and world.game.data and world.game.data.gen2Scripts
  if not (npc and scripts and scripts[script]) then return false end
  local rows = { { op = Rivals.OP, walkin = obj, walk = walk and true or false } }
  for _, row in ipairs(scripts[script]) do rows[#rows + 1] = row end
  scripts[Rivals.WALKIN_SCRIPT] = rows
  world.talkNpc = npc
  if world.vm then world.vm.lastTalked = obj + 1 end
  return world.vm:start(Rivals.WALKIN_SCRIPT) and true or false
end

-- The "!" over him, his walk up (with `walk`), and the two face each other.
function Rivals.walkIn(obj, walk, run, world, env)
  local npc = world:objectEntity(obj + 1)
  local player = world.player
  if not (npc and player) then return end
  run("showemote", { emote = 0, object = obj, frames = 15, args = { 0, obj, 15 } })
  local here = { npc.cellX, npc.cellY }
  local me = { player.cellX, player.cellY }
  if walk then
    local dirs, stop = Rivals.path(here, Rivals.neighbours(me, here), env.free)
    if dirs and #dirs > 0 then
      local key = Rivals.WALKIN_SCRIPT .. ":approach"
      env.movements[key] = Rivals.bytes(dirs)
      run("applymovement", { object = obj, movement = key, args = { obj } })
      here = stop
    end
  end
  local toPlayer = Rivals.facing(here, me)
  run("turnobject", { object = obj, facing = Rivals.DIRS[toPlayer], args = { obj, Rivals.DIRS[toPlayer] } })
  run("turnobject", { object = 0, facing = Rivals.DIRS[Rivals.OPPOSITE[toPlayer]],
    args = { 0, Rivals.DIRS[Rivals.OPPOSITE[toPlayer]] } })
end

-- What Rivals.scene needs of the running game, for his object `npc`.
function Rivals.battleEnv(world, vm, npc)
  local game = world.game
  local function save() return game and game.save end
  local phoneOk, RivalPhone = pcall(require, ROOT .. "RivalPhone")
  return {
    free = Rivals.freeFn(world, npc),
    movements = vm.movements,
    aborted = function() return vm.aborted and true or false end,
    setWon = function(r, n) Rivals.setWon(save(), r, n) end,
    -- startbattle's result in wScriptVar: 1 is a loss (BATTLE_RESULTS).
    lost = function() return vm.scriptVar == 1 end,
    music = function(label) Rivals.playMusic(world, label) end,
    mapMusic = function() if world.playMapMusic then world:playMapMusic() end end,
    classItems = function(r, items) Rivals.setClassItems(game.data, r, items) end,
    moveTo = function(o, cell) world:moveObject(o + 1, cell[1], cell[2]) end,
    appear = function(o) world:appearObject(o + 1) end,
    freeFor = function(who) return Rivals.freeFn(world, who) end,
    -- His number, the first time (RivalPhone.offer): true when it was new.
    register = function(r) return phoneOk and RivalPhone.offer(game, r.key) or false end,
    registerSfx = phoneOk and RivalPhone.state.sfx or nil,
    -- A catch-up's team: raised as a house visitor's (HouseVisitors'
    -- trainer.party link reads its state.fight).
    raise = function(on)
      local Visitors = require(ROOT .. "HouseVisitors")
      if on then
        local Wanderer = require(ROOT .. "Wanderer")
        Visitors.state.fight = { top = Wanderer.partyLevel(save().party) }
      else
        Visitors.state.fight = nil
      end
    end,
  }
end

-- The cart_rival op: a scene of two, a walk-in, or a battle (a catch-up
-- with `cmd.late`).
function Rivals.runOp(cmd, run, world, vm)
  local function saveOf() return world.game and world.game.save end
  local scene = cmd.scene and Rivals.sceneByKey(cmd.scene)
  if scene then
    Rivals.playScene(scene, run, world, {
      freeFor = function(npc) return Rivals.freeFn(world, npc) end,
      movements = vm.movements,
      aborted = function() return vm.aborted and true or false end,
      setSeen = function(sc) Rivals.setSceneSeen(saveOf(), sc) end,
      moveTo = function(o, cell) world:moveObject(o + 1, cell[1], cell[2]) end,
      music = function(label) Rivals.playMusic(world, label) end,
      mapMusic = function() if world.playMapMusic then world:playMapMusic() end end,
    })
    return
  end
  if cmd.walkin then
    Rivals.walkIn(cmd.walkin, cmd.walk, run, world, {
      free = Rivals.freeFn(world, world:objectEntity(cmd.walkin + 1)), movements = vm.movements,
    })
    return
  end
  local rival = Rivals.byKey(cmd.who)
  if not rival then return end
  local late = cmd.late and Rivals.state.late
  if cmd.late and not (late and late.key == rival.key and late.n == cmd.n and late.obj.index) then return end
  local _, placeId = Rivals.placeOn(rival, cmd.n, world.map and world.map.id)
  local objIndex = late and late.obj.index or Rivals.state.objects[placeId or (rival.key .. ":" .. cmd.n)] or 0
  local env = Rivals.battleEnv(world, vm, world:objectEntity(objIndex + 1))
  Rivals.scene(rival, cmd.n, cmd.seen, run, world, env,
    late and { late = true, obj = late.obj.index, from = late.from } or nil)
  Rivals.state.entering = nil
  if late then
    late.inScene = false
    late.done = true
  end
end

function Rivals.apply(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = Rivals.install(data.gen2Maps, data.gen2Scripts, data.gen2Text,
      rawget(data, "gen2Sprites") or data.sprites)
  end
  local World = require("src.world.gen2.World")
  local function saveOf(world) return world and world.game and world.game.save end
  local Options = require(ROOT .. "Options")
  -- Off for the drivers that walk past them, or with EXTRAS off.
  local function off(world) return Rivals.state.off or not Options.extrasOn(saveOf(world)) end

  -- A rival's object stands only while its battle is the active one.
  local timeVisible = Patch.original(World, "objectTimeVisible")
  Patch.wrap(World, "objectTimeVisible", function(self, obj, ...)
    local tag = obj and obj.cartRival
    if type(tag) == "table" then
      if off(self) then return false end
      local rival = Rivals.byKey(tag.key)
      if not (rival and Rivals.active(rival, tag.n, Rivals.envFor(self, saveOf(self)))) then return false end
      local b, id = Rivals.placeOn(rival, tag.n, self.map and self.map.id)
      if not b then b, id = rival.battles[tag.n], tag.key .. ":" .. tag.n end
      if b and b.hidden and Rivals.state.entering ~= id then return false end
    end
    local ltag = obj and obj.cartRivalLate
    if type(ltag) == "table" then
      local late = Rivals.state.late
      if off(self) or not (late and late.obj == obj and late.shown) then return false end
    end
    local stag = obj and obj.cartRivalScene
    if type(stag) == "table" then
      if off(self) then return false end
      if not Rivals.sceneActive(Rivals.sceneByKey(stag.scene), Rivals.envFor(self, saveOf(self))) then return false end
    end
    return timeVisible(self, obj, ...)
  end)

  -- The trigger cells, before the map's own coord events.
  local tryCoord = Patch.original(World, "tryCoordScript")
  Patch.wrap(World, "tryCoordScript", function(self, ...)
    if not off(self) and not self:busy() and self.map and self.player and self.vm
        and not self.player.moving then
      local env = Rivals.envFor(self, saveOf(self))
      local rival, n = Rivals.triggerAt(self.map.id, self.player.cellX, self.player.cellY, env)
      if rival then
        self.talkNpc = nil
        return self.vm:start(Rivals.scriptKey(rival, n))
      end
      local scene = Rivals.sceneTriggerAt(self.map.id, self.player.cellX, self.player.cellY, env)
      if scene then
        self.talkNpc = nil
        return self.vm:start(Rivals.sceneScriptKey(scene))
      end
    end
    return tryCoord(self, ...)
  end)

  -- The catch-up: his hidden object on the map, then the steps.
  local DailyObjects = require(ROOT .. "DailyObjects")
  DailyObjects.install()
  DailyObjects.register("rivallate", function(world, mapId) return Rivals.lateObject(world, mapId, off(world)) end)
  local StepEvents = require(ROOT .. "StepEvents")
  StepEvents.install()
  StepEvents.register("rivallate", function(world, steps)
    if off(world) then return false end
    return Rivals.lateStep(world, steps)
  end)
  StepEvents.register("rivalscene", function(world, steps)
    if off(world) or steps < 1 or not (world.map and world.vm) then return false end
    local scene = Rivals.sceneAnywhere(world.map.id, Rivals.envFor(world, saveOf(world)))
    if not scene then return false end
    world.talkNpc = nil
    return world.vm:start(Rivals.sceneScriptKey(scene)) and true or false
  end)

  if link and link.OWN then
    link.OWN[Rivals.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local world = game and game.world
      if not (vm and world and cmd) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      Rivals.runOp(cmd, run, world, vm)
      return nil
    end
  end

  if Log then
    Log.say("rivals: %d objects for %d extra rivals (gpicart's: %s) and %d scenes", added, #Rivals.list(),
      table.concat(Rivals.NAMES, ", "), #Rivals.scenes())
  end
  return added
end

-- A song by its label, through the engine's own id.
function Rivals.playMusic(world, label)
  local audio = world and world.game and world.game.data and world.game.data.audio
  for i, name in ipairs(audio and audio.musicOrder or {}) do
    if name == label then
      if world.playMusicId then world:playMusicId(i - 1) end
      return true
    end
  end
  return false
end

-- The class's items for this battle (the AI's Potions), engine ids.
function Rivals.setClassItems(data, rival, items)
  if not (data and items) then return end
  local Items = require(ROOT .. "Items")
  local out = {}
  for i, id in ipairs(items) do out[i] = Items.engineId(id) end
  for _, t in ipairs({ data.gen2Trainers, data.trainers }) do
    local class = type(t) == "table" and t.classes and t.classes[rival.class]
    if class then class.items = out end
  end
end

return Rivals
