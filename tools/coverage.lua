-- Coverage against the ROM (docs/dev/auto-audits-plan.md, PR 1): for each of
-- Polished's tables, the entries the cart and the engine have nothing for.
--
--   luajit tools/coverage.lua CACHE [--out FILE] [--section NAME]...
--
-- CACHE is the cart's Polished cache (mod_cache/gleaming_crystal/
-- polished-vN, or its data/generated); POKEPORT_POLISHED_CACHE stands in
-- for it.  The engine is read from the pinned checkout in .upstream/
-- (ENGINE overrides it), and nothing there is changed.  The report is
-- Markdown, a table per section and one summary line; it names labels and
-- ids only.  Exit 1 when a finding is not on tools/coverage_allow.txt, 2 on
-- a usage error.
--
-- Each section is a function of a context (Coverage.context) that answers
-- its findings, { key, what, where }.  "Covered" means:
--
--   items       an item usable from the bag or in battle (its field or
--               battle menu is not ITEMMENU_NOUSE) has an engine
--               `item_effects` record, or the engine's or the cart's code
--               names it (a field switch, a wrap, a family table)
--   sprites     every overworld sprite of Polished's order has a sheet in
--               the cache or is a slot the cart resolves; every SPRITE_*
--               the engine's Gen 2 code or the cart's code names exists in
--               Polished's set, or the cart names the stand-in
--   specials    every `special` a script calls has a handler in the engine
--               (Specials.ALL) or in the cart (Specials.HANDLERS, LATER,
--               ELSEWHERE, GONE)
--   commands    every command a script uses has an arm in the engine's VM,
--               or the cart's ScriptLink or another `script.command` link
--               answers it
--   stdscripts  every standard script resolves to a script of the cache,
--               and every `callstd` / `jumpstd` and sign names one
--   objects     every map object's sprite, script, text, item and trainer
--               resolves; every sign's and coordinate event's script and
--               text resolves; a person written into both maps of a seam
--               has its twin, with the same sprite, on the same cell
--
--
-- The second half (sound, effects, abilities, text, collision) is in
-- tools/coverage_more.lua, which says what "covered" means for each.
--
-- The "where" column names the maps whose events reach the script (by
-- following every script key a row names), at most three.
package.path = "./?.lua;./?/init.lua;" .. package.path

local Coverage = {}

Coverage.SECTIONS = { "items", "sprites", "specials", "commands", "stdscripts", "objects", "sound", "effects",
  "abilities", "text", "collision" }
Coverage.ALLOW = "tools/coverage_allow.txt"
Coverage.WHERE_MAX = 3

-- ------------------------------------------------------------------ sources

-- Lua source without its comments (long and short), so a name that is only
-- explained is not taken for one that is handled.  Strings are kept.
function Coverage.stripComments(src)
  src = src:gsub("%-%-%[(=*)%[.-%]%1%]", "")
  return (src:gsub("%-%-[^\n]*", ""))
end

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

