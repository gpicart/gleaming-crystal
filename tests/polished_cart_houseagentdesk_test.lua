-- The estate agent's reception desk (cart/runtime/HouseAgentDesk.lua and
-- Tilesets.EXTRA_BLOCKS' TILESET_MART rows): the desk's blocks, painted
-- while she is there, and talked across from the cell below.
--   luajit tests/polished_cart_houseagentdesk_test.lua
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path

local S = require("tests.harness").suite("polished cart house agent desk")
local check, eq = S.check, S.eq

local Desk = require("cart.runtime.HouseAgentDesk")
local House = require("cart.runtime.House")
local Tilesets = require("cart.runtime.Tilesets")

local COUNTER, FLOOR = 0x90, 0x00

-- A TILESET_MART stand-in: $63 blocks, each tile numbered by block and
-- position, with the ROM's collision for the pieces the desk takes.
local function mart()
  local blocks, attributes, collision = {}, {}, {}
  for b = 0, 0x62 do
    local tiles, attrs = {}, {}
    for i = 1, 16 do tiles[i], attrs[i] = b * 16 + i, 0 end
    blocks[b + 1], attributes[b + 1], collision[b + 1] = tiles, attrs, { FLOOR, FLOOR, FLOOR, FLOOR }
  end
  collision[0x01 + 1] = { 0x7a, 0x07, FLOOR, FLOOR } -- the wall's: not the floor
  collision[0x2e + 1] = { COUNTER, FLOOR, COUNTER, COUNTER }
  collision[0x10 + 1] = { COUNTER, COUNTER, COUNTER, FLOOR }
  collision[0x0e + 1] = { COUNTER, FLOOR, FLOOR, FLOOR }
  collision[0x04 + 1] = { FLOOR, FLOOR, FLOOR, FLOOR }
  return { TILESET_MART = { blocks = blocks, attributes = attributes, collision = collision } }
end

