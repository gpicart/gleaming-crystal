-- tools/coverage.lua's sections on a fixture, without the ROM
-- (docs/dev/auto-audits-plan.md, PR 1).  Each section is fed a small world
-- with one covered entry and one that is not, and must name only the second.
-- The real run is `luajit tools/coverage.lua CACHE`.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local Coverage = dofile("tools/coverage.lua")
local checks = require("tests.polished_harness").new()
local check, eq = checks.check, checks.eq

local function keys(findings)
  local out = {}
  for _, f in ipairs(findings) do out[#out + 1] = f.key end
  table.sort(out)
  return table.concat(out, ",")
end

-- ------------------------------------------------------------------ helpers

eq(Coverage.stripComments('x = "a" -- SPRITE_GONE\n--[[ BIG ]] y'), 'x = "a" \n y', "comments are dropped")
local tokens = Coverage.tokens({ "f" }, function() return 'local t = { ODD_SOUVENIR = 1 } -- POKE_DOLL' end)
check(tokens.ODD_SOUVENIR ~= nil and tokens.POKE_DOLL == nil, "a token in code counts, one in a comment does not")
local sprites = Coverage.spriteNames({ "f" }, function() return 'a = "SPRITE_A"; b = List.SPRITE_X; c = SPRITE_B' end)
check(sprites.SPRITE_A and sprites.SPRITE_B and not sprites.SPRITE_X, "a field named SPRITE_* is not a sprite")
eq(Coverage.signed(251), -5, "251 is -5")
eq(Coverage.signed(200), 200, "a long route's 200 stays 200")
local ops = Coverage.vmOps('if op == "end" then elseif op == "sjump" then end')
check(ops["end"] and ops.sjump and not ops.other, "the VM's arms are its op == comparisons")

-- An object at (25, 22) on a 10-block-wide map is on its east neighbour at
-- (5, 8) when the connection's offset is 7 (Route 39 and Route 38's Olivia).
local seamMaps = {
  WEST = { width = 10, height = 27, connections = { east = { mapId = "EAST", offset = 7 } } },
  EAST = { width = 20, height = 9, connections = {} },
}
local other, nx, ny = Coverage.acrossSeam(seamMaps, seamMaps.WEST, 25, 22)
check(other == "EAST" and nx == 5 and ny == 8, "the seam's cell across the east connection")

-- ------------------------------------------------------------------ fixture

local scripts = {
  ["01:0001"] = { { op = "special", special = "HandledSpecial" }, { op = "special", special = "MissingSpecial" },
    { op = "writetext" }, { op = "brandnewop" }, { op = "callstd", std = "GoodStd", script = "01:0010" },
    { op = "jumpstd", std = "BadStd" } },
  ["01:0010"] = { { op = "end" } },
}
local maps = {
  TOWN = {
    width = 10, height = 9, connections = { east = { mapId = "ROUTE", offset = 0 } },
    objects = {
      { index = 1, sprite = "SPRITE_GUY", x = 2, y = 2, scriptKey = "01:0001" },
      { index = 2, sprite = "SPRITE_NOPE", x = 3, y = 3 },
      { index = 3, sprite = "SPRITE_GUY", x = 21, y = 4 },  -- twin on ROUTE (1, 4)
      { index = 4, sprite = "SPRITE_GUY", x = 22, y = 5 },  -- no twin on ROUTE (2, 5)
      { index = 5, sprite = "SPRITE_GUY", x = 4, y = 4, scriptKey = "99:9999" },
      { index = 6, sprite = "SPRITE_GUY", x = 5, y = 5, type = "OBJECTTYPE_GENERICTRAINER",
        trainer = { class = 9, id = 2, seenText = "t1" } },
    },
    bgEvents = { { text = "t1" }, { text = "t404" } },
    coordEvents = {},
  },
  ROUTE = { width = 10, height = 9, connections = {},
    objects = { { index = 1, sprite = "SPRITE_GUY", x = 1, y = 4 } } },
}
local data = {
  scripts = scripts, maps = maps,
  text = { t1 = "hello" },
  sprites = { SPRITE_GUY = { image = "guy.png" }, SPRITE_LOST = { image = "lost.png" } },
  constants = {
    spriteOrder = { "SPRITE_NONE", "SPRITE_GUY", "SPRITE_LOST", "SPRITE_GONE", "SPRITE_SLOT", "UNUSED_10" },
    specialOrder = { "HandledSpecial", "MissingSpecial", "UncalledSpecial" },
  },
  items = {
    POTION = { pocket = "MEDICINE", fieldMenu = "ITEMMENU_PARTY", battleMenu = "ITEMMENU_PARTY" },
    ODD_THING = { pocket = "ITEM", fieldMenu = "ITEMMENU_PARTY", battleMenu = "ITEMMENU_NOUSE" },
    NUGGET = { pocket = "ITEM", fieldMenu = "ITEMMENU_NOUSE", battleMenu = "ITEMMENU_NOUSE" },
    CART_ITEM = { pocket = "ITEM", fieldMenu = "ITEMMENU_CLOSE", battleMenu = "ITEMMENU_NOUSE" },
    keyItems = { TICKET = { fieldMenu = "ITEMMENU_CURRENT", battleMenu = "ITEMMENU_NOUSE" } },
  },
  std_scripts = { order = { "GoodStd", "BadStd" }, names = { "good", "bad" },
    scripts = { GoodStd = { key = "01:0010" }, BadStd = { key = "77:7777" } } },
  trainers = { classes = { HIKER = { index = 9, id = "HIKER", trainers = { {}, {} } } } },
}
local ctx = {
  data = function(name) return data[name] end,
  maps = function() return maps end,
  scripts = function() return scripts end,
  reached = Coverage.reach(maps, scripts),
  cart = function() return { CART_ITEM = "cart/runtime/X.lua", SPRITE_SLOT = "cart/runtime/Y.lua" } end,
  engineGen2 = function() return {} end,
  spriteNames = function(which)
    local file = "src/world/gen2/World.lua"
    if which == "engine" then return { SPRITE_GUY = file, SPRITE_OLD = file } end
    return { SPRITE_CARTS = "cart/runtime/Z.lua" }
  end,
  engineItemRecords = function() return { POTION = {} } end,
  engineSpecials = function() return { HandledSpecial = function() end } end,
  cartSpecials = function() return { HANDLERS = {} } end,
  vmSource = function() return 'if op == "writetext" then elseif op == "end" then elseif op == "special" then '
    .. 'elseif op == "callstd" then elseif op == "jumpstd" then end' end,
  scriptLink = function() return { SHORTHANDS = {} }, { OWN = {} } end,
  cartFiles = {},
  read = function() return nil end,
  variableSlots = function() return { SPRITE_SLOT = 0 } end,
  sheetExists = function(image) return image == "guy.png" end,
}

