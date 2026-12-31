-- The consoles and drills of the Magnet Tunnel, which only Polished has. Both
-- stand on two by two cells. Lengths are pixels of the drawing.
local _,module=...
local Mesh,Parts,Rocks=module("mesh"),module("parts"),module("crystal_rocks")
local Machines={console=90060,drill=90062,body=90061,rubble=90100,cart=90101,plate=90102,rail=90103,track=90104}

local function box(p,x,X,y,Y,z,Z,lid,face)
    p:top(x,X,z,Z,Y,lid[1],lid[2],lid[3],lid[4],1)
    p:front(x,X,y,Y,Z,face[1],face[2],face[3],face[4],1)
    p:plane(p:pt(x,Y,z),p:pt(x,Y,Z),p:pt(x,y,Z),p:pt(x,y,z),face[1],face[2],2,face[4],.8)
    p:plane(p:pt(X,Y,Z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(X,y,Z),face[1]+face[3]-2,face[2],2,face[4],.7)
end

-- A dish on the lid: a rim one step high around the painted rings.
local function dish(p,cx,cz,r,y,Y,u,v)
    local last
    for i=0,20 do
        local a=i*math.pi/10
        local c,s=math.cos(a),math.sin(a)
        local at={x=cx+r*c,z=cz+r*s,u=p.u+(u+r*c)/16,v=p.v+(v+r*s)/16}
        if last then
            p:plane(p:pt(at.x,Y,at.z),p:pt(last.x,Y,last.z),p:pt(last.x,y,last.z),p:pt(at.x,y,at.z),u-8,v+9,2,1,.8)
            p.m:tri(p:pt(cx,Y,cz),p:pt(at.x,Y,at.z),p:pt(last.x,Y,last.z),
                p.u+u/16,p.v+v/16,at.u,at.v,last.u,last.v,1.05)
        end
        last=at
    end
end

local function console(p)
    box(p,0,32,0,17,14,39,{0,0,32,21},{0,21,32,18})
    box(p,7,24,5,14,39,42,{8,21,16,2},{7,23,17,9})
    dish(p,10.5,25,9.5,17,20,10.5,10)
end

-- The bit is a cone lying towards whoever looks at it.
local function bit(p)
    local rings={{12,7.5,14},{17,7,18},{22,4.5,24},{31,.8,30}}
    for i=1,#rings-1 do
        local m,n=rings[i],rings[i+1]
        for k=0,11 do
            local a,b=k*math.pi/6,(k+1)*math.pi/6
            local function pt(q,t) return p:pt(16+q[2]*math.cos(t),8+q[2]*math.sin(t),q[1]) end
            local u=16+7*math.cos((a+b)/2)
            p:plane(pt(m,b),pt(m,a),pt(n,a),pt(n,b),math.max(9,math.min(21,u-1)),
                m[3],2,n[3]-m[3],.82+.25*math.sin((a+b)/2))
        end
    end
end
local function drill(p)
    for _,x in ipairs({0,23}) do box(p,x,x+9,0,9,6,29,{x,6,9,17},{x,23,9,9}) end
    box(p,8,24,3,19,2,14,{9,0,14,10},{9,9,14,6})
    bit(p)
end

-- Bare floor to continue under a machine.
local function donor(g)
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            local t=c.tiles
            if c.coll==0 and c.walkable and not c.warp and t[1]==1 and t[2]==1 and t[3]==1 and t[4]==1 then return c end
        end
    end
end

-- Lay floor at the height of the open ground in front of a cell.
local function ground(base,beds,g,c,heights,from,level)
    local z=c.z
    level=level or 0
    for i=1,3 do
        local y=heights and heights[(z+i)*g.w+c.x]
        if y then level=y/16;break end
    end
    base:floor(c.x,z,1,1,level,from.x,from.z)
    if level~=0 then
        for i=0,3 do beds[(2*z+math.floor(i/2))*2*g.w+2*c.x+i%2]={level,level} end
    end
    return level
end

-- The rails go on under a cart, and under the plate that turns it.
local function track(g,c)
    for _,d in ipairs({{-1,0},{1,0},{0,-1},{0,1}}) do
        local o=g:cell(c.x+d[1],c.z+d[2])
        local t=o and o.tiles[1]
        if t==(d[2]==0 and Machines.rail or Machines.track) then return o end
    end
end
local function cart(p)
    box(p,1,15,1,10,5,14,{1,1,14,8},{1,9,14,7})
end
local function plate(p)
    box(p,1,16,0,5,1,16,{1,1,15,12},{1,12,15,4})
end
-- Loose stones on the ground, half as high as a boulder.
local function rubble(front,c,level)
    local first=#front.vertices
    Rocks.boulder(front,c.x,c.z,c.x,c.z,1,.42)
    for i=first+1,#front.vertices do front.vertices[i][2]=front.vertices[i][2]+level end
end
local around
local function small(base,front,beds,g,c,heights)
    local t=c.tiles[1]
    local draw=t==Machines.cart and cart or t==Machines.plate and plate
    if not draw and t~=Machines.rubble then return false end
    g.bareFloor=g.bareFloor or donor(g) or c
    local level=ground(base,beds,g,c,nil,draw and track(g,c) or g.bareFloor,around(g,c,heights))
    if draw then draw(Parts.at(front,nil,c.x,c.z,nil,nil,level)) else rubble(front,c,level) end
    return true
end

-- Returns true for the cells of a machine. The model goes with its last row,
-- so people in front of it are drawn over it.
function Machines.stone(base,front,beds,g,c,heights)
    local t=c.tiles[1]
    if small(base,front,beds,g,c,heights) then return true end
    if t~=Machines.console and t~=Machines.drill and t~=Machines.body then return false end
    g.bareFloor=g.bareFloor or donor(g) or c
    local level=ground(base,beds,g,c,heights,g.bareFloor)
    local head=g:cell(c.x,c.z-1)
    local kind=t==Machines.body and head and head.tiles[1]
    local draw=kind==Machines.console and console or kind==Machines.drill and drill
    if draw then draw(Parts.at(front,nil,c.x,c.z-1,nil,nil,level)) end
    return true
end

-- A bank half a cell deep with open floor on both sides.
function Machines.bank(base,front,beds,g,c,heights)
    local t,north,south=c.tiles,g:cell(c.x,c.z-1),g:cell(c.x,c.z+1)
    if t[1]~=1 or t[2]~=1 or t[3]==1 or not (north and north.walkable and south
        and south.walkable) then return false end
    g.bareFloor=g.bareFloor or donor(g) or c
    local level=ground(base,beds,g,c,heights,g.bareFloor)
    local p=Parts.at(front,nil,c.x,c.z,nil,nil,level)
    p:plane(p:pt(0,0,6),p:pt(16,0,6),p:pt(16,8,11),p:pt(0,8,11),0,5,16,4,.95)
    p:plane(p:pt(0,8,11),p:pt(16,8,11),p:pt(16,0,16),p:pt(0,0,16),0,9,16,7,1)
    return true
end

-- Crystal keeps loose rocks at the lowest level. These stand on the ground
-- around them, which the closest open cell gives.
local sides={{0,1},{1,0},{-1,0},{0,-1}}
local function lowest(g,cells,heights,reach)
    local best
    for _,c in ipairs(cells) do
        for _,d in ipairs(sides) do
            local x,z=c[1]+d[1]*reach,c[2]+d[2]*reach
            local o=g:cell(x,z)
            local y=o and o.walkable and not o.warp and heights[z*g.w+x]
            if y and (not best or y<best) then best=y end
        end
    end
    return best
end

-- The blocks Papermon draws as one stone, two cells wide and deep. The four
-- cells are one height, or the void shows under the stone.
local whole={[0x19]=true,[0x3b]=true,[0x0b]=true}
local function footprint(g,c)
    if g.tilesetId~=29 then return {{c.x,c.z}} end
    local bx,bz=math.floor(c.x/2),math.floor(c.z/2)
    local block=g.blocks and g.blocks[bz*g.def.width+bx+1]
    if not whole[block==0 and g.border or block] then return {{c.x,c.z}} end
    local x,z=bx*2,bz*2
    return {{x,z},{x+1,z},{x,z+1},{x+1,z+1}}
end

local function near(g,c,heights)
    local cells=footprint(g,c)
    for reach=1,4 do
        local y=lowest(g,cells,heights,reach)
        if y then return y end
    end
    return 0
end
-- A field of rocks is on one level, the lowest that any of them touches.
local function loose(c)
    local t=c and c.tiles[1]
    return t==12 or t==Machines.rubble
end
function around(g,c,heights)
    if not loose(c) then return near(g,c,heights)/16 end
    local field=g.rockField or {}
    g.rockField=field
    if field[c] then return field[c] end
    local list,low,seen={c},math.huge,{[c]=true}
    local i=1
    while i<=#list do
        local o=list[i]
        i=i+1
        low=math.min(low,near(g,o,heights))
        for _,d in ipairs(sides) do
            local n=g:cell(o.x+d[1],o.z+d[2])
            if loose(n) and not seen[n] then seen[n]=true;list[#list+1]=n end
        end
    end
    for _,o in ipairs(list) do field[o]=low/16 end
    return low/16
end

-- The rock south of the rails would hide them: it climbs away from them, and
-- so do its corners.
local climb,turn={0,0,0,.5,.5,.5,1,1,1},{0,0,0,0,0,.5,0,.75,1}
local function behind(g,c)
    local north=g:cell(c.x,c.z-1)
    local t=north and north.tiles[1]
    return t==Machines.rail or t==Machines.cart or t==Machines.plate
end
function Machines.shy(g,c,level)
    return c.coll==0xb2 and level==1 and behind(g,c) and climb
end
function Machines.corner(g,c,shape)
    local a,b=c.tiles[1],c.tiles[2]
    return shape and (a==1 and b==5 or a==7 and b==1) and behind(g,c) and turn or shape
end

function Machines.outcrop(front,beds,g,c,heights)
    local rock=Mesh.new(g.image)
    if not Rocks.outcrop(rock,g,c) then return false end
    local level=around(g,c,heights)
    for _,v in ipairs(rock.vertices) do v[2]=v[2]+level end
    module("gleaming_terraces").append(front,rock)
    if level~=0 then
        for i=0,3 do beds[(2*c.z+math.floor(i/2))*2*g.w+2*c.x+i%2]={level,level} end
    end
    return true
end
return Machines
