-- Things Polished Crystal draws and Crystal does not: overlapping groves,
-- palms, jungle trees, pillars, crates, boulders and gravestones. The numbers
-- from 90001 up are ours (gleaming_tiles.lua gives them to the first tile of
-- each thing), so no rule for a tile of Crystal's can meet them.
local _,module=...
local Mesh=module("mesh")
local Props={grave=90040,leafy={berry=true,apricorn=true,cherry=true,blossom=true,oak=true,canopy=true,palm=true,
    jungle=true,trunked=true}}
local rise,slope=Mesh.indoorRise,Mesh.indoorDepth
local min,max=math.min,math.max
local fronds

-- {kind, width, height} in tiles, by the number of the first one.
local whole={
    [90001]={"boulder",2,2},[90003]={"palm",4,4},[90004]={"crate",2,2},[90005]={"bollard",2,2},
    [90006]={"pine",1,2},[90007]={"sign",2,2},[90008]={"board",2,2},[90009]={"kiosk",2,2}
}
-- A crown over its own foot, or half hidden behind the next crown.
local stacked={[90020]="jungle",[90021]="trunked",[90022]="pillar"}
local foot={[90030]=true}
-- Out at sea. The water painted around them stays.
local afloat={[90050]="searock",[90051]="buoy"}
-- Halves of a crown four tiles wide, and of the trunk under it. Ilex Forest
-- also has Crystal's own, whose numbers are lawn in other tilesets.
local halves={[90010]="crownLeft",[90011]="crownRight",[90012]="trunk",[90013]="trunk"}
local ilex={[12]="crownLeft",[14]="crownRight",[44]="trunk",[46]="trunk"}

function Props.single(tile,x,z,add)
    local t=tile(x,z)
    local w,kind=whole[t],stacked[t]
    -- A garden tree with its trunk in sight stands on it.
    if t==30 and foot[tile(x,z+2)] then kind="trunked" end
    if not (w or kind) or z%2>0 or x%2>0 and not (w and w[2]==1) then return end
    if w then add(w[1],x,z,w[2],w[3])
    elseif foot[tile(x,z+2)] then add(kind,x,z,2,4,true)
    else add(kind,x,z,2,2) end
    return true
end

-- A shrine's gate spans a path eight tiles wide. The path goes on under it,
-- and what shows beside its posts is half a tree each.
function Props.gates(f,claim,push)
    f.path={}
    for z=0,f.h-6,2 do
        for x=0,f.w-8,2 do
            if f.tile(x,z)==90015 and claim(x,z,8,2) then
                claim(x,z+2,2,3)
                claim(x+6,z+2,2,3)
                local path=z/2*f.g.w+x/2+1
                f.path[path],f.path[path+1]=true,true
                push({kind="gate",x=x,z=z,w=8,h=6,foot=(z/2+3)*16})
            end
        end
    end
end

-- Groves overlap row by row, so a crown takes its own two rows and only the
-- nearest tree shows a trunk. What is left of a trunk painted under another
-- crown goes back to being ground.
function Props.groves(f,claim,push)
    local tile=f.tile
    Props.gates(f,claim,push)
    for z=0,f.h-2,2 do
        for x=0,f.w-2,2 do
            local kind=afloat[tile(x,z)]
            if kind then push({kind=kind,x=x,z=z,w=2,h=2,foot=(z/2+1)*16}) end
        end
        for x=0,f.w-3 do
            if tile(x,z)==90052 and claim(x,z,3,2) then push({kind="fountain",x=x,z=z,w=3,h=2,foot=(z/2+1)*16}) end
        end
    end
    local own=f.g.tileset=="TILESET_FOREST" and ilex or {}
    local function half(x,z) local t=tile(x,z); return halves[t] or own[t] end
    for z=0,f.h-2,2 do
        for x=0,f.w-4,2 do
            if half(x,z)=="crownLeft" and half(x+2,z)=="crownRight" and claim(x,z,4,2) then
                local full=half(x,z+2)=="trunk" and half(x+2,z+2)=="trunk" and claim(x,z+2,4,2)
                push({kind=full and "oak" or "canopy",x=x,z=z,w=4,h=full and 4 or 2,foot=(z/2+2)*16})
            end
        end
    end
    for z=0,f.h-2,2 do
        for x=0,f.w-2,2 do
            if half(x,z)=="trunk" then claim(x,z,2,2) end
        end
    end
end

-- A tall thing in front of a cliff hides some of its rock. That rock goes on
-- behind it, drawn like the cell beside it. Returns how far away that cell is.
function Props.behind(f,items,under,rim)
    local out={}
    for _,o in ipairs(items) do
        if o.h>=4 and o.x%2==0 then
            for z=o.z,o.z+o.h-3 do
                local left,right=z*f.w+o.x-1,z*f.w+o.x+o.w
                if o.x>1 and o.x+o.w<f.w and rim[left] and rim[right] then
                    for x=o.x,o.x+o.w-1 do
                        local k=z*f.w+x
                        under[k],rim[k],out[k]=nil,true,-1-math.floor((x-o.x)/2)
                    end
                end
            end
        end
    end
    return out
