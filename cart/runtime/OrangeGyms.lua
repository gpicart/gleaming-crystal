-- gpicart's Orange Island gyms.  Not in Polished Crystal
-- 3.2.3: gpicart's addition (his earlier port's Orange Islands plan;
-- docs/dev/phase15-plan.md), rebuilt on the cart's own mechanisms.
-- The data is in orange/Gyms.lua.
--
-- * The first maps the cart adds.  A new map is a def in the routed map
--   table (`data.gen2Maps`) copied from a gym of the ROM (its blocks,
--   tileset, palette and music) under a new id, its warps pointing back to
--   the island, and the island's door pointed at it.  The engine resolves
--   warps by map id, so nothing else needs to know about it.  Shamouti's
--   gym takes Azalea Gym's blocks through the Merchant's door (an empty
--   building in 3.2.3); Valencia's takes Violet Gym's through the locked
--   door at (13,5), whose block has a wall's collision there: that block
--   (used once, there) gets a door's collision in the routed tileset.
-- * Fire and Lightning Islands: the cave is the trial; the trainers and the
--   leader wait on the shrine's roof, no new map.
-- * The leaders are four classes of their own past Laser's ($EA-$ED), with
--   Brock's AI, items, DVs, EVs and money, a ROM class's picture and
--   palette (Kukui's, Valerie's, Marlon's, Candela's), the Johto gym battle
--   song and `boss = true`.  The trainers are new parties at the end of
--   their ROM class, seen as any map trainer (OBJECTTYPE_GENERICTRAINER),
--   their beaten flags the cart's own events from 4000.
-- * The badge is a flag on the save (`save.gleamingOrangeBadges[key]`), not
--   an engine flag: the trainer card's Orange page (PR 4) reads it.  The
--   leader's scene (`cart_orange`): the badge refused by Cissy without the
--   other three, his line, the battle, the badge's line and SFX, his
--   trainers beaten, the TM by its move, his line after.
local MODULE = ...
local ROOT = (MODULE or ""):gsub("OrangeGyms$", "")

local OrangeGyms = {}

OrangeGyms.OP = "cart_orange"
OrangeGyms.PREFIX = "cart:orange:"
OrangeGyms.BASE_CLASS = "BROCK"
-- The leaders' battle song.  The Orange Islands play Sun and Moon's
-- battle themes (Region.REGIONAL: Music_WildBattleSM, Music_TrainerBattleSM),
-- and Polished has no Sun and Moon gym leader theme, so the leaders take
-- Sun and Moon's strongest one, the Elite Four's (gpicart, 2026-12-03).
OrangeGyms.BATTLE_SONG = "Music_EliteFourBattleSM"
-- COLL_DOOR, the collision byte of a door the player walks into.
OrangeGyms.COLL_DOOR = 0x71
OrangeGyms.MAX_LINE = 18

OrangeGyms.state = {}

local function data()
  OrangeGyms.state.data = OrangeGyms.state.data or require(ROOT .. "orange.Gyms")
  return OrangeGyms.state.data
end
OrangeGyms.data = data

