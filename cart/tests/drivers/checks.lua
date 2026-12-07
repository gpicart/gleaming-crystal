-- The checks every driver gets for free (phase 31, PR 1), and chain mode's
-- state assertions.  Pure functions over a save table and the game's data,
-- so tests/polished_driver_checks_test.lua runs them without LOVE; lib.lua
-- calls them from L.pass and L.start.
--
--   C.roundTrip(save, deps)      the save encoded, decoded, migrated,
--                                normalized, validated and encoded again
--   C.sanity(save, data, deps)   the party, the bag, money and BP, the map
--   C.suspect(line)              whether a printed line is an error the
--                                engine or the cart caught and logged
--   C.loadAllow(path)            checks_allow.txt
--   C.allowed(allow, check, driver, text)
--   C.missing(game, spec)        what chain mode expected and the save lacks
--   C.summary(save)              one line of the game's state, for the ledger
local C = {}

local function req(name)
  local ok, mod = pcall(require, name)
  return ok and mod or nil
end

-- A deep copy that keeps only what the serializer can write (the encoded
-- string is the copy).
local function copy(SaveSerializer, t)
  return SaveSerializer.decode(SaveSerializer.encode(t))
end

-- The first differing paths between two tables, at most `limit`.
function C.diff(a, b, limit)
  limit = limit or 5
  local out = {}
  local function walk(x, y, path)
    if #out >= limit then return end
    if type(x) ~= "table" or type(y) ~= "table" then
      if x ~= y and not (x ~= x and y ~= y) then
        out[#out + 1] = ("%s: %s -> %s"):format(path, tostring(x), tostring(y))
      end
      return
    end
    local keys, seen = {}, {}
    for k in pairs(x) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    for k in pairs(y) do if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
    table.sort(keys, function(p, q)
      if type(p) ~= type(q) then return type(p) < type(q) end
      return p < q
    end)
    for _, k in ipairs(keys) do
      walk(x[k], y[k], path == "" and tostring(k) or (path .. "." .. tostring(k)))
      if #out >= limit then return end
    end
  end
  walk(a, b, "")
  return out
end

-- The save's round trip: what SAVE writes (Save.save normalizes, then
-- encodes) read back the way Save.load reads it (decode, migrate,
-- normalize, validate) and written again must be the same text, and the
-- load must quarantine nothing.  Returns ok, why (a list of lines).
function C.roundTrip(save, deps)
  deps = deps or {}
  local SaveSerializer = deps.SaveSerializer or require("src.core.SaveSerializer")
  local Save = deps.Save or require("src.core.gen2.Save")
  local ok, first = pcall(function()
    local t = copy(SaveSerializer, save)
    Save.normalize(t)
    return SaveSerializer.encode(t)
  end)
  if not ok then return false, { "encode: " .. tostring(first) } end
  local data, err = SaveSerializer.decode(first)
  if type(data) ~= "table" then return false, { "decode: " .. tostring(err) } end
  local report
  ok, err = pcall(function()
    Save.migrate(data)
    Save.normalize(data)
    report = Save.validate(data)
  end)
  if not ok then return false, { "load: " .. tostring(err) } end
  local why = {}
  if report and not Save.emptyReport(report) then
    for key, list in pairs(report) do
      if type(list) == "table" and #list > 0 then
        why[#why + 1] = ("quarantined %d %s"):format(#list, key)
      end
    end
  end
  local second = SaveSerializer.encode(data)
  if second ~= first then
    for _, line in ipairs(C.diff(SaveSerializer.decode(first), data)) do why[#why + 1] = "changed " .. line end
    if #why == 0 then why[#why + 1] = "the text differs" end
  end
  return #why == 0, why
end

C.MAX_MONEY, C.MAX_BP, C.MAX_COUNT = 999999, 65535, 999

-- The state's sanity.  Returns ok, why.
function C.sanity(save, data, deps)
  deps = deps or {}
  local Bag = deps.Bag or req("src.inventory.Bag")
  local why = {}
  local function bad(fmt, ...) why[#why + 1] = fmt:format(...) end
  if type(save) ~= "table" then return false, { "no save" } end
  local party = save.party or {}
  if #party > 6 then bad("party of %d", #party) end
  local species = data and data.pokemon or {}
  local moves = data and data.moves or {}
  for i, mon in ipairs(party) do
    if type(mon) ~= "table" then bad("party %d is not a mon", i)
    elseif not mon.egg and not mon.isEgg then
      if not species[mon.species] then bad("party %d: unknown species %s", i, tostring(mon.species)) end
      local hp, maxHp = tonumber(mon.hp), tonumber(mon.maxHp or (mon.stats and mon.stats.hp))
      if not hp or hp < 0 or (maxHp and hp > maxHp) then
        bad("party %d (%s): HP %s of %s", i, tostring(mon.species), tostring(mon.hp), tostring(maxHp))
      end
      local level = tonumber(mon.level)
      if not level or level < 1 or level > 100 then bad("party %d (%s): level %s", i, tostring(mon.species), tostring(mon.level)) end
      local n = 0
      for _, m in ipairs(mon.moves or {}) do
        local id = type(m) == "table" and m.id or m
        if id ~= nil then
          n = n + 1
          if next(moves) ~= nil and not moves[id] then bad("party %d (%s): unknown move %s", i, tostring(mon.species), tostring(id)) end
        end
      end
      if n > 4 then bad("party %d (%s): %d moves", i, tostring(mon.species), n) end
    end
  end
  local items = data and data.items or {}
  for id, count in pairs(save.inventory or {}) do
    if next(items) ~= nil and not items[id] then bad("unknown item %s", tostring(id)) end
    if type(count) ~= "number" or count < 0 or count > C.MAX_COUNT or count % 1 ~= 0 then
      bad("item %s: count %s", tostring(id), tostring(count))
    end
  end
  -- The pockets need the game's items (which pocket each one goes in):
  -- with none (tests/polished_old_saves_test.lua without a cache) every id
  -- would count in ITEM, and a deep save's TMs and key items overfill it
  -- (phase 33, PR 3).
  if Bag and Bag.slots and Bag.capacity and next(items) ~= nil then
    for _, pocket in ipairs({ "ITEM", "BALL", "KEY_ITEM", "TM_HM" }) do
      local okSlots, slots = pcall(Bag.slots, save, data, pocket)
      local cap = Bag.capacity(data, pocket)
      if okSlots and type(slots) == "number" and slots > cap then bad("pocket %s: %d slots of %d", pocket, slots, cap) end
    end
  end
  local player = save.player or {}
  local money = tonumber(player.money)
  if not money or money < 0 or money > C.MAX_MONEY then bad("money %s", tostring(player.money)) end
  local bp = save.cartBattlePoints
  if bp ~= nil and (type(bp) ~= "number" or bp < 0 or bp > C.MAX_BP) then bad("BP %s", tostring(bp)) end
  local pos = save.position
  local maps = data and data.gen2Maps
  if type(pos) == "table" and maps and next(maps) ~= nil and not maps[pos.map] then
    bad("on a map that does not exist: %s", tostring(pos.map))
  end
  return #why == 0, why
end

-- Lines the engine or the cart print when they catch an error and go on:
-- the engine's Logger ("[error] ...", "[warn] ... failed ..."), the cart's
-- Log ("[polished] ... refused/failed ...").  A count of 0 is not one.
local SUSPECT = {
  "^%[error%] ",
  "^%[warn%] .*[Ff]ail",
  "^%[warn%] gen2 script: ",
  "^%[warn%] gold load report",
  "^%[polished%] .*FAILED",
  "^%[polished%] .*failed: ",
  "^%[polished%] .*[^%d][1-9]%d* [%a ]-failed",
  "^%[polished%] .*NOT found",
  "^%[polished%] .*did not load",
  "^%[polished%] .*[^%d][1-9]%d* [%a ]-refused",
  "^%[polished%] .*refused: ",
}

function C.suspect(line)
  if type(line) ~= "string" then return false end
  for _, p in ipairs(SUSPECT) do
    if line:find(p) then return true end
  end
  return false
end

-- checks_allow.txt: one line per known harmless finding,
--   <check> <tab> <driver or *> <tab> <Lua pattern> [<tab> # reason]
function C.loadAllow(path)
  local allow = {}
  local f = path and io.open(path, "r")
  if not f then return allow end
  for line in f:lines() do
    if not line:match("^%s*#") and line:match("%S") then
      local check, driver, pattern = line:match("^([^\t]+)\t([^\t]+)\t([^\t]+)")
      if check then allow[#allow + 1] = { check = check, driver = driver, pattern = pattern } end
    end
  end
  f:close()
  return allow
end

function C.allowed(allow, check, driver, text)
  for _, a in ipairs(allow or {}) do
    if a.check == check and (a.driver == "*" or a.driver == driver) and tostring(text):find(a.pattern) then
      return true
    end
  end
  return false
end

-- Chain mode: what the stand-ins of `spec` would have set, missing from
-- the game.  `spec` as L.start's: badges, kantoBadges, events, items, party
-- (a minimum count).
function C.missing(game, spec)
  local save, out = game.save or {}, {}
  local player = save.player or {}
  for _, b in ipairs(spec.badges or {}) do
    if not (player.badges or {})[b] then out[#out + 1] = "badge " .. b end
  end
  for _, b in ipairs(spec.kantoBadges or {}) do
    if not (player.kantoBadges or {})[b] then out[#out + 1] = "Kanto badge " .. b end
  end
  local events = game.world and game.world.events
  for _, e in ipairs(spec.events or {}) do
    if not (events and events:get(e)) then out[#out + 1] = "event " .. e end
  end
  for _, i in ipairs(spec.items or {}) do
    if ((save.inventory or {})[i] or 0) < 1 then out[#out + 1] = "item " .. i end
  end
  if spec.party and #(save.party or {}) < spec.party then
    out[#out + 1] = ("a party of %d (has %d)"):format(spec.party, #(save.party or {}))
  end
  return out
end

local function count(t)
  local n = 0
  for _, v in pairs(t or {}) do if v then n = n + 1 end end
  return n
end

-- One line of the game's state, for the long run's ledger.
function C.summary(save)
  save = save or {}
  local player, dex, t = save.player or {}, save.pokedex or {}, save.playTime or {}
  local pos = save.position or {}
  local lead = (save.party or {})[1]
  return ("badges=%d kanto=%d party=%d lead=%s:%s dex=%d/%d money=%d play=%d:%02d map=%s"):format(
    count(player.badges), count(player.kantoBadges), #(save.party or {}),
    tostring(lead and lead.species), tostring(lead and lead.level),
    count(dex.caught), count(dex.seen), tonumber(player.money) or 0,
    tonumber(t.hours) or 0, tonumber(t.minutes) or 0, tostring(pos.map))
end

return C
