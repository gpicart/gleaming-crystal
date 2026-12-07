-- Where the twelve new TMs stand in the world
-- (docs/dev/tutor-sprite-and-places-plan.md, PR 2, decision 4).
--
-- Teachables.lua made TM76 to TM87; until now only the house's TM counter
-- sold them.  Each one now also has one place in the world, never later in
-- the story than the counter's badge count for it:
--
--   * BALLS: a TM ball of the cart's own on a map of Polished's.  It is a
--     copy of one of Polished's TM balls (sprite, palette, movement) with
--     the cart's TM in `cartMachine`; Items.placeOnMaps gives it the
--     engine's index and the ball's "found TM77 Mud Shot." line as it does
--     for Polished's.  The engine hides it by its own event flag once
--     picked up.
--   * GIFTS: a person of the cart's own who hands the TM over once, with
--     the cart's own lines.  `needs` is an event flag of Polished's the
--     gift waits for (Team Rocket gone from the Radio Tower); `hiddenBy`
--     hides the person while a flag of Polished's is set (the Radio
--     Tower's civilians during the takeover).  Discharge is in the Olivine
--     Lighthouse from the start, and Play Rough on Route 38 (gpicart,
--     2026-12-03: the Power Plant and Mt. Moon came too late for what
--     they do).
--   * SHOP: rows added to a TM mart of Polished's (Goldenrod Dept. Store
--     5F), at the counter's price for them.  The counter keeps its own
--     badge count: the rows are put on the engine's mart, not into the
--     ROM's mart data the counter reads.
--
-- The cart's event flags 4120 to 4128 (Boot.EVENT_BYTES keeps up to 4159):
-- one per ball, then one per gift.  TmSources reads `TmPlaces.sources()`,
-- so the TM Radar and its missing list name these places.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TmPlaces"):gsub("TmPlaces$", "")
local TmPlaces = {}

