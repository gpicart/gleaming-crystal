-- Trial Isle: gpicart's roguelike island, reached by boat
-- from Vermilion.  Not in Polished Crystal 3.2.3: gpicart's earlier port's
-- Trial Isle plan; docs/dev/phase15-plan.md, criterion 8.  The
-- rules are rogue/Rules.lua, the lines rogue/Lines.lua.
--
-- * Four new maps, as OrangeGyms makes them (a routed def copied from a
--   template, `source = "cart:<template>"`):
--     CART_TRIAL_ISLE        Lucky Island's blocks with Indigo Plateau's
--                            building and its path pasted on the north
--     CART_TRIAL_ISLE_LOBBY  Battle Tower 1F's blocks: the receptionist who
--                            starts a run, the nurse, the records sign
--     CART_TRIAL_ISLE_HALL   Battle Tower Hallway's: the doors, its clerk
--     CART_TRIAL_ISLE_ROOM   Battle Tower Battle Room's: the room's people
--   The three inside maps take a variant of the tower's tileset
--   ("@cart_rogue") whose door and elevator quarters are walls: the doors
--   are read (a sign on each), never walked through.
-- * A sailor beside the Seagallop's in Vermilion's ferry gate sails there,
--   and one on the island's south shore back (the ferry's sound and fade).
-- * The run is one script from the door on: the door's line, the room (the
--   battle, the nurse, the three balls, or a ??? room: a Battle Point
--   vendor, a hard trainer, a strong wild mon, a trainee nurse, nothing),
--   the points, the next floor's hallway; or, lost, the lobby.  Nothing is
--   saved inside a room.  Floor 10 won: one of three mons at level 10, to
--   the party, the PC, or kept by the receptionist until there is room.
--   While the Pokedex lacks a Kanto or Johto starter the third is one of
--   them, with its hidden ability.
-- * The battles: the tower trainers and the wild mons through the engine's
--   own battle start (World:startBattle, as the tower's), the bosses through
--   `loadtrainer` on the leader's own class with a member of the cart's (so
--   the leader's song, AI, picture and boss rules come with it); all of
--   them BATTLETYPE_CANLOSE (no white-out), no prize money, and no items
--   without the bag (three patches, cart-seams.md).
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.Rogue"):match("^(.-)[^%.]+$")

local R = require(ROOT .. "rogue.Rules")
local L = require(ROOT .. "rogue.Lines")
local HookOrder = require(ROOT .. "HookOrder")

local Rogue = {}
Rogue.R, Rogue.L = R, L
Rogue.OP = "cart_rogue"
Rogue.PREFIX = "cart:rogue:"
Rogue.state = {}

Rogue.ISLE, Rogue.LOBBY = "CART_TRIAL_ISLE", "CART_TRIAL_ISLE_LOBBY"
Rogue.HALL, Rogue.ROOM = "CART_TRIAL_ISLE_HALL", "CART_TRIAL_ISLE_ROOM"
Rogue.GATE = "SEAGALLOP_FERRY_VERMILION_GATE"
-- The isle's name on its map sign (and wherever the current map's place is
-- named).  Its maps keep Vermilion City's landmark (the town map, a
-- caught Pokemon's place), so without it the sign read "Vermilion City"
-- (gpicart 2026-11-20).
Rogue.NAME = "Trial Isle"
Rogue.TILESET = "TILESET_BATTLE_TOWER_INSIDE"
Rogue.VARIANT = "TILESET_BATTLE_TOWER_INSIDE@cart_rogue"
Rogue.COLL_WALL = 0x07

-- The maps: their template, numbers (free in Polished's groups) and what
-- goes on them.  Cells are map cells (x, y).
Rogue.MAPS = {
  { id = "CART_TRIAL_ISLE", template = "LUCKY_ISLAND", group = 17, number = 40,
    -- Indigo Plateau's building (blocks 3-8 of rows 0-2) and the path in
    -- front (blocks 4-7 of row 3), on the island's north.
    pastes = { { from = "INDIGO_PLATEAU", x = 3, y = 0, w = 6, h = 3, toX = 14, toY = 4 },
      { from = "INDIGO_PLATEAU", x = 4, y = 3, w = 4, h = 1, toX = 15, toY = 7 } },
    warps = { { x = 33, y = 13, to = "CART_TRIAL_ISLE_LOBBY", warp = 1 },
      { x = 34, y = 13, to = "CART_TRIAL_ISLE_LOBBY", warp = 2 } } },
  { id = "CART_TRIAL_ISLE_LOBBY", template = "BATTLE_TOWER_1F", group = 9, number = 40,
    -- The two front doors out; the elevator and the stairs are gone.
    keepWarps = 2, exit = { "CART_TRIAL_ISLE", 1 }, exits = { 1, 2 } },
  { id = "CART_TRIAL_ISLE_HALL", template = "BATTLE_TOWER_HALLWAY", group = 9, number = 41,
    keepWarps = 0 },
  -- The room runs on entry and is left by script; its carpet leads to the
  -- lobby only if a script ever left the player there (a run left that way
  -- counts as quit).
  { id = "CART_TRIAL_ISLE_ROOM", template = "BATTLE_TOWER_BATTLE_ROOM", group = 9, number = 42,
    exit = { "CART_TRIAL_ISLE_LOBBY", 1 } },
}

-- Where people stand and the player lands.
Rogue.AT = {
  -- Back from the isle the player lands where Polished's Seagallop lands
  -- (its gate's scene 1 walks them up from the pier).
  gateLanding = { 6, 5 },
  isleSailor = { 35, 28, "up" }, isleLanding = { 35, 27 }, isleSign = { 35, 15 },
  receptionist = { 10, 7, "down" }, nurse = { 6, 8, "down" }, records = { 9, 7 },
  lobbyLanding = { 10, 8 },
  clerk = { 12, 1, "down" }, hallLanding = { 11, 2 },
  roomLanding = { 4, 6 }, opponent = { 4, 2, "down" },
  -- The room's top door (Battle Tower's own opponent stands there in
  -- Crystal): the opponent comes in from it and leaves by it.
  door = { 4, 0 },
  balls = { { 2, 3 }, { 4, 3 }, { 6, 3 } },
}
-- Every door of the hallway's top row; R.DOOR_X are the ones that open.
Rogue.DOOR_CELLS = { 1, 3, 5, 7, 9, 13, 15, 17, 19, 21 }
-- The cells the variant tileset walls up: the hallway's doors, its elevator
-- and its bottom row's stair quarters; the lobby's elevator and stairs; the
-- room's top door (the same block as the lobby's elevator).
Rogue.WALLS = {
  CART_TRIAL_ISLE_HALL = { { 5, 0 }, { 11, 1 }, { 1, 3 } },
  CART_TRIAL_ISLE_LOBBY = { { 10, 0 }, { 0, 7 } },
}
-- The room's people: their object numbers and the flags that hide them.
Rogue.FIRST_EVENT = 4100
Rogue.OPPONENT, Rogue.BALL1 = 1, 2
-- The room seen before anything happens in it (gpicart 2026-12-07: "not a
-- white screen and then the battle"; docs/dev/trial-isle-entrance-plan.md):
-- after a warp the scene waits for the fade-in (at most ARRIVAL_MAX
-- frames), then BEAT frames of the room as it is; a boss stands BOSS_BEAT
-- frames at the mark before speaking.  The walk is `step` (0x0c) down or
-- up, the door's row to the mark's.
Rogue.ARRIVAL_MAX, Rogue.BEAT, Rogue.BOSS_BEAT = 240, 24, 30
Rogue.STEP, Rogue.STEP_END = 0x0c, 0x47
Rogue.STEP_DOWN, Rogue.STEP_UP = 0, 1
Rogue.WALK_IN, Rogue.WALK_OUT = Rogue.PREFIX .. "walkIn", Rogue.PREFIX .. "walkOut"
-- The kinds whose room has someone in it, who walks in.
Rogue.PEOPLE = { trainer = true, boss = true, hard = true, heal = true, trainee = true, vendor = true }

Rogue.BOSS_SPRITES = {
  FALKNER = "SPRITE_FALKNER", BUGSY = "SPRITE_BUGSY", WHITNEY = "SPRITE_WHITNEY", MORTY = "SPRITE_MORTY",
  CHUCK = "SPRITE_CHUCK", JASMINE = "SPRITE_JASMINE", PRYCE = "SPRITE_PRYCE", CLAIR = "SPRITE_CLAIR",
  BROCK = "SPRITE_BROCK", MISTY = "SPRITE_MISTY", LT_SURGE = "SPRITE_SURGE", ERIKA = "SPRITE_ERIKA",
  JANINE = "SPRITE_JANINE", SABRINA = "SPRITE_SABRINA", BLAINE = "SPRITE_BLAINE", BLUE = "SPRITE_BLUE",
  WILL = "SPRITE_WILL", KOGA = "SPRITE_KOGA", BRUNO = "SPRITE_BRUNO", KAREN = "SPRITE_KAREN",
  CHAMPION = "SPRITE_LANCE", RED = "SPRITE_RED",
  YELLOW = "SPRITE_YELLOW", LEAF = "SPRITE_LEAF", CAP = "SPRITE_PALMER", LASER = "SPRITE_WALKER",
}
Rogue.NURSE_SPRITE, Rogue.BALL_SPRITE = "SPRITE_NURSE", "SPRITE_BALL_CUT_TREE"
Rogue.VENDOR_SPRITE = "SPRITE_CLERK"
-- The ??? vendor's list, in the engine's marts as a BP mart past
-- GoldenrodPeople's two.
Rogue.MART = 210
-- The ferry's sound and fade (the Seagallop sailor's 54:5fde).
Rogue.FERRY_SFX, Rogue.FADE_SPECIAL = 35, 37
Rogue.HEAL_SPECIAL = 20
Rogue.VAR_BATTLETYPE, Rogue.BATTLETYPE_CANLOSE = 3, 1
Rogue.UP, Rogue.DOWN = 1, 0
Rogue.CANDY_KIND = { EXP_CANDY_S = 2, EXP_CANDY_M = 3 }
Rogue.CANDY_NAME = { EXP_CANDY_S = "Exp.Candy S", EXP_CANDY_M = "Exp.Candy M" }

local function deepcopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = deepcopy(x) end
  return out
end

function Rogue.key(what) return Rogue.PREFIX .. what end

-- {PLAYER} is the player's name when the values do not give one (the
-- text box fills it only in map text, not in a script's raw text).
function Rogue.playerName()
  local env = Rogue.state and Rogue.state.env
  local save = env and env.save and env.save()
  return save and save.player and save.player.name or nil
end

function Rogue.fill(text, values)
  return (text:gsub("{(%u[%u%d]*)}", function(k)
    local v = values and values[k]
    if v == nil and k == "PLAYER" then v = Rogue.playerName() end
    if v == nil then return nil end
    return tostring(v)
  end))
end

function Rogue.isInside(mapId)
  return mapId == Rogue.LOBBY or mapId == Rogue.HALL or mapId == Rogue.ROOM
end

function Rogue.isRun(mapId)
  return mapId == Rogue.HALL or mapId == Rogue.ROOM
end

-- ------------------------------------------------------------ the maps

local function cellQuarter(def, x, y)
  local bx, by = math.floor(x / 2), math.floor(y / 2)
  return def.blocks[by * def.width + bx + 1], (y % 2) * 2 + (x % 2) + 1
end
Rogue.cellQuarter = cellQuarter

-- The tower tileset's variant: the same table with its own collision, the
-- walled quarters of Rogue.WALLS.
function Rogue.variant(tilesets, maps)
  local base = tilesets and tilesets[Rogue.TILESET]
  if type(base) ~= "table" then return nil end
  if tilesets[Rogue.VARIANT] then return tilesets[Rogue.VARIANT] end
  local v = {}
  for k, x in pairs(base) do v[k] = x end
  v.collision = deepcopy(base.collision)
  v.id = Rogue.VARIANT
  v.source = "cart:" .. Rogue.TILESET
  for mapId, cells in pairs(Rogue.WALLS) do
    local def = maps[mapId]
    for _, c in ipairs(cells) do
      local block, quarter = cellQuarter(def, c[1], c[2])
      local quad = block and v.collision[block + 1]
      if quad then quad[quarter] = Rogue.COLL_WALL end
    end
  end
  tilesets[Rogue.VARIANT] = v
  return v
end

local function paste(def, src, p)
  for y = 0, p.h - 1 do
    for x = 0, p.w - 1 do
      def.blocks[(p.toY + y) * def.width + (p.toX + x) + 1] = src.blocks[(p.y + y) * src.width + (p.x + x) + 1]
    end
  end
end

-- The four maps into `maps`, once.  Returns how many were made.
function Rogue.makeMaps(maps, tilesets)
  if type(maps) ~= "table" then return 0 end
  local OrangeGyms = require(ROOT .. "OrangeGyms")
  local made = 0
  local landmark = maps.VERMILION_CITY and maps.VERMILION_CITY.landmark
  for _, spec in ipairs(Rogue.MAPS) do
    if not maps[spec.id] and maps[spec.template] then
      local exit = spec.exit or { Rogue.ISLE, 1 }
      local def = OrangeGyms.newMap(maps, { id = spec.id, template = spec.template, group = spec.group,
        map = spec.number, landmark = landmark, exit = { map = exit[1], warp = exit[2] } })
      def.signName = Rogue.NAME
      def.blocks = deepcopy(def.blocks)
      for _, p in ipairs(spec.pastes or {}) do paste(def, maps[p.from], p) end
      if spec.keepWarps then
        for i = #def.warps, spec.keepWarps + 1, -1 do table.remove(def.warps, i) end
      end
      for i, n in ipairs(spec.exits or {}) do
        if def.warps[i] then def.warps[i].destWarp = n end
      end
      if spec.warps then
        def.warps = {}
        for i, w in ipairs(spec.warps) do
          def.warps[i] = { x = w.x, y = w.y, destMap = w.to, destWarp = w.warp }
        end
      end
      maps[spec.id] = def
      made = made + 1
    end
  end
  -- The warps' numbers, now that every map exists.
  for _, spec in ipairs(Rogue.MAPS) do
    for _, w in ipairs(maps[spec.id] and maps[spec.id].warps or {}) do
      local dest = maps[w.destMap]
      w.destGroup, w.destMapNum = dest and dest.group, dest and dest.map
    end
  end
  if made > 0 and tilesets then
    Rogue.variant(tilesets, maps)
    for _, id in ipairs({ Rogue.LOBBY, Rogue.HALL, Rogue.ROOM }) do
      maps[id].baseTileset = maps[id].baseTileset or maps[id].tileset
      maps[id].tileset = Rogue.VARIANT
    end
  end
  return made
end

local function sign(def, x, y, scriptKey, tag)
  def.bgEvents = def.bgEvents or {}
  for i = #def.bgEvents, 1, -1 do
    local b = def.bgEvents[i]
    if b.x == x and b.y == y then table.remove(def.bgEvents, i) end
  end
  def.bgEvents[#def.bgEvents + 1] = { x = x, y = y, event = "BGEVENT_READ", kind = 0,
    scriptKey = scriptKey, cartRogue = tag }
end

local function talk(what, extra)
  local row = { op = Rogue.OP, what = what }
  for k, v in pairs(extra or {}) do row[k] = v end
  return { { op = "faceplayer" }, { op = "opentext" }, row, { op = "closetext" }, { op = "end" } }
end

local function read(what, extra)
  local row = { op = Rogue.OP, what = what }
  for k, v in pairs(extra or {}) do row[k] = v end
  return { { op = "opentext" }, row, { op = "closetext" }, { op = "end" } }
end

-- ------------------------------------------------------------ the ferry

-- Trial Isle is one more stop of Polished's Seagallop sailor in Vermilion's
-- ferry gate (gpicart 2026-12-07: one sailor, not two).  His script is
-- Polished's; the cart takes over its router (the `checkkeyitem` ladder after
-- the OrangeTicket gift) when Trial Isle is offered (EXTRAS on): one menu of
-- the places the player can sail to, each into Polished's own question and
-- departure.  With EXTRAS off the router is Polished's as it was.
Rogue.FERRY = {
  { map = "SEAGALLOP_FERRY_SHAMOUTI_GATE", item = "ORANGETICKET", label = "Shamouti Isle" },
  { map = "SEAGALLOP_FERRY_NAVEL_GATE", item = "MYSTICTICKET", label = "Navel Rock" },
  { map = "FARAWAY_ISLAND_SOUTH", item = "OLD_SEA_MAP", label = "Faraway Isle" },
}
Rogue.FERRY_TRIAL, Rogue.FERRY_CANCEL = #Rogue.FERRY + 1, #Rogue.FERRY + 2
Rogue.FERRY_TRIAL_LABEL, Rogue.FERRY_CANCEL_LABEL = "Trial Isle", "Cancel"
Rogue.ferryKeys = nil