check(ctx.reached["01:0010"] and ctx.reached["01:0010"].TOWN, "a script a map's script names is reached from the map")

eq(keys(Coverage.S.items(ctx)), "ODD_THING,TICKET", "items: the usable ones nothing names")
eq(keys(Coverage.S.sprites(ctx)), "SPRITE_CARTS,SPRITE_GONE,SPRITE_LOST,SPRITE_OLD",
  "sprites: no sheet, a missing sheet file, and names the code uses that Polished lacks")
local specials = Coverage.S.specials(ctx)
eq(keys(specials), "MissingSpecial", "specials: only a called one with no handler")
eq(specials[1] and specials[1].where, "TOWN", "specials: where it is called")
eq(keys(Coverage.S.commands(ctx)), "brandnewop", "commands: an op with no arm")
eq(keys(Coverage.S.stdscripts(ctx)), "BadStd,BadStd", "stdscripts: the bad entry and the row naming it")
eq(keys(Coverage.S.objects(ctx)), "TOWN object 2,TOWN object 4,TOWN object 5,TOWN sign 2",
  "objects: a sprite, a twin, a script and a text that resolve to nothing")

-- ------------------------------------------------------------------ second half

local function secondHalf()

  -- sound: a script's id, a map's song, a label in code; Music_Nothing and a
  -- Crystal label the cart answers count as present.
  local labels = Coverage.soundLabels({ "f" }, function()
    return 'play("Sfx_Good"); play(\'Music_Theme\') -- "Sfx_Commented"\nlocal s = "Cry_Not"'
  end)
  check(labels.Sfx_Good and labels.Music_Theme and not labels.Sfx_Commented and not labels.Cry_Not,
    "sound labels: quoted Sfx_/Music_ in code only")
  local soundData = {
    constants = { sfxOrder = { "Sfx_Good", "Sfx_Gone" }, musicOrder = { "Music_Nothing", "Music_Theme" } },
    cart_audio = { sfx = { Sfx_Good = {}, Sfx_Polished = {} }, songs = { Music_Theme = {} },
      failed = {}, sfxFailed = {} },
  }
  local soundCtx = {
    data = function(name) return soundData[name] end,
    scripts = function() return { ["02:0001"] = { { op = "playsound", id = 0 }, { op = "playsound", id = 1 } } } end,
    maps = function() return { A = { music = 0 }, B = { music = 1 } } end,
    soundAliases = function() return { Sfx_Crystal = "Sfx_Polished" } end,
    soundLabels = function(which)
      if which == "engine" then return { Sfx_Crystal = "src/ui/gen2/X.lua" } end
      return { Sfx_Typo = "cart/runtime/Y.lua" }
    end,
  }
  eq(keys(Coverage.S.sound(soundCtx)), "Sfx_Gone,Sfx_Typo", "sound: a script's missing effect and a code typo")

  -- effects and abilities
  local battleData = {
    moves = { TACKLE = { effect = "EFFECT_NORMAL_HIT" }, ODD = { effect = "EFFECT_ODD" },
      SEEN = { effect = "EFFECT_SEEN" } },
    items = { CHARM = { heldEffect = "HELD_CHARM" }, TAG = { heldEffect = "HELD_TAG" },
      PLAIN = { heldEffect = "HELD_NONE" } },
    pokemon = { A = { abilities = { "BLAZE", "NO_ABILITY" } }, B = { abilities = { "ODD_SKILL" } } },
  }
  local battleCtx = {
    data = function(name) return battleData[name] end,
    engineGen2 = function() return { EFFECT_SEEN = "e" } end,
    cart = function() return { TAG = "c" } end,
    cartBattle = function() return { BLAZE = "c" } end,
  }
  eq(keys(Coverage.S.effects(battleCtx)), "EFFECT_ODD,HELD_CHARM",
    "effects: nothing names the effect or an item that has it")
  eq(keys(Coverage.S.abilities(battleCtx)), "ODD_SKILL", "abilities: one the cart's battle code never names")

  -- text
  check(Coverage.allCaps("CANCEL") and Coverage.allCaps("PARTY <PK><MN>") and not Coverage.allCaps("Cancel")
    and not Coverage.allCaps("{PLAYER}'s PC") and not Coverage.allCaps("A"), "capitals: Crystal's menus only")
  local textCtx = {
    crystalText = function() return { ["M.Quit"] = "QUIT", ["M.Fixed"] = "FIXED", ["M.Merged"] = "MERGED",
      ["M.Named"] = "NAMED", ["M.Mixed"] = "Mixed" } end,
    data = function() return { ["M.Merged"] = "Merged" } end,
    romTextCode = function() return { ["M.Fixed"] = "Fixed" } end,
    cart = function() return { ["M.Named"] = "c" } end,
    engineTextFiles = function() return { ".upstream/src/ui/gen2/M.lua" } end,
    read = function() return 'a("M.Quit") b("M.Fixed") c("M.Merged") d("M.Named") e("M.Mixed") -- "M.Gone"' end,
  }
  local textFound = Coverage.S.text(textCtx)
  eq(keys(textFound), "src/ui/gen2/M.lua", "text: one finding per engine file")
  local textWhat = textFound[1] and textFound[1].what or ""
  check(textWhat:find("M.Quit", 1, true) and not textWhat:find("M.Fixed", 1, true),
    "text: only the label nothing covers")
  eq(keys(Coverage.S.text({ crystalText = function() return false end })), "(Crystal's rom_text)",
    "text: no Crystal cache is a finding, not a pass")

  -- collision
  eq(Coverage.engineCollStd('local TILE_COLLISION_STD_SCRIPTS = {\n  [0x93] = "PCScript", -- COLL_PC\n}')[0x93],
    "PCScript", "the engine's std table, from its source")
  check(Coverage.namesByte("X = { [0x85] = true }", 0x85) and Coverage.namesByte("if c == 0x60 then", 0x60)
    and Coverage.namesByte("S.STOP = 0x80", 0x80) and not Coverage.namesByte("-- [0x85]", 0x85)
    and Coverage.namesByte("return math.floor(c / 16) == 7", 0x72, true), "a byte named in code")
  local collMaps = { HOUSE = { tileset = "T", blocks = { 0, 1 } }, BEACH = { tileset = "T", blocks = { 2 } } }
  local collCtx = {
    maps = function() return collMaps end,
    data = function() return { T = { collision = { { 0x00, 0x9b, 0x93, 0x07 }, { 0x92, 0x00, 0x00, 0x00 },
      { 0x85, 0x23, 0xee, 0x00 } } } } end,
    engineSource = function(rel)
      if rel == "world/gen2/World" then return 'TILE_COLLISION_STD_SCRIPTS = { [0x93] = "PCScript" }' end
      if rel == "world/gen2/Permissions" then return "local ICE = { [0x23] = true }" end
      return ""
    end,
    cartCollStd = function() return { [0x9b] = "RefrigeratorScript" } end,
    read = function() return nil end,
  }
  eq(keys(Coverage.S.collision(collCtx)), "$85 COLL_PUDDLE,$92 COLL_TRASH_CAN,$ee",
    "collision: a std script nothing runs, a routine nothing does, a byte Polished never names")
end
secondHalf()

-- ------------------------------------------------------------------ allow list

local allow, problems = Coverage.parseAllow("# c\nitems\tTICKET\tisn't the time\nbroken line\n")
eq(allow.items and allow.items.TICKET, "isn't the time", "the allow list's reason")
eq(#problems, 1, "a line with no reason is a problem")
local result, open = Coverage.run(ctx, { "items" }, { items = { TICKET = "why", GONE_ITEM = "old" } })
eq(open, 1, "an allowed finding does not count")
eq(#result.items.allowed, 1, "it is listed as allowed")
eq(result.items.stale[1], "GONE_ITEM", "an entry no longer found is stale")
local text = Coverage.report(result, { "items" }, open)
check(text:find("`ODD_THING`", 1, true) and text:find("Summary: 1 finding", 1, true), "the report names it and sums up")

print(("polished cart coverage: %d/%d checks passed"):format(checks.passed, checks.total))
if checks.passed ~= checks.total then os.exit(1) end
