-- Gleaming Crystal 2.0 (Polished Crystal 3.3.0) in Crystal's own tile numbers.
-- The cart renumbers every tile and names its own tilesets, and each renderer
-- here knows a map by Crystal's numbers. This turns a cart tile into the
-- Crystal tile that draws the same thing (gleaming_tiles.lua, by the tile of
-- Polished's sheet and its flips), so the shapes apply. The pixels are always
-- the live picture's: nothing of the drawing changes.
local mod,module=...
local Gleaming={}
-- A tile Crystal does not have. No rule names it, so it keeps its own number
-- and falls to what its collision says.
local unknown=100000

local translators=setmetatable({},{__mode="k"})
local function flips(attr)
    return attr and (attr.xFlip and 1 or 0)+(attr.yFlip and 2 or 0) or 0
end

local function build(ts)
    local sheet=module("gleaming_tiles")[ts.base]
    if not sheet then return false end
    local tiles,attrs={},ts.tileAttrs or {}
    for i,source in ipairs(ts.sources) do
        tiles[i-1]=sheet.tiles[source*4+flips(attrs[i])] or unknown+i-1
    end
    return {name=sheet.name,id=sheet.id,tiles=tiles}
end

-- The translation of a tileset record, or nil for one of Crystal's own.
function Gleaming.of(ts)
    if type(ts)~="table" or not ts.sources or not ts.base then return end
    local found=translators[ts]
    if found==nil then
        found=build(ts)
        translators[ts]=found
    end
    return found or nil
end

function Gleaming.block(ts,block)
    local t=Gleaming.of(ts)
    if not t or not block then return block end
    local out={}
    for i=1,#block do out[i]=t.tiles[block[i]] or block[i] end
    return out
end

-- The game paints some tiles over people: the planks of a bridge seen from
-- below, an arch, the top of a door. Here all of those stand up and hide
-- people by themselves, and the flat copy would float around the player.
local function nothing() end
function Gleaming.people(world,scale,billboard)
    local kept=rawget(world,"drawBgPriorityOver")
    world.drawBgPriorityOver=nothing
    local ok,err=pcall(world.drawPeople,world,scale,billboard)
    world.drawBgPriorityOver=kept
    if not ok then error(err,0) end
end

-- The square over the spot chosen while decorating the house. The cart leaves
-- its cells on the world and draws a flat one unless told it is `drawn`.
local tableTop=11/16
function Gleaming.cursor(world,point,ground)
    local c=world.cartDecorCursor
    if not c then return end
    local lift=c.top and tableTop or 0
    local corners,unit={},1
    for _,q in ipairs({{0,0},{c.w,0},{c.w,c.h},{0,c.h}}) do
        local z=(c.y+q[2])*16
        local x,y,scale=point(c.x+q[1],(ground and ground(z) or z)/16,lift)
        corners[#corners+1],corners[#corners+2]=x,y
        unit=scale
    end
    local G,t=love.graphics,c.tint or {1,1,1,.45}
    G.push("all")
    G.setShader()
    G.setBlendMode("alpha")
    G.setColor(t[1],t[2],t[3],t[4])
    G.polygon("fill",corners)
    G.setColor(.1,.1,.1,1)
    G.setLineJoin("miter")
    G.setLineWidth(math.max(2,1.5*unit))
    G.polygon("line",corners)
    G.pop()
    c.drawn=true
end

-- The catalogue points at objects on Crystal's own maps, which the cart
-- replaces. They are still in the player's import of Crystal.
-- Each record is read the first time a rule asks for it.
local reference
local function records(registry)
    return setmetatable({},{__index=function(t,id)
        local record=registry:get(id) or false
        rawset(t,id,record)
        return record
    end})
end
function Gleaming.reference()
    if reference==nil then
        local view=mod.datasets:open("crystal")
        local content=view and view.content
        reference=content and {maps=records(content.maps),tilesets=records(content.tilesets)} or false
    end
    return reference or nil
end
return Gleaming