-- The places on the menu (Rogue.FERRY's rows and Trial Isle), from the key
-- items the player has; nil when Trial Isle is not offered.
function Rogue.ferryChoices(hasItem, extras)
  if not extras then return nil end
  local list = {}
  for i, row in ipairs(Rogue.FERRY) do
    if hasItem(row.item) then list[#list + 1] = { value = i, label = row.label } end
  end
  list[#list + 1] = { value = Rogue.FERRY_TRIAL, label = Rogue.FERRY_TRIAL_LABEL }
  return list
end

-- The scripts reachable from `key`, each once.
local function reachable(scripts, key)
  local seen, order, queue = {}, {}, { key }
  while #queue > 0 do
    local k = table.remove(queue, 1)
    local list = scripts[k]
    if type(k) == "string" and not seen[k] and type(list) == "table" then
      seen[k] = true
      order[#order + 1] = k
      for _, cmd in ipairs(list) do
        if type(cmd) == "table" and type(cmd.script) == "string" then queue[#queue + 1] = cmd.script end
      end
    end
  end
  return order
end

-- Polished's pieces of the sailor's script: his router, each place's
-- question (the script that asks and then warps there), the departure and
-- the refusal.  nil when the script is not the one the cart knows.
function Rogue.ferryParts(maps, scripts)
  local gate = maps and maps[Rogue.GATE]
  if not (gate and scripts) then return nil end
  local main
  for _, o in ipairs(gate.objects or {}) do
    if o.sprite == "SPRITE_SAILOR" and not o.cartRogue and o.scriptKey then main = o.scriptKey break end
  end
  local list = main and scripts[main]
  if type(list) ~= "table" then return nil end
  local router
  for _, cmd in ipairs(list) do
    if cmd.op == "continue" or cmd.op == "iftruefwd" then router = cmd.script end
  end
  if not (router and type(scripts[router]) == "table") then return nil end
  local parts = { main = main, router = router, ask = {} }
  for _, k in ipairs(reachable(scripts, router)) do
    local rows = scripts[k]
    if rows[1] and rows[1].op == "writetext" then
      for _, cmd in ipairs(rows) do
        if cmd.op == "warp" and cmd.mapName then parts.ask[cmd.mapName] = parts.ask[cmd.mapName] or k end
        if cmd.op == "scall" then parts.departure = parts.departure or cmd.script end
        if cmd.op == "iffalsefwd" or cmd.op == "iffalse" then parts.refused = parts.refused or cmd.script end
      end
    end
  end
  for _, row in ipairs(Rogue.FERRY) do
    if not parts.ask[row.map] then return nil end
  end
  if not (parts.departure and parts.refused) then return nil end
  return parts
end

function Rogue.installFerry(maps, scripts, text)
  if not scripts then return false end
  local isle = maps and maps[Rogue.ISLE]
  local parts = Rogue.ferryParts(maps, scripts)
  if not (parts and isle and isle.group and isle.map) then return false end
  local original = Rogue.key("ferry:polished")
  if scripts[parts.router][1] and scripts[parts.router][1].op == Rogue.OP then return true end
  scripts[original] = scripts[parts.router]
  local rows = { { op = Rogue.OP, what = "ferry" } }
  for i, row in ipairs(Rogue.FERRY) do
    rows[#rows + 1] = { op = "ifequal", value = i, script = parts.ask[row.map] }
  end
  rows[#rows + 1] = { op = "ifequal", value = Rogue.FERRY_TRIAL, script = Rogue.key("ferry:trial") }
  rows[#rows + 1] = { op = "ifequal", value = Rogue.FERRY_CANCEL, script = parts.refused }
  rows[#rows + 1] = { op = "sjump", script = original }
  scripts[parts.router] = rows
  local at = Rogue.AT.isleLanding
  scripts[Rogue.key("ferry:trial")] = {
    { op = "writetext", text = Rogue.key("ferry:trial") },
    { op = "yesorno" },
    { op = "iffalse", script = parts.refused },
    { op = "scall", script = parts.departure },
    { op = "warpfacing", facing = Rogue.DOWN, group = isle.group, map = isle.map, x = at[1], y = at[2] },
    { op = "end" },
  }
  if text then text[Rogue.key("ferry:trial")] = L.sail .. "{DONE}" end
  Rogue.ferryKeys = parts
  return true
end

-- Everything, once: the maps, the people, the signs and the doors, their
-- scripts, and the lines the battles read by key.  Returns how many
-- objects went in.
function Rogue.install(maps, scripts, text, sprites, tilesets)
  if type(maps) ~= "table" then return 0 end
  Rogue.makeMaps(maps, tilesets)
  local OrangeGyms = require(ROOT .. "OrangeGyms")
  local object = OrangeGyms.object
  local added = 0
  local function person(mapId, at, sprite, what, extra)
    local def = maps[mapId]
    if not def then return nil end
    def.objects = def.objects or {}
    for i, o in ipairs(def.objects) do if o.cartRogue == what then return i end end
    local index = #def.objects + 1
    local fields = { scriptKey = Rogue.key(what), cartRogue = what }
    for k, v in pairs(extra or {}) do fields[k] = v end
    def.objects[index] = object(index, at[1], at[2], sprite, at[3] or "down", sprites, fields)
    added = added + 1
    return index
  end
  local A = Rogue.AT
  person(Rogue.ISLE, A.isleSailor, "SPRITE_SAILOR", "sailBack")
  person(Rogue.LOBBY, A.receptionist, "SPRITE_RECEPTIONIST", "receptionist")
  person(Rogue.LOBBY, A.nurse, Rogue.NURSE_SPRITE, "nurse")
  person(Rogue.HALL, A.clerk, "SPRITE_RECEPTIONIST", "clerk")
  -- The room's people, hidden by their flags until a room shows them.
  person(Rogue.ROOM, A.opponent, Rogue.NURSE_SPRITE, "opponent",
    { eventFlag = Rogue.FIRST_EVENT, scriptKey = nil })
  for i, at in ipairs(A.balls) do
    person(Rogue.ROOM, at, Rogue.BALL_SPRITE, "ball" .. i, { eventFlag = Rogue.FIRST_EVENT + i, scriptKey = nil })
  end
  if maps[Rogue.ISLE] then sign(maps[Rogue.ISLE], A.isleSign[1], A.isleSign[2], Rogue.key("sign"), "sign") end
  if maps[Rogue.LOBBY] then sign(maps[Rogue.LOBBY], A.records[1], A.records[2], Rogue.key("records"), "records") end
  if maps[Rogue.HALL] then
    for _, x in ipairs(Rogue.DOOR_CELLS) do
      sign(maps[Rogue.HALL], x, 0, Rogue.key("door:" .. x), "door:" .. x)
    end
  end
  if scripts then
    scripts[Rogue.key("sailBack")] = talk("sailBack")
    scripts[Rogue.key("receptionist")] = talk("receptionist")
    scripts[Rogue.key("nurse")] = talk("nurse")
    scripts[Rogue.key("clerk")] = talk("clerk")
    scripts[Rogue.key("sign")] = { { op = "jumptext", text = Rogue.key("sign") } }
    scripts[Rogue.key("records")] = read("records")
    for _, x in ipairs(Rogue.DOOR_CELLS) do scripts[Rogue.key("door:" .. x)] = read("door", { x = x }) end
  end
  Rogue.installFerry(maps, scripts, text)
  if text then
    text[Rogue.key("sign")] = L.sign .. "{DONE}"
    text[Rogue.key("lost")] = L.lost .. "{DONE}"
    text[Rogue.key("bossWin")] = L.bossWin .. "{DONE}"
    for class, lines in pairs(L.bosses) do text[Rogue.key("bossWin:" .. class)] = lines[2] .. "{DONE}" end
  end
  return added
end

-- ------------------------------------------------------------ the scenes

-- The VM side, so the scenes can run on a fake: `vm` (showRaw, the yields),
-- `run(op, row)` one script row through the link, `env` the game.
local function S() return require("src.script.gen2.Specials").shared end

local function show(vm, text, values)
  vm:showRaw(Rogue.fill(text, values))
end

local function yesNo(vm, text, values)
  S().showRawHeld(vm, Rogue.fill(text, values))
  return coroutine.yield({ kind = "yesorno" }) and true or false
end

local function ferry(run)
  run("closetext", {})
  run("playsound", { id = Rogue.FERRY_SFX, args = { Rogue.FERRY_SFX } })
  run("special", { special = "FadeOutPalettes", id = Rogue.FADE_SPECIAL, args = { Rogue.FADE_SPECIAL } })
  run("waitsfx", {})
end

-- After the warp nothing is said until the map is on screen: the script
-- runs on through the warp's fade-in, so a line after it was drawn over
-- the white (env.arrive waits for it).
local function warp(run, env, mapId, at, facing)
  local def = env.maps()[mapId]
  run("closetext", {})
  run("warpfacing", { facing = facing or Rogue.DOWN, group = def.group, map = def.map, x = at[1], y = at[2] })
  if env.arrive then env.arrive() end
end
Rogue.warp = warp

function Rogue.canFight(party)
  for _, mon in ipairs(party or {}) do
    if type(mon) == "table" and not mon.isEgg and (mon.hp == nil or mon.hp > 0) then return true end
  end
  return false
end

function Rogue.doorsText(state)
  local doors = state.doors or {}
  if #doors == 1 then return L.doors1 end
  return Rogue.fill(L.doors3, { D1 = R.LABELS[doors[1]], D2 = R.LABELS[doors[2]], D3 = R.LABELS[doors[3]] })
end

function Rogue.hallIntro(vm, state)
  show(vm, L.floor .. "\f" .. Rogue.doorsText(state), { N = state.floor })
end

-- The Seagallop sailor's menu: its row's value (Rogue.FERRY's index,
-- Rogue.FERRY_TRIAL or Rogue.FERRY_CANCEL) into hScriptVar for the router's
-- `ifequal`s; 0 (Polished's own router) when Trial Isle is not offered.
function Rogue.ferryScene(vm, _run, env)
  local list = Rogue.ferryChoices(env.hasKeyItem, env.extras())
  if not list then vm.scriptVar = 0 return end
  if #list == 1 then vm.scriptVar = list[1].value return end
  local labels = {}
  for i, row in ipairs(list) do labels[i] = row.label end
  labels[#labels + 1] = Rogue.FERRY_CANCEL_LABEL
  local choice = env.menu(vm, L.ferryAsk, labels)
  vm.scriptVar = list[choice] and list[choice].value or Rogue.FERRY_CANCEL
end

-- Back to Vermilion the way the Seagallop comes in: the gate's scene 1
-- walks the player up from the pier.
function Rogue.sailBackScene(vm, run, env)
  if not yesNo(vm, L.sailBack) then return show(vm, L.sailNo) end
  ferry(run)
  local gate = env.maps()[Rogue.GATE]
  if gate then run("setmapscene", { group = gate.group, map = gate.map, scene = 1 }) end
  warp(run, env, Rogue.GATE, Rogue.AT.gateLanding, Rogue.UP)
end

function Rogue.nurseScene(vm, _run_, env)
  if not yesNo(vm, L.nurse) then return show(vm, L.nurseNo) end
  env.heal()
  show(vm, L.nurseDone)
end

function Rogue.recordsScene(vm, _run, env)
  local s = R.state(env.save())
  show(vm, L.records, { BEST = s.best, RUNS = s.runs, WINS = s.wins, NOBAG = s.noBag, MOSTBP = s.mostBp })
end

-- The run over, back in the lobby healed, the line of how far it went.
local function backToLobby(vm, run, env, how)
  local save = env.save()
  local s = R.finish(save, how)
  env.heal()
  warp(run, env, Rogue.LOBBY, Rogue.AT.lobbyLanding, Rogue.UP)
  local last = s.last or { floor = s.floor, bp = s.bp }
  if how == "won" then show(vm, L.won) else show(vm, L.over, { N = last.floor }) end
  show(vm, L.overBp, { BP = last.bp or 0 })
  return how
end
Rogue.backToLobby = backToLobby

function Rogue.receptionistScene(vm, run, env)
  local save = env.save()
  if R.state(save).prize then
    show(vm, L.prizeWait)
    if Rogue.prizeScene(vm, env) == "kept" then return "kept" end
  end
  show(vm, L.hello)
  if not yesNo(vm, L.ask) then return show(vm, L.helloNo) end
  if not Rogue.canFight(save.party) then return show(vm, L.noMon) end
  local bag = yesNo(vm, L.askBag)
  show(vm, bag and L.bagYes or L.bagNo)
  env.heal()
  local s = R.start(save, bag, env.seed())
  show(vm, L.go)
  warp(run, env, Rogue.HALL, Rogue.AT.hallLanding, Rogue.UP)
  Rogue.hallIntro(vm, s)
  return "started"
end

function Rogue.clerkScene(vm, run, env)
  local save = env.save()
  if not R.active(save) then
    -- A hallway with no run (nothing should leave one): the way out.
    warp(run, env, Rogue.LOBBY, Rogue.AT.lobbyLanding, Rogue.UP)
    return "out"
  end
  local s = R.state(save)
  Rogue.hallIntro(vm, s)
  if not yesNo(vm, L.quit) then return show(vm, L.stay) end
  show(vm, L.quitKeep)
  return backToLobby(vm, run, env, "quit")
end

-- The room's people for a room of `kind`: the balls shown or hidden by
-- their flags, the opponent dressed.  `sprite` for a trainer or a boss.
-- The opponent is never there on arrival: he walks in (Rogue.walkIn).
function Rogue.dressRoom(env, kind, sprite)
  local def = env.maps()[Rogue.ROOM]
  local opp = def and def.objects[Rogue.OPPONENT]
  env.setEvent(Rogue.FIRST_EVENT, true)
  for i = 1, 3 do env.setEvent(Rogue.FIRST_EVENT + i, kind ~= "item") end
  if opp then
    local name = (kind == "heal" or kind == "trainee") and Rogue.NURSE_SPRITE
      or kind == "vendor" and Rogue.VENDOR_SPRITE or sprite or Rogue.NURSE_SPRITE
    local s = env.sprites()[name]
    opp.sprite = name
    opp.spriteId = s and s.index or opp.spriteId
    opp.palette = s and s.palette or opp.palette
    opp.paletteId = s and s.paletteId or opp.paletteId
    opp.x, opp.y = Rogue.AT.opponent[1], Rogue.AT.opponent[2]
  end
end

-- The rows from the door down to the mark, as `step`s in `dir`.
function Rogue.walkBytes(dir)
  local out = {}
  for i = 1, Rogue.AT.opponent[2] - Rogue.AT.door[2] do out[i] = Rogue.STEP + dir end
  out[#out + 1] = Rogue.STEP_END
  return out
end

-- Someone comes in by the room's top door (object `obj`) and walks down to
-- the mark, facing the player; `pause` frames there before a word.  The
-- annex's rooms (Annex.lua) are the same room and walk theirs the same way.
function Rogue.personIn(vm, run, env, obj, pause)
  if env.moveTo then env.moveTo(obj, Rogue.AT.door) end
  run("appear", { object = obj, args = { obj } })
  if env.setMovement then env.setMovement(Rogue.WALK_IN, Rogue.walkBytes(Rogue.STEP_DOWN), vm) end
  run("applymovement", { object = obj, movement = Rogue.WALK_IN, args = { obj } })
  -- His place is the mark again (a battle's `reloadmap` puts him there).
  if env.moveTo then env.moveTo(obj, Rogue.AT.opponent) end
  if pause and pause > 0 and env.wait then env.wait(vm, pause) end
end

-- ...and back out by the door.
function Rogue.personOut(vm, run, env, obj)
  if env.setMovement then env.setMovement(Rogue.WALK_OUT, Rogue.walkBytes(Rogue.STEP_UP), vm) end
  run("applymovement", { object = obj, movement = Rogue.WALK_OUT, args = { obj } })
  run("disappear", { object = obj, args = { obj } })
  if env.moveTo then env.moveTo(obj, Rogue.AT.opponent) end
end

-- The room's person walks in; a boss stands a moment first.
function Rogue.walkIn(vm, run, env, plan)
  if not Rogue.PEOPLE[plan.kind] then return end
  Rogue.personIn(vm, run, env, Rogue.OPPONENT, plan.kind == "boss" and Rogue.BOSS_BEAT or 0)
end

-- After a battle won, back out by the door.
function Rogue.walkOut(vm, run, env, plan)
  if not Rogue.PEOPLE[plan.kind] then return end
  Rogue.personOut(vm, run, env, Rogue.OPPONENT)
end

-- What the room holds, rolled from the seed before the player walks in.
-- `kind` is the door's, or for a ??? door what it holds.
function Rogue.roomPlan(env, state, kind)
  local floor, seed = state.floor, state.seed
  local plan = { kind = kind, floor = floor }
  if kind == "trainer" or kind == "hard" then
    local data = env.tower()
    local n = data and #data.trainers or 0
    if n > 0 then
      plan.index = R.trainerPick(seed, floor, n)
      plan.trainer = data.trainers[plan.index + 1]
      plan.sprite = (data.classSprites or {})[plan.trainer.class]
    end
  elseif kind == "boss" then
    plan.class = R.bossPick(seed, floor)
    plan.sprite = Rogue.BOSS_SPRITES[plan.class]
  elseif kind == "wild" or kind == "strong" then
    plan.pick = R.wildPick(env.wildPool(), seed, floor)
  elseif kind == "item" then
    plan.items = R.itemChoices(seed, floor)
  end
  return plan
end

function Rogue.doorScene(vm, run, env, x)
  local save = env.save()
  if not R.active(save) then return show(vm, L.shut) end
  local s = R.state(save)
  local index, kind = R.doorAt(s, x)
  if not index then return show(vm, L.shut) end
  if not yesNo(vm, L.door, { KIND = R.LABELS[kind] }) then return "stay" end
  local room = R.enter(save, index)
  local plan = Rogue.roomPlan(env, s, room.mystery or kind)
  plan.door = kind
  Rogue.dressRoom(env, plan.kind, plan.sprite)
  warp(run, env, Rogue.ROOM, Rogue.AT.roomLanding, Rogue.UP)
  return Rogue.roomScene(vm, run, env, plan)
end

-- The item room: the three balls' items in a menu, one taken.
function Rogue.itemName(env, id)
  return Rogue.CANDY_NAME[id] or env.itemName(id) or id
end

function Rogue.takeItem(vm, env, id)
  local name = Rogue.itemName(env, id)
  local kind = Rogue.CANDY_KIND[id]
  local ok
  if kind then ok = env.giveCandy(kind) else ok = env.giveItem(id) end
  if not ok then return show(vm, L.full) end
  show(vm, kind and L.candy or L.got, { ITEM = name })
end

-- The trainee nurse: one mon of the party, chosen, healed.
function Rogue.traineeScene(vm, env)
  local party = env.save().party or {}
  show(vm, L.trainee)
  local labels, slots = {}, {}
  for i, mon in ipairs(party) do
    if type(mon) == "table" and not mon.isEgg then
      labels[#labels + 1] = env.monName(mon)
      slots[#slots + 1] = i
    end
  end
  if #slots == 0 then return end
  local choice = env.menu(vm, L.traineeAsk, labels)
  if choice < 1 or choice > #slots then choice = 1 end
  local mon = party[slots[choice]]
  env.heal(mon)
  show(vm, L.traineeDone, { MON = labels[choice] })
end

-- Floor 10's prize: one of the three, to the party, the PC, or kept.
function Rogue.prizeScene(vm, env)
  local save = env.save()
  local s = R.state(save)
  local choices = s.prizeChoices or {}
  if not s.prize or #choices == 0 then return nil end
  local labels = {}
  for i, id in ipairs(choices) do labels[i] = env.speciesName(id) end
  local choice = env.menu(vm, L.prize, labels)
  if choice < 1 or choice > #choices then choice = 1 end
  local where, prize = env.givePrize(vm, choices[choice], R.PRIZE_LEVEL)
  if not where then
    show(vm, L.prizeKeep)
    return "kept"
  end
  R.prizeTaken(save)
  show(vm, L.prizeGot, { MON = labels[choice] })
  if where == "box" then
    local line = prize and env.boxLine and env.boxLine(prize)
    if line and vm.showRaw then vm:showRaw(line) else show(vm, L.prizeBox, { MON = labels[choice] }) end
  end
  return where
end

function Rogue.roomScene(vm, run, env, plan)
  local save = env.save()
  local s = R.state(save)
  local result
  -- The room as it is for a beat, then whoever is in it walks in.
  if env.wait then env.wait(vm, Rogue.BEAT) end
  Rogue.walkIn(vm, run, env, plan)
  if plan.kind == "heal" then
    show(vm, L.heal)
    env.heal()
    show(vm, L.nurseDone)
    result = "cleared"
  elseif plan.kind == "trainee" then
    Rogue.traineeScene(vm, env)
    result = "cleared"
  elseif plan.kind == "empty" then
    show(vm, L.empty)
    result = "cleared"
  elseif plan.kind == "vendor" then
    show(vm, L.vendor)
    env.vendor(run)
    result = "cleared"
  elseif plan.kind == "item" then
    local labels = {}
    for i, id in ipairs(plan.items) do labels[i] = Rogue.itemName(env, id) end
    local choice = env.menu(vm, L.balls, labels)
    if choice < 1 or choice > #plan.items then choice = 1 end
    Rogue.takeItem(vm, env, plan.items[choice])
    result = "cleared"
  else
    Rogue.state.noPrize = true
    Rogue.state.noItems = not s.bag
    local ok, outcome = pcall(Rogue.battle, vm, run, env, plan, s)
    Rogue.state.noPrize, Rogue.state.noItems = false, false
    if not ok then error(outcome, 0) end
    if outcome == "aborted" then return "aborted" end
    result = R.outcome(outcome)
  end
  if result == "lose" then
    if plan.kind == "wild" or plan.kind == "strong" then show(vm, L.lost) end
    return backToLobby(vm, run, env, "lost")
  end
  if result == "win" then
    Rogue.walkOut(vm, run, env, plan)
    local points = R.points(plan.kind, s.floor, s.bag)
    R.pay(save, points)
    show(vm, L.bp, { BP = points })
  end
  if R.cleared(save, env.knownSpecies, env.missingSpecies) == "won" then
    local last = s.last or {}
    env.heal()
    warp(run, env, Rogue.LOBBY, Rogue.AT.lobbyLanding, Rogue.UP)
    show(vm, L.won)
    show(vm, L.overBp, { BP = last.bp or 0 })
    Rogue.prizeScene(vm, env)
    return "won"
  end
  warp(run, env, Rogue.HALL, Rogue.AT.hallLanding, Rogue.UP)
  Rogue.hallIntro(vm, s)
  return result
end

-- The room's battle; the engine's outcome ("win", "lose", "run", ...), or
-- "aborted".
function Rogue.battle(vm, run, env, plan, s)
  local ref = R.reference(env.save().party)
  local floor = s.floor
  if plan.kind == "trainer" then
    local level = R.trainerLevel(ref, floor)
    return env.towerBattle(vm, plan, level, R.partySize(floor), R.tier(floor), R.evs(floor))
  elseif plan.kind == "hard" then
    show(vm, L.hard)
    local level = R.trainerLevel(ref, floor)
    return env.towerBattle(vm, plan, level, R.hardSize(floor), R.hardTier(floor), R.hardEvs(floor))
  elseif plan.kind == "wild" or plan.kind == "strong" then
    if not plan.pick then return "win" end
    show(vm, plan.kind == "strong" and L.strong or L.wild)
    local level = plan.kind == "strong" and R.strongLevel(ref, floor) or R.wildLevel(ref, floor)
    local species = env.evolve(plan.pick.species, plan.pick.level, level)
    return env.wildBattle(vm, species, level)
  end
  -- The boss: his team at the floor's level on his own class.
  local member, index = env.bossMember(plan.class, R.bossLevel(ref, floor))
  if not member then return "win" end
  local own = L.bosses[plan.class]
  show(vm, own and own[1] or L.boss)
  run("winlosstext",
    { winText = Rogue.key(own and ("bossWin:" .. plan.class) or "bossWin"), lossText = Rogue.key("lost") })
  run("setlasttalked", { object = Rogue.OPPONENT, args = { Rogue.OPPONENT } })
  run("loadtrainer", { class = index, member = member, args = { index, member } })
  run("loadvar", { args = { Rogue.VAR_BATTLETYPE, Rogue.BATTLETYPE_CANLOSE } })
  run("startbattle", {})
  if env.aborted() then return "aborted" end
  local outcome = vm.battleOutcome
  run("reloadmap", {})
  return outcome
end

-- ------------------------------------------------------------ the game

-- The game's side of the scenes.
-- The scenes' menus and battles, on `env`.
function Rogue.envBattles(env, K)
  local T, game, data = K.T, K.game, K.data
  local Mon, EngineSpecials = K.Mon, K.EngineSpecials
  -- A menu over the standing text; the row (1-based), 0 on B.
  function env.menu(vm, text, labels)
    local g = game()
    local w = g and g.world
    local width = 0
    for _, label in ipairs(labels) do width = math.max(width, #label) end
    local header = { top = 0, left = 19 - width - 2, right = 19, bottom = #labels * 2 + 1,
      dataFlags = 0x80, items = labels }
    if not (g and g.stack and w and w.openScriptMenu) then
      S().showRawHeld(vm, text)
      return coroutine.yield({ kind = "menu", style = "vertical", header = header }) or 0
    end
    return EngineSpecials.block(vm, function(done)
      local TextBox = require("src.render.TextBox")
      local box = TextBox.new(g, text, nil, { instant = true, stay = {} })
      g.stack:push(box)
      w.lastText = text
      w:openScriptMenu(header, "vertical", function(index)
        if g.stack:top() == box then g.stack:pop() end
        done(index or 0)
      end)
    end) or 0
  end
  -- A tower trainer's battle at the floor's level.
  function env.towerBattle(vm, plan, level, size, tier, evs)
    local tower = env.tower()
    local trainer = plan.trainer
    if not (tower and trainer) then return "win" end
    local s = R.state(env.save())
    local picks = R.setPicks(tower.tiers or {}, s.seed, s.floor, size, tier)
    local foes = T.buildSets(data(), picks, level, evs)
    if #foes == 0 then return "win" end
    local romText = Rogue.state.romText or {}
    local rand = R.rng(s.seed, s.floor, 7)
    local _, count = T.lineLabel(tower, trainer.class, 1, 0)
    local line = rand(math.max(1, count or 1))
    local greeting = romText[T.lineLabel(tower, trainer.class, 1, line) or ""]
    if greeting then vm:showRaw(greeting) end
    local classes = data().trainers and data().trainers.classes or {}
    local class = classes[trainer.class] or {}
    local className = class.name or trainer.class
    local world = game().world
    return EngineSpecials.block(vm, function(done)
      world:startBattle({
        battleType = Rogue.BATTLETYPE_CANLOSE,
        trainer = {
          class = class.index, classId = trainer.class, memberId = "TRIAL_ISLE",
          name = className .. " " .. trainer.name, trainerName = trainer.name, className = className,
          party = foes, baseMoney = 0, attributes = class.attributes, items = {},
          winText = romText[T.lineLabel(tower, trainer.class, 3, line) or ""],
          lossText = L.lost,
        },
      }, function(result) done(result or "lose") end)
    end)
  end
  function env.wildBattle(vm, species, level)
    local mon = Mon.new(data(), species, level, { wild = true })
    if not mon then return "win" end
    local world = game().world
    return EngineSpecials.block(vm, function(done)
      world:startBattle({ wild = mon, battleType = Rogue.BATTLETYPE_CANLOSE },
        function(result) done(result or "lose") end)
    end)
  end
  -- The boss's member on his own class: his rematch rows (or his only
  -- ones) at `target`.  Returns the member and the class's index.
  function env.bossMember(classId, target)
    local classes = data().trainers and data().trainers.classes or {}
    local class = classes[classId]
    if not (class and class.trainers) then return nil end
    local source = class.trainers[2] or class.trainers[1]
    -- Cap's and Laser's classes (Rivals.lua) hold every battle of theirs:
    -- the latest of their biggest teams (the summit's are three each).
    local okR, Rivals = pcall(require, ROOT .. "Rivals")
    local isRival = false
    for _, r in ipairs(okR and Rivals.list() or {}) do if r.class == classId then isRival = true end end
    if isRival then
      local best, size = nil, 0
      for m = 1, #class.trainers do
        local tr = class.trainers[m]
        local n = type(tr) == "table" and not tr.cartRogue and #(tr.party or {}) or 0
        if n >= size and n > 0 then best, size = tr, n end
      end
      source = best or source
    end
    if not source then return nil end
    local member
    for m, tr in pairs(class.trainers) do if type(tr) == "table" and tr.cartRogue then member = m end end
    member = member or (#class.trainers + 1)
    class.trainers[member] = {
      id = classId .. "_ROGUE", index = member, name = source.name, cartRogue = true,
      trainerType = "TRAINERTYPE_ITEM_MOVES",
      party = R.bossParty(source.party, target, function(species, from, to, item)
        return env.evolve(species, from, to, item)
      end),
    }
    return member, class.index
  end
end

function Rogue.env(mod, _link, T)
  local Items = require(ROOT .. "Items")
  local Mon = require("src.battle.gen2.Mon")
  local Scaling = require(ROOT .. "battle.Scaling")
  local EngineSpecials = require("src.script.gen2.Specials")
  local function game() return mod.game end
  local function data() return game() and game().data or {} end
  local env = {}
  local pool
  function env.save() return game().save end
  function env.hasKeyItem(name)
    local inventory = env.save() and env.save().inventory
    local id = Items.engineId and Items.engineId(name) or name
    return type(inventory) == "table" and (tonumber(inventory[id] or inventory[name]) or 0) > 0
  end
  function env.extras() return require(ROOT .. "Options").extrasOn(env.save()) end
  function env.maps() return data().gen2Maps or {} end
  function env.sprites() return rawget(data(), "gen2Sprites") or data().sprites or {} end
  function env.tower() return T and T.data end
  function env.setEvent(n, value)
    local w = game() and game().world
    if w and w.events then w.events:set(n, value and true or false) end
  end
  -- The party healed, or the one mon `only`.
  function env.heal(only)
    for _, mon in ipairs(only and { only } or env.save().party or {}) do
      if type(mon) == "table" and not mon.isEgg then
        mon.hp = mon.maxHp or (mon.stats and mon.stats.hp) or mon.hp
        mon.status, mon.statusTurns = nil, nil
        for _, m in ipairs(mon.moves or {}) do if m.maxPp then m.pp = m.maxPp end end
      end
    end
  end
  function env.knownSpecies(id)
    local def = data().pokemon and data().pokemon[id]
    return type(def) == "table"
  end
  -- A species the player's Pokedex has not caught.
  function env.missingSpecies(id)
    local dex = env.save().pokedex
    local caught = type(dex) == "table" and dex.caught
    return not (type(caught) == "table" and caught[id])
  end
  function env.speciesName(id)
    local def = data().pokemon and data().pokemon[id]
    return type(def) == "table" and def.name or id
  end
  function env.monName(mon)
    return mon.nickname or env.speciesName(mon.species)
  end
  -- The prize mon at `level`: into the party through the world's own gift
  -- (the OT, the caught data, the Pokedex, the nickname's question), or with
  -- a full party into the current box or the first with room.  "party",
  -- "box", or nil with no room anywhere.
  function env.givePrize(vm, id, level)
    local g = game()
    local world = g and g.world
    local def = data().pokemon and data().pokemon[id]
    if not (world and def and def.index) then return nil end
    local save = env.save()
    save.party = save.party or {}
    local Boxes = require("src.core.gen2.Boxes")
    local full = #save.party >= Boxes.PARTY_SIZE
    local box
    if full then
      local current = math.max(1, math.min(Boxes.NUM_BOXES, math.floor(tonumber(save.currentBox) or 1)))
      if not Boxes.isFull(save, current) then box = current end
      for i = 1, Boxes.NUM_BOXES do
        if not box and not Boxes.isFull(save, i) then box = i end
      end
      if not box then return nil end
    end
    local give = vm and vm.givePokeFn or (world.scriptHooks and world.scriptHooks.givePoke)
    if not give then return nil end
    local mon = give(def.index, level, 0)
    if not mon then return nil end
    -- Its met place reads the isle's name, not its maps' landmark's.
    if type(mon) == "table" and type(mon.caught) == "table" then mon.caught.place = Rogue.NAME end
    -- A starter comes with its hidden ability.
    -- (Polished's three abilities are in the cart's species table, not the
    -- engine's row.)
    if R.STARTER[id] and type(mon) == "table" and type(mon.dvs) == "table" then
      local okI, Identity = pcall(require, ROOT .. "battle.Identity")
      local species = okI and type(Identity.state) == "table" and Identity.state.species
      local row = type(species) == "table" and species[id] or def
      if type(row.abilities) == "table" and row.abilities[3] then mon.dvs.abilitySlot = 3 end
    end
    if not full then
      EngineSpecials.askNickname(vm, mon)
      return "party"
    end
    -- The party refused it (full): the mon, stamped, goes to the box's head
    -- as a catch does.
    for i = #save.party, 1, -1 do if save.party[i] == mon then table.remove(save.party, i) end end
    table.insert(Boxes.box(save, box), 1, mon)
    Boxes.enterBox(mon, data())
    return "box", mon
  end
  -- "<MON> was sent to <BOX>." for a prize in a box.
  function env.boxLine(mon)
    return require(ROOT .. "GiftBox").lineOf(data(), env.save(), mon)
  end
  -- The ??? vendor: the BP mart of the cart's list.
  function env.vendor(run)
    local state = Items.state
    if not state then return end
    local bp
    for i, name in ipairs(state.martTypes or {}) do if name == "MARTTYPE_BP" then bp = i - 1 end end
    if not bp then return end
    run("pokemart",
      { martType = bp, martId = Rogue.MART, args = { bp, Rogue.MART % 256, math.floor(Rogue.MART / 256) } })
  end
  function env.seed()
    if love and love.math and love.math.random then return love.math.random(1, 2147483646) end
    return math.random(1, 2147483646)
  end
  function env.wildPool()
    if not pool then
      local enc = Rogue.state.encounters
      pool = R.wildPool(enc)
      local known = {}
      for _, p in ipairs(pool) do
        if data().pokemon and data().pokemon[p.species] then known[#known + 1] = p end
      end
      pool = known
    end
    return pool
  end
  function env.evolve(species, from, to, item)
    return Scaling.evolve(data().pokemon, species, from, to, { item = item })
  end
  function env.itemName(id)
    local items = data().items
    local engine = Items.engineId(id)
    local def = items and (items[engine] or items[id])
    return def and def.name
  end
  function env.giveItem(id)
    local Bag = require("src.inventory.Bag")
    return Bag.add(env.save(), Items.engineId(id), 1, data()) and true or false
  end
  function env.giveCandy(kind)
    return require(ROOT .. "CandyJar").receive(env.save(), kind, 1)
  end
  function env.aborted() return Rogue.state.vm and Rogue.state.vm.aborted and true or false end
  -- `n` frames of the scene's VM.
  function env.wait(vm, n)
    if vm and vm.waitFrames and n and n > 0 then vm:waitFrames(n) end
  end
  -- Until the warp's fade-in is over: nothing is drawn over its white.
  -- `vm` the scene's (the run's by default).
  function env.arrive(vm)
    local world = game() and game().world
    vm = vm or Rogue.state.vm
    if not (vm and vm.waitFrames and world) then return end
    for _ = 1, Rogue.ARRIVAL_MAX do
      if not (world.mapSetup or world.pendingWarp ~= nil) then return end
      vm:waitFrames(1)
    end
  end
  function env.moveTo(obj, cell)
    local world = game() and game().world
    if world and world.moveObject then world:moveObject(obj + 1, cell[1], cell[2]) end
  end
  -- A movement for `applymovement`, by name, in the VM's table.
  function env.setMovement(key, bytes, vm)
    vm = vm or Rogue.state.vm
    if vm and vm.movements then vm.movements[key] = bytes end
  end
  Rogue.envBattles(env, { T = T, game = game, data = data, Mon = Mon, EngineSpecials = EngineSpecials })
  return env
end

-- The three patches: no prize money in a run's battle, and no bag in a run
-- without it (the battle's PACK and the field bag), the Escape Rope never
-- inside the building.
function Rogue.patch(Items, Log, mod)
  local okB, Battle = Patch.require("src.battle.gen2.Battle")
  if okB and type(Battle) == "table" and Battle.awardPrizeMoney and not Battle.cartRoguePrize then
    local award = Patch.original(Battle, "awardPrizeMoney")
    Patch.wrap(Battle, "awardPrizeMoney", function(self, ...)
      if Rogue.state.noPrize then return nil end
      return award(self, ...)
    end)
    Battle.cartRoguePrize = true
  end
  local okS, BattleState = Patch.require("src.ui.gen2.BattleState")
  if okS and type(BattleState) == "table" and BattleState.openPack and not BattleState.cartRoguePack then
    local openPack = Patch.original(BattleState, "openPack")
    Patch.wrap(BattleState, "openPack", function(self, ...)
      if Rogue.state.noItems then return self:refuseMenu(L.locked) end
      return openPack(self, ...)
    end)
    BattleState.cartRoguePack = true
  end
  -- The bag's lock in the field pack, on `item.use` (it
  -- wrapped PackMenu.useSelected before), before the key items' links as
  -- the wrap was outside theirs.  SELECT's use carries no pack.
  if mod and mod.hooks and not Rogue.cartPackLink then
    Rogue.cartPackLink = true
    local Strings = require("src.core.Strings")
    mod.hooks:wrap("item.use", function(nextFn, game, battle, itemId, target, pack)
      local world = Rogue.state.world and Rogue.state.world()
      local mapId = world and world.map and world.map.id
      if not battle and pack and itemId and Rogue.isInside(mapId) then
        local save = Rogue.state.save and Rogue.state.save()
        local s = save and save.gleamingRogue
        local rope = itemId == (Items and Items.engineId("ESCAPE_ROPE") or "ESCAPE_ROPE")
        if R.itemRefused(rope and "ESCAPE_ROPE" or itemId, true, Rogue.isRun(mapId) and R.active(save),
            s and s.bag) then
          return pack:showMessage(Strings(L.locked))
        end
      end
      return nextFn(game, battle, itemId, target, pack)
    end, HookOrder.of("item.use", "Rogue"))
  end
  if Log then Log.say("trial isle: no prize money and the bag's lock patched") end
end

-- The ??? vendor's list and prices, in the marts the cart's `pokemart`
-- stages (Items.martFor).
function Rogue.vendorList(Items)
  local state = Items and Items.state
  if not (state and state.lists) then return false end
  local ids, points = {}, {}
  for i, row in ipairs(R.VENDOR) do
    local id = Items.engineId(row[1])
    ids[i] = id
    points[id] = row[2]
  end
  state.lists[Rogue.MART] = ids
  state.points = state.points or {}
  state.points[Rogue.MART] = points
  return true
end

-- World:landmarkName() (the current map's place) gives a map's own
-- `signName` when it has one: the map sign, DexNav, the snapshot.
function Rogue.patchName()
  local ok, World = pcall(require, "src.world.gen2.World")
  if not (ok and type(World) == "table" and World.landmarkName) or World.cartSignNameWrapped then return end
  local landmarkName = Patch.original(World, "landmarkName")
  Patch.wrap(World, "landmarkName", function(self, landmark, ...)
    local def = landmark == nil and self and self.map and self.map.def
    if def and def.signName then return def.signName end
    return landmarkName(self, landmark, ...)
  end)
  World.cartSignNameWrapped = true
end

-- The building a paste put on the isle, in its own colours (rogue/Colors.lua).
function Rogue.dress(d, piece)
  local pal = d.gen2Palettes and d.gen2Palettes.polished
  return require(ROOT .. "rogue.Colors").dress(d.gen2Maps[Rogue.ISLE], d.gen2Maps[piece.from], piece, pal)
end

function Rogue.apply(mod, link, cache, Items, Log)
  local game = mod.game
  local d = game and game.data
  local added = 0
  local T = require(ROOT .. "TowerChallenge")
  if d then
    added = Rogue.install(d.gen2Maps, d.gen2Scripts, d.gen2Text, rawget(d, "gen2Sprites") or d.sprites,
      rawget(d, "gen2Tilesets") or d.tilesets)
    Rogue.dress(d, Rogue.MAPS[1].pastes[1])
  end
  Rogue.state.encounters = cache and cache:data("encounters") or {}
  Rogue.state.romText = cache and cache:data("rom_text") or {}
  Rogue.state.world = function() return mod.game and mod.game.world end
  Rogue.state.save = function() return mod.game and mod.game.save end
  Rogue.patch(Items, Log, mod)
  Rogue.patchName()
  Rogue.vendorList(Items)
  local env = Rogue.env(mod, link, T)
  Rogue.state.env = env
  local SCENES = {
    ferry = Rogue.ferryScene, sailBack = Rogue.sailBackScene, nurse = Rogue.nurseScene,
    records = Rogue.recordsScene, receptionist = Rogue.receptionistScene, clerk = Rogue.clerkScene,
  }
  if link and link.OWN then
    link.OWN[Rogue.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      if not (vm and cmd and mod.game and mod.game.world) then return nil end
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      Rogue.state.vm = vm
      if cmd.what == "door" then
        Rogue.doorScene(vm, run, env, cmd.x)
      elseif SCENES[cmd.what] then
        SCENES[cmd.what](vm, run, env)
      end
      return nil
    end
  end
  -- A run left by any other way than the clerk or a lost room counts as
  -- quit when the lobby is entered.
  if mod.events and mod.events.on then
    mod.events:on("map.entered", function()
      local world = mod.game and mod.game.world
      local save = mod.game and mod.game.save
      if world and world.map and world.map.id == Rogue.LOBBY and save and R.active(save) then
        R.finish(save, "quit")
      end
    end)
  end
  if Log then Log.say("trial isle: %d objects, %d maps", added, #Rogue.MAPS) end
  return added
end

return Rogue