-- The four gyms, then Drake, the champion (docs/dev/orange-treasures-plan.md,
-- PR 2): everything the maps, classes and scenes go through.  The badge
-- count, Cissy's gate and the trainer card read `data().gyms` alone.
function OrangeGyms.all()
  local D = data()
  local out = {}
  for i, g in ipairs(D.gyms) do out[i] = g end
  if D.champion then out[#out + 1] = D.champion end
  return out
end

function OrangeGyms.gym(key)
  for _, g in ipairs(OrangeGyms.all()) do if g.key == key then return g end end
end

-- A trainer's beaten flag: three a gym from FIRST_EVENT, in all()'s order
-- (Drake's two are FIRST_EVENT + 12 and + 13).
function OrangeGyms.trainerEvent(gi, t)
  return data().FIRST_EVENT + (gi - 1) * 3 + t - 1
end

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end
OrangeGyms.deepcopy = deepcopy

-- ------------------------------------------------------------ the badges

function OrangeGyms.badges(save)
  if not save then return {} end
  save.gleamingOrangeBadges = save.gleamingOrangeBadges or {}
  return save.gleamingOrangeBadges
end

function OrangeGyms.hasBadge(save, key)
  local b = save and save.gleamingOrangeBadges
  return b and b[key] and true or false
end

-- Drake beaten: the Orange League's trophy (RECORDS 2, the trophy case).
function OrangeGyms.isChampion(save)
  return save and save.gleamingOrangeChampion and true or false
end

-- The leader beaten: his badge, or for Drake the champion's mark.
function OrangeGyms.beaten(save, gym)
  if gym.champion then return OrangeGyms.isChampion(save) end
  return OrangeGyms.hasBadge(save, gym.key)
end

function OrangeGyms.badgeCount(save)
  local n = 0
  for _, g in ipairs(data().gyms) do if OrangeGyms.hasBadge(save, g.key) then n = n + 1 end end
  return n
end

-- The rematches (PR 4): open for good once Red has been beaten (EVENT_BEAT_RED,
-- which Polished clears again when Red comes back, so the cart keeps its
-- own mark), once a day per leader (`save.gleamingDaily`, cleared by the
-- daily reset, Daily.lua).
OrangeGyms.EVENT_BEAT_RED = 761

function OrangeGyms.rematchOpen(save)
  return save and save.gleamingRedBeaten and true or false
end

function OrangeGyms.daily(save)
  save.gleamingDaily = save.gleamingDaily or {}
  return save.gleamingDaily
end

function OrangeGyms.foughtToday(save, key)
  local d = save and save.gleamingDaily
  return d and d["orange:" .. key] and true or false
end

-- Red beaten: the mark that stays.  True when it is (or was) set.
function OrangeGyms.noteRed(save, events)
  if not save then return false end
  if not save.gleamingRedBeaten and events and events:get(OrangeGyms.EVENT_BEAT_RED) then
    save.gleamingRedBeaten = true
  end
  return save.gleamingRedBeaten and true or false
end

-- Cissy's gate: the other badges a leader asks for, and whether the player
-- has them.
function OrangeGyms.admits(gym, save)
  if not gym.needs then return true end
  local others = 0
  for _, g in ipairs(data().gyms) do
    if g.key ~= gym.key and OrangeGyms.hasBadge(save, g.key) then others = others + 1 end
  end
  return others >= gym.needs, others
end

-- The machine's 0-based constant for a move (verbosegivetmhm's operand).
function OrangeGyms.machineFor(machines, move)
  for _, m in ipairs(machines or {}) do
    if m.move == move and m.label and m.label:sub(1, 2) == "TM" then return m.number - 1, m end
  end
end

-- ------------------------------------------------------------ the classes

local function partyRow(row)
  local copy = { level = row.level, species = row.species, item = row.item,
    form = row.form, formId = row.formId or 0 }
  local moves = {}
  for j, m in ipairs(row.moves or {}) do moves[j] = m end
  copy.moves = moves
  return copy
end
OrangeGyms.partyRow = partyRow

-- The rematch team (PR 4): the same mons, moves, items and forms, from
-- REMATCH_LOW for the first to REMATCH_HIGH for the ace, last (Drake: his
-- own `rematchLow`/`rematchHigh`).
OrangeGyms.REMATCH_LOW, OrangeGyms.REMATCH_HIGH = 73, 75
function OrangeGyms.rematchParty(rows, low, high)
  local out, n = {}, #rows
  low, high = low or OrangeGyms.REMATCH_LOW, high or OrangeGyms.REMATCH_HIGH
  local span = high - low
  for j, row in ipairs(rows) do
    local copy = partyRow(row)
    copy.level = low + (n > 1 and math.floor((j - 1) * span / (n - 1) + 0.5) or span)
    out[j] = copy
  end
  return out
end

-- The leaders' classes and the trainers' parties into the cache's trainer
-- table, before Trainers.apply reads it.  The trainers' member numbers go
-- in OrangeGyms.state.members[gym][n].  Returns how many leaders went in.
function OrangeGyms.prepare(trainers)
  if type(trainers) ~= "table" or type(trainers.classes) ~= "table" then return 0 end
  local D = data()
  local base = trainers.classes[OrangeGyms.BASE_CLASS] or {}
  local members = {}
  local n = 0
  trainers.palettes = trainers.palettes or {}
  for i, gym in ipairs(OrangeGyms.all()) do
    local L = gym.leader
    local picClass = trainers.classes[L.pic] or {}
    local party = {}
    for j, row in ipairs(L.party) do party[j] = partyRow(row) end
    local rematch = OrangeGyms.rematchParty(L.party, gym.rematchLow, gym.rematchHigh)
    trainers.classes[L.class] = {
      id = L.class, index = gym.index or (D.FIRST_INDEX + i - 1), name = L.className or "Leader",
      ai = base.ai, attributes = base.attributes, itemSwitch = base.itemSwitch,
      dvs = base.dvs, evs = base.evs, baseMoney = base.baseMoney, gender = base.gender,
      items = base.items, pic = picClass.pic, battleTheme = OrangeGyms.BATTLE_SONG,
      boss = true, cartOrange = gym.key,
      trainers = { { id = L.class .. "_1", index = 1, name = L.name, party = party },
        { id = L.class .. "_2", index = 2, name = L.name, party = rematch } },
    }
    trainers.palettes[L.class] = trainers.palettes[L.pic]
    n = n + 1
    members[gym.key] = {}
    for t, tr in ipairs(gym.trainers) do
      local class = trainers.classes[tr.class]
      if type(class) == "table" then
        class.trainers = class.trainers or {}
        -- Once: a second prepare on the same table finds its own party.
        local member
        for m, existing in ipairs(class.trainers) do
          if existing.cartOrange == gym.key .. ":" .. t then member = m end
        end
        if not member then
          local rows = {}
          for j, row in ipairs(tr.party) do rows[j] = partyRow(row) end
          member = #class.trainers + 1
          class.trainers[member] = { id = tr.class .. "_" .. member, index = member, name = tr.name,
            party = rows, cartOrange = gym.key .. ":" .. t }
        end
        members[gym.key][t] = { class = class.index, member = member }
      end
    end
  end
  OrangeGyms.state.members = members
  return n
end

-- ------------------------------------------------------------ the maps

-- A new map from a template: the template's blocks, tileset, palette,
-- music and environment; the new id, numbers and landmark; none of the
-- template's objects, signs, scripts or callbacks; its warps to `exit`.
function OrangeGyms.newMap(maps, spec)
  local template = maps[spec.template]
  if type(template) ~= "table" then return nil end
  local def = deepcopy(template)
  def.id = spec.id
  def.group, def.map = spec.group, spec.map or spec.number
  def.landmark = spec.landmark or def.landmark
  def.source = "cart:" .. spec.template
  -- The song is the template's too: Audio.cartMapSongs, once every new
  -- map exists (the engine reads a map's song from audio.mapSongs by id).
  def.cartTemplate = spec.template
  def.objects, def.bgEvents, def.coordEvents = {}, {}, {}
  def.scripts, def.sceneScripts, def.callbacks, def.events = {}, {}, {}, {}
  def.connections = {}
  def.objectEventsAddr = nil
  for _, w in ipairs(def.warps or {}) do
    w.destMap, w.destWarp = spec.exit.map, spec.exit.warp
    local dest = maps[spec.exit.map]
    w.destGroup, w.destMapNum = dest and dest.group, dest and dest.map
  end
  return def
end

-- The island's warp `n` now leads into the new map's first warp.
function OrangeGyms.pointDoor(maps, mapId, n, def)
  local island = maps[mapId]
  local w = island and island.warps and island.warps[n]
  if not w then return false end
  w.destMap, w.destWarp, w.destGroup, w.destMapNum = def.id, 1, def.group, def.map
  return true
end

-- A new warp on the island at (x, y) into the new map; returns its number.
function OrangeGyms.addDoor(maps, mapId, x, y, def)
  local island = maps[mapId]
  if not island then return nil end
  island.warps = island.warps or {}
  for i, w in ipairs(island.warps) do
    if w.x == x and w.y == y then
      w.destMap, w.destWarp, w.destGroup, w.destMapNum = def.id, 1, def.group, def.map
      return i
    end
  end
  island.warps[#island.warps + 1] = { x = x, y = y, destMap = def.id, destWarp = 1,
    destGroup = def.group, destMapNum = def.map }
  return #island.warps
end

-- The cell's block and its quarter, and that block's collision row.
function OrangeGyms.openDoor(def, tileset, x, y)
  if not (def and tileset and tileset.collision and def.blocks) then return false end
  local bx, by = math.floor(x / 2), math.floor(y / 2)
  local block = def.blocks[by * def.width + bx + 1]
  local quad = block and tileset.collision[block + 1]
  if not quad then return false end
  quad[(y % 2) * 2 + (x % 2) + 1] = OrangeGyms.COLL_DOOR
  return true
end

-- ------------------------------------------------------------ the lines

function OrangeGyms.key(gym, what)
  return OrangeGyms.PREFIX .. gym.key .. ":" .. what
end

function OrangeGyms.romText(line)
  return line .. "{DONE}"
end

-- The glyphs over 18 on any line, as Rivals.lineErrors counts them.
function OrangeGyms.lineErrors(text)
  local Rivals = require(ROOT .. "Rivals")
  return Rivals.lineErrors(text)
end

local function fill(line, gym, extra)
  local out = line:gsub("{GYM}", gym.leader and gym.island and gym.gymName or "")
  out = out:gsub("{LEADER}", gym.leader.name:upper())
  out = out:gsub("{BADGE}", gym.badgeName)
  for k, v in pairs(extra or {}) do out = out:gsub("{" .. k .. "}", v) end
  return out
end
OrangeGyms.fill = fill

-- ------------------------------------------------------------ objects

local function object(index, x, y, sprite, facing, sprites, extra)
  local Objects = require(ROOT .. "Objects")
  local s = sprites and sprites[sprite]
  local movement = "STANDING_" .. string.upper(facing or "down")
  local o = {
    index = index, x = x, y = y, sprite = sprite, spriteId = s and s.index or nil,
    palette = s and s.palette or "PAL_OW_RED", paletteId = s and s.paletteId or 0,
    movement = Objects.CRYSTAL_MOVEMENT[movement], polishedMovement = "SPRITEMOVEDATA_" .. movement,
    hours = { -1, -1 }, timeOfDay = 255, polishedTimeOfDay = 255,
    radius = { x = 0, y = 0 }, sight = 0, type = "OBJECTTYPE_SCRIPT", typeId = 0,
  }
  for k, v in pairs(extra or {}) do o[k] = v end
  return o
end

OrangeGyms.object = object

local function hasCart(def, tag)
  for _, o in ipairs(def.objects or {}) do if o.cartOrange == tag then return true end end
  for _, b in ipairs(def.bgEvents or {}) do if b.cartOrange == tag then return true end end
end

local function sign(def, x, y, scriptKey, tag)
  def.bgEvents = def.bgEvents or {}
  for i = #def.bgEvents, 1, -1 do
    local b = def.bgEvents[i]
    if b.x == x and b.y == y then table.remove(def.bgEvents, i) end
  end
  def.bgEvents[#def.bgEvents + 1] = { x = x, y = y, event = "BGEVENT_READ", kind = 0,
    scriptKey = scriptKey, cartOrange = tag }
end

-- Fire Island's cave as short as Ice's and Lightning's (gpicart,
-- 2026-12-03): its first warp from the coast's door, (9,19), led into a
-- maze of five; it now leads to (17,23), the warp beside the way down to
-- the roof's exit (the hole at (20,27) still drops back to the door).  The
-- rest of the maze stays, reachable but not needed.  Checked by the cells,
-- so a ROM whose cave differs is left alone.
OrangeGyms.FIRE_SHORTCUT = { map = "FIRE_ISLAND", from = 9, at = { 9, 19 }, to = 12, toAt = { 17, 23 } }
function OrangeGyms.shortenFireCave(maps)
  local c = OrangeGyms.FIRE_SHORTCUT
  local cave = maps and maps[c.map]
  local warps = cave and cave.warps
  local w, dest = warps and warps[c.from], warps and warps[c.to]
  if not (w and dest and w.x == c.at[1] and w.y == c.at[2] and dest.x == c.toAt[1] and dest.y == c.toAt[2]) then
    return false
  end
  w.destWarp = c.to
  return true
end

-- Everything on the maps, once: the new maps, the doors, the people, the
-- signs, the scripts and the lines.  `tilesets` is the routed tileset table
-- (Valencia's door), `events` the first event number (D.FIRST_EVENT).
-- Returns how many objects went in.
function OrangeGyms.install(maps, scripts, text, sprites, tilesets)
  if type(maps) ~= "table" then return 0 end
  local D = data()
  local added = 0
  OrangeGyms.shortenFireCave(maps)
  OrangeGyms.state.objects = OrangeGyms.state.objects or {}
  local members = OrangeGyms.state.members or {}
  for gi, gym in ipairs(OrangeGyms.all()) do
    local where = gym.island
    local island = maps[gym.island]
    gym.gymName = (gym.map and gym.map.id or gym.island):gsub("_GYM", ""):gsub("_ISLAND_ROOF", " ISLAND")
      :gsub("_ISLAND", " ISLAND"):gsub("_", " ")
    if gym.map and island then
      local def = maps[gym.map.id]
      if not def then
        local door = gym.map.door
        local exitWarp = door.warp
        if not exitWarp then
          exitWarp = #(island.warps or {}) + 1
        end
        def = OrangeGyms.newMap(maps, { id = gym.map.id, template = gym.map.template,
          group = gym.map.group, map = gym.map.number, landmark = island.landmark,
          exit = { map = gym.island, warp = exitWarp } })
        if def and gym.map.blocks then
          -- Blocks of its own: the size, the blocks and the door's two
          -- cells (both lead back out, as the template's did).
          def.width, def.height = gym.map.width, gym.map.height
          def.blocks = deepcopy(gym.map.blocks)
          local out = def.warps and def.warps[1]
          def.warps = {}
          for i, c in ipairs(gym.map.warps or {}) do
            def.warps[i] = { x = c[1], y = c[2], destMap = out and out.destMap, destWarp = out and out.destWarp,
              destGroup = out and out.destGroup, destMapNum = out and out.destMapNum }
          end
        end
        if def then
          maps[def.id] = def
          if door.warp then
            OrangeGyms.pointDoor(maps, gym.island, door.warp, def)
          else
            OrangeGyms.addDoor(maps, gym.island, door.x, door.y, def)
          end
        end
      end
      where = gym.map.id
    end
    if gym.unlock and tilesets and island then
      OrangeGyms.openDoor(island, tilesets[island.tileset], gym.unlock.x, gym.unlock.y)
    end
    local def = maps[where]
    if def and not hasCart(def, gym.key .. ":leader") then
      def.objects = def.objects or {}
      local L = gym.leader
      local index = #def.objects + 1
      def.objects[index] = object(index, L.at[1], L.at[2], L.sprite, L.facing, sprites,
        { scriptKey = OrangeGyms.key(gym, "leader"), cartOrange = gym.key .. ":leader" })
      OrangeGyms.state.objects[gym.key] = index
      added = added + 1
      for t, tr in ipairs(gym.trainers) do
        local m = members[gym.key] and members[gym.key][t]
        index = #def.objects + 1
        def.objects[index] = object(index, tr.at[1], tr.at[2], tr.sprite, tr.facing, sprites, {
          type = "OBJECTTYPE_GENERICTRAINER", typeId = 3, sight = tr.sight,
          -- The struct as the engine reads it (Trainers.normalize's shape:
          -- the routed maps were normalized before this runs), its line
          -- after the battle as a one-command script.
          trainer = m and {
            class = m.class, member = m.member, event = OrangeGyms.trainerEvent(gi, t),
            seenText = OrangeGyms.key(gym, "t" .. t .. ":seen"),
            winText = OrangeGyms.key(gym, "t" .. t .. ":win"),
            scriptKey = OrangeGyms.key(gym, "t" .. t .. ":afterscript"),
          },
          cartOrange = gym.key .. ":t" .. t,
        })
        added = added + 1
      end
      if gym.guide then
        index = #def.objects + 1
        local g = gym.map and gym.map.guide or { 7, 13 }
        def.objects[index] = object(index, g[1], g[2], "SPRITE_GYM_GUY", "down", sprites,
          { scriptKey = OrangeGyms.key(gym, "guide"), cartOrange = gym.key .. ":guide" })
        added = added + 1
        local st = gym.map and gym.map.statues or { { 3, 13 }, { 6, 13 } }
        sign(def, st[1][1], st[1][2], OrangeGyms.key(gym, "statue"), gym.key .. ":statue1")
        sign(def, st[2][1], st[2][2], OrangeGyms.key(gym, "statue"), gym.key .. ":statue2")
      end
    end
    if gym.sign and maps[gym.sign.map] then
      sign(maps[gym.sign.map], gym.sign.x, gym.sign.y, OrangeGyms.key(gym, "sign"), gym.key .. ":sign")
    end
    if gym.unlock and maps[gym.unlock.map] then
      -- The "It's locked…" sign on the door goes with the lock.
      local isl = maps[gym.unlock.map]
      for i = #(isl.bgEvents or {}), 1, -1 do
        local b = isl.bgEvents[i]
        if b.x == gym.unlock.x and b.y == gym.unlock.y then table.remove(isl.bgEvents, i) end
      end
    end
    -- Scripts and lines.
    if scripts then
      scripts[OrangeGyms.key(gym, "leader")] = { { op = OrangeGyms.OP, gym = gym.key, what = "leader" } }
      scripts[OrangeGyms.key(gym, "statue")] = { { op = OrangeGyms.OP, gym = gym.key, what = "statue" } }
      scripts[OrangeGyms.key(gym, "guide")] = { { op = "jumptextfaceplayer", text = OrangeGyms.key(gym, "guide") } }
      scripts[OrangeGyms.key(gym, "sign")] = { { op = "jumptext", text = OrangeGyms.key(gym, "sign") } }
      for t = 1, #gym.trainers do
        scripts[OrangeGyms.key(gym, "t" .. t .. ":afterscript")] =
          { { op = "jumptext", text = OrangeGyms.key(gym, "t" .. t .. ":after") } }
      end
    end
    if text then
      for what, line in pairs(gym.lines) do text[OrangeGyms.key(gym, what)] = OrangeGyms.romText(line) end
      -- The leader's lines out of battle wear his name on the text box's tab.
      local tab = require(ROOT .. "ui.SpeakerTab")
      for _, what in ipairs({ "before", "badge", "tm", "trophy", "after", "rematch", "tomorrow" }) do
        if gym.lines[what] then tab.register(OrangeGyms.key(gym, what), gym.leader.name) end
      end
      for t, tl in ipairs(gym.trainerLines) do
        for what, line in pairs(tl) do text[OrangeGyms.key(gym, "t" .. t .. ":" .. what)] = OrangeGyms.romText(line) end
      end
      if gym.guide then text[OrangeGyms.key(gym, "guide")] = OrangeGyms.romText(gym.guide) end
      if D.signs[gym.key] then text[OrangeGyms.key(gym, "sign")] = OrangeGyms.romText(D.signs[gym.key]) end
      if gym.champion then
        text[OrangeGyms.key(gym, "received")] = OrangeGyms.romText(gym.received)
      else
        text[OrangeGyms.key(gym, "received")] = OrangeGyms.romText(fill(D.received, gym))
        text[OrangeGyms.key(gym, "statue:won")] = OrangeGyms.romText(fill(D.statue, gym))
        text[OrangeGyms.key(gym, "statue:open")] = OrangeGyms.romText(fill(D.statueBefore, gym))
      end
    end
  end
  -- The islanders (PR 4).
  added = added + require(ROOT .. "OrangeTalk").install(maps, scripts, text, sprites, OrangeGyms)
  return added
end

-- ------------------------------------------------------------ the scenes

-- A leader whose badge the player has.  After Red (PR 4): the daily
-- rematch, his team at 73-75, the money again, no badge or TM.  With
-- REMATCH on (docs/dev/rematch-plan.md, PR 2): before Red, his line, then
-- "Battle again?" and his first team raised to the party
-- (TrainerRematch.active); after Red, the question every time instead of
-- the daily limit.
function OrangeGyms.rematchScene(gym, run, env)
  local save = env.save
  local on = env.rematchOn and env.rematchOn() or false
  local T = require(ROOT .. "TrainerRematch")
  local open = OrangeGyms.rematchOpen(save)
  if not open and not on then
    run("showtext", { text = OrangeGyms.key(gym, "after") })
    return "after"
  end
  if on then
    -- His line first, then the question (playtest, 2026-11-25).
    run("showtext", { text = OrangeGyms.key(gym, "after") })
    run("opentext", {})
    require(ROOT .. "ui.SpeakerTab").as(gym.leader.name, run, "writetext", { text = T.TEXT_ASK })
    run("yesorno", {})
    local yes = env.answer and env.answer() or false
    run("closetext", {})
    if not yes then return "after" end
  elseif OrangeGyms.foughtToday(save, gym.key) then
    run("showtext", { text = OrangeGyms.key(gym, "tomorrow") })
    return "tomorrow"
  end
  run("showtext", { text = OrangeGyms.key(gym, "rematch") })
  run("winlosstext", { winText = OrangeGyms.key(gym, "rematchWin") })
  local obj = OrangeGyms.state.objects and OrangeGyms.state.objects[gym.key]
  if obj then run("setlasttalked", { object = obj, args = { obj } }) end
  local index = env.classIndex(gym.leader.class)
  local member = open and 2 or 1
  run("loadtrainer", { class = index, member = member, args = { index, member } })
  T.active = not open
  run("startbattle", {})
  T.active = false
  if env.aborted() then return "aborted" end
  run("reloadmapafterbattle", {})
  if env.aborted() then return "lost" end
  if not open then return "raised" end
  OrangeGyms.daily(save)["orange:" .. gym.key] = true
  if not on then run("showtext", { text = OrangeGyms.key(gym, "tomorrow") }) end
  return "rematch"
end

-- The leader: `run(op, row)` runs one script row through ScriptLink and
-- the VM; `env` gives the save, the text table, the TM and the badge SFX.
function OrangeGyms.leaderScene(gym, run, env)
  local save = env.save
  run("faceplayer", {})
  if OrangeGyms.beaten(save, gym) then
    return OrangeGyms.rematchScene(gym, run, env)
  end
  local ok, others = OrangeGyms.admits(gym, save)
  if not ok then
    local key = OrangeGyms.key(gym, "refuse:" .. others)
    env.text[key] = OrangeGyms.romText((gym.lines.refuse or ""):gsub("{N}", tostring(others)))
    run("showtext", { text = key })
    return "refused"
  end
  run("showtext", { text = OrangeGyms.key(gym, "before") })
  run("winlosstext", { winText = OrangeGyms.key(gym, "win") })
  local obj = OrangeGyms.state.objects and OrangeGyms.state.objects[gym.key]
  if obj then run("setlasttalked", { object = obj, args = { obj } }) end
  local index = env.classIndex(gym.leader.class)
  run("loadtrainer", { class = index, member = 1, args = { index, 1 } })
  run("startbattle", {})
  if env.aborted() then return "aborted" end
  run("reloadmapafterbattle", {})
  if env.aborted() then return "lost" end
  -- His trainers count as beaten, as a ROM leader's do.
  for gi, g in ipairs(OrangeGyms.all()) do
    if g.key == gym.key then
      for t = 1, #g.trainers do env.setEvent(OrangeGyms.trainerEvent(gi, t)) end
    end
  end
  if gym.champion then
    -- Drake: the trophy, the fanfare, his prize, no badge or TM.
    save.gleamingOrangeChampion = true
    run("showtext", { text = OrangeGyms.key(gym, "trophy") })
    run("showtext", { text = OrangeGyms.key(gym, "received") })
    if env.badgeSfx then run("playsound", { id = env.badgeSfx, args = { env.badgeSfx } }) end
    run("waitsfx", {})
    if gym.prize and env.giveItem then env.giveItem(gym.prize.item, gym.prize.quantity) end
    run("showtext", { text = OrangeGyms.key(gym, "after") })
    return "champion"
  end
  OrangeGyms.badges(save)[gym.key] = true
  run("showtext", { text = OrangeGyms.key(gym, "badge") })
  run("showtext", { text = OrangeGyms.key(gym, "received") })
  if env.badgeSfx then run("playsound", { id = env.badgeSfx, args = { env.badgeSfx } }) end
  run("waitsfx", {})
  run("showtext", { text = OrangeGyms.key(gym, "tm") })
  local machine = env.machine(gym.leader.tm)
  if machine then run("verbosegivetmhm", { args = { machine } }) end
  run("showtext", { text = OrangeGyms.key(gym, "after") })
  return "won"
end

function OrangeGyms.statueScene(gym, run, env)
  local won = OrangeGyms.hasBadge(env.save, gym.key)
  run("showtext", { text = OrangeGyms.key(gym, won and "statue:won" or "statue:open") })
  return won
end

-- ------------------------------------------------------------ the wiring

function OrangeGyms.apply(mod, link, Log, opts)
  opts = opts or {}
  local game = mod.game
  local d = game and game.data
  local added = 0
  if d then
    added = OrangeGyms.install(d.gen2Maps, d.gen2Scripts, d.gen2Text,
      rawget(d, "gen2Sprites") or d.sprites, rawget(d, "gen2Tilesets") or d.tilesets)
  end
  local badgeSfx
  if opts.sfxOrder then
    for i, name in ipairs(opts.sfxOrder) do if name == "Sfx_GetBadge" then badgeSfx = i - 1 end end
  end
  if link and link.OWN then
    link.OWN[OrangeGyms.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local world = game and game.world
      local gym = cmd and OrangeGyms.gym(cmd.gym)
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      local save = world and world.game and world.game.save
      if vm and world and cmd and cmd.what == "guide" then
        require(ROOT .. "OrangeTalk").guideScene(run, save, data().gyms, OrangeGyms.hasBadge)
        return nil
      end
      if not (vm and world and gym) then return nil end
      OrangeGyms.noteRed(save, world.events)
      local env = {
        save = world.game and world.game.save,
        text = game.data.gen2Text,
        aborted = function() return vm.aborted and true or false end,
        rematchOn = function() return require(ROOT .. "TrainerRematch").enabled(save) end,
        answer = function() return (vm.scriptVar or 0) ~= 0 end,
        setEvent = function(n) if world.events then world.events:set(n, true) end end,
        classIndex = function(id)
          local t = game.data.gen2Trainers or game.data.trainers
          local c = t and t.classes and t.classes[id]
          return c and c.index
        end,
        machine = function(move) return OrangeGyms.machineFor(opts.machines, move) end,
        -- An item by the engine's index: a row without `args`, which
        -- ScriptLink leaves unrenumbered (as TreeMallet.lua gives).
        giveItem = function(id, quantity)
          local items = game.data.items
          local def = items and items[id]
          if not (def and def.index) then return false end
          link.call(next, ctx, "verbosegiveitem", { def.index, quantity },
            { op = "verbosegiveitem", item = def.index, quantity = quantity })
          return true
        end,
        badgeSfx = badgeSfx,
      }
      if cmd.what == "statue" then
        OrangeGyms.statueScene(gym, run, env)
      else
        OrangeGyms.leaderScene(gym, run, env)
      end
      return nil
    end
  end
  -- Red beaten opens the rematches for good: noted on every map entered
  -- (the battle ends with a map reload), as Polished clears the event again.
  if mod.events and mod.events.on then
    mod.events:on("map.entered", function()
      local world = game and game.world
      OrangeGyms.noteRed(world and world.game and world.game.save, world and world.events)
    end)
  end
  if Log then Log.say("orange gyms: %d objects, %d gyms and the champion", added, #data().gyms) end
  return added
end

return OrangeGyms