local source = mart()
Tilesets.addBlocks(source)
local def = source.TILESET_MART
for id = 0x63, 0x65 do check(def.collision[id + 1], ("$%02x added after the ROM's last block"):format(id)) end
check(not def.blocks[0x66 + 1], "three blocks only")
-- The pieces are the ROM's: the top corner and the bar from $10, the
-- arms' fronts and the bottom arm's end from $0e, the bottom corner from
-- $2e; the top arm's top is drawn (Tilesets.DESK_ARM).
eq(def.blocks[0x65 + 1][9], 0x10 * 16 + 1, "$65: the top corner is the service counter's")
eq(def.blocks[0x65 + 1][1], 0x04 * 16 + 1, "$65: plain floor above it")
check(def.blocks[0x65 + 1][11] >= Tilesets.COMPOSED_BASE, "$65: the top arm's top is drawn")
eq(def.blocks[0x65 + 1][15], 0x0e * 16 + 5, "$65: the top arm's front is the service counter's")
eq(def.blocks[0x63 + 1][1], 0x10 * 16 + 9, "$63: the bar is the service counter's")
eq(def.blocks[0x63 + 1][3], 0x04 * 16 + 3, "$63: plain floor in the advisor's cell")
eq(def.blocks[0x63 + 1][11], 0x04 * 16 + 11, "$63: plain floor in the agent's cell")
eq(def.blocks[0x64 + 1][1], 0x2e * 16 + 9, "$64: the bottom corner is the service counter's")
eq(def.blocks[0x64 + 1][3], 0x2e * 16 + 11, "$64: the bottom arm goes on as the service counter's")
-- The drawn arm: the corner's dark and grey edge on top, the counter's
-- bottom edge under it, the right tile closed by the end's edge; the
-- counter's palette (its base tile's) and its 3D class.
local arm = Tilesets.DESK_ARM
eq(#arm, 2, "the arm's top: two tiles")
for i, t in ipairs(arm) do
  eq(#t.art, 8, ("arm tile %d: eight rows"):format(i))
  for r, line in ipairs(t.art) do eq(#line, 8, ("arm tile %d row %d: eight pixels"):format(i, r)) end
  eq(t.art[1], "33333333", ("arm tile %d: the dark edge on top, as the corner's"):format(i))
  eq(t.art[8], "33333333", ("arm tile %d: the dark edge under, as the counter's"):format(i))
  eq(t.voxel, "gleaming_desk_arm", ("arm tile %d: a counter in 3D"):format(i))
  eq(t.base[1], 0x0e, ("arm tile %d: in the counter's palette"):format(i))
end
eq(arm[1].art[2], "11111111", "the grey edge runs on")
eq(arm[2].art[4]:sub(8, 8), "3", "the right tile ends on the dark edge")
eq(Tilesets.CHANGED_BLOCKS[Desk.MAP][3], 0x65, "the new block is counted as drawn")

-- The desk on her west, against the east wall: her cell, the talking
-- cell west of it, the bar between, an arm above and below her.
local a = House.AGENT
eq(a.map, Desk.MAP, "the desk is on the agent's map")
eq(a.x, 15, "the agent in the store's east column, against the wall")
eq(a.y, 5, "the agent between the arms")
eq(a.movement, "STANDING_LEFT", "the agent faces west, over the desk")
local function cellColl(x, y)
  for _, b in ipairs(Desk.BLOCKS) do
    if math.floor(x / 2) == b[1] and math.floor(y / 2) == b[2] then
      return def.collision[b[3] + 1][(y % 2) * 2 + (x % 2) + 1]
    end
  end
  return FLOOR
end
eq(cellColl(a.x, a.y), FLOOR, "her cell is floor")
eq(cellColl(a.x - 1, a.y), COUNTER, "the bar between her and the player")
eq(Desk.TALK[1], a.x - 2, "the talking cell west of her")
eq(Desk.TALK[2], a.y, "the talking cell on her row")
eq(Desk.TALK[3], "right", "the player faces her")
eq(cellColl(Desk.TALK[1], Desk.TALK[2]), FLOOR, "the talking cell is floor")
for y = 3, 6 do eq(cellColl(14, y), COUNTER, ("the bar on (14, %d)"):format(y)) end
eq(cellColl(15, 3), COUNTER, "the top arm on (15, 3)")
eq(cellColl(15, 6), COUNTER, "the bottom arm on (15, 6)")
eq(cellColl(15, 4), FLOOR, "the advisor's cell is floor")
-- The advisor above her, talked to from the cell west of the bar.
local Advisor = require("cart.runtime.HouseAdvisor")
local p = Advisor.PERSON
eq(p.map, Desk.MAP, "the advisor is on the desk's map")
eq(p.x, 15, "the advisor behind the bar")
eq(p.y, 4, "the advisor a cell north of the agent")
eq(p.movement, "STANDING_LEFT", "the advisor faces west, over the desk")
check(p.palette ~= a.palette, "the advisor in another colour than the agent")
eq(Desk.ADVISOR_TALK[1], p.x - 2, "the advisor's talking cell west of her")
eq(Desk.ADVISOR_TALK[2], p.y, "the advisor's talking cell on her row")
eq(cellColl(Desk.ADVISOR_TALK[1], Desk.ADVISOR_TALK[2]), FLOOR, "the advisor's talking cell is floor")
for _, y in ipairs({ 2 }) do
  eq(cellColl(14, y), FLOOR, ("(14, %d) still floor"):format(y))
  eq(cellColl(15, y), FLOOR, ("(15, %d) still floor: the way down from the stairs"):format(y))
end
eq(cellColl(14, 7), FLOOR, "(14, 7) still floor")
eq(cellColl(15, 7), FLOOR, "(15, 7) still floor")

-- Painted once into the routed map, on the store's own floor.
local blocks = { 0x03, 0x05, 0x03, 0x03, 0x08, 0x03, 0x0a, 0x02,
  0x0b, 0x04, 0x04, 0x04, 0x0c, 0x0d, 0x0e, 0x04,
  0x04, 0x07, 0x07, 0x04, 0x04, 0x04, 0x04, 0x04,
  0x0b, 0x07, 0x07, 0x06, 0x25, 0x04, 0x04, 0x04 }
local maps = { [Desk.MAP] = { width = 8, height = 4, blocks = blocks } }
eq(Desk.paint(maps), 3, "the three blocks painted")
eq(blocks[1 * 8 + 7 + 1], 0x65, "$65 on block (7, 1)")
eq(blocks[2 * 8 + 7 + 1], 0x63, "$63 on block (7, 2)")
eq(blocks[3 * 8 + 7 + 1], 0x64, "$64 on block (7, 3)")
eq(blocks[2 * 8 + 6 + 1], 0x04, "block (6, 2) left alone")
eq(Desk.paint(maps), 3, "painting again changes nothing")
eq(Desk.paint({}), 0, "no store, nothing painted")

-- Per load: the desk while she is there, the floor otherwise.
local function world(here)
  local w = { map = { id = Desk.MAP, width = 8, blocks = { unpack(blocks) } }, game = { save = {} }, changed = {} }
  function w:changeBlock(x, y, b)
    self.map.blocks[y * self.map.width + x + 1] = b
    self.changed[#self.changed + 1] = { x, y, b }
  end
  local agentHere = House.agentHere
  House.agentHere = function() return here end
  local got = Desk.onStore(w)
  House.agentHere = agentHere
  return w, got
end
local w, got = world(true)
eq(got, "desk", "with the agent: the desk")
eq(#w.changed, 0, "with the agent: nothing changed")
w, got = world(false)
eq(got, "floor", "without the agent: the floor")
eq(w.map.blocks[1 * 8 + 7 + 1], 0x04, "without the agent: (7, 1) is floor again")
eq(w.map.blocks[2 * 8 + 7 + 1], 0x04, "without the agent: (7, 2) is floor again")
eq(w.map.blocks[3 * 8 + 7 + 1], 0x04, "without the agent: (7, 3) is floor again")
eq(Desk.onStore({ map = { id = "GOLDENROD_DEPT_STORE_2F", blocks = {} } }), nil, "another map: left alone")

-- The rule for her being there (House.agent's).
local Options = require("cart.runtime.Options")
local extrasOn = Options.extrasOn
Options.extrasOn = function() return false end
eq(House.agentHere({}), false, "EXTRAS Off: no agent")
Options.extrasOn = extrasOn

S.finish()