end

-- The floor beside a thing, where it is none of the kinds crystal_land lends.
function Props.beside(f,T,x,z,under,taken,rim,high)
    if f.path and f.path[z*f.g.w+x] then return {x,z+1} end
    for _,d in ipairs({{-1,0},{1,0},{0,1},{-2,0},{2,0}}) do
        local u,v=x+d[1],z+d[2]
        local c=f.g:cell(u,v)
        local clean=c and c.walkable and not c.warp and not c.water
        for i=0,3 do
            local k=(v*2+math.floor(i/2))*f.w+u*2+i%2
            local t=clean and c.tiles[i+1]
            clean=t and not (under[k] or taken[k] or rim[k] or high[k] or T.grass[t] or T.long and T.long[t]
                or t==T.flower or t>=90000)
        end
        if clean then
            if T.ground[c.tiles[1]] then return end
            return {u,v}
        end
    end
end

-- A head of leaves that arch out of the trunk and hang. Every point takes its
-- colour from where it falls in the drawing, as in crystal_land's `turned`.
local arch={{0,20,0},{6,21.5,1.5},{11.5,18,2.9},{16.5,10,.4}}
function fronds(p)
    local cx,cz,box=16,24,{p.u,p.v,p.u+2,p.v+22/16}
    local function point(r,y,side,c,s)
        local x,z=r*c-side*s,(r*s+side*c)*.8
        local u,v=16+x,30.5-y*rise-(13-z)*slope
        return {p:pt(cx+x,y,cz+z),p.u+max(.5,min(31.5,u))/16,p.v+max(.5,min(21.5,v))/16}
    end
    local function face(a,b,c,light)
        p.m:tri(a[1],b[1],c[1],a[2],a[3],b[2],b[3],c[2],c[3],light,nil,nil,box)
    end
    for i=0,8 do
        local angle=(i+.25)*2*math.pi/9
        local c,s=math.cos(angle),math.sin(angle)
        for k=1,#arch-1 do
            local m,n,light=arch[k],arch[k+1],1.14-.13*k
            local a,b=point(m[1],m[2]-m[3]*.5,-m[3],c,s),point(m[1],m[2]-m[3]*.5,m[3],c,s)
            local d,e=point(n[1],n[2]-n[3]*.5,-n[3],c,s),point(n[1],n[2]-n[3]*.5,n[3],c,s)
            local o,q=point(m[1],m[2],0,c,s),point(n[1],n[2],0,c,s)
            face(a,o,q,light);face(a,q,d,light)
            face(o,b,e,light*.9);face(o,e,q,light*.9)
        end
    end
end

-- Two posts, a roof beam over them, and the lintel with the plaque. A row of
-- the drawing is a height over the feet of the posts, on its row 39.
local function gate(p,block)
    local function up(v) return (39-v)/rise end
    local function beam(x,X,v,V,z,Z) block(p,x,X,up(V),up(v),z,Z,x,v,X-x,0,V-v) end
    for _,x in ipairs({9,49}) do
        beam(x,x+6.5,25,39,32,39)
        beam(x+1,x+5.5,8,25,33,38)
    end
    beam(4,60,6,8,33,38)
    beam(5,59,11,15,34,37)
    beam(16,48,6,16,33.5,37.5)
    block(p,0,64,up(6),up(3),31,40,0,0,64,3,3)
end

-- A notice under a pitched roof, on one post. A row of the drawing is a
-- height over the foot of the post, on its row 16.
local function kiosk(p,block)
    local front=15
    local function up(v) return (front+1-v)/rise end
    local function at(x,v,z) return p:pt(x,up(v),z) end
    block(p,6,10,0,up(13),front-4,front,6,13,4,0,3)
    block(p,1,15,up(13),up(6),front-7,front-1,1,7,14,0,6)
    local function face(a,b,c)
        p.m:tri(at(a[1],a[2],front),at(b[1],b[2],front),at(c[1],c[2],front),p.u+a[1]/16,p.v+a[2]/16,
            p.u+b[1]/16,p.v+b[2]/16,p.u+c[1]/16,p.v+c[2]/16,1.08)
    end
    face({8,0},{16,4.4},{0,4.4})
    p:front(0,16,up(7),up(4.4),front,0,4.4,16,2.6,1.08)
    local back=front-9
    p:plane(at(0,4.4,back),at(8,0,back),at(8,0,front),at(0,4.4,front),3,4,2,1,1)
    p:plane(at(8,0,back),at(16,4.4,back),at(16,4.4,front),at(8,0,front),11,4,2,1,.9)
    p:plane(at(0,4.4,back),at(0,4.4,front),at(0,7,front),at(0,7,back),1,5,2,1,.8)
    p:plane(at(16,4.4,front),at(16,4.4,back),at(16,7,back),at(16,7,front),13,5,2,1,.75)
end

