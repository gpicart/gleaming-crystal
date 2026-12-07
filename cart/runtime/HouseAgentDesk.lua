-- The estate agent's reception desk (gpicart, 2026-11-26: "a reception,
-- and she serves from behind it").
--
-- Not Polished's: the cart's.  The agent (House.AGENT) stood on the bare
-- floor of Goldenrod's Dept. Store 1F, east of the service counter.  Now
-- she stands behind a desk of her own, on its side (gpicart: "she faces
-- left and the desk is on that side", "against the wall"): she moves to
-- (15, 5), the bar along her west and an arm above and below, its open
-- side against the store's east wall.  Since the house advisor
-- (HouseAdvisor.lua, docs/dev/house-advisor-plan.md) the desk is a cell
-- longer: the bar runs from (14, 3) to (14, 6), the arms are on (15, 3) and
-- (15, 6), and the advisor stands at (15, 4) above the agent.  Three
-- blocks the cart adds to TILESET_MART draw it (Tilesets.EXTRA_BLOCKS,
-- $63-$65: the service counter's own pieces, and the top arm's edge drawn,
-- Tilesets.DESK_ARM).  The desk is a counter (collision $90), so the
-- player talks to each of them across it, from (13, 5) and (13, 4), as to
-- the receptionist; the 3D counter models are the service counter's.
--
-- The blocks are written once into the routed map (paint, at apply); when
-- she is not there (EXTRAS Off, or before the fourth badge with no house
-- bought: House.agentHere) the store's own floor comes back for that load
-- (World:changeBlock, as House.onTown does with the town's field).
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.HouseAgentDesk"):gsub("HouseAgentDesk$", "")

local Desk = {}

local function House() return require(ROOT .. "House") end

Desk.MAP = "GOLDENROD_DEPT_STORE_1F"
-- { bx, by, block, floor }: the desk's blocks and the store's own ($04,
-- the plain floor) under them.
Desk.BLOCKS = {
  { 7, 1, 0x65, 0x04 }, -- the top corner and the top arm, under the floor
  { 7, 2, 0x63, 0x04 }, -- the bar beside the advisor's cell and hers
  { 7, 3, 0x64, 0x04 }, -- the bottom arm
}
-- Where the player stands to talk to her across the desk.
Desk.TALK = { 13, 5, "right" }
-- And to the advisor (HouseAdvisor.lua), a cell north.
Desk.ADVISOR_TALK = { 13, 4, "right" }

-- The desk into the map's blocks (once, as the maps are routed): how many.
function Desk.paint(maps)
  local def = maps and maps[Desk.MAP]
  if not (def and def.blocks and def.width) then return 0 end
  local n = 0
  for _, b in ipairs(Desk.BLOCKS) do
    local i = b[2] * def.width + b[1] + 1
    if def.blocks[i] == b[4] or def.blocks[i] == b[3] then
      def.blocks[i] = b[3]
      n = n + 1
    end
  end
  return n
end

-- The store as loaded: the desk while the agent is there, the bare floor
-- otherwise.  Returns "desk", "floor" or nil (another map).
function Desk.onStore(world)
  local map = world and world.map
  if not (map and map.id == Desk.MAP and map.blocks) then return nil end
  local game = world.game
  local here = House().agentHere(game and game.save)
  for _, b in ipairs(Desk.BLOCKS) do
    local want = here and b[3] or b[4]
    if map.blocks[b[2] * map.width + b[1] + 1] ~= want then world:changeBlock(b[1], b[2], want) end
  end
  return here and "desk" or "floor"
end

Desk.state = {}

function Desk.apply(mod, _link, Log)
  local game = mod.game
  local data = game and game.data
  local n = Desk.paint(data and data.gen2Maps)
  mod.events:on("map.entered", function()
    local g = mod.game
    Desk.state.last = Desk.onStore(g and g.world)
  end)
  if Log then Log.say("house agent desk: %d blocks", n) end
  return true
end

return Desk
