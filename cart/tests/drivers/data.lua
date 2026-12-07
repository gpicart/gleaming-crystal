-- Polished's data reaches the engine, and Crystal's does not reach the world
-- (docs/dev/phase2-plan.md, PR 2).
--
--   POLISHED_ROM=<rom> tools/cart_run.sh cart/tests/drivers/data.lua
--   CART_OFF=1 tools/cart_run.sh cart/tests/drivers/data.lua   (Crystal alone)
--
-- With the cart: game.data's world tables are the cart's, the world built
-- from them holds 605 maps and 45 tilesets, the merged constants and engine
-- texts are Polished's, and no id that only Crystal has is visible in any
-- world table.  Without it: the same tables are Crystal's, unchanged.
local L = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/lib.lua")

-- world field -> game.data key -> cache module
local TABLES = {
  { field = "maps", key = "gen2Maps", file = "maps" },
  -- converted by the cart (cart/runtime/Tilesets.lua); Crystal's file for
  -- the leak check is still tilesets.lua
  { field = "tilesets", key = "gen2Tilesets", file = "cart_tilesets", crystalFile = "tilesets" },
  { field = "sprites", key = "gen2Sprites", file = "sprites" },
  { field = "scripts", key = "gen2Scripts", file = "scripts" },
  { field = "text", key = "gen2Text", file = "text" },
  { field = "stdScripts", key = "gen2StdScripts", file = "std_scripts" },
  { field = "roofs", key = "gen2Roofs", file = "roofs" },
  { field = "landmarks", key = "gen2Landmarks", file = "landmarks" },
}

local function load(path)
  local chunk = love.filesystem.load(path)
  return chunk and chunk() or nil
end

