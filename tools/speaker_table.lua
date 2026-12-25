-- Writes cart/runtime/ui/SpeakerNames.lua: who says each of Polished's
-- story texts that does not name its speaker itself (docs/dev/text-box-plan.md,
-- "Story speakers").
--
--   POKEPORT_POLISHED_CACHE=<cache> luajit tools/speaker_table.lua <sym>
--
-- <cache> is the cart's cache folder (mod_cache/gleaming_crystal/polished-vNN)
-- and <sym> the same version's polishedcrystal-*.sym.  Each row carries the
-- text's label as a comment (tools/rom_labels.lua), which is how the table
-- is reviewed; the exceptions below go by label too, so a new version only
-- needs another run (tools/rom_tables.sh).
--
-- How a text gets a speaker: the script that shows it is walked from every
-- object, coord event and scene script of every map.  A script run by
-- talking to an object whose sprite is a story character (SPRITES below)
-- starts with that character as the speaker; in any script, a command that
-- moves, turns or shows an emote over an object makes that object the
-- speaker (a story character's name, or nobody for anyone else).  A text
-- reached with two different speakers is left out unless OVERRIDE names it.
-- Left out too: texts that name their speaker already ("Lyra: "), the
-- narration ("{PLAYER} handed…", "{STRBUF} looks…"), radio broadcasts in
-- quotes, and the battles' win and loss lines.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
local SpeakerTab = require("cart.runtime.ui.SpeakerTab")

local Table = {}

-- Sprite -> the name on the tab, as Polished's own prefixes spell it
-- ("Elm: ", "Oak: ", "Ivy: ", "Surge: ").
Table.SPRITES = {
  SPRITE_LYRA = "Lyra", SPRITE_RIVAL = "{RIVAL}", SPRITE_ELM = "Elm", SPRITE_OAK = "Oak",
  SPRITE_MOM = "Mom", SPRITE_DAD = "Lyra's Dad", SPRITE_KURT = "Kurt", SPRITE_LANCE = "Lance",
  SPRITE_EUSINE = "Eusine", SPRITE_BILL = "Bill", SPRITE_CLAIR = "Clair",
  SPRITE_FALKNER = "Falkner", SPRITE_BUGSY = "Bugsy", SPRITE_WHITNEY = "Whitney",
  SPRITE_MORTY = "Morty", SPRITE_CHUCK = "Chuck", SPRITE_JASMINE = "Jasmine",
  SPRITE_PRYCE = "Pryce", SPRITE_BROCK = "Brock", SPRITE_MISTY = "Misty",
  SPRITE_SURGE = "Surge", SPRITE_ERIKA = "Erika", SPRITE_JANINE = "Janine",
  SPRITE_SABRINA = "Sabrina", SPRITE_BLAINE = "Blaine", SPRITE_BLUE = "Blue",
  SPRITE_WILL = "Will", SPRITE_KOGA = "Koga", SPRITE_BRUNO = "Bruno", SPRITE_KAREN = "Karen",
  SPRITE_RED = "Red", SPRITE_GIOVANNI = "Giovanni", SPRITE_PETREL = "Petrel",
  SPRITE_PROTON = "Proton", SPRITE_ARIANA = "Ariana", SPRITE_ARCHER = "Archer",
  SPRITE_BUENA = "Buena", SPRITE_MARY = "Mary", SPRITE_DAISY = "Daisy", SPRITE_IVY = "Ivy",
  SPRITE_WESTWOOD = "Westwood", SPRITE_STEVEN = "Steven", SPRITE_CYNTHIA = "Cynthia",
  SPRITE_LAWRENCE = "Lawrence", SPRITE_LORELEI = "Lorelei", SPRITE_AGATHA = "Agatha",
  SPRITE_CAITLIN = "Caitlin", SPRITE_MATSUMOTO = "Matsumoto", SPRITE_JESSIE = "Jessie",
  SPRITE_JAMES = "James",
}

-- A sprite that is someone else on one map: "MAP:SPRITE" -> name, or false.
Table.MAP_SPRITES = {
  ["ECRUTEAK_SHRINE_INSIDE:SPRITE_SABRINA"] = "Rei",
}

-- Text label -> name, or false to leave it out: where the walk is wrong or
-- cannot tell.  Each says why.
Table.OVERRIDE = {
  -- The rival before the player names him at Elm's lab.
  NewBarkTownRivalText1 = "???", NewBarkTownRivalText2 = "???",
  CherrygroveRivalText_Seen = "???", CherrygroveRivalTextAfter1 = "???", CherrygroveRivalTextAfter2 = "???",
  -- Elm's lab after the theft: Lyra walks in, but Elm goes on talking.
  ElmAfterTheftText4 = "Elm", ElmAfterTheftText6 = "Elm",
  -- The Rocket base: Petrel and Ariana come in together; she speaks.
  RocketBaseExecutiveFHoldItText = "Ariana", RocketBaseBossFThrashText = "Ariana",
  -- Route 48: the two speak as one.
  Route48JessieJamesSeenText = "Jessie & James", Route48JessieJamesAfterText = "Jessie & James",
}

-- ------------------------------------------------------------ the walk

local MOVERS = {
  applymovement = true, turnobject = true, showemote = true, appear = true,
  faceobject = true, moveobject = true,
}
local NOT_A_BOX = { winlosstext = true }

-- Narration and the like, by the text itself.
function Table.narration(text)
  if type(text) ~= "string" then return true end
  if text:find("^{PLAYER} ") or text:find("^{RIVAL} ") or text:find("^{STRBUF}") then return true end
  if text:find("^“") or text:find("^\"") then return true end
  -- A prefix the tab's parser turns down ("???: Myuu!") is still a speaker.
  if text:find("^[^\n\f ]+: ") then return true end
  return false
end

function Table.build(maps, scripts)
  local found, from = {}, {}
  local function add(key, name, where)
    found[key] = found[key] or {}
    found[key][name] = true
    from[key] = from[key] or where
  end
  local function nameOf(mapId, obj)
    local override = Table.MAP_SPRITES[mapId .. ":" .. tostring(obj.sprite)]
    if override ~= nil then return override or nil end
    return Table.SPRITES[obj.sprite]
  end
  local function walk(key, mapId, map, cur, seen, where)
    if seen[key] then return end
    seen[key] = true
    local list = scripts[key]
    if type(list) ~= "table" then return end
    for _, cmd in ipairs(list) do
      local object = tonumber(cmd.object)
      if MOVERS[cmd.op] and object and object > 0 and object < 254 then
        cur = nil
        for _, o in ipairs(map.objects or {}) do
          if o.index == object then cur = nameOf(mapId, o) end
        end
      end
      if type(cmd.text) == "string" and not NOT_A_BOX[cmd.op] and cur then add(cmd.text, cur, where) end
      if type(cmd.script) == "string" then walk(cmd.script, mapId, map, cur, seen, where) end
    end
  end
  local ids = {}
  for id in pairs(maps) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local map = maps[id]
    for _, o in ipairs(map.objects or {}) do
      local name = nameOf(id, o)
      if name and o.scriptKey then walk(o.scriptKey, id, map, name, {}, id) end
    end
    for _, list in ipairs({ map.coordEvents or {}, map.sceneScripts or {}, map.callbacks or {} }) do
      for _, e in ipairs(list) do
        local key = type(e) == "table" and e.scriptKey or e
        if type(key) == "string" then walk(key, id, map, nil, {}, id) end
      end
    end
  end
  return found, from
end

-- The rows: { key, name, map }, sorted by map then key.  `labels`: key ->
-- the text's label, which OVERRIDE and the report go by.
function Table.rows(maps, scripts, text, labels)
  labels = labels or {}
  local found, from = Table.build(maps, scripts)
  local rows = {}
  for key, names in pairs(found) do
    local t = text[key]
    local list = {}
    for n in pairs(names) do list[#list + 1] = n end
    table.sort(list)
    local name = #list == 1 and list[1] or nil
    if #list > 1 and Table.report then
      Table.report(("two speakers, left out: %s %s (%s) %s"):format(
        key, labels[key] or "-", table.concat(list, ", "), from[key]))
    end
    local override = Table.OVERRIDE[labels[key]]
    if override ~= nil then name = override or nil
    elseif t == nil or Table.narration(t) then name = nil
    else
      local _, prefixes = SpeakerTab.parse(t)
      if prefixes[1] then name = nil end
    end
    if name then rows[#rows + 1] = { key, name, from[key] } end
  end
  table.sort(rows, function(a, b)
    if a[3] ~= b[3] then return a[3] < b[3] end
    return a[1] < b[1]
  end)
  return rows
end

-- OVERRIDE's labels that no text of this version has.
function Table.stale(labels)
  local seen, out = {}, {}
  for _, label in pairs(labels) do seen[label] = true end
  for label in pairs(Table.OVERRIDE) do
    if not seen[label] then out[#out + 1] = label end
  end
  table.sort(out)
  return out
end

function Table.render(rows, labels)
  local out = {
    "-- Generated by tools/speaker_table.lua from Polished Crystal's maps and",
    "-- scripts: who says each story text that does not name its speaker",
    "-- (cart/runtime/ui/SpeakerTab.lua).  Text key -> the name on the tab.",
    "-- Do not edit by hand: change the tool's tables and run it again.",
    "return {",
  }
  local last
  for _, r in ipairs(rows) do
    if r[3] ~= last then
      out[#out + 1] = "  -- " .. r[3]
      last = r[3]
    end
    local label = labels and labels[r[1]]
    out[#out + 1] = ("  [%q] = %q,%s"):format(r[1], r[2], label and ("  -- " .. label) or "")
  end
  out[#out + 1] = "}"
  return table.concat(out, "\n") .. "\n"
end

local function main(symPath)
  local root = os.getenv("POKEPORT_POLISHED_CACHE")
  if not (root and symPath) then
    io.stderr:write("usage: POKEPORT_POLISHED_CACHE=<cache> luajit tools/speaker_table.lua <sym>\n")
    return 2
  end
  local gen = root .. "/data/generated/"
  local maps, scripts, text = dofile(gen .. "maps.lua"), dofile(gen .. "scripts.lua"), dofile(gen .. "text.lua")
  local labels = require("tools.rom_labels").read(symPath, text).labelOf
  local stale = Table.stale(labels)
  if #stale > 0 then
    io.stderr:write("OVERRIDE names labels this version does not have: ", table.concat(stale, ", "), "\n")
    return 1
  end
  Table.report = function(line) io.stderr:write(line, "\n") end
  local rows = Table.rows(maps, scripts, text, labels)
  local path = "cart/runtime/ui/SpeakerNames.lua"
  local f = assert(io.open(path, "w"))
  f:write(Table.render(rows, labels))
  f:close()
  print(("%s: %d texts"):format(path, #rows))
  return 0
end

if not pcall(debug.getlocal, 4, 1) then os.exit(main(...)) end

return Table