-- Round things and boxes for the outdoor maps, drawn with crystal_land's own
-- two tools. `whole` is true when the foot of the thing is in sight.
function Props.install(props,turned,block)
    function props.canopy(p,_,segments)
        turned(p,{13,13,6,4},16,27,{{0,5.5,.42},{3,4,.42},{25,3.4,.4}},.55,8)
        turned(p,{0,0,32,17},16,25,{{22,11,.62},{25,15,.8},{30,15.6,.95},{35,12.5,1.08},{38.5,7,1.14,1}},.6,segments)
    end
    function props.palm(p,_,segments)
        turned(p,{6,20,20,12},16,26,{{0,7},{3,9,.8},{6,6,1}},.7,segments)
        turned(p,{12,14,8,6},16,24.5,{{4,2.2,.6},{16,1.8,.6}},.8,6)
        fronds(p)
    end
    function props.jungle(p,_,segments,full)
        if full then
            turned(p,{0,16,16,16},8,24,{{0,7},{6,7.8,.8},{13,6.5,.9}},.9,segments)
            turned(p,{0,0,16,17},8,24,{{12,6.4,.7},{16,7.9,.85},{24,7,1},{31,2.6,1.1,1.5}},.9,segments)
        else
            turned(p,{0,0,16,16},8,16,{{0,7.4,.6},{16,7.9,.8},{24,7,1},{31,2.6,1.1,1.5}},.9,segments)
        end
    end
    function props.trunked(p,_,segments,full)
        if not full then return props.jungle(p,_,segments) end
        turned(p,{4,16,8,15},8,24,{{0,3.8},{4,2.8,.9},{16,2.6,.8}},.9,8)
        turned(p,{0,0,16,17},8,24,{{13,4,.65},{17,7.9,.85},{24,7.2,1},{31,2.8,1.1,1.5}},.9,segments)
    end
    function props.pine(p)
        turned(p,{0,0,8,16},4,12,{{0,3.6,.8},{6,3.9,.92},{13,2.4,1.05},{17,.8,1.12,1}},.9,8)
    end
    -- Rocks out at sea keep the water painted around them.
    function props.searock(p)
        turned(p,{1,0,14,15},8,8.5,{{-3,6},{1,6.2,.9},{5,4.6,1.02},{7,1.8,1.1,.5}},.85,10)
    end
    function props.buoy(p)
        turned(p,{0,0,16,15},8,8.5,{{-3,6.6},{1,7,.92},{8,7,1},{9.5,5.8,1.06}},.85,12)
    end
    -- A basin, and the bowl over it with its jet.
    function props.fountain(p)
        turned(p,{0,5,24,11},12,9,{{0,10,.85},{3,11.2,.95},{5,11.6,1}},.5,16)
        turned(p,{4,0,16,8},12,9,{{5,2.6,.75},{8,3.2,.8},{11,6.6,.95},{11.1,1.4,1.05},{15,1,1.1,.3}},.5,12)
    end
    function props.gate(p) gate(p,block) end
    function props.kiosk(p) kiosk(p,block) end
    function props.crate(p) block(p,1,15,0,9,3,15,1,1,14,6,8) end
    function props.pillar(p,_,_,full)
        local z=full and 24 or 8
        turned(p,{1,full and 16 or 0,14,16},8,z,{{0,6.8},{3,6.8,.9},{4,5.8,.9},{14,5.8,1}},.95,14)
        if full then
            turned(p,{1,0,14,17},8,z,{{14,5.8,.9},{24,5.8,.95},{25,7,1},{29,7,1.06},{31,5.6,1.1}},.95,14)
        end
    end
end

-- Gravestones stand inside houses, where the renderer takes a list of things.
function Props.graves(g,matches)
    local out
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            if c and c.tiles and c.tiles[1]==Props.grave then
                if not out then out={unpack(matches)} end
                out[#out+1]={key="gleaming_grave",builder="gleaming.grave",floor="clear",x=x,z=z,w=1,h=1}
            end
        end
    end
    return out or matches
end

-- A slab on a low step. A row of the drawing is always height minus depth.
function Props.graveBuilder(p)
    local function box(x,X,y,Y,z,Z,u,v,w,lid,face)
        p:top(x,X,z,Z,Y,u,v,w,lid,1)
        p:front(x,X,y,Y,Z,u,v+lid,w,face,1)
        p:plane(p:pt(x,Y,z),p:pt(x,Y,Z),p:pt(x,y,Z),p:pt(x,y,z),u,v+lid,1,face,.8)
        p:plane(p:pt(X,Y,Z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(X,y,Z),u+w-1,v+lid,1,face,.74)
    end
    box(1,15,0,3/rise,-7,0,1,11,14,2,3)
    box(3,13,3/rise,14/rise,-6,-3,3,1,10,1,9)
end
-- The Bell Tower's roof is drawn whole, slope and all: raised as rock, tile by
-- tile, it came apart. Papermon's plain relief keeps it in one piece.
local pictures={TIN_TOWER_ROOF=true}
function Props.picture(g)
    return g.gleaming and pictures[g.id] and module("crystal_grid").fallback(g)
end
return Props