TmPlaces.FIRST_EVENT = 4120
TmPlaces.PREFIX = "cart:tmplace:"
TmPlaces.GIVE_OP = "cart_tm_place_give"
-- Polished's TM balls are OBJECTTYPE_ITEMBALL with PLAYEREVENT_TMHMBALL
-- (10) in the sight byte and a quantity of 0 (Items.placeOnMaps).
TmPlaces.BALL_SIGHT = 10
TmPlaces.BALL_SPRITE = "SPRITE_BALL_CUT_FRUIT"
-- constants/event_flags.asm: EVENT_CLEARED_RADIO_TOWER (Heist.lua,
-- Announce.lua), and the flag that hides the Radio Tower's civilians
-- while Team Rocket holds it (RadioTower1F's people).
TmPlaces.EVENT_CLEARED_RADIO_TOWER = 39
TmPlaces.EVENT_RADIO_TOWER_CIVILIANS = 1693

-- The balls: `x`, `y` a free floor cell walked to from the map's warps and
-- edges (tests/polished_cart_tmplaces_test.lua floods the map), seen in 2D
-- and 3D (cart/tests/drivers/tmplaces.lua's shots).
TmPlaces.BALLS = {
  { tm = "TM_MUD_SHOT", map = "UNION_CAVE_1F", x = 17, y = 21 },
  { tm = "TM_SNARL", map = "ILEX_FOREST", x = 2, y = 11 },
  { tm = "TM_PSYCHO_CUT", map = "RUINS_OF_ALPH_OUTSIDE", x = 5, y = 7 },
  { tm = "TM_LIQUIDATION", map = "WHIRL_ISLAND_SW", x = 7, y = 4 },
  { tm = "TM_TRIPLE_AXEL", map = "ICE_PATH_1F", x = 34, y = 12 },
  { tm = "TM_PLAY_ROUGH", map = "ROUTE_38", x = 29, y = 12 },
}

-- The gifts: the giver stands at `x`, `y` facing `facing`.
TmPlaces.GIFTS = {
  { tm = "TM_FOUL_PLAY", map = "RADIO_TOWER_1F", x = 2, y = 3, sprite = "SPRITE_GENTLEMAN", facing = "down",
    needs = TmPlaces.EVENT_CLEARED_RADIO_TOWER, hiddenBy = TmPlaces.EVENT_RADIO_TOWER_CIVILIANS, who = "producer" },
  { tm = "TM_DISCHARGE", map = "OLIVINE_LIGHTHOUSE_6F", x = 10, y = 9, sprite = "SPRITE_SAILOR", facing = "down",
    who = "keeper" },
  { tm = "TM_PHANTOM_FORCE", map = "LAVENDER_TOWN", x = 4, y = 9, sprite = "SPRITE_HEX_MANIAC", facing = "down",
    who = "medium" },
}

-- The shop: Polished's mart number (MART_GOLDENROD_5F_TM), the map whose
-- clerk opens it, and the rows with their price.
TmPlaces.SHOP = {
  mart = 9, martName = "MART_GOLDENROD_5F_TM", map = "GOLDENROD_DEPT_STORE_5F",
  rows = {
    { tm = "TM_FIRE_FANG", price = 10000 },
    { tm = "TM_ICE_FANG", price = 10000 },
    { tm = "TM_THUNDER_FANG", price = 10000 },
  },
}

-- The givers' lines, in the ROM's text format: \n the second line, \v a
-- scroll, \f a new box.  `before`: the gift is not ready yet; `give`: the
-- line before the TM; `after`: once it is given.
TmPlaces.TEXT = {
  producer = {
    before = "Team Rocket wants\nthis tower for a\vdirty trick.\f"
      .. "I'll save my best\ntrick for the one\vwho drives them\vout!",
    give = "You chased Team\nRocket out! You\vbeat them at their\vown game.\f"
      .. "This TM turns a\nfoe's own power\vagainst it. Take\vit!",
    after = "FOUL PLAY hits\nharder when the\vfoe's ATTACK is\vhigh. Fitting,\veh?",
  },
  keeper = {
    give = "I keep this light\nwith AMPHY.\fOne night it\nsparked so hard\vit charged this\vTM. Take it!",
    after = "DISCHARGE hits\nevery Pokémon\varound and can\vparalyze them.",
  },
  medium = {
    give = "The spirits here\nslip through the\vwalls at night…\fThis TM teaches\na Pokémon to\vvanish like them.",
    after = "PHANTOM FORCE\nhides for a turn,\vthen strikes\vthrough PROTECT.",
  },
}

-- ------------------------------------------------------------ the rows

-- Each ball's and gift's event flag, in table order.
function TmPlaces.ballFlag(i) return TmPlaces.FIRST_EVENT + i - 1 end
function TmPlaces.giftFlag(i) return TmPlaces.FIRST_EVENT + #TmPlaces.BALLS + i - 1 end

-- Every new TM's world place: { id, kind, map, price? }, the rows
-- TmSources adds.
function TmPlaces.sources()
  local out = {}
  for _, b in ipairs(TmPlaces.BALLS) do out[#out + 1] = { id = b.tm, kind = "Ball", map = b.map } end
  for _, g in ipairs(TmPlaces.GIFTS) do out[#out + 1] = { id = g.tm, kind = "Gift", map = g.map } end
  for _, r in ipairs(TmPlaces.SHOP.rows) do
    out[#out + 1] = { id = r.tm, kind = "Shop", map = TmPlaces.SHOP.map, price = r.price }
  end
  return out
end

-- The script keys of gift `g`.
function TmPlaces.key(g, part) return TmPlaces.PREFIX .. g.who .. (part and (":" .. part) or "") end

local function copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = type(v) == "table" and copy(v) or v end
  return out
end

-- One of Polished's TM balls, as Objects.normalize left it: the template
-- of the cart's balls.  Nil when no map has one.
function TmPlaces.template(maps)
  local ids = {}
  for id, def in pairs(maps or {}) do if type(def) == "table" then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, o in ipairs(maps[id].objects or {}) do
      if o.typeId == 1 and o.sight == TmPlaces.BALL_SIGHT and (o.quantity or 1) == 0 and not o.cartMachine then
        return o
      end
    end
  end
end

local function present(def, field, value)
  for i, o in ipairs(def.objects or {}) do
    if o[field] == value then return i end
  end
end

-- A ball of the cart's: the template's look at the row's cell.
function TmPlaces.ball(template, row, index, flag, sprites)
  local o
  if template then
    o = copy(template)
  else
    o = require(ROOT .. "OrangeGyms").object(index, row.x, row.y, TmPlaces.BALL_SPRITE, "down", sprites)
    o.type, o.typeId, o.sight, o.quantity = "OBJECTTYPE_ITEMBALL", 1, TmPlaces.BALL_SIGHT, 0
  end
  o.index, o.x, o.y = index, row.x, row.y
  o.eventFlag, o.polishedEventFlag = flag, nil
  o.item, o.itemball, o.script, o.scriptKey = nil, nil, nil, nil
  o.cartMachine = row.tm
  return o
end

-- A giver of the cart's.
function TmPlaces.giver(g, index, sprites)
  local o = require(ROOT .. "OrangeGyms").object(index, g.x, g.y, g.sprite, g.facing, sprites,
    { scriptKey = TmPlaces.key(g), cartTmGiver = g.who })
  if g.hiddenBy then o.eventFlag = g.hiddenBy end
  return o
end

-- The giver's script: the line after the gift once given; the line before
-- it while `needs` is not set; else the gift.
function TmPlaces.script(g, flag)
  local rows = {
    { op = "faceplayer" }, { op = "opentext" },
    { op = "checkevent", event = flag },
    { op = "iftrue", script = TmPlaces.key(g, "after") },
  }
  if g.needs then
    rows[#rows + 1] = { op = "checkevent", event = g.needs }
    rows[#rows + 1] = { op = "iffalse", script = TmPlaces.key(g, "before") }
  end
  local tail = {
    { op = "writetext", text = TmPlaces.key(g, "give") }, { op = "promptbutton" },
    { op = TmPlaces.GIVE_OP, tm = g.tm, flag = flag },
    { op = "writetext", text = TmPlaces.key(g, "after") }, { op = "waitbutton" },
    { op = "closetext" }, { op = "end" },
  }
  for _, r in ipairs(tail) do rows[#rows + 1] = r end
  return rows
end

local function says(key)
  return { { op = "writetext", text = key }, { op = "waitbutton" }, { op = "closetext" }, { op = "end" } }
end

-- Puts the balls, the givers, their scripts and lines on the maps, once.
-- Answers how many objects went in.
function TmPlaces.install(maps, scripts, text, sprites)
  if type(maps) ~= "table" then return 0 end
  local added = 0
  local template = TmPlaces.template(maps)
  for i, b in ipairs(TmPlaces.BALLS) do
    local def = maps[b.map]
    if type(def) == "table" then
      def.objects = def.objects or {}
      if not present(def, "cartMachine", b.tm) then
        local index = #def.objects + 1
        def.objects[index] = TmPlaces.ball(template, b, index, TmPlaces.ballFlag(i), sprites)
        added = added + 1
      end
    end
  end
  for i, g in ipairs(TmPlaces.GIFTS) do
    local def = maps[g.map]
    if type(def) == "table" then
      def.objects = def.objects or {}
      if not present(def, "cartTmGiver", g.who) then
        local index = #def.objects + 1
        def.objects[index] = TmPlaces.giver(g, index, sprites)
        added = added + 1
      end
    end
    if type(scripts) == "table" then
      scripts[TmPlaces.key(g)] = TmPlaces.script(g, TmPlaces.giftFlag(i))
      scripts[TmPlaces.key(g, "after")] = says(TmPlaces.key(g, "after"))
      if g.needs then scripts[TmPlaces.key(g, "before")] = says(TmPlaces.key(g, "before")) end
    end
    if type(text) == "table" then
      for part, line in pairs(TmPlaces.TEXT[g.who] or {}) do text[TmPlaces.key(g, part)] = line .. "{DONE}" end
    end
  end
  return added
end

-- The shop's rows on a list of engine ids (Items.state.lists' shape), each
-- once, after the ROM's.  Answers the rows added.
function TmPlaces.addShopRows(list, engineId)
  if type(list) ~= "table" then return 0 end
  local have, n = {}, 0
  for _, id in ipairs(list) do have[id] = true end
  for _, r in ipairs(TmPlaces.SHOP.rows) do
    local id = engineId and engineId(r.tm) or r.tm
    if not have[id] then
      list[#list + 1] = id
      have[id] = true
      n = n + 1
    end
  end
  return n
end

-- The shop's prices on the TMs' item records (the cart's new TMs carry 0,
-- and MartMenu prices a row from its item).
function TmPlaces.price(items)
  for _, r in ipairs(TmPlaces.SHOP.rows) do
    local def = type(items) == "table" and items[r.tm]
    if type(def) == "table" then def.price = r.price end
  end
end

function TmPlaces.apply(mod, link, Log)
  local Items = require(ROOT .. "Items")
  local game = mod.game
  local data = game and game.data
  local added = 0
  if data then
    added = TmPlaces.install(data.gen2Maps, data.gen2Scripts, data.gen2Text,
      rawget(data, "gen2Sprites") or data.sprites)
    TmPlaces.price(data.items)
  end
  -- The fangs on the 5F counter: the engine's mart and the cart's copy of
  -- its list (Items.martFor stages it for a mart with a tail).
  local rows = 0
  local lists = Items.state and Items.state.lists
  if lists and lists[TmPlaces.SHOP.mart] then
    rows = TmPlaces.addShopRows(lists[TmPlaces.SHOP.mart], Items.engineId)
    local registry = mod.content and mod.content.marts
    if registry then
      pcall(registry.override, registry, tostring(TmPlaces.SHOP.mart), lists[TmPlaces.SHOP.mart])
    end
  end
  if link and link.OWN then
    -- GiveTMHMScript: the engine's verbosegiveitem on the TM's own index
    -- (a machine rings the TM jingle), then the gift's flag.
    link.OWN[TmPlaces.GIVE_OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      local def = cmd and g and g.data and g.data.items and g.data.items[cmd.tm]
      if not (vm and def and def.index) then return nil end
      local row = { op = "verbosegiveitem", item = def.index, quantity = 1 }
      local results = { link.call(next, ctx, "verbosegiveitem", { def.index, 1 }, row) }
      if cmd.flag and vm.events then vm.events:set(cmd.flag, true) end
      if Log then Log.say("tm places: %s given", tostring(cmd.tm)) end
      return unpack(results)
    end
  end
  if Log then
    Log.say("tm places: %d objects (%d balls, %d givers), %d shop rows", added, #TmPlaces.BALLS,
      #TmPlaces.GIFTS, rows)
  end
  return added
end

return TmPlaces
