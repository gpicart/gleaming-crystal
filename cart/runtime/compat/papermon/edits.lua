-- What changes in Papermon's own Crystal modules so that its 3D map reads
-- Polished's maps (compat/PapermonMaps.lua, docs/dev/papermon.md):
-- edits[module] = { { its lines, ours }, ... }, in the order of the file.
-- The lines on the left are looked up in the Papermon the player installed
-- and must be there once; its files are never written.
--
-- Based on Nexhas28's Papermon (https://github.com/Nexhas28/papermon),
-- Copyright (C) 2026 Nexhas28, GPLv3 with an attribution term under Section
-- 7(b).  The lines quoted here, and the edited ones, are under that license.
-- Papermon's own style is kept in them.
local edits = {}

edits.crystal_caves = {
  { [==[
local Objects=module("catalogue_objects_b")
]==], [==[
local Objects=module("catalogue_objects_b")
local Machines,Ledges=module("gleaming_machines"),module("gleaming_ledges")
]==] },
  { [==[
local function surface(m,beds,g,x,z,y)
    m:floor(x,z,1,1,y)
]==], [==[
local function surface(m,beds,g,x,z,y,u,v)
    m:floor(x,z,1,1,y,u,v or u and z)
]==] },
  { [==[

local function stone(base,front,beds,g,c,heights)
]==], [==[

Caves.sample=sample

-- A wall is the edge of its plateau: the shelf beside it sets the height.
local function shelf(g,x,z,heights)
    local k=z*g.w+x
    return math.max(Elevation.rise,heights[k-g.w] or 0,heights[k+g.w] or 0,
        x>0 and heights[k-1] or 0,x+1<g.w and heights[k+1] or 0)
end

-- Polished draws lava and open sky inside the cells of its walls. They stay
-- down (gleaming_tiles.lua names them) while the rock around them is raised.
local lowArt=90002
-- Where the outline of a peak crosses a tile, only its rock goes up.
local outline={[90109]={0,1,1,0,1,1},[90110]={0,0,1,1,0,1}}
local function peak(front,u,v,y,tile)
    local o=outline[tile]
    if not o then return end
    local p={}
    for i=1,5,2 do p[#p+1]={u+o[i]/2,y,v+o[i+1]/2} end
    front:tri(p[1],p[2],p[3],p[1][1],p[1][3],p[2][1],p[2][3],p[3][1],p[3][3],1)
end
local function low(tile) return tile==lowArt or outline[tile] end
-- One level up, the rock right behind the outline of a peak is level with it.
local function outlined(g,c,heights)
    if shelf(g,c.x,c.z,heights)>Elevation.rise then return false end
    for dx=-1,1,2 do
        local o=g:cell(c.x+dx,c.z)
        local t=o and o.tiles
        if t and (outline[t[2]] and outline[t[3]] or outline[t[1]] and outline[t[4]]) then return true end
    end
    return false
end
local function lavaside(front,beds,g,c,heights)
    local t=c.tiles
    if not (low(t[1]) or low(t[2]) or low(t[3]) or low(t[4])) then return false end
    local y=shelf(g,c.x,c.z,heights)/16
    for i=0,3 do
        local u,v=c.x+(i%2)/2,c.z+math.floor(i/2)/2
        local h=(low(t[i+1]) or t[i+1]==1) and 0 or y
        front:floor(u,v,.5,.5,h)
        -- The rock below slopes, so the lower tile starts at its foot.
        peak(front,u,v,i<2 and y or math.max(1,y-1),t[i+1])
        beds[v*4*g.w+u*2]={h,h}
    end
    return true
end

local function stone(base,front,beds,g,c,heights)
]==] },
  { [==[
    local x,z=c.x,c.z
]==], [==[
    local x,z=c.x,c.z
    if lavaside(front,beds,g,c,heights) then return end
    if g.gleaming and Ledges.stone(base,front,beds,g,c,heights,surface) then return end
    if g.gleaming and Ledges.wall(front,beds,g,c,heights) then return end
    if g.gleaming and (Machines.stone(base,front,beds,g,c,heights) or Machines.bank(base,front,beds,g,c,heights)) then return end
]==] },
  { [==[
    elseif not Rocks.outcrop(front,g,c) then
]==], [==[
    elseif not (g.gleaming and Machines.outcrop(front,beds,g,c,heights) or not g.gleaming and Rocks.outcrop(front,g,c)) then
]==] },
  { [==[
        if shape then return hillside(front,beds,g,x,z,shape,mirror,top) end
]==], [==[
        if g.gleaming then shape=not outlined(g,c,heights) and Machines.corner(g,c,shape) end
        if shape then return hillside(front,beds,g,x,z,shape,mirror,top) end
]==] },
  { [==[
        local k=z*g.w+x
        local y=math.max(Elevation.rise,heights[k-g.w] or 0,heights[k+g.w] or 0,
            x>0 and heights[k-1] or 0,x+1<g.w and heights[k+1] or 0)
]==], [==[
        local y=shelf(g,x,z,heights)
]==] },
  { [==[
                    if cell and cell.coll==255 and g.caveBorder then level=g.caveBorder end
                    surface(base,beds,g,x,z,level/16)
]==], [==[
                    if cell and cell.coll==255 and g.caveBorder then level=g.caveBorder end
                    local climb=g.gleaming and cell and Machines.shy(g,cell,level/16)
                    if climb then hillside(base,beds,g,x,z,climb,false,1)
                    elseif g.gleaming and cell and Ledges.open(g,cell,heights) then Ledges.wall(base,beds,g,cell,heights)
                    else surface(base,beds,g,x,z,level/16) end
]==] },
}

-- Flights of several cells, and the walls of Cliff Edge (gleaming_ledges.lua).
edits.crystal_elevation = {
  { [==[
local Elevation={rise=16,lip=6,fall=32}
]==], [==[
local _,module=...
local Elevation={rise=16,lip=6,fall=32}
local Ledges=module("gleaming_ledges")
]==] },
  { [==[
            if stairs(c,ice) then
                steps[k]=true
                connect(x,z,z+1,Elevation.rise)
]==], [==[
            if steps[k] then
                -- Part of the flight that begins above.
            elseif stairs(c,ice) then
                local last=z
                repeat
                    steps[last*w+x]=true
                    last=last+1
                until not (g.gleaming and stairs(g:cell(x,last),ice))
                connect(x,z,last,Elevation.rise*(last-z))
]==] },
  { [==[
    -- Resolve the four steps from the two dry landing heights. A block
    -- edit can leave a stair drawing with no flight behind it.
    for k in pairs(steps) do
        local top,bottom=heights[k-w],heights[k+w]
]==], [==[
    Ledges.heights(g,heights)
    local ends={}
    for k in pairs(steps) do ends[k]={Ledges.flight(g,steps,heights,k)} end
    -- Resolve the four steps from the two dry landing heights. A block
    -- edit can leave a stair drawing with no flight behind it.
    for k in pairs(steps) do
        local top,bottom=ends[k][1],ends[k][2]
]==] },
}

-- A rock two cells wide has one even top from end to end.
edits.crystal_rocks = {
  { [==[
local smallFront={0,1,1, 0,1,1, 0,0,0}
]==], [==[
local smallFront={0,1,1, 0,1,1, 0,0,0}
local smallSide={0,1,1, 0,1,1, 0,1,1}
]==] },
  { [==[
    local shape,dx=spec[1],spec[2]
]==], [==[
    local shape,dx=spec[1],spec[2]
    if g.gleaming and shape==smallFront and c.tiles[1]==c.tiles[3] and c.tiles[2]==c.tiles[4] then
        return smallSide,dx<0,course/16
    end
]==] },
}

edits.crystal_facades = {
  { [==[
local function courses(run,cover)
]==], [==[
local function courses(run,cover)
    if cover.whole then return {{0,cover.last,z=0,Z=run}} end
]==] },
  { [==[
    local z,Z=b.rear,b.front+eaves+1
    local up=b.depth*.22
]==], [==[
    local z,Z=b.rear,b.front+eaves+1
    local up=b.depth*(design.pitch or .22)
]==] },
  { [==[
    local cover={head=8,foot=split-8,last=split-lip,span=math.max(8,split-16)}
    if split<=16 then
]==], [==[
    local cover={head=8,foot=split-8,last=split-lip,span=math.max(8,split-16)}
    if design.whole then return F.drawn(p,d,item,b,{y=y,z=z,Z=Z,up=up,lip=lip,split=split}) end
    if split<=16 then
]==] },
  { [==[
    local chequer={2,g.chequer,12,g.lip>13 and 16 or 4}
]==], [==[
    local chequer={2,g.chequer,12,g.lip>13 and math.min(16,g.lip-13) or 4}
]==] },
  { [==[
    local cover=T>13 and {head=8,foot=24,last=29,span=16} or {head=5,foot=9,last=13,span=4,period=4}
]==], [==[
    local cover=T>13 and {head=8,foot=T-5,last=T,span=math.max(8,T-13)} or {head=5,foot=9,last=13,span=4,period=4}
]==] },
  { [==[
    F.fold(p,item.art,{{64,0},{224,0}},{front=Z,scale=1,body=true})
    local poly={{Z,0},{Z,160},{z,160},{z,0}}
    side(p,item.art,item.skin or blank,x,poly,224,1,false,.95)
    side(p,item.art,item.skin or blank,X,poly,224,1,true,.9)
    d.back(x,X,0,160,z,{9,66})
    d.box(1,63,160,188,z-2,Z+2,{8,36,48,28})
    d.front(1,63,160,188,Z+2.05,{1,36,62,28},1.03)
    d.under(1,63,z-2,Z+2,160,ink)
    fascia(d,0,64,z-4,Z+4,195,7,{0,0,64},29)
    hipped(d,{w=64,z=z-4,Z=Z+4,y=195,up=b.depth*.22,ink={8,28}},{head=8,foot=24,last=29,span=16})
]==], [==[
    -- The shaft is what is left under the gallery.
    local h=b.h
    local top=h-64
    F.fold(p,item.art,{{64,0},{h,0}},{front=Z,scale=1,body=true})
    local poly={{Z,0},{Z,top},{z,top},{z,0}}
    side(p,item.art,item.skin or blank,x,poly,h,1,false,.95)
    side(p,item.art,item.skin or blank,X,poly,h,1,true,.9)
    d.back(x,X,0,top,z,{9,66})
    d.box(1,63,top,top+28,z-2,Z+2,{8,36,48,28})
    d.front(1,63,top,top+28,Z+2.05,{1,36,62,28},1.03)
    d.under(1,63,z-2,Z+2,top,ink)
    fascia(d,0,64,z-4,Z+4,top+35,7,{0,0,64},29)
    hipped(d,{w=64,z=z-4,Z=Z+4,y=top+35,up=b.depth*.22,ink={8,28}},{head=8,foot=24,last=29,span=16})
]==] },
  { [==[
local landmarks={lighthouse=true,pagoda=true,ruin=true,radio=true,battle=true}
]==], [==[
local landmarks={lighthouse=true,pagoda=true,ruin=true,radio=true,battle=true,spire=true,porch=true}
module("gleaming_roofs")(F,roofs,{rows=rows,strips=strips,fascia=fascia,body=body,eaves=eaves})
]==] },
  { [==[
    if first>last then return end
]==], [==[
    if first>last or not out[out.fill] then return end
]==] },
  { [==[
    local list,used,out={},{},{}
]==], [==[
    local list,used,out={},{},{}
    for _,o in ipairs(g.gleaming and module("gleaming_facades").list(g.id) or EMPTY) do
        out[#out+1]=o
        for z=o.z,o.z+o.h-1 do
            for x=o.x,o.x+o.w-1 do used[z*g.w+x]=true end
        end
    end
]==] },
}

edits.crystal_fixtures = {
  { [==[
end
local lab={
]==], [==[
end
registry["gleaming.grave"]=module("gleaming_props").graveBuilder
module("gleaming_rooms").install(registry)
local lab={
]==] },
}

edits.crystal_grid = {
  { [==[
local _,module=...
]==], [==[
local _,module=...
local Gleaming=module("gleaming")
]==] },
  { [==[
    local solid=raw==nil or raw==0
]==], [==[
    local own=Gleaming.of(ts)
    -- Polished has no such rule: its block 0 is open water or a wood.
    local solid=raw==nil or raw==0 and not own
]==] },
  { [==[
    return tiles[i] or 0,tiles[i+1] or 0,tiles[i+4] or 0,tiles[i+5] or 0,
        quad and quad[1+x%2+2*(z%2)] or 255
]==], [==[
    local a,b,c,d=tiles[i] or 0,tiles[i+1] or 0,tiles[i+4] or 0,tiles[i+5] or 0
    if own then a,b,c,d=own.tiles[a] or a,own.tiles[b] or b,own.tiles[c] or c,own.tiles[d] or d end
    return a,b,c,d,quad and quad[1+x%2+2*(z%2)] or 255
]==] },
  { [==[
    end
    local g=setmetatable({world=world,id=id,def=def,map=map,ts=ts,image=image,
]==], [==[
    end
    local own=Gleaming.of(ts)
    local g=setmetatable({world=world,id=id,def=def,map=map,ts=ts,image=image,
]==] },
  { [==[
        tileset=def.tileset,tilesetId=def.tilesetId,environment=def.environment,palette=def.palette,
]==], [==[
        gleaming=own and Gleaming.reference(),
        tileset=own and own.name or def.tileset,tilesetId=own and own.id or def.tilesetId,environment=def.environment,palette=def.palette,
]==] },
  { [==[
    if tags[coll] then cell[tags[coll]]=true end
]==], [==[
    if tags[coll] then cell[tags[coll]]=true end
    -- Polished's $3b is a current that carries the player, on level water.
    if self.gleaming and coll==0x3b then cell.waterfall=nil end
]==] },
  { [==[
    local world=self.world
]==], [==[
    local world=self.gleaming or self.world
]==] },
}

edits.crystal_land = {
  { [==[
local Shores,Facades=module("crystal_shores"),module("crystal_facades")
]==], [==[
local Shores,Facades=module("crystal_shores"),module("crystal_facades")
local Extra,Terraces,Things=module("gleaming_props"),module("gleaming_terraces"),module("gleaming_things")
local Cliffs=module("gleaming_cliffs")
]==] },
  { [==[
    turned(p,{0,0,16,16},8,8.5,{{0,6.6},{7,6.6,.95},{8.4,5.8,1.05}},1,12)
]==], [==[
    turned(p,{0,0,16,16},8,8.5,{{0,6.6},{7,6.6,.95},{8.4,5.8,1.05}},1,12)
end
-- What only Polished draws (gleaming_props.lua).
Extra.install(props,turned,block)
Things.install(props,turned,block)
function props.boulder(p)
    turned(p,{0,0,16,16},8,8.5,{{0,6.4},{4,7.4,.85},{9,6.2,1},{12,3,1.06,.8}},.95,12)
]==] },
  { [==[
            if taken[z*f.w+x] or under[z*f.w+x] then t=nil end
]==], [==[
            if taken[z*f.w+x] or under[z*f.w+x] then t=nil end
            if t and Extra.single(tile,x,z,add) then t=nil end
]==] },
  { [==[
    end
    return items,under
]==], [==[
    end
    if f.g.gleaming then
        local function push(o) items[#items+1]=o end
        Extra.groves(f,claim,push)
        Things.place(f,claim,push)
    end
    return items,under
]==] },
  { [==[
        if o.kind=="fir" or o.kind=="bush" or o.kind=="oak" then n=n+1 end
]==], [==[
        if o.kind=="fir" or o.kind=="bush" or Extra.leafy[o.kind] then n=n+1 end
]==] },
  { [==[
    local base,front=Mesh.new(image),Mesh.new(image)
    local f=Shores.field(g)
]==], [==[
    local base,front=Mesh.new(image),Mesh.new(image)
    local picture=Extra.picture(g)
    if picture then return picture end
    local f=Shores.field(g)
]==] },
  { [==[
    local corners,high,rim=relief(f,T,taken)
]==], [==[
    local corners,high,rim=relief(f,T,taken)
    local behind=g.gleaming and Extra.behind(f,items,under,rim) or none
    -- Walkable terraces of Polished's maps (gleaming_terraces.lua).
    local terrace=Terraces.build(f,T,rim,high)
    if terrace then
        local flat=corners
        function corners(x,z)
            local a,b,c,d=flat(x,z)
            local A,B,C,D=terrace.corners(x,z)
            return max(a,A),max(b,B),max(c,C),max(d,D)
        end
    end
    local function level(x,z) return terrace and terrace.level(x,z) or 0 end
    if g.gleaming and T.height>0 then
        local plain,mounds=corners,terrace and terrace.mounds or {}
        function corners(x,z)
            local m=mounds[z*W+x]
            if m then return m[1],m[2],m[3],m[4] end
            return plain(x,z)
        end
    end
]==] },
  { [==[
    local function queue(foot,tag,a,b,c,d,e,q,r,s,t)
]==], [==[
    local function queue(foot,tag,a,b,c,d,e,q,r,s,t,w)
]==] },
  { [==[
        row[n+6]=e;row[n+7]=q;row[n+8]=r;row[n+9]=s;row[n+10]=t
        row.n=n+10
]==], [==[
        row[n+6]=e;row[n+7]=q;row[n+8]=r;row[n+9]=s;row[n+10]=t;row[n+11]=w or false
        row.n=n+11
]==] },
  { [==[
    local fall=T.tiles and pitch(f,T)
]==], [==[
    local fall=T.tiles and pitch(f,T)
    local dry=#base.vertices
    if terrace then f.hung=Terraces.hung(f) end
]==] },
  { [==[
    local drawn=Shores.build(base,f,taken)
]==], [==[
    local drawn=Shores.build(base,f,taken)
    if terrace then Terraces.ponds(f,base,dry,level) end
]==] },
  { [==[
        if o.kind=="fir" or o.kind=="bush" or o.kind=="oak" or o.kind=="shrub" or o.kind=="sapling" then
]==], [==[
        if o.kind=="fir" or o.kind=="bush" or Extra.leafy[o.kind] or o.kind=="shrub" or o.kind=="sapling" then
]==] },
  { [==[
        local d=o and lawn[k]
]==], [==[
        -- A boat has the water to its right under it (gleaming_works.lua).
        local wide=f.boats and f.boats[i]
        if wide then return p:top(u,u+size,v,v+size,Shores.low,u+wide,v,size,size,1) end
        local d=o and lawn[k]
]==] },
  { [==[
        end
        if not d and not tile then
]==], [==[
        end
        if not d and not tile and g.gleaming then d=Extra.beside(f,T,cx,cz,under,taken,rim,high) end
        if not d and not tile then
]==] },
  { [==[
            local plain,buried,mass=true,true,true
]==], [==[
            local plain,buried,mass=true,true,true
            local y0,raised=level(x*2,z*2),false
]==] },
  { [==[
                    if not covered then buried=false end
]==], [==[
                    if not covered then buried=false end
                    local y=level(tx,tz)
                    if y>0 then raised=true end
                    if y~=y0 then plain,buried=false,false end
]==] },
  { [==[
            if plain then Parts.at(base,nil,x,z):top(0,16,0,16,0,0,0,16,16,1)
            elseif buried then patch(Parts.at(base,nil,x,z),x*2,z*2,16)
]==], [==[
            -- Raised ground hides whoever walks behind it, so it is drawn
            -- between the actors, from its own mesh.
            local bed=raised and Mesh.new(image) or base
            local flight=terrace and terrace.steps[z*g.w+x]
            if raised then Terraces.under(base,g,c,terrace) end
            if flight then Terraces.stairs(base,x,z,flight)
            elseif plain then Parts.at(bed,nil,x,z,nil,nil,y0/16):top(0,16,0,16,0,0,0,16,16,1)
            elseif buried then patch(Parts.at(bed,nil,x,z,nil,nil,y0/16),x*2,z*2,16)
]==] },
  { [==[
                local p=Parts.at(base,nil,x,z)
]==], [==[
]==] },
  { [==[
                        local tx,tz=x*2+i,z*2+j
]==], [==[
                        local tx,tz=x*2+i,z*2+j
                        local p=Parts.at(bed,nil,x,z,nil,nil,level(tx,tz)/16)
]==] },
  { [==[
                                    queue((z+1)*16,3,x,z,u,v,a,b,q,d,rock)
]==], [==[
                                    queue((z+1)*16,3,x,z,u,v,a,b,q,d,rock,behind[k])
]==] },
  { [==[
                            edging(p,T,t,u,v)
                        end
                    end
                end
            end
        end
    end
]==], [==[
                            edging(p,T,t,u,v)
                        end
                    end
                end
            end
            if raised then
                for i=0,3 do
                    local tx,tz=x*2+i%2,z*2+floor(i/2)
                    Terraces.edges(Parts.at(bed,nil,x,z,nil,nil,level(tx,tz)/16),terrace,rim,f,tx,tz)
                    Terraces.back(bed,terrace,rim,f,tx,tz)
                end
                queue(z*16+1,7,bed)
            end
        end
    end
    if terrace then Terraces.skirts(f,terrace,corners,rim,high,queue) end
]==] },
  { [==[
        for i=1,row.n,10 do
]==], [==[
        for i=1,row.n,11 do
]==] },
  { [==[
                slab(Parts.at(front,nil,row[i+1],row[i+2]),row[i+3],row[i+4],8,row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
]==], [==[
                local p=Parts.at(front,nil,row[i+1],row[i+2],row[i+10] and row[i+1]+row[i+10],row[i+10] and row[i+2])
                if not (terrace and row[i+9] and Cliffs.rock(p,row[i+3],row[i+4],row[i+5],row[i+6],row[i+7],row[i+8])) then
                    slab(p,row[i+3],row[i+4],8,row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
                end
]==] },
  { [==[
                closeEdge(front,row[i+1],row[i+2],row[i+3],row[i+4],row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
]==], [==[
                closeEdge(front,row[i+1],row[i+2],row[i+3],row[i+4],row[i+5],row[i+6],row[i+7],row[i+8],row[i+9])
            elseif tag==7 then
                Terraces.append(front,row[i+1])
]==] },
  { [==[
                local p=Parts.at(front,nil,o.x/2,o.z/2)
]==], [==[
                local p=Parts.at(front,nil,o.x/2,o.z/2,nil,nil,level(o.x,o.z+o.h-1)/16)
]==] },
  { [==[
                Facades.draw(Parts.at(front,nil,o.x,o.z),o)
]==], [==[
                Facades.draw(Parts.at(front,nil,o.x,o.z,nil,nil,level(o.x*2,(o.z+o.h)*2-1)/16),o)
]==] },
  { [==[
    return {base=base,front=front,ranges=ranges,ground=identity,lift=Shores.lift(f),camera="follow",
]==], [==[
    local lift=Shores.lift(f)
    if terrace then
        local sea=lift
        lift=function(x,z) return terrace.lift(x,z)+(sea and sea(x,z) or 0) end
        lift,terrace.follow=module("gleaming_ramps").join(f,terrace,base,front,lift,terrace.follow)
    end
    return {base=base,front=front,ranges=ranges,ground=identity,lift=lift,followHeight=terrace and terrace.follow,camera="follow",
]==] },
}

edits.crystal_light = {
  { [==[
local contact,radiance,filled
]==], [==[
local contact,radiance
]==] },
  { [==[
    contact=own(G.newCanvas(1,1,{dpiscale=1}))
]==], [==[
    -- An image, since a canvas painted once is emptied with its window.
    contact=own(G.newImage(love.image.newImageData(1,1,"rgba8","\255\255\0\255")))
]==] },
  { [==[
    G.setCanvas(contact)
    G.clear(1,1,0,1)
]==], [==[
]==] },
  { [==[
    filled=nil
]==], [==[
]==] },
  { [==[
    owned,known,shaders,maps,buffers,contact,radiance,filled,last={},{},nil,nil,nil,nil,nil,nil,nil
]==], [==[
    owned,known,shaders,maps,buffers,contact,radiance,last={},{},nil,nil,nil,nil,nil,nil
]==] },
  { [==[
    U.snap[1],U.snap[2]=x,z
]==], [==[
    U.snap[1],U.snap[2]=x,z
    local W,H=G.getDimensions()
    if last and (last.W~=W or last.H~=H) then last=nil end
]==] },
  { [==[
    last={key=f.key,datum=f.datum,grid=true,centre=centre,slope=f.slope,extent=extent}
]==], [==[
    last={key=f.key,datum=f.datum,grid=true,centre=centre,slope=f.slope,extent=extent,W=W,H=H}
]==] },
  { [==[
    if filled~=f.look then
        G.setCanvas(radiance)
        G.clear(f.look.fill[1],f.look.fill[2],f.look.fill[3],1)
        filled=f.look
    end
]==], [==[
    -- Every frame: a new window (full screen, another size) empties canvases.
    G.setCanvas(radiance)
    G.clear(f.look.fill[1],f.look.fill[2],f.look.fill[3],1)
]==] },
}

edits.crystal_mask = {
  { [==[
    [29]={wall={13,"| 82 83"}},
}
]==], [==[
    [29]={wall={13,"| 82 83"}},
}
local _,module=...
local Lab=module("gleaming_lab")
solids[Lab.id]=Lab.solids
]==] },
  -- The cabins' tables and chairs against a plain wall and its foot.
  { [==[
    [19]={["2,3,9,10"]={"desk",8},["16,16,10,12"]={"desk",8},["19,62,54,43"]={"shelf",4},["54,43,59,60"]={"shelf"},
]==], [==[
    [19]={["2,3,9,10"]={"desk",8},["16,16,10,12"]={"desk",8},["19,62,54,43"]={"shelf",4},["54,43,59,60"]={"shelf"},
        ["0,0,9,10"]={"desk",8},["0,0,10,12"]={"desk",8},["2,3,10,12"]={"desk",8},["0,0,84,85"]={"seat",8},
]==] },
  { [==[
-- Doors drawn upright in an inner wall, whatever their collision says.
]==], [==[
mixed[Lab.id]=compilePatterns({Lab.mixed})[1]
-- Doors drawn upright in an inner wall, whatever their collision says.
]==] },
  { [==[
    if not tiles then return edge and wall or c.counter and counter or object,true end
]==], [==[
    if c.sky then return FLAT,true end
    if not tiles then return edge and wall or c.counter and counter or object,true end
]==] },
}

edits.crystal_rooms = {
  { [==[
                            sx=(open or part) and i or donor.sx,sz=z,filled=not open}
]==], [==[
                            sx=(open or part) and i or blend and module("gleaming_rooms").twin(g,walls,i,z) or donor.sx,
                            sz=z,filled=not open}
]==] },
  { [==[
    local claimed,props=collect(g,matches or {},image)
]==], [==[
    local claimed,props=collect(g,module("gleaming_rooms").list(g,module("gleaming_props").graves(g,matches or {})),image)
]==] },
  { [==[
    local ranges={}
    local function close(foot)
]==], [==[
    local ranges,rests={},{}
    local function close(foot)
]==] },
  -- What stands on a piece of furniture is drawn after it (Gleaming.rest).
  { [==[
                raise(front,cell,low)
                if cell.link then raise(front,cell.link,low) end
]==], [==[
                local first=#front.indices
                raise(front,cell,low)
                if cell.link then raise(front,cell.link,low) end
                rests[z*g.w+x]={first,#front.indices}
]==] },
  { [==[
            append(front,prop.mesh)
            close(prop.footPx)
]==], [==[
            local first=#front.indices
            append(front,prop.mesh)
            for v=math.floor(m.y/16),math.ceil((m.y+m.h)/16)-1 do
                for x=math.floor(m.x/16),math.ceil((m.x+m.w)/16)-1 do rests[v*g.w+x]={first,#front.indices} end
            end
            close(prop.footPx)
]==] },
  { [==[
    return {base=base,front=front,ranges=ranges,ground=ground,edge="indoor",lift=stage and stageLift,
]==], [==[
    return {base=base,front=front,ranges=ranges,ground=ground,edge="indoor",lift=stage and stageLift,rests=rests,
]==] },
}

edits.crystal_rules = {
  { [==[
    local maps=g.world and g.world.maps
]==], [==[
    local world=g.gleaming or g.world
    local maps=world and world.maps
]==] },
}

edits.crystal_scene = {
  -- Rooms measured for Crystal's furniture; Polished moved it.
  { [==[
    return room and g.w==room.w and g.h==room.h and room
]==], [==[
    return room and not g.gleaming and g.w==room.w and g.h==room.h and room
]==] },
  { [==[
        local kind,height=Scene.borderKind(g.tileset,g.ts.blocks[i],g.ts.collision and g.ts.collision[i])
]==], [==[
        local kind,height=Scene.borderKind(g.tileset,module("gleaming").block(g.ts,g.ts.blocks[i]),g.ts.collision and g.ts.collision[i])
]==] },
}

edits.crystal_shores = {
  { [==[
local Parts,Grid=module("parts"),module("crystal_grid")
]==], [==[
local Parts,Grid,Gleaming=module("parts"),module("crystal_grid"),module("gleaming")
]==] },
  { [==[
            return n.def.tileset,f.g:sampleLive(n.id,floor(u/2),floor(v/2))
]==], [==[
            local ts=f.g.world.tilesets and f.g.world.tilesets[n.def.tileset]
            local own=Gleaming.of(ts)
            return own and own.name or n.def.tileset,f.g:sampleLive(n.id,floor(u/2),floor(v/2))
]==] },
  { [==[
    local kind
]==], [==[
    local kind
    -- Water goes on under a high bridge (gleaming_terraces.lua).
    if inside and f.hung and f.hung(x,z) then return true,"water" end
    -- And under a boat (gleaming_works.lua).
    if inside and f.boats and f.boats[z*f.w+x] then return true,"water" end
]==] },
}

edits.johto = {
  { [==[
    if entry.flat or entry.w~=w or entry.h~=h or entry.tileset~=def.tileset or entry.g.ts~=ts
        or entry.g.environment~=def.environment or entry.g.tilesetId~=def.tilesetId
]==], [==[
    if entry.flat or entry.w~=w or entry.h~=h or entry.g.def.tileset~=def.tileset or entry.g.ts~=ts
        or entry.g.environment~=def.environment or entry.g.def.tilesetId~=def.tilesetId
]==] },
  { [==[
    local block=image and ts and ts.blocks[i]
]==], [==[
    local block=image and ts and module("gleaming").block(ts,ts.blocks[i])
]==] },
  -- Furniture under the actor first. Drawn again in its turn, it covers
  -- nothing: the same faces do not pass the depth test twice.
  { [==[
local function drawBillboard(fx,fy,body)
]==], [==[
local function under(wx,wz)
    local map,rest=module("gleaming").rest(activeMaps,wx,wz)
    if not rest or rest[2]<=map.drawn then return end
    G.push("all")
    G.origin()
    G.setColor(1,1,1,1)
    G.setShader(pen)
    G.setDepthMode("less",true)
    move(activeRoom,map.x,map.z)
    if activeShining then Light.sheet(map.texture) end
    map.entry.front:setDrawRange(rest[1]+1,rest[2]-rest[1])
    drawBound(map.entry.front,map.texture)
    G.setDepthMode()
    G.pop()
end

local function drawBillboard(fx,fy,body)
]==] },
  { [==[
    local x,y,scale,vertical,light=place(wx,wz)
    light=light or 1
]==], [==[
    under(wx,wz)
    local x,y,scale,vertical,light=place(wx,wz)
    light=light or 1
]==] },
  { [==[
        local ok,image=pcall(fill,world,entry.g)
]==], [==[
        local ok,image=pcall(module("gleaming").border,fill,world,entry.g)
]==] },
  { [==[
        world:drawPeople(1/dpi,drawBillboard)
]==], [==[
        module("gleaming").people(world,1/dpi,drawBillboard)
]==] },
  { [==[
    else Light.finish() end
]==], [==[
    else Light.finish() end
    if world.cartDecorCursor then module("gleaming").cursor(world,room.point,scene.ground) end
]==] },
}

return edits
