-- The house's furniture (docs/dev/furniture-plan.md, PR 1).
--
-- Not Polished's: gpicart's idea (2026-11-18), more furniture for the
-- house's room.  Every piece is a block of the room's own tileset
-- (TILESET_JOHTO_HOUSE), so nothing is drawn and the 3D shapes of
-- voxel/johto_house.lua serve most of them:
--
--   * beds of four colours (the Johto homes' single beds), each one a bed
--     to sleep in as the house's own bed is (Bed.lua, healing);
--   * a big table, potted plants and a flower box;
--   * rug squares of four colours, walked on, as many as fit: side by side
--     they make a bigger rug;
--   * PR 2: against the north wall, on the posters' slots
--     (HouseDecor.ANCHORS.wall): a TV, a radio, a fridge, a stove, a
--     bookcase, a dresser, and four pictures.  The ROM draws the TV, the
--     stove, the dresser and three of the pictures only beside something
--     else: those blocks are the cart's (Tilesets.EXTRA_BLOCKS, $9e-$a3),
--     of the same tiles.
--
-- Each is a row of HouseDecor.CART_PIECES (kind "furniture" or "rug"),
-- set up on any free floor block by the decorating mode, the way kept open
-- (HouseDecor.fits).  `solid` is the block's solid cells, as its tiles'
-- collision reads ({ dx, dy } in the block), for the way's check;
-- `surface` the cells a doll may stand on (PR 3: the big table, the
-- bookcase's and the dresser's tops).
--
-- Bought once each from the estate agent's FURNITURE row
-- (ui/FurnitureShop.lua), at the price below (half with CASUAL):
-- save.gleamingHouse.furniture = { [id] = true }.
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseFurniture"):gsub("HouseFurniture$", "")

local HouseFurniture = {}

HouseFurniture.BED_SCRIPT = "cart:housefurniture:bed"

local LEFT = { { 0, 0 }, { 0, 1 } }
local RIGHT = { { 1, 0 }, { 1, 1 } }
local ALL = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } }
-- A wall piece's solid cells: the floor row under the wall (the block's
-- bottom row); the wall's own row is solid anyway.
local FOOT_RIGHT = { { 1, 1 } }

