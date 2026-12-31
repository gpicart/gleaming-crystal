-- Gleaming Crystal 1.2 (Polished Crystal 3.3.0) in Crystal's own tile numbers.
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

-- Tiles the cart draws itself have no place on Polished's sheet, only a name.
local named={["kfountain:1:1"]=90052}
local function build(ts)
    local lab=module("gleaming_lab")
    if ts.base==lab.base then return lab.sheet(ts) end
    local sheet=module("gleaming_tiles")[ts.base]
    if not sheet then return false end
    local tiles,attrs={},ts.tileAttrs or {}
    for i,source in ipairs(ts.sources) do
        local art=ts.artNames and ts.artNames[i]
        tiles[i-1]=art and named[art] or sheet.tiles[source*4+flips(attrs[i])] or unknown+i-1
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

-- The cart draws what people ride or stand on a row early and that much lower
-- (Objects.patchUnderfoot). How far below its feet such a thing really is.
local cast
local function sunk(wx,wz)
    for _,npc in ipairs(cast or {}) do
        local down=npc.spriteYOffset or 0
        if down>=16 and npc.px and npc.px+8==wx and npc.py+16==wz then return down end
    end
    return 0
end

-- The map and the triangles of the furniture that fills the actor's cell: a
-- ball on a table two cells deep.
function Gleaming.rest(maps,wx,wz)
    wz=wz+sunk(wx,wz)
    for i=1,#maps do
        local map=maps[i]
        local e=map.entry
        local x,z=math.floor(wx/16)-map.x,math.floor((wz-8)/16)-map.z
        if x>=0 and z>=0 and x<e.w and z<e.h then return map,e.scene.rests and e.scene.rests[z*e.w+x] end
    end
end

-- The game paints some tiles over people: the planks of a bridge seen from
-- below, an arch, the top of a door. Here all of those stand up and hide
-- people by themselves, and the flat copy would float around the player.
local function nothing() end
function Gleaming.people(world,scale,billboard)
    local kept=rawget(world,"drawBgPriorityOver")
    world.drawBgPriorityOver,cast=nothing,world.npcs
    local ok,err=pcall(world.drawPeople,world,scale,billboard)
    world.drawBgPriorityOver,cast=kept,nil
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

-- Reading those records is most of a second at the first map outdoors.
-- Each call reads one of them ahead, and says whether any is left.
function Gleaming.ahead()
    local maps,tilesets,at={},{},0
    local function wanted(id)
        if not maps[id] then maps[id]=true;maps[#maps+1]=id end
    end
    module("crystal_rules").venues(wanted)
    module("catalogue_patterns")(wanted,nothing,nothing)
    return function()
        local own=Gleaming.reference()
        at=at+1
        local map=own and maps[at] and own.maps[maps[at]]
        if map and not tilesets[map.tileset] then
            tilesets[map.tileset]=own.tilesets[map.tileset] or true
        end
        return own and at<#maps or false
    end
end

-- Beyond the sides of the summit of Mt. Silver Papermon laid the snow of the
-- map's border, a white slab beside the open sky. There is sky there too.
local skies={SILVER_CAVE_ROOM_3=81}
function Gleaming.border(fill,world,g)
    local def=g.gleaming and skies[g.id] and world.maps[g.id]
    if not def then return fill(world,g) end
    local own=def.borderBlock
    def.borderBlock=skies[g.id]
    local ok,image=pcall(fill,world,g)
    def.borderBlock=own
    if not ok then error(image,0) end
    return image
end
return Gleaming