local function listLua(dir)
  local out = {}
  local p = io.popen('find "' .. dir .. '" -name "*.lua" -type f 2>/dev/null | sort')
  if p then
    for line in p:lines() do out[#out + 1] = line end
    p:close()
  end
  return out
end

-- Every identifier and every string's word in the files, comments dropped:
-- token -> the first file that has it.
function Coverage.tokens(files, read)
  read = read or readFile
  local set = {}
  for _, path in ipairs(files) do
    local src = read(path)
    if src then
      for word in Coverage.stripComments(src):gmatch("[%a_][%w_]*") do
        if not set[word] then set[word] = path end
      end
    end
  end
  return set
end

-- Every SPRITE_* constant the files name (not after a `.`: a field such as
-- PhoneList.SPRITE_X is not one), comments dropped: name -> first file.
function Coverage.spriteNames(files, read)
  local set = {}
  for _, path in ipairs(files) do
    local src = read(path)
    if src then
      for name in (" " .. Coverage.stripComments(src)):gmatch("[^%.%w_](SPRITE_[%u%d_]*[%u%d])") do
        if not set[name] then set[name] = path end
      end
    end
  end
  return set
end

-- ------------------------------------------------------------------ context

-- The script keys every map's events reach: key -> { map = true }.  A row's
-- string fields that are script keys are followed (script, scriptKey, the
-- forward jumps' targets), so `where` is the map a player meets it on.
function Coverage.reach(maps, scripts)
  local where = {}
  local function walk(key, map, seen)
    if seen[key] or not scripts[key] then return end
    seen[key] = true
    where[key] = where[key] or {}
    where[key][map] = true
    for _, row in ipairs(scripts[key]) do
      if type(row) == "table" then
        for _, v in pairs(row) do
          if type(v) == "string" and scripts[v] then walk(v, map, seen) end
        end
      end
    end
  end
  for name, map in pairs(maps) do
    local seen = {}
    for _, list in ipairs({ map.objects, map.bgEvents, map.coordEvents, map.callbacks, map.sceneScripts }) do
      for _, ev in pairs(list or {}) do
        if type(ev) == "table" then
          for _, field in ipairs({ "scriptKey", "stdScript" }) do
            if type(ev[field]) == "string" then walk(ev[field], name, seen) end
          end
        end
      end
    end
  end
  return where
end

function Coverage.whereOf(ctx, key)
  local maps = {}
  for map in pairs((ctx.reached or {})[key] or {}) do maps[#maps + 1] = map end
  table.sort(maps)
  if #maps == 0 then return "" end
  local shown = {}
  for i = 1, math.min(#maps, Coverage.WHERE_MAX) do shown[i] = maps[i] end
  if #maps > Coverage.WHERE_MAX then shown[#shown + 1] = ("+%d"):format(#maps - Coverage.WHERE_MAX) end
  return table.concat(shown, ", ")
end

-- Each row of every script of the cache, with its key: fn(key, row).
function Coverage.eachRow(scripts, fn)
  local keys = {}
  for key, list in pairs(scripts) do
    if type(list) == "table" and key ~= "movements" then keys[#keys + 1] = key end
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    for _, row in ipairs(scripts[key]) do
      if type(row) == "table" and row.op then fn(key, row) end
    end
  end
end

-- The real context: the cache, the engine and the cart.  Each table loads on
-- first use, so a section that needs no maps does not read them.
function Coverage.context(cacheRoot, engine)
  engine = engine or ".upstream"
  local dir = cacheRoot
  if readFile(cacheRoot .. "/data/generated/maps.lua") then dir = cacheRoot .. "/data/generated" end
  package.path = "./?.lua;./?/init.lua;" .. engine .. "/?.lua;" .. engine .. "/?/init.lua;" .. package.path
  local ctx = { engine = engine }
  local loaded = {}
  function ctx.data(name)
    if loaded[name] == nil then
      local chunk = assert(loadfile(dir .. "/" .. name .. ".lua"))
      loaded[name] = chunk()
    end
    return loaded[name]
  end
  local function lazy(field, build)
    return function()
      if ctx[field] == nil then ctx[field] = build() end
      return ctx[field]
    end
  end
  ctx.engineGen2 = lazy("_engineGen2", function()
    local files = {}
    for _, sub in ipairs({ "world/gen2", "ui/gen2", "battle/gen2", "script/gen2" }) do
      for _, f in ipairs(listLua(engine .. "/src/" .. sub)) do files[#files + 1] = f end
    end
    files[#files + 1] = engine .. "/src/ui/BagMenu.lua"
    files[#files + 1] = engine .. "/src/world/OverworldController.lua"
    return Coverage.tokens(files)
  end)
  ctx.cartFiles = listLua("cart/runtime")
  local spriteNames = {}
  function ctx.spriteNames(which)
    if not spriteNames[which] then
      local files = {}
      if which == "cart" then
        files = ctx.cartFiles
      else
        for _, sub in ipairs({ "world/gen2", "ui/gen2", "battle/gen2", "script/gen2" }) do
          for _, f in ipairs(listLua(engine .. "/src/" .. sub)) do files[#files + 1] = f end
        end
      end
      spriteNames[which] = Coverage.spriteNames(files, readFile)
    end
    return spriteNames[which]
  end
  ctx.cart = lazy("_cart", function() return Coverage.tokens(ctx.cartFiles) end)
  ctx.read = readFile
  ctx.maps = function() return ctx.data("maps") end
  ctx.scripts = function() return ctx.data("scripts") end
  ctx.reached = Coverage.reach(ctx.data("maps"), ctx.data("scripts"))
  ctx.sheetExists = function(image)
    return readFile(cacheRoot .. "/" .. image) ~= nil or readFile(dir .. "/../../" .. image) ~= nil
  end
  -- The engine's and the cart's tables, loaded the way the unit tests do.
  ctx.engineItemRecords = function()
    _G.love = _G.love or require("tests.love_stub")
    return require("src.core.gen2.ItemEffects").RECORDS
  end
  ctx.engineSpecials = function() return require("src.script.gen2.Specials").ALL end
  ctx.cartSpecials = function() return dofile("cart/runtime/Specials.lua") end
  ctx.vmSource = function() return readFile(engine .. "/src/script/gen2/Vm.lua") end
  ctx.scriptLink = function()
    _G.love = _G.love or require("tests.love_stub")
    local SL = dofile("cart/runtime/ScriptLink.lua")
    local link = SL.new({ period = function() return "DAY" end, world = function() return nil end,
      note = function() end })
    return SL, link
  end
  -- The names the cart turns into the engine's numbers: the variable slots
  -- and the day-care pair.
  ctx.variableSlots = function()
    local VS = dofile("cart/runtime/VariableSprites.lua")
    local slots = {}
    for name, v in pairs(VS.SLOTS) do slots[name] = v end
    for name, v in pairs(VS.DAY_CARE or {}) do slots[name] = v end
    return slots
  end
  -- The second half's sources (tools/coverage_more.lua).
  local soundLabels = {}
  function ctx.soundLabels(which)
    if not soundLabels[which] then
      local files = which == "cart" and ctx.cartFiles or {}
      if which ~= "cart" then
        for _, sub in ipairs({ "world/gen2", "ui/gen2", "battle/gen2", "script/gen2", "core/gen2" }) do
          for _, f in ipairs(listLua(engine .. "/src/" .. sub)) do files[#files + 1] = f end
        end
        files[#files + 1] = engine .. "/src/world/OverworldController.lua"
      end
      soundLabels[which] = Coverage.soundLabels(files, readFile)
    end
    return soundLabels[which]
  end
  ctx.soundAliases = function()
    local src = readFile("cart/runtime/Audio.lua") or ""
    local out = {}
    local body = src:match("Audio%.CRYSTAL_LABELS%s*=%s*(%b{})") or ""
    for from, to in body:gmatch("([%w_]+)%s*=%s*\"([%w_]+)\"") do out[from] = to end
    return out
  end
  ctx.cartBattle = lazy("_cartBattle", function() return Coverage.tokens(listLua("cart/runtime/battle")) end)
  ctx.engineSource = function(rel) return readFile(engine .. "/src/" .. rel .. ".lua") end
  -- Crystal's rom_text, which the engine prints by label: the engine's own
  -- cache next to the mod cache (CRYSTAL_CACHE stands in for it).
  ctx.crystalText = lazy("_crystalText", function()
    local root = os.getenv("CRYSTAL_CACHE")
    local tries = root and { root, root .. "/data/generated" }
      or { cacheRoot .. "/../../../crystal/data/generated", dir .. "/../../../../../crystal/data/generated" }
    for _, d in ipairs(tries) do
      local chunk = loadfile(d .. "/rom_text.lua")
      if chunk then return chunk() end
    end
    return false
  end)
  ctx.romTextCode = function() return dofile("cart/runtime/RomTextFixes.lua").CODE end
  -- The engine's code that prints rom_text by label (not the other games').
  ctx.engineTextFiles = function()
    local files = {}
    for _, sub in ipairs({ "core", "ui", "world", "script", "battle", "import" }) do
      for _, f in ipairs(listLua(engine .. "/src/" .. sub)) do
        if not (f:find("game3", 1, true) or f:find("/gen1/", 1, true) or f:find("/gba/", 1, true)) then
          files[#files + 1] = f
        end
      end
    end
    return files
  end
  ctx.cartCollStd = function() return dofile("cart/runtime/Collision.lua").STD_SCRIPTS end
  return ctx
end

-- ------------------------------------------------------------------ sections

local S = {}
Coverage.S = S

local function usable(menu) return menu ~= nil and menu ~= "ITEMMENU_NOUSE" end

S.items = function(ctx)
  local items = ctx.data("items")
  local records = ctx.engineItemRecords()
  local engine, cart = ctx.engineGen2(), ctx.cart()
  local out = {}
  local function consider(id, item, kind)
    if not (usable(item.fieldMenu) or usable(item.battleMenu)) then return end
    if records[id] or engine[id] or cart[id] then return end
    local menus = {}
    if usable(item.fieldMenu) then menus[#menus + 1] = "field " .. item.fieldMenu:gsub("^ITEMMENU_", "") end
    if usable(item.battleMenu) then menus[#menus + 1] = "battle " .. item.battleMenu:gsub("^ITEMMENU_", "") end
    out[#out + 1] = { key = id, what = ("%s, used from the %s: nothing handles it"):format(kind,
      table.concat(menus, " and ")) }
  end
  for id, item in pairs(items) do
    if type(item) == "table" and item.pocket then
      consider(id, item, item.pocket == "ITEM" and "item" or (item.pocket:lower() .. " item"))
    end
  end
  for id, item in pairs(items.keyItems or {}) do
    if type(item) == "table" then consider(id, item, "key item") end
  end
  return out
end

-- Sprites a map object names that stand for something else: a party or
-- wild mon's picture (MonIconObjects and the day-care / grotto code).
S.MON_SPRITES = { SPRITE_MON_ICON = true, SPRITE_MON_DOLL_1 = true, SPRITE_MON_DOLL_2 = true,
  SPRITE_DAYCARE_MON_1 = true, SPRITE_DAYCARE_MON_2 = true, SPRITE_GROTTO_MON = true }

-- A mon sprite is covered when the cart's code names it (it resolves it).
function S.monSpriteCovered(ctx, name) return S.MON_SPRITES[name] and ctx.cart()[name] ~= nil end

S.sprites = function(ctx)
  local sprites = ctx.data("sprites")
  local constants = ctx.data("constants")
  local slots = ctx.variableSlots()
  local out = {}
  local known = {}
  for _, name in ipairs(constants.spriteOrder or {}) do known[name] = true end
  for _, name in ipairs(constants.spriteOrder or {}) do
    if name ~= "SPRITE_NONE" and not name:match("^UNUSED_") then
      local rec = sprites[name]
      if rec then
        if rec.image and not ctx.sheetExists(rec.image) then
          out[#out + 1] = { key = name, what = "its sheet " .. rec.image .. " is not in the cache" }
        end
      elseif not (slots[name] or S.monSpriteCovered(ctx, name)) then
        out[#out + 1] = { key = name, what = "no sheet in the cache and no slot the cart resolves" }
      end
    end
  end
  -- The other way: a SPRITE_* that code names and Polished has not (a
  -- field such as PhoneList.SPRITE_X is not a sprite).
  local named = {}
  local engine, cart = ctx.spriteNames("engine"), ctx.spriteNames("cart")
  for word, file in pairs(engine) do
    if not known[word] and not ctx.cart()[word] then
      named[#named + 1] = { key = word, what = "the engine's Gen 2 code names it; Polished has no such sprite",
        where = file:gsub("^.-/src/", "src/") }
    end
  end
  for word, file in pairs(cart) do
    if not known[word] then
      named[#named + 1] = { key = word, what = "the cart's code names it; Polished has no such sprite",
        where = file }
    end
  end
  for _, f in ipairs(named) do out[#out + 1] = f end
  return out
end

S.specials = function(ctx)
  local constants = ctx.data("constants")
  local ENGINE = ctx.engineSpecials()
  local cartSpecials = ctx.cartSpecials()
  local cart = ctx.cart()
  local order = constants.specialOrder or {}
  local DataRouting = require("cart.runtime.DataRouting")
  local names = DataRouting.specialNames(order, ENGINE)
  local called = {}
  Coverage.eachRow(ctx.scripts(), function(key, row)
    if row.op == "special" then
      local name = row.special or (row.id and order[row.id + 1])
      if name then
        called[name] = called[name] or {}
        called[name][#called[name] + 1] = key
      end
    end
  end)
  local out = {}
  for i, polished in ipairs(order) do
    local name = names[i]
    local handled = ENGINE[name] or cartSpecials.HANDLERS[name] or (cartSpecials.LATER or {})[name]
      or (cartSpecials.ELSEWHERE or {})[name] or (cartSpecials.GONE or {})[name]
      -- the modules that put their handlers in at apply time (Grottoes,
      -- BattleTower, TowerChallenge...) name them in their code
      or cart[name] or cart[polished]
    if not handled and called[polished] then
      local maps, seen = {}, {}
      for _, key in ipairs(called[polished]) do
        for map in pairs(ctx.reached[key] or {}) do
          if not seen[map] then seen[map] = true; maps[#maps + 1] = map end
        end
      end
      table.sort(maps)
      local where = {}
      for j = 1, math.min(#maps, Coverage.WHERE_MAX) do where[j] = maps[j] end
      if #maps > Coverage.WHERE_MAX then where[#where + 1] = "+" .. (#maps - Coverage.WHERE_MAX) end
      out[#out + 1] = { key = polished, what = ("called by %d script(s); a silent no-op"):format(#called[polished]),
        where = #where > 0 and table.concat(where, ", ") or "(no map reaches it)" }
    end
  end
  return out
end

-- The ops the engine's VM has an arm for: every `op == "name"` of Vm.lua.
function Coverage.vmOps(src)
  local ops = {}
  for name in src:gmatch('op == "([%w_]+)"') do ops[name] = true end
  return ops
end

S.commands = function(ctx)
  local vmOps = Coverage.vmOps(ctx.vmSource())
  local SL, link = ctx.scriptLink()
  -- Other links on `script.command`: the ops their files compare against.
  local others = {}
  for _, path in ipairs(ctx.cartFiles) do
    local src = ctx.read(path)
    if src and src:find("script.command", 1, true) then
      for name in Coverage.stripComments(src):gmatch('op == "([%w_]+)"') do others[name] = true end
    end
  end
  local used = {}
  Coverage.eachRow(ctx.scripts(), function(key, row)
    local op = row.op
    if not (vmOps[op] or link.OWN[op] or SL.SHORTHANDS[op] or others[op]) then
      used[op] = used[op] or {}
      used[op][#used[op] + 1] = key
    end
  end)
  local out = {}
  for op, keys in pairs(used) do
    local maps, seen = {}, {}
    for _, key in ipairs(keys) do
      for map in pairs(ctx.reached[key] or {}) do
        if not seen[map] then seen[map] = true; maps[#maps + 1] = map end
      end
    end
    table.sort(maps)
    local where = {}
    for j = 1, math.min(#maps, Coverage.WHERE_MAX) do where[j] = maps[j] end
    if #maps > Coverage.WHERE_MAX then where[#where + 1] = "+" .. (#maps - Coverage.WHERE_MAX) end
    out[#out + 1] = { key = op, what = ("%d row(s) reach the VM's unknown arm"):format(#keys),
      where = #where > 0 and table.concat(where, ", ") or "(no map reaches it)" }
  end
  return out
end

S.stdscripts = function(ctx)
  local std = ctx.data("std_scripts")
  local scripts = ctx.scripts()
  local out = {}
  for i, name in ipairs(std.order or {}) do
    local entry = std.scripts and std.scripts[name]
    local key = type(entry) == "table" and (entry.key or entry.scriptKey) or entry
    if not (type(key) == "string" and scripts[key]) then
      out[#out + 1] = { key = name, what = ("standard script %d (%s) has no script in the cache"):format(i - 1,
        tostring((std.names or {})[i])) }
    end
  end
  local bad = {}
  Coverage.eachRow(scripts, function(key, row)
    if (row.op == "callstd" or row.op == "jumpstd") and not (row.script and scripts[row.script]) then
      local name = row.std or ("#" .. tostring(row.id))
      bad[name] = bad[name] or {}
      bad[name][#bad[name] + 1] = key
    end
  end)
  for name, keys in pairs(bad) do
    out[#out + 1] = { key = name, what = ("%d %s row(s) name no script"):format(#keys, "callstd/jumpstd"),
      where = Coverage.whereOf(ctx, keys[1]) }
  end
  for mapName, map in pairs(ctx.maps()) do
    for i, ev in ipairs(map.bgEvents or {}) do
      if ev.std and not (ev.stdScript and scripts[ev.stdScript]) and not (ev.scriptKey and scripts[ev.scriptKey]) then
        out[#out + 1] = { key = mapName .. " sign " .. i, what = "names standard script " .. tostring(ev.std)
          .. ", which resolves to nothing", where = mapName }
      end
    end
  end
  return out
end

-- An object's coordinate as the ROM means it: the extractor keeps the byte,
-- so a twin a few cells west or north of the map is 248..255 (-8..-1).  The
-- long routes have real coordinates past 127, so only that last stretch is
-- taken as negative.
function Coverage.signed(v)
  if type(v) ~= "number" then return nil end
  return v >= 248 and v - 256 or v
end

-- The cell of a map that a neighbour's out-of-bounds cell (x, y) is, by the
-- connection it falls in: name, nx, ny (cells; a block is two).
function Coverage.acrossSeam(maps, map, x, y)
  local w, h = (map.width or 0) * 2, (map.height or 0) * 2
  local dir
  if x < 0 then dir = "west" elseif x >= w then dir = "east"
  elseif y < 0 then dir = "north" elseif y >= h then dir = "south" end
  if not dir then return nil end
  local c = (map.connections or {})[dir]
  local other = c and maps[c.mapId]
  if not other then return nil, dir end
  local off = (c.offset or 0) * 2
  if dir == "east" then return c.mapId, x - w, y - off end
  if dir == "west" then return c.mapId, x + other.width * 2, y - off end
  if dir == "north" then return c.mapId, x - off, y + other.height * 2 end
  return c.mapId, x - off, y - h
end

-- An object's trainer data: OBJECTTYPE_TRAINER with class 0 is loaded by
-- its script (`trainer` in it), so only a class given here is checked.
local function checkTrainer(w, o, add)
  local t = o.trainer
  if type(t) ~= "table" or (t.class or 0) == 0 then return end
  local class = w.classIndex[t.class]
  if not class then return add("trainer class " .. tostring(t.class) .. " is not in the cache") end
  if t.id and not (class.trainers or {})[t.id] then
    add(("trainer %s #%s has no party"):format(tostring(class.id), tostring(t.id)))
  end
  for _, field in ipairs({ "seenText", "winText", "afterText", "lossText" }) do
    local key = t[field]
    if type(key) == "string" and not w.text[key] and not w.scripts[key] then
      add(("trainer's %s %s is not in the cache"):format(field, key))
    end
  end
end

-- A seam twin: an object outside its map's bounds is drawn by the
-- neighbour; SeamTwins drops the ghost when the neighbour holds the same
-- sprite on the same cell.  Its trainer data points into the other map's
-- bank and is never read, so it is not checked.
local function checkTwin(w, map, o, x, y, add)
  local other, nx, ny = Coverage.acrossSeam(w.maps, map, x, y)
  if not other then return add(("outside the map (%d, %d) with no connection there"):format(x, y)) end
  for _, p in ipairs(w.maps[other].objects or {}) do
    if p.x == nx and p.y == ny and p.sprite == o.sprite then return end
  end
  add(("outside the map, on %s (%d, %d), with no %s twin there"):format(other, nx, ny, tostring(o.sprite)))
end

local function checkObject(w, ctx, map, o, add)
  if o.sprite and not (w.sprites[o.sprite] or w.slots[o.sprite] or S.monSpriteCovered(ctx, o.sprite)) then
    add("sprite " .. tostring(o.sprite) .. " resolves to nothing")
  end
  if o.scriptKey and not w.scripts[o.scriptKey] then add("script " .. o.scriptKey .. " is not in the cache") end
  if type(o.text) == "string" and not w.text[o.text] then add("text " .. o.text .. " is not in the cache") end
  local item = o.item
  if type(item) == "string" and not (w.items[item] or (w.items.keyItems or {})[item]
      or item:match("^TM_") or item:match("^HM_")) then
    add("item " .. item .. " is not one of Polished's")
  end
  local x, y = Coverage.signed(o.x), Coverage.signed(o.y)
  if not (x and y) then return end
  if x >= 0 and y >= 0 and x < (map.width or 0) * 2 and y < (map.height or 0) * 2 then
    checkTrainer(w, o, add)
  else
    checkTwin(w, map, o, x, y, add)
  end
end

local function checkEvents(w, mapName, map, out)
  for i, ev in ipairs(map.bgEvents or {}) do
    local key = mapName .. " sign " .. i
    if ev.scriptKey and not w.scripts[ev.scriptKey] then
      out[#out + 1] = { key = key, what = "script " .. ev.scriptKey .. " is not in the cache", where = mapName }
    end
    if type(ev.text) == "string" and not w.text[ev.text] then
      out[#out + 1] = { key = key, what = "text " .. ev.text .. " is not in the cache", where = mapName }
    end
  end
  for i, ev in ipairs(map.coordEvents or {}) do
    if ev.scriptKey and not w.scripts[ev.scriptKey] then
      out[#out + 1] = { key = mapName .. " coord " .. i, what = "script " .. ev.scriptKey .. " is not in the cache",
        where = mapName }
    end
  end
end

S.objects = function(ctx)
  local trainers = ctx.data("trainers")
  local w = { maps = ctx.maps(), scripts = ctx.scripts(), text = ctx.data("text"), sprites = ctx.data("sprites"),
    items = ctx.data("items"), slots = ctx.variableSlots(), classIndex = {} }
  for _, class in pairs(trainers.classes or {}) do
    if type(class) == "table" and class.index then w.classIndex[class.index] = class end
  end
  local out = {}
  local names = {}
  for name in pairs(w.maps) do names[#names + 1] = name end
  table.sort(names)
  for _, mapName in ipairs(names) do
    local map = w.maps[mapName]
    for _, o in ipairs(map.objects or {}) do
      local key = mapName .. " object " .. tostring(o.index)
      checkObject(w, ctx, map, o, function(what) out[#out + 1] = { key = key, what = what, where = mapName } end)
    end
    checkEvents(w, mapName, map, out)
  end
  return out
end

require("tools.coverage_more")(Coverage, S)

-- ------------------------------------------------------------------ allow list

-- section<TAB>key<TAB>reason; # comments.  Answers { [section] = { [key] =
-- reason } } and the problems with the file (a line without a reason).
function Coverage.parseAllow(src)
  local allow, problems = {}, {}
  local n = 0
  for line in (src or ""):gmatch("[^\n]*") do
    n = n + 1
    if line:match("%S") and not line:match("^%s*#") then
      local section, key, reason = line:match("^([^\t]+)\t([^\t]+)\t(.*%S)%s*$")
      if not section then
        problems[#problems + 1] = ("line %d: want section<TAB>key<TAB>reason"):format(n)
      else
        allow[section] = allow[section] or {}
        allow[section][key] = reason
      end
    end
  end
  return allow, problems
end

-- ------------------------------------------------------------------ the run

-- Runs the sections; answers { [section] = { findings, allowed, stale } }
-- and the count of findings not on the list.
function Coverage.run(ctx, sections, allow)
  local result, open = {}, 0
  for _, name in ipairs(sections) do
    local found = S[name](ctx)
    table.sort(found, function(a, b) return a.key < b.key end)
    local list = (allow or {})[name] or {}
    local r = { findings = {}, allowed = {}, stale = {} }
    local seen = {}
    for _, f in ipairs(found) do
      seen[f.key] = true
      if list[f.key] then
        f.reason = list[f.key]
        r.allowed[#r.allowed + 1] = f
      else
        r.findings[#r.findings + 1] = f
      end
    end
    for key in pairs(list) do
      if not seen[key] then r.stale[#r.stale + 1] = key end
    end
    table.sort(r.stale)
    open = open + #r.findings
    result[name] = r
  end
  return result, open
end

local function cell(s) return (tostring(s or ""):gsub("|", "\\|"):gsub("\n", " ")) end

function Coverage.report(result, sections, open)
  local lines = { "# Coverage against the ROM", "" }
  local totals = {}
  for _, name in ipairs(sections) do
    local r = result[name]
    totals[#totals + 1] = ("%s %d"):format(name, #r.findings)
    lines[#lines + 1] = ("## %s"):format(name)
    lines[#lines + 1] = ""
    if #r.findings == 0 then
      lines[#lines + 1] = "No finding."
    else
      lines[#lines + 1] = "| Entry | What | Where |"
      lines[#lines + 1] = "| --- | --- | --- |"
      for _, f in ipairs(r.findings) do
        lines[#lines + 1] = ("| `%s` | %s | %s |"):format(cell(f.key), cell(f.what), cell(f.where))
      end
    end
    if #r.allowed > 0 then
      lines[#lines + 1] = ""
      lines[#lines + 1] = ("%d more on the allow list."):format(#r.allowed)
    end
    if #r.stale > 0 then
      lines[#lines + 1] = ""
      lines[#lines + 1] = "On the allow list and no longer found (remove them): "
        .. table.concat(r.stale, ", ") .. "."
    end
    lines[#lines + 1] = ""
  end
  lines[#lines + 1] = ("Summary: %d finding(s) not on the allow list (%s)."):format(open, table.concat(totals, ", "))
  return table.concat(lines, "\n") .. "\n"
end

-- ------------------------------------------------------------------ main

local function main(args)
  local root, out
  local sections = {}
  local i = 1
  while i <= #args do
    local a = args[i]
    if a == "--out" then out = args[i + 1]; i = i + 1
    elseif a == "--section" then sections[#sections + 1] = args[i + 1]; i = i + 1
    elseif not root then root = a
    else io.stderr:write("unknown argument: " .. a .. "\n"); return 2 end
    i = i + 1
  end
  root = root or os.getenv("POKEPORT_POLISHED_CACHE")
  if not root or root == "" then
    io.stderr:write("usage: luajit tools/coverage.lua CACHE [--out FILE] [--section NAME]...\n")
    return 2
  end
  if #sections == 0 then sections = Coverage.SECTIONS end
  for _, name in ipairs(sections) do
    if not S[name] then io.stderr:write("no section " .. name .. "\n"); return 2 end
  end
  local allow, problems = Coverage.parseAllow(readFile(Coverage.ALLOW))
  for _, p in ipairs(problems) do io.stderr:write(Coverage.ALLOW .. ": " .. p .. "\n") end
  local ctx = Coverage.context(root, os.getenv("ENGINE"))
  local result, open = Coverage.run(ctx, sections, allow)
  local text = Coverage.report(result, sections, open)
  if out then
    local f = assert(io.open(out, "wb"))
    f:write(text)
    f:close()
    print(("coverage: %d finding(s) not on the allow list; report in %s"):format(open, out))
  else
    io.write(text)
  end
  return (open > 0 or #problems > 0) and 1 or 0
end

if arg and arg[0] and arg[0]:match("coverage%.lua$") then
  os.exit(main(arg))
end

return Coverage