-- The pieces, in the catalogue's order.
HouseFurniture.PIECES = {
  { id = "cart_bed_pink", name = "Pink Bed", category = "Beds", price = 3000, block = 0x77, solid = LEFT, bed = true },
  { id = "cart_bed_blue", name = "Blue Bed", category = "Beds", price = 3000, block = 0x7b, solid = LEFT, bed = true },
  { id = "cart_bed_yellow", name = "Yellow Bed", category = "Beds",
    price = 3000, block = 0x7f, solid = LEFT, bed = true },
  { id = "cart_bed_white", name = "White Bed", category = "Beds",
    price = 3000, block = 0x83, solid = LEFT, bed = true },
  { id = "cart_table", name = "Big Table", category = "Tables",
    price = 3000, block = 0x68, solid = ALL, surface = ALL },
  { id = "cart_palm", name = "Palm", category = "Plants", price = 2000, block = 0x02, solid = LEFT },
  { id = "cart_fern", name = "Fern", category = "Plants", price = 2000, block = 0x73, solid = RIGHT },
  { id = "cart_pot", name = "Pot Plant", category = "Plants", price = 1000, block = 0x90, solid = { { 1, 0 } } },
  { id = "cart_flowers", name = "Flower Box", category = "Plants", price = 1500, block = 0x53, solid = LEFT },
  { id = "cart_rug_pink", name = "Pink Rug", category = "Rugs", price = 1000, block = 0x75, rug = true },
  { id = "cart_rug_blue", name = "Blue Rug", category = "Rugs", price = 1000, block = 0x79, rug = true },
  { id = "cart_rug_yellow", name = "Yellow Rug", category = "Rugs", price = 1000, block = 0x7d, rug = true },
  { id = "cart_rug_green", name = "Green Rug", category = "Rugs", price = 1000, block = 0x81, rug = true },
  { id = "cart_tv", name = "TV", category = "Furniture", price = 4000, block = 0x9e, solid = FOOT_RIGHT, wall = true },
  { id = "cart_radio", name = "Radio", category = "Furniture", price = 2000, block = 0x39, solid = FOOT_RIGHT,
    wall = true },
  { id = "cart_fridge", name = "Fridge", category = "Furniture", price = 3000, block = 0x38, solid = FOOT_RIGHT,
    wall = true },
  { id = "cart_stove", name = "Stove", category = "Furniture", price = 3000, block = 0xa0, solid = FOOT_RIGHT,
    wall = true },
  { id = "cart_bookcase", name = "Bookcase", category = "Furniture", price = 2000, block = 0x3b, solid = FOOT_RIGHT,
    surface = FOOT_RIGHT, wall = true },
  { id = "cart_dresser", name = "Dresser", category = "Furniture", price = 2000, block = 0x9f, solid = FOOT_RIGHT,
    surface = FOOT_RIGHT, wall = true },
  { id = "cart_picture", name = "Framed Picture", category = "Pictures", price = 1000, block = 0x3a, wall = true },
  { id = "cart_picture_pikachu", name = "Pikachu Picture", category = "Pictures", price = 1000, block = 0xa1,
    wall = true },
  { id = "cart_picture_clefairy", name = "Clefairy Picture", category = "Pictures", price = 1000, block = 0xa2,
    wall = true },
  { id = "cart_picture_blue", name = "Blue Picture", category = "Pictures", price = 1000, block = 0xa3, wall = true },
  -- docs/dev/house-life-plan.md, PR 6: the cart's own drawings
  -- (HouseArt.lua), not sold.  `free` says when they are yours: the trophy
  -- case with the house, the champion's photo from the first Hall of Fame.
  -- A on one opens its screen (`opens`).
  -- (gpicart, 2026-11-30: "I have the cursor there and it still says it
  -- goes on the floor") Against the north wall too, on a free wall slot,
  -- painted with `wallBlock` there (HouseDecor.fits).
  { id = "cart_trophy_case", name = "Trophy Case", category = "Furniture", price = 0, block = 0xc5, solid = LEFT,
    wallBlock = 0xc7, free = "house", opens = "trophies" },
  { id = "cart_champion_photo", name = "Champion Photo", category = "Pictures", price = 0, block = 0xc4,
    wall = true, free = "hof", opens = "photo" },
}
HouseFurniture.BY_ID = {}
for i, p in ipairs(HouseFurniture.PIECES) do HouseFurniture.BY_ID[p.id] = p p.order = i end

local function House() return require(ROOT .. "House") end
local function HouseDecor() return require(ROOT .. "HouseDecor") end

-- True when the save has a team in the Hall of Fame.
function HouseFurniture.hofTeams(save)
  local ok, Core = pcall(require, "src.core.gen2.HallOfFame")
  if ok and type(Core) == "table" and Core.teamCount then
    local okN, n = pcall(Core.teamCount, save)
    if okN and (tonumber(n) or 0) > 0 then return true end
  end
  return require(ROOT .. "DailyObjects").hofEntered(save) and true or false
end

-- Owned: save.gleamingHouse.furniture[id]; a free piece once its time
-- has come.
function HouseFurniture.owned(save, id)
  local p = HouseFurniture.BY_ID[id]
  if p and p.free == "house" then return House().owned(save) end
  if p and p.free == "hof" then return House().owned(save) and HouseFurniture.hofTeams(save) end
  local rec = type(save) == "table" and type(save[House().KEY]) == "table" and save[House().KEY]
  return rec and type(rec.furniture) == "table" and rec.furniture[id] == true or false
end

function HouseFurniture.price(save, id)
  local p = HouseFurniture.BY_ID[id]
  if not p then return 0 end
  return require(ROOT .. "Options").price(save, p.price)
end

-- The purchase: `env.money()`, `env.spend(n)`.  true, or false and why
-- ("house", "none", "owned", "poor").
function HouseFurniture.buy(save, id, env)
  if not House().owned(save) then return false, "house" end
  if not HouseFurniture.BY_ID[id] or HouseFurniture.BY_ID[id].free then return false, "none" end
  if HouseFurniture.owned(save, id) then return false, "owned" end
  local price = HouseFurniture.price(save, id)
  if env.money() < price then return false, "poor" end
  env.spend(price)
  local rec = House().record(save)
  if type(rec.furniture) ~= "table" then rec.furniture = {} end
  rec.furniture[id] = true
  return true
end

-- The pieces as HouseDecor's rows (done when the module loads, so the
-- model knows them without the game).
for _, p in ipairs(HouseFurniture.PIECES) do
  HouseDecor().CART_PIECES[p.id] = {
    action = p.rug and "SET_UP_RUG" or p.wall and "SET_UP_WALL" or "SET_UP_FURNITURE", block = p.block,
    solid = p.solid, wallBlock = p.wallBlock,
    surface = p.surface, name = p.name, category = p.category, order = 100 + p.order, multi = p.rug or nil, bed = p.bed,
    owned = function(save) return HouseFurniture.owned(save, p.id) end,
  }
end

-- The piece at cell (x, y) of the room that `test(attr, id)` takes, or
-- nil, found by its mask `which` ("solid" or "art").
function HouseFurniture.pieceAt(layout, x, y, test, which)
  local HD = HouseDecor()
  for _, piece in ipairs(HD.pieces(layout)) do
    local attr = HD.attrOf(piece.id)
    if attr and test(attr, piece.id) then
      for _, c in ipairs(HD.mask(attr, which or "solid", piece.x, piece.y, piece.swap)) do
        if c[1] == x and c[2] == y then return piece.id end
      end
    end
  end
  return nil
end

-- The bed at cell (x, y) of the room, or nil: a bed piece (the
-- furniture's, or since 2026-11-25 a decoration's, which stands anywhere
-- too) whose solid cells hold it.
function HouseFurniture.bedAt(layout, x, y)
  return HouseFurniture.pieceAt(layout, x, y, function(attr) return HouseDecor().isBed(attr) end)
