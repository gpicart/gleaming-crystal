-- Where each TM comes from (docs/dev/tm-finder-plan.md, PR 1).
--
-- Read from the cache as it is, once, with no table written by hand except
-- the cart's own sources:
--
--   Ball    a map object whose quantity is 0 (`tmhmball`, as
--           Items.placeOnMaps tells it from an item ball)
--   Gift    a `givetmhm` / `verbosegivetmhm` in a script a map owns
--   Leader  the same in a gym (and Clair's, in the Dragon's Den)
--   Prize   the same in a script that also checks coins: the Game Corners'
--           TM vendors, with the price in coins
--   Shop    a TM mart's row (Goldenrod 5F, Celadon 3F), with its price
--   Counter the house's TM counter (HouseServices.lua), with the badge
--           count it sells the TM from
--
-- plus the Orange gyms' leaders, whose TMs come from cart code
-- (orange/Gyms.lua), and the new TMs' places (TmPlaces.lua).  A script
-- belongs to the first map whose events reach it (objects, signs, coord events, scene scripts, callbacks, then every
-- jump, call and `continue` from there).
--
-- `TmSources.of(machine)` lists a TM's sources best first: by kind in the
-- order above, then by the map's place in the story (its landmark, with the
-- road to the League before Kanto).  Pure: tested without LOVE.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TmSources"):gsub("TmSources$", "")
local TmSources = {}

TmSources.KINDS = { "Ball", "Gift", "Leader", "Prize", "Shop", "Counter" }
TmSources.RANK = {}
for i, k in ipairs(TmSources.KINDS) do TmSources.RANK[k] = i end

-- Maps whose TM gift is a leader's although the map is no gym.
TmSources.LEADER_MAPS = { DRAGONS_DEN_B1F = true }

-- Landmarks (constants/landmark_constants.asm): Kanto from PALLET_TOWN
-- ($44); Route 26 to the Indigo Plateau ($7b-$7f) are on Johto's road to
-- the League; the Orange islands from SHAMOUTI_ISLAND ($82).
TmSources.KANTO_LANDMARK = 0x44
TmSources.LEAGUE_ROAD = { first = 0x7b, last = 0x7f }
TmSources.ISLANDS_LANDMARK = 0x82

-- "johto", "kanto" or "islands" for a landmark number.
function TmSources.region(landmark)
  landmark = tonumber(landmark)
  if not landmark then return "johto" end
  if landmark >= TmSources.LEAGUE_ROAD.first and landmark <= TmSources.LEAGUE_ROAD.last then return "johto" end
  if landmark >= TmSources.ISLANDS_LANDMARK then return "islands" end
  if landmark >= TmSources.KANTO_LANDMARK then return "kanto" end
  return "johto"
end

-- A number that sorts maps in story order: Johto's landmarks, the road to
-- the League, Kanto, the islands.
function TmSources.storyOrder(landmark)
  landmark = tonumber(landmark) or 0xff
  local road = TmSources.LEAGUE_ROAD
  if landmark >= road.first and landmark <= road.last then
    return TmSources.KANTO_LANDMARK - 1 + (landmark - road.first) / 10
  end
  return landmark
end

-- ------------------------------------------------------------ the names

-- Words a map id spells differently from its plain title case.
TmSources.WORDS = {
  DEPT = "Dept.", POKECENTER = "Pokémon Center", POKECOM = "PokéCom", MR = "Mr.", MRS = "Mrs.",
  GAME = "Game", SS = "S.S.", TM = "TM", OAKS = "Oak's", ELMS = "Elm's", BILLS = "Bill's", KURTS = "Kurt's",
  MAGNET = "Magnet", HQ = "HQ", PKMN = "Pokémon", POKEMON = "Pokémon", OF = "of", AND = "and", THE = "the",
  UNDERGROUND = "Underground", DRAGONS = "Dragon's", NE = "NE", NW = "NW", SE = "SE", SW = "SW",
}