local function count(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

return function(game)
  L.open("data")
  L.U.wait(2)
  local cart = L.cart(game)
  local crystalDir = "crystal/data/generated/"

  if os.getenv("CART_OFF") == "1" then
    L.check(cart == nil, "the cart is not installed")
    -- Crystal's own tables, give or take what the engine adds to them at
    -- boot (UnionCenter2F adds the link rooms to gen2Maps): every Crystal id
    -- is there and no id that only Polished has.
    for _, t in ipairs(TABLES) do
      local mine = load(crystalDir .. (t.crystalFile or t.file) .. ".lua") or {}
      local held = game.data[t.key] or {}
      local missing = 0
      for id in pairs(mine) do if held[id] == nil then missing = missing + 1 end end
      L.check(missing == 0, "%s holds all of Crystal's %d entries (%d in all)", t.key,
        count(mine), count(held))
    end
    L.check(game.data.gen2Maps.BATTLE_FACTORY_1F == nil, "no Polished-only map (BATTLE_FACTORY_1F)")
    L.check(game.world.maps == game.data.gen2Maps, "the world walks game.data.gen2Maps")
    L.check(game.data.gen2Constants.abilityOrder == nil, "constants are Crystal's (no abilities)")
    L.pass("Crystal without the cart is unchanged")
    return
  end

  L.check(cart and cart.state == "loaded", "the cart is loaded")
  local CacheFormat = require(cart.path:gsub("[/\\]", ".") .. ".polished.CacheFormat")
  local cartDir = ("mod_cache/gleaming_crystal/polished-v%d/data/generated/"):format(CacheFormat.VERSION)

  local world = game.world
  L.check(world ~= nil and world.maps ~= nil, "a world is up (phase %s, status %s)",
    tostring(game.phase), tostring(game.status))
  -- The cart's own maps (phase 15's Orange gyms) carry `source = "cart:..."`.
  local own = 0
  for _, def in pairs(world.maps) do
    if type(def) == "table" and type(def.source) == "string" and def.source:find("^cart:") then own = own + 1 end
  end
  L.check(count(world.maps) - own == 605, "the world has %d maps, %d of them the cart's (Polished has 605)",
    count(world.maps), own)
  local bases, variants = 0, 0
  for id in pairs(world.tilesets) do
    if id:find("@", 1, true) then variants = variants + 1 else bases = bases + 1 end
  end
  L.check(bases == 45, "and %d tilesets (45), plus %d roof variants", bases, variants)

  local crystalOnly, details = 0, {}
  for _, t in ipairs(TABLES) do
    local polished = load(cartDir .. t.file .. ".lua") or {}
    local crystal = load(crystalDir .. (t.crystalFile or t.file) .. ".lua") or {}
    local held = world[t.field]
    if t.field == "landmarks" then held = game.data[t.key] end
    L.check(held == game.data[t.key], "world.%s is game.data.%s", t.field, t.key)
    -- The side tables DataRouting's `fill` keeps from Crystal's
    -- (gen1recomp v0.4.7 reads them; phase 35).
    local okR, Routing = pcall(require, "mods.gleaming_crystal.runtime.DataRouting")
    local kept = {}
    for _, k in ipairs(okR and Routing.filled and Routing.filled[t.key] or {}) do kept[k] = true end
    if t.field == "text" then kept.labels = true end
    local leaked = 0
    for id, entry in pairs(held or {}) do
      -- The cart's own defs may reuse a Crystal name (FieldRocks.lua's
      -- SPRITE_ROCK and SPRITE_BOULDER, Polished's pictures).
      local cartDef = type(entry) == "table" and type(entry.source) == "string" and entry.source:sub(1, 5) == "cart:"
      if crystal[id] ~= nil and polished[id] == nil and not kept[id] and not cartDef then
        leaked = leaked + 1
        L.say("%s: Crystal's %s, not Polished's", t.field, tostring(id))
      end
    end
    crystalOnly = crystalOnly + leaked
    details[#details + 1] = ("%s %d/%d"):format(t.field, count(held), count(polished))
    -- The cart adds one script per sign it renumbers (MapEvents.lua,
    -- "cart:bg:<map>:<n>") and the fruit tree sprites (FruitTrees.lua,
    -- "SPRITE_CART_FRUIT_<kind>") and its own maps (OrangeGyms.lua, a def
    -- with `source = "cart:..."`); every other entry is the cache's.
    local own2 = 0
    for id, entry in pairs(held or {}) do
      if kept[id] then entry = { source = "cart:fill" } end
      -- DataRouting.textLabels' lines ("polished:<label>", "crystal:<label>").
      local cartOwn = type(id) == "string" and (id:sub(1, 5) == "cart:" or id:sub(1, 12) == "SPRITE_CART_"
          or id:sub(1, 9) == "polished:" or id:sub(1, 8) == "crystal:" or (t.field == "text" and id == "labels"))
        or (type(entry) == "table" and type(entry.source) == "string" and entry.source:sub(1, 5) == "cart:")
      if not cartOwn then own2 = own2 + 1 end
    end
    if own2 ~= count(polished) then
      local odd = {}
      for id, entry in pairs(held or {}) do
        -- The ones counted as the cache's that it does not have, first.
        local cartish = type(id) == "string" and (id:find("^cart:") or id:find("^SPRITE_CART_")
            or id:find("^polished:") or id:find("^crystal:") or id == "labels")
          or (type(entry) == "table" and type(entry.source) == "string" and entry.source:sub(1, 5) == "cart:")
        if polished[id] == nil and not cartish then table.insert(odd, 1, tostring(id)) end
      end
      while #odd > 6 do table.remove(odd) end
      L.say("%s: own %d, the cache's %d; not the cache's: %s", t.field, own2, count(polished), table.concat(odd, ", "))
    end
    L.check(own2 == count(polished), "%s has the cart's %d entries (%d added by the cart)",
      t.field, count(polished), count(held) - own2)
  end
  L.say("entries: %s", table.concat(details, ", "))
  L.check(crystalOnly == 0, "%d Crystal-only ids visible in the world's tables", crystalOnly)

  local constants = game.data.gen2Constants
  L.check(constants.abilityOrder ~= nil and #constants.abilityOrder == 155,
    "constants are merged with Polished's (%s abilities)", tostring(constants.abilityOrder and #constants.abilityOrder))
  L.check(#constants.mapGroups == 605, "mapGroups is Polished's (%d)", #constants.mapGroups)
  L.check(#constants.battleAnimFramesetOrder > 0, "and Crystal-only keys stay (battle animation orders)")
  local polishedText = load(cartDir .. "rom_text.lua") or {}
  local same, total = 0, 0
  -- Less the lines RomTextFixes fits to Crystal's slots (or leaves
  -- Crystal's) and its code strings (phase 35).
  local okF, Fixes = pcall(require, "mods.gleaming_crystal.runtime.RomTextFixes")
  local okD, Routed = pcall(require, "mods.gleaming_crystal.runtime.DataRouting")
  local fitted = okD and Routed.fitted or {}
  local adjusted = 0
  for label, value in pairs(polishedText) do
    if fitted[label] or (okF and Fixes.CODE[label]) then adjusted = adjusted + 1
    else
      total = total + 1
      if game.data.text[label] == value then same = same + 1 end
    end
  end
  L.say("engine texts: %d fitted or code strings", adjusted)
  L.check(total > 0 and same == total, "engine texts: %d of %d labels are Polished's", same, total)

  local sylveon = game.data.pokemon.SYLVEON
  L.check(sylveon ~= nil, "species: SYLVEON is in data.pokemon (index %s)", tostring(sylveon and sylveon.index))

  if world.map then
    L.say("the world booted on %s at %s,%s", tostring(world.map.id),
      tostring(world.player and world.player.x), tostring(world.player and world.player.y))
    L.U.wait(30)
    L.U.shot(game, L.out .. "/data-boot.png")
  else
    L.say("the world has no map yet (status %s)", tostring(world.status))
  end
  L.pass("Polished's data is in the engine")
end