end

-- What A at cell (x, y) opens ("trophies" or "photo"), or nil: a piece
-- with `opens` drawn there.
function HouseFurniture.opensAt(layout, x, y)
  local id = HouseFurniture.pieceAt(layout, x, y, function(_, pid)
    local p = HouseFurniture.BY_ID[pid]
    return p ~= nil and p.opens ~= nil
  end, "art")
  return id and HouseFurniture.BY_ID[id].opens or nil
end

-- The catalogue's rows for `save`: { id, name, price, owned }.
function HouseFurniture.rows(save)
  local out = {}
  for _, p in ipairs(HouseFurniture.PIECES) do
    if not p.free then
      out[#out + 1] = { id = p.id, name = p.name, price = HouseFurniture.price(save, p.id),
        owned = HouseFurniture.owned(save, p.id) }
    end
  end
  return out
end

HouseFurniture.state = {}

-- The shop over the world, the script held until it closes.  `penv`:
-- GoldenrodPeople's env (money, pay, sfx).
function HouseFurniture.shop(g, vm, penv)
  local Shop = require(ROOT .. "ui.FurnitureShop")
  local S = require("src.script.gen2.Specials").shared
  return S.block(vm, function(done)
    local screen = Shop.new(g, {
      rows = function() return HouseFurniture.rows(g.save) end,
      money = function() return penv.money() end,
      buy = function(id)
        return HouseFurniture.buy(g.save, id, { money = penv.money, spend = penv.pay })
      end,
      sfx = penv.sfx,
      onClose = function()
        HouseFurniture.state.screen = nil
        done(true)
      end,
    })
    HouseFurniture.state.screen = screen
    g.stack:push(screen)
  end)
end

HouseFurniture.OP = "cart_house_piece"
HouseFurniture.SCRIPTS = { trophies = "cart:housefurniture:trophies", photo = "cart:housefurniture:photo" }

-- The champion's photos (the Hall of Fame's viewer, the PC's own) over the
-- room until B.
function HouseFurniture.photos(g, vm, S)
  if not (g and g.stack) or not HouseFurniture.hofTeams(g.save) then return false end
  local Screens = require("src.ui.Screens")
  S.block(vm, function(done)
    Screens.push(g, "Gen2HallOfFame", {
      save = g.save,
      mode = "view",
      onDone = function()
        g.stack:pop()
        done(true)
      end,
    })
  end)
  return true
end

function HouseFurniture.install(mod, link, Log)
  local game = mod.game
  local data = game and game.data
  local Bed = require(ROOT .. "Bed")
  if data and data.gen2Scripts then
    data.gen2Scripts[HouseFurniture.BED_SCRIPT] = { { op = "opentext" }, { op = Bed.OP, standing = true },
      { op = "closetext" }, { op = "end" } }
  end
  -- A on a furniture bed: the bed's own script, as the house's bed.
  local Patch = require(ROOT .. "Patch")
  local World = require("src.world.gen2.World")
  local bgEventAt = Patch.original(World, "bgEventAt")
  Patch.wrap(World, "bgEventAt", function(self, cx, cy, ...)
    local ev = bgEventAt(self, cx, cy, ...)
    if ev then return ev end
    local map = self.map
    local save = self.game and self.game.save
    if map and map.id == House().ROOM and House().owned(save) then
      local layout = House().decor(save)
      if HouseFurniture.bedAt(layout, cx, cy) then
        return { x = cx, y = cy, kind = 0, event = "BGEVENT_READ", scriptKey = HouseFurniture.BED_SCRIPT,
          cartFurnitureBed = true }
      end
      local opens = HouseFurniture.opensAt(layout, cx, cy)
      if opens then
        return { x = cx, y = cy, kind = 0, event = "BGEVENT_READ", scriptKey = HouseFurniture.SCRIPTS[opens],
          cartFurnitureOpens = opens }
      end
    end
    return nil
  end)
  if data and data.gen2Scripts then
    for what, key in pairs(HouseFurniture.SCRIPTS) do
      data.gen2Scripts[key] = { { op = "opentext" }, { op = HouseFurniture.OP, opens = what },
        { op = "closetext" }, { op = "end" } }
    end
  end
  if link and link.OWN then
    link.OWN[HouseFurniture.OP] = function(next, ctx, _op, _args, cmd)
      local vm = ctx and ctx.vm
      local g = mod.game
      if not (vm and g) then return nil end
      local S = require("src.script.gen2.Specials").shared
      local function run(op, row)
        row.op = op
        return link.call(next, ctx, op, row.args or {}, row)
      end
      HouseFurniture.state.last = cmd and cmd.opens
      if cmd and cmd.opens == "trophies" then
        House().trophies(g, vm, run, S)
      elseif cmd and cmd.opens == "photo" then
        run("closetext", {})
        HouseFurniture.photos(g, vm, S)
      end
      return nil
    end
  end
  if Log then Log.say("house furniture: %d pieces in the agent's catalogue", #HouseFurniture.PIECES) end
  return true
end

return HouseFurniture