-- The place's name from its map id: "GOLDENROD_DEPT_STORE_5F" ->
-- "Goldenrod Dept. Store 5F", "ROUTE_34" -> "Route 34".
function TmSources.placeName(mapId)
  local out = {}
  for word in tostring(mapId or ""):gmatch("[^_]+") do
    if TmSources.WORDS[word] then
      out[#out + 1] = TmSources.WORDS[word]
    elseif word:match("^B?%d+F$") or word:match("^%d+$") then
      out[#out + 1] = word
    else
      out[#out + 1] = word:sub(1, 1) .. word:sub(2):lower()
    end
  end
  local name = table.concat(out, " ")
  return (name:gsub("^%l", string.upper))
end

-- ------------------------------------------------------------ the scripts

local function eventKey(map, ev)
  if type(ev) ~= "table" then return nil end
  if type(ev.scriptKey) == "string" then return ev.scriptKey end
  local bank = map.scripts and map.scripts.bank
  if bank and tonumber(ev.script) and ev.script >= 0x4000 then return ("%02x:%04x"):format(bank, ev.script) end
  return nil
end

-- The map that owns each script key: { [key] = mapId }.  Maps are visited
-- in a fixed order (by id), so a script two maps reach goes to the first.
function TmSources.owners(maps, scripts)
  local owner = {}
  local ids = {}
  for id, def in pairs(maps or {}) do
    if type(def) == "table" then ids[#ids + 1] = id end
  end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local map = maps[id]
    local queue = {}
    for _, field in ipairs({ "objects", "bgEvents", "coordEvents", "sceneScripts", "callbacks" }) do
      for _, ev in ipairs(map[field] or {}) do
        local key = eventKey(map, ev)
        if key then queue[#queue + 1] = key end
      end
    end
    local i = 1
    while i <= #queue do
      local key = queue[i]
      i = i + 1
      if owner[key] == nil and type(scripts[key]) == "table" then
        owner[key] = id
        for _, row in ipairs(scripts[key]) do
          if type(row) == "table" then
            if type(row.script) == "string" then queue[#queue + 1] = row.script end
            if type(row.scripts) == "table" then
              for _, k in ipairs(row.scripts) do if type(k) == "string" then queue[#queue + 1] = k end end
            end
          end
        end
      end
    end
  end
  return owner
end

local function word(args)
  return (args and args[1] or 0) + (args and args[2] or 0) * 256
end

local GIVES = { givetmhm = true, verbosegivetmhm = true }

local function isGym(mapId)
  return (mapId:find("_GYM$") or mapId:find("_GYM_") or mapId:find("GYM%d")) and not mapId:find("SPEECH_HOUSE")
    and true or false
end

-- ------------------------------------------------------------ building

local function sortedIds(maps)
  local ids = {}
  for id, def in pairs(maps) do
    if type(def) == "table" then ids[#ids + 1] = id end
  end
  table.sort(ids)
  return ids
end

-- Balls: a map object whose quantity is 0 (not a key item's ball).
local function addBalls(add, maps, machineOf)
  for _, id in ipairs(sortedIds(maps)) do
    for _, obj in ipairs(maps[id].objects or {}) do
      if obj.typeId == 1 and obj.item and (obj.quantity or 1) == 0 and obj.sight ~= 11 then
        add(machineOf[obj.item], { kind = "Ball", map = id })
      end
    end
  end
end

local function coinsIn(list)
  local coins
  for _, row in ipairs(list) do
    if type(row) == "table" and row.op == "checkcoins" then coins = word(row.args) end
  end
  return coins
end

local function giftKind(mapId, coins)
  if coins then return "Prize" end
  if isGym(mapId) or TmSources.LEADER_MAPS[mapId] then return "Leader" end
  return "Gift"
end

-- Gifts, leaders and prizes: the gives in the scripts a map owns.
local function addGifts(add, scripts, owner, machineOf)
  for key, list in pairs(scripts) do
    local mapId = owner[key]
    if type(list) == "table" and mapId then
      local coins = coinsIn(list)
      for _, row in ipairs(list) do
        if type(row) == "table" and GIVES[row.op] then
          add(machineOf[row.args and row.args[1]], { kind = giftKind(mapId, coins), map = mapId, coins = coins })
        end
      end
    end
  end
end

-- The map of each mart id: a clerk whose object is the command itself
-- (OBJECTTYPE_COMMAND), or a script with `pokemart` a map owns.
local function martMaps(maps, scripts, owner)
  local out = {}
  for _, id in ipairs(sortedIds(maps)) do
    for _, obj in ipairs(maps[id].objects or {}) do
      local cmd = obj.command
      if type(cmd) == "table" and cmd.op == "pokemart" and cmd.martId and out[cmd.martId] == nil then
        out[cmd.martId] = id
      end
    end
  end
  for key, list in pairs(scripts) do
    for _, row in ipairs(type(list) == "table" and list or {}) do
      if type(row) == "table" and row.op == "pokemart" and row.martId and owner[key] and out[row.martId] == nil then
        out[row.martId] = owner[key]
      end
    end
  end
  return out
end

-- Shops: a TM mart's rows, at the map that opens it.
local function addShops(add, marts, where)
  for i, list in ipairs((marts and marts.lists) or {}) do
    local mapId = where[i - 1]
    for _, row in ipairs(mapId and list.items or {}) do
      if type(row.item) == "string" and row.item:find("^TM_") then
        add(row.item, { kind = "Shop", map = mapId, price = row.price, points = row.points })
      end
    end
  end
end

-- The cart's own: the Orange gyms' leaders, the house's counter.
local function addCart(add, ctx, maps)
  local byMove = {}
  for _, m in pairs(ctx.machines or {}) do
    if type(m) == "table" and m.move and type(m.id) == "string" then byMove[m.move] = m.id end
  end
  for _, gym in ipairs(ctx.orangeGyms or {}) do
    local tm = gym.leader and gym.leader.tm and byMove[gym.leader.tm]
    if tm then
      local island = maps[gym.island]
      add(tm, { kind = "Leader", map = gym.island, place = TmSources.placeName(gym.island):gsub(" Roof$", "")
        .. " Gym", landmark = island and island.landmark, region = "islands", cart = true })
    end
  end
  -- The new TMs' places (TmPlaces.lua): balls, gifts and shop rows the
  -- cart puts on Polished's maps.
  for _, row in ipairs(ctx.places or {}) do
    add(row.id, { kind = row.kind, map = row.map, price = row.price, cart = true })
  end
  for _, row in ipairs(ctx.counter or {}) do
    add(row.id, { kind = "Counter", place = "Your TM counter", badges = row.badges, price = row.price,
      region = "johto", landmark = 0, cart = true })
  end
end

-- Best first: by kind, then by the map's place in the story, then by name.
function TmSources.before(a, b)
  local ra, rb = TmSources.RANK[a.kind], TmSources.RANK[b.kind]
  if ra ~= rb then return ra < rb end
  local oa, ob = TmSources.storyOrder(a.landmark), TmSources.storyOrder(b.landmark)
  if oa ~= ob then return oa < ob end
  return (a.place or "") < (b.place or "")
end

-- ctx: { maps, scripts, marts, machines (the cache's items.machines),
-- numbering (Items.numbering), orangeGyms (orange/Gyms.lua's gyms),
-- counter (HouseServices.tmRows' rows: { id, badges, price }), places
-- (TmPlaces.sources(): { id, kind, map, price? }) }.
-- Answers { [machineId] = { source, ... } } with each list sorted.
function TmSources.build(ctx)
  local maps, scripts = ctx.maps or {}, ctx.scripts or {}
  local machineOf = (ctx.numbering and ctx.numbering.machine) or {}
  local out = {}
  local function add(machine, source)
    if type(machine) ~= "string" or not machine:find("^TM_") then return end
    local map = source.map and maps[source.map]
    source.landmark = source.landmark or (map and map.landmark)
    source.region = source.region or TmSources.region(source.landmark)
    source.place = source.place or (source.map and TmSources.placeName(source.map))
    out[machine] = out[machine] or {}
    table.insert(out[machine], source)
  end
  local owner = TmSources.owners(maps, scripts)
  addBalls(add, maps, machineOf)
  addGifts(add, scripts, owner, machineOf)
  addShops(add, ctx.marts, martMaps(maps, scripts, owner))
  addCart(add, ctx, maps)
  for _, list in pairs(out) do table.sort(list, TmSources.before) end
  return out
end

-- ------------------------------------------------------------ the answers

TmSources.state = { table = nil }

-- The sources from the running game's data (built once).
function TmSources.fromGame(game)
  if TmSources.state.table then return TmSources.state.table end
  local data = game and game.data
  if not data then return {} end
  local Items = require(ROOT .. "Items")
  local Services = require(ROOT .. "HouseServices")
  local machines = {}
  for _, def in pairs(data.items or {}) do
    if type(def) == "table" and def.polishedMachine and type(def.polishedId) == "string" then
      machines[#machines + 1] = { id = def.polishedId, number = def.polishedMachine, move = def.teaches }
    end
  end
  local ctx = {
    maps = data.gen2Maps, scripts = data.gen2Scripts, marts = Services.state.marts,
    machines = machines, numbering = Items.state and Items.state.numbering,
    orangeGyms = require(ROOT .. "orange.Gyms").gyms,
    places = require(ROOT .. "TmPlaces").sources(),
  }
  local ok, rows = pcall(Services.tmRowsFor, data)
  if ok then ctx.counter = rows end
  TmSources.state.table = TmSources.build(ctx)
  return TmSources.state.table
end

-- A TM's sources, best first (`sources` is TmSources.build's table).
function TmSources.of(sources, machine)
  return (sources or {})[machine] or {}
end

-- The best source of a TM, or nil.
function TmSources.best(sources, machine)
  return TmSources.of(sources, machine)[1]
end

-- A source's kind with its cost: "Leader", "Shop ¥20,000", "Prize 5,500
-- coins", "Shop 32 BP", "4 badges" (the house's counter).
function TmSources.tail(source)
  if type(source) ~= "table" then return "" end
  local function money(n)
    local s = tostring(math.floor(n))
    return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
  end
  if source.kind == "Prize" and source.coins then return ("Prize %s coins"):format(money(source.coins)) end
  if source.kind == "Shop" and source.points then return ("Shop %d BP"):format(source.points) end
  if source.kind == "Shop" and source.price then return ("Shop ¥%s"):format(money(source.price)) end
  if source.kind == "Counter" then return ("%d badges"):format(source.badges or 0) end
  return tostring(source.kind or "?")
end

-- One source as a line: "Goldenrod Gym - Leader", "Celadon Dept. Store 3F
-- - Shop ¥20,000", "Your TM counter - 4 badges".
function TmSources.line(source)
  if type(source) ~= "table" then return "" end
  return ("%s - %s"):format(source.place or "?", TmSources.tail(source))
end

-- Whether a TM has a source other than the house's counter.
function TmSources.covered(sources, machine)
  for _, s in ipairs(TmSources.of(sources, machine)) do
    if s.kind ~= "Counter" then return true end
  end
  return false
end

return TmSources
