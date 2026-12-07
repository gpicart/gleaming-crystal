-- The second half of tools/coverage.lua's sections (docs/dev/auto-audits-plan.md,
-- PR 2): sound, effects, abilities, text and collision.  coverage.lua loads
-- this file and gives it its section table and helpers; it reads the same
-- context (Coverage.context) and answers the same { key, what, where }.
--
--   sound      every sound effect and song a script plays (by id) or the
--              engine's Gen 2 code or the cart's code plays (by its "Sfx_" /
--              "Music_" label) is a header in the cart's converted banks
--   effects    every move effect a move has and every held effect an item
--              has is named by the engine's Gen 2 code or the cart's code
--              (or one of the moves or items that have it is)
--   abilities  every ability a species can have is named by the cart's
--              battle code (cart/runtime/battle); the engine has none
--   text       every string of Crystal's rom_text the engine names in its
--              code that is all capitals (Crystal's menus) has Polished's
--              line (the routing's merge), a RomTextFixes.CODE entry, or the
--              cart names its label; one finding per engine file
--   collision  every collision byte a map's blocks use has a name in
--              Polished; one Polished gives a std script runs it (the
--              engine's TileCollisionStdScripts or Collision.STD_SCRIPTS);
--              one Polished's code does something with is handled by the
--              engine's collision code or the cart (COLL_BEHAVIOUR)
--
-- A name in code is evidence, not proof: a table of names counts.  The
-- sections find what nothing at all mentions.
return function(Coverage, S)
  local function list(names, max)
    table.sort(names)
    local shown = {}
    for i = 1, math.min(#names, max or 4) do shown[i] = names[i] end
    if #names > (max or 4) then shown[#shown + 1] = ("+%d"):format(#names - (max or 4)) end
    return table.concat(shown, ", ")
  end

  -- ---------------------------------------------------------------- sound

  -- The "Sfx_" / "Music_" labels a file plays by name: quoted strings only,
  -- comments dropped.
  function Coverage.soundLabels(files, read)
    local set = {}
    for _, path in ipairs(files) do
      local src = read(path)
      if src then
        for label in Coverage.stripComments(src):gmatch("[\"']((%u%l+)_[%w_]+)[\"']") do
          if (label:match("^Sfx_") or label:match("^Music_")) and not set[label] then set[label] = path end
        end
      end
    end
    return set
  end

  S.sound = function(ctx)
    local constants, banks = ctx.data("constants"), ctx.data("cart_audio")
    local sfx, songs = banks.sfx or {}, banks.songs or {}
    local failed = {}
    for _, t in ipairs({ banks.failed or {}, banks.sfxFailed or {} }) do
      for k, v in pairs(t) do failed[type(k) == "string" and k or v] = true end
    end
    local aliases = ctx.soundAliases()
    local function has(label)
      -- Music_Nothing is the stop (no header); a Crystal label the cart
      -- answers with Polished's effect (Audio.CRYSTAL_LABELS) is that effect.
      if label == "Music_Nothing" then return true end
      label = aliases[label] or label
      if failed[label] then return false end
      return (label:match("^Sfx_") and sfx[label] or songs[label]) ~= nil
    end
    local out, byLabel = {}, {}
    local function want(label, where)
      if has(label) then return end
      byLabel[label] = byLabel[label] or {}
      byLabel[label][#byLabel[label] + 1] = where
    end
    Coverage.eachRow(ctx.scripts(), function(key, row)
      local label
      if row.op == "playsound" and row.id then label = (constants.sfxOrder or {})[row.id + 1]
      elseif row.op == "playmusic" and row.id then label = (constants.musicOrder or {})[row.id + 1] end
      if label then want(label, "script " .. key)
      elseif (row.op == "playsound" or row.op == "playmusic") and row.id then
        want(("%s #%d"):format(row.op, row.id), "script " .. key)
      end
    end)
    for name, map in pairs(ctx.maps()) do
      local label = map.music and (constants.musicOrder or {})[map.music + 1]
      if label then want(label, "map " .. name) end
    end
    for _, which in ipairs({ "engine", "cart" }) do
      for label, file in pairs(ctx.soundLabels(which)) do want(label, file:gsub("^.-/src/", "src/")) end
    end
    for label, wheres in pairs(byLabel) do
      out[#out + 1] = { key = label, what = "no header in the cart's banks", where = list(wheres, 3) }
    end
    return out
  end

  -- ---------------------------------------------------------------- effects

  S.effects = function(ctx)
    local engine, cart = ctx.engineGen2(), ctx.cart()
    local out = {}
    local function check(table_, field, none, kind)
      local users = {}
      for id, rec in pairs(table_) do
        local name = type(rec) == "table" and rec[field]
        if type(name) == "string" and name ~= none then
          users[name] = users[name] or {}
          users[name][#users[name] + 1] = id
        end
      end
      for name, ids in pairs(users) do
        -- the item itself named also counts (World's Cleanse Tag test,
        -- Prize's Amulet Coin)
        local named = engine[name] or cart[name]
        for _, id in ipairs(ids) do named = named or engine[id] or cart[id] end
        if not named then
          out[#out + 1] = { key = name, what = ("%d %s(s) have it; nothing names it"):format(#ids, kind),
            where = list(ids) }
        end
      end
    end
    check(ctx.data("moves"), "effect", "EFFECT_NORMAL_HIT", "move")
    check(ctx.data("items"), "heldEffect", "HELD_NONE", "item")
    return out
  end

  S.abilities = function(ctx)
    local battle = ctx.cartBattle()
    local users = {}
    for id, mon in pairs(ctx.data("pokemon")) do
      if type(mon) == "table" and type(mon.abilities) == "table" then
        for _, name in pairs(mon.abilities) do
          if type(name) == "string" and name ~= "NO_ABILITY" then
            users[name] = users[name] or {}
            users[name][id] = true
          end
        end
      end
    end
    local out = {}
    for name, set in pairs(users) do
      if not battle[name] then
        local ids = {}
        for id in pairs(set) do ids[#ids + 1] = id end
        out[#out + 1] = { key = name, what = ("%d species can have it; the cart's battle code does not name it")
          :format(#ids), where = list(ids) }
      end
    end
    return out
  end

  -- ---------------------------------------------------------------- text

  -- A line in Crystal's capitals: two capitals in a row and no small letter
  -- once {SLOTS} and <CHARS> are left out.
  function Coverage.allCaps(text)
    if type(text) ~= "string" then return false end
    local bare = text:gsub("%b{}", ""):gsub("%b<>", "")
    return bare:match("%u%u") ~= nil and not bare:match("%l")
  end

  -- The rom_text labels a file names: quoted "Owner.Label" / "Owner#n".
  function Coverage.codeLabels(src)
    local set = {}
    for label in Coverage.stripComments(src):gmatch("\"([%w_]+[%.#][%w_#%.]+)\"") do set[label] = true end
    return set
  end

  S.text = function(ctx)
    local crystal = ctx.crystalText()
    if not crystal then
      return { { key = "(Crystal's rom_text)", what = "not found: set CRYSTAL_CACHE to the engine's Crystal cache" } }
    end
    local polished, code, cart = ctx.data("rom_text"), ctx.romTextCode(), ctx.cart()
    local out = {}
    for _, path in ipairs(ctx.engineTextFiles()) do
      local src = ctx.read(path)
      local labels = {}
      for label in pairs(src and Coverage.codeLabels(src) or {}) do
        local text = crystal[label]
        if Coverage.allCaps(text) and polished[label] == nil and code[label] == nil and not cart[label] then
          labels[#labels + 1] = label .. " \"" .. text:gsub("\n", "/") .. "\""
        end
      end
      if #labels > 0 then
        out[#out + 1] = { key = (path:gsub("^.-/src/", "src/")),
          what = ("%d label(s) in capitals: %s"):format(#labels, list(labels, 3)) }
      end
    end
    return out
  end

  -- ---------------------------------------------------------------- collision

  -- constants/collision_constants.asm (Polished 3.2.3): the bytes it names.
  S.POLISHED_COLL = {
    [0x00] = "COLL_FLOOR", [0x01] = "COLL_VOID", [0x02] = "COLL_COAST_SAND", [0x07] = "COLL_WALL",
    [0x14] = "COLL_LONG_GRASS", [0x15] = "COLL_HEADBUTT_TREE", [0x18] = "COLL_TALL_GRASS",
    [0x1c] = "COLL_OVERHEAD", [0x23] = "COLL_ICE", [0x24] = "COLL_WHIRLPOOL", [0x27] = "COLL_BUOY",
    [0x29] = "COLL_WATER", [0x33] = "COLL_WATERFALL", [0x38] = "COLL_CURRENT_RIGHT",
    [0x39] = "COLL_CURRENT_LEFT", [0x3a] = "COLL_CURRENT_UP", [0x3b] = "COLL_CURRENT_DOWN",
    [0x60] = "COLL_HOLE", [0x70] = "COLL_WARP_CARPET_DOWN", [0x71] = "COLL_DOOR", [0x72] = "COLL_LADDER",
    [0x73] = "COLL_AWNING", [0x76] = "COLL_WARP_CARPET_LEFT", [0x78] = "COLL_WARP_CARPET_UP",
    [0x7a] = "COLL_STAIRCASE", [0x7b] = "COLL_CAVE", [0x7c] = "COLL_WARP_PANEL",
    [0x7e] = "COLL_WARP_CARPET_RIGHT", [0x80] = "COLL_STOP_SPIN", [0x81] = "COLL_SPIN_UP",
    [0x82] = "COLL_SPIN_DOWN", [0x83] = "COLL_SPIN_LEFT", [0x84] = "COLL_SPIN_RIGHT",
    [0x85] = "COLL_PUDDLE", [0x90] = "COLL_COUNTER", [0x91] = "COLL_BOOKSHELF", [0x92] = "COLL_TRASH_CAN",
    [0x93] = "COLL_PC", [0x94] = "COLL_RADIO", [0x95] = "COLL_TOWN_MAP", [0x96] = "COLL_MART_SHELF",
    [0x97] = "COLL_TV", [0x98] = "COLL_POKECENTER_SIGN", [0x99] = "COLL_MART_SIGN",
    [0x9a] = "COLL_VENDING_MACHINE", [0x9b] = "COLL_FRIDGE", [0x9c] = "COLL_SINK", [0x9d] = "COLL_WINDOW",
    [0x9e] = "COLL_STOVE", [0x9f] = "COLL_INCENSE", [0xa0] = "COLL_LEDGE_RIGHT", [0xa1] = "COLL_LEDGE_LEFT",
    [0xa2] = "COLL_LEDGE_UP", [0xa3] = "COLL_LEDGE_DOWN", [0xa4] = "COLL_LEDGE_DOWN_RIGHT",
    [0xa5] = "COLL_LEDGE_DOWN_LEFT", [0xa6] = "COLL_LEDGE_UP_RIGHT", [0xa7] = "COLL_LEDGE_UP_LEFT",
    [0xb0] = "COLL_RIGHT_WALL", [0xb1] = "COLL_LEFT_WALL", [0xb2] = "COLL_TOP_WALL",
    [0xb3] = "COLL_BOTTOM_WALL", [0xb4] = "COLL_BOTTOM_RIGHT_WALL", [0xb5] = "COLL_BOTTOM_LEFT_WALL",
    [0xb6] = "COLL_TOP_RIGHT_WALL", [0xb7] = "COLL_TOP_LEFT_WALL", [0xc0] = "COLL_STAIRS_RIGHT_DOWN",
    [0xc1] = "COLL_STAIRS_LEFT_DOWN", [0xc2] = "COLL_STAIRS_RIGHT_UP", [0xc3] = "COLL_STAIRS_LEFT_UP",
    [0xd1] = "COLL_ELEVATOR_BUTTON",
  }

  -- data/collision/collision_std_scripts.asm: TileCollisionStdScripts.
  S.POLISHED_COLL_STD = {
    [0x91] = "MagazineBookshelfScript", [0x92] = "TrashCanScript", [0x93] = "PCScript",
    [0x94] = "Radio1Script", [0x95] = "TownMapScript", [0x96] = "MerchandiseShelfScript", [0x97] = "TVScript",
    [0x98] = "PokeCenterSignScript", [0x99] = "MartSignScript", [0x9a] = "VendingMachineScript",
    [0x9b] = "RefrigeratorScript", [0x9c] = "SinkScript", [0x9d] = "WindowScript", [0x9e] = "StoveScript",
    [0x9f] = "IncenseBurnerScript", [0xd1] = "ElevatorButtonScript",
  }

  -- The bytes Polished's overworld code does something with besides the
  -- permission, and the routine.  `engine`: where the engine handles the same
  -- byte the same way (checked: the file names the byte); `cart`: the cart
  -- file that does (checked the same way).  Neither: a finding.
  S.COLL_BEHAVIOUR = {
    [0x02] = { "RenderShamoutiCoastSand" },
    [0x14] = { "CheckGrassCollision, ShakeGrass", engine = "world/gen2/Permissions" },
    [0x15] = { "TryHeadbuttOW", engine = "world/gen2/Permissions" },
    [0x18] = { "CheckGrassCollision, ShakeGrass", engine = "world/gen2/Permissions" },
    [0x23] = { "CheckIceTile", engine = "world/gen2/Permissions" },
    [0x24] = { "TryWhirlpoolOW", engine = "world/gen2/Permissions" },
    [0x33] = { "TryWaterfallOW", engine = "world/gen2/Permissions" },
    [0x38] = { "DoPlayerMovement .water_table", engine = "world/gen2/Permissions", range = true },
    [0x39] = { "DoPlayerMovement .water_table", engine = "world/gen2/Permissions", range = true },
    [0x3a] = { "DoPlayerMovement .water_table", engine = "world/gen2/Permissions", range = true },
    [0x3b] = { "DoPlayerMovement .water_table", engine = "world/gen2/Permissions" },
    [0x60] = { "CheckWarpCollision (hole)", engine = "world/gen2/Permissions" },
    [0x70] = { "CheckDirectionalWarp", engine = "world/gen2/Permissions" },
    [0x71] = { "DoPlayerMovement .warps (down)", engine = "world/gen2/Permissions" },
    [0x72] = { "CheckWarpCollision", engine = "world/gen2/Permissions", range = true },
    [0x73] = { "DoPlayerMovement .warps (up)", cart = "Collision" },
    [0x76] = { "CheckDirectionalWarp", engine = "world/gen2/Permissions" },
    [0x78] = { "CheckDirectionalWarp", engine = "world/gen2/Permissions" },
    [0x7a] = { "DoPlayerMovement .warps (down)", engine = "world/gen2/Permissions" },
    [0x7b] = { "DoPlayerMovement .warps (down)", engine = "world/gen2/Permissions" },
    [0x7c] = { "CheckWarpFacingDown", engine = "world/gen2/Permissions" },
    [0x7e] = { "CheckDirectionalWarp", engine = "world/gen2/Permissions" },
    [0x80] = { "spin tiles", cart = "SpinTiles" }, [0x81] = { "spin tiles", cart = "SpinTiles" },
    [0x82] = { "spin tiles", cart = "SpinTiles" }, [0x83] = { "spin tiles", cart = "SpinTiles" },
    [0x84] = { "spin tiles", cart = "SpinTiles" },
    [0x85] = { "SplashPuddle" },
    [0x90] = { "CheckCounter (talk across)", engine = "world/gen2/Permissions" },
  }
  for b = 0xa0, 0xa7 do S.COLL_BEHAVIOUR[b] = { "ledge hop", engine = "core/CollPermissions", range = true } end
  for b = 0xb0, 0xb7 do S.COLL_BEHAVIOUR[b] = { "one-way wall", engine = "world/gen2/FieldMoves" } end

  -- Does the source name byte b as code: [0xNN] or == 0xNN (any case), or
  -- (`range`) the nybble test the engine writes for a whole row?
  function Coverage.namesByte(src, b, range)
    if not src then return false end
    src = Coverage.stripComments(src)
    for hex in src:gmatch("%[%s*0[xX](%x%x)%s*%]") do if tonumber(hex, 16) == b then return true end end
    for hex in src:gmatch("==%s*0[xX](%x%x)") do if tonumber(hex, 16) == b then return true end end
    -- a named constant: SpinTiles.STOP = 0x80
    for hex in src:gmatch("[%u_]+%s*=%s*0[xX](%x%x)") do if tonumber(hex, 16) == b then return true end end
    if range then
      local hi = math.floor(b / 16)
      local low = src:lower()
      if low:find(("0x%x0"):format(hi), 1, true) or low:find(("== 0x%x"):format(hi), 1, true)
        or low:find(("/ 16) == %d"):format(hi), 1, true) then return true end
    end
    return false
  end

  -- The engine's TileCollisionStdScripts, from World.lua: byte -> label.
  function Coverage.engineCollStd(src)
    local out = {}
    local body = src and src:match("TILE_COLLISION_STD_SCRIPTS%s*=%s*(%b{})")
    for hex, label in (body or ""):gmatch("%[0[xX](%x%x)%]%s*=%s*\"([%w_]+)\"") do out[tonumber(hex, 16)] = label end
    return out
  end

  -- The collision bytes the maps' blocks use: byte -> { map = true }.
  function Coverage.usedCollisions(maps, tilesets)
    local used = {}
    for id, map in pairs(maps) do
      local ts = type(map) == "table" and map.tileset and tilesets[map.tileset]
      if ts and map.blocks then
        local seen = {}
        for _, b in ipairs(map.blocks) do
          local cell = not seen[b] and ts.collision and ts.collision[b + 1]
          seen[b] = true
          for _, c in ipairs(cell or {}) do
            used[c] = used[c] or {}
            used[c][id] = true
          end
        end
      end
    end
    return used
  end

  local function behaviourFinding(ctx, b, rule)
    local engineOk = rule.engine and Coverage.namesByte(ctx.engineSource(rule.engine), b, rule.range)
    local cartOk = rule.cart and Coverage.namesByte(ctx.read("cart/runtime/" .. rule.cart .. ".lua"), b, rule.range)
    if engineOk or cartOk then return nil end
    if rule.engine or rule.cart then
      return ("Polished's %s; %s no longer names the byte"):format(rule[1], rule.engine or ("cart " .. rule.cart))
    end
    return ("Polished's %s; nothing handles it"):format(rule[1])
  end

  S.collision = function(ctx)
    local used = Coverage.usedCollisions(ctx.maps(), ctx.data("tilesets"))
    local engineStd, cartStd = Coverage.engineCollStd(ctx.engineSource("world/gen2/World")), ctx.cartCollStd()
    local out = {}
    for b, maps in pairs(used) do
      local names = {}
      for id in pairs(maps) do names[#names + 1] = id end
      local name = S.POLISHED_COLL[b]
      local key = ("$%02x %s"):format(b, name or "")
      local what
      if not name then
        what = "Polished names no collision for this byte"
      elseif S.POLISHED_COLL_STD[b] then
        local label = S.POLISHED_COLL_STD[b]
        if engineStd[b] ~= label and cartStd[b] ~= label then
          what = ("facing it runs %s in Polished; nothing runs it"):format(label)
        end
      elseif S.COLL_BEHAVIOUR[b] then
        what = behaviourFinding(ctx, b, S.COLL_BEHAVIOUR[b])
      end
      if what then out[#out + 1] = { key = key:gsub("%s+$", ""), what = what, where = list(names, 3) } end
    end
    return out
  end
end
