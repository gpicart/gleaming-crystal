-- The gate of Cliff Edge, whose rooms are four rows of rock apart: the only
-- cave of Polished with walls higher than one level. Lengths are pixels.
local _,module=...
local Parts=module("parts")
local Ledges={fence=90106,desk=90107,rail=90108}

-- {left, right, top, bottom, height}: the rock seen from above, which no path
-- reaches. In front of the rooms it stays low, or it would hide them, and
-- where the height is false it goes down in a slope.
-- `block` is the stone in the lower room, one level high like any other.
local maps={CLIFF_EDGE_GATE={block={8,13,14,15},
    {0,18,0,1,96},{0,0,2,19,96},{19,19,0,13,96},{7,8,2,3,96},{5,19,20,21,16},
    {19,19,14,19,false},{0,4,20,21,false}}}

-- The number of cells of the flight of stairs that `k` belongs to, and the
-- heights where that one cell begins and ends.
function Ledges.flight(g,steps,heights,k)
    local w=g.w
    local first,last=k,k
    while g.gleaming and steps[first-w] do first=first-w end
    while g.gleaming and steps[last+w] do last=last+w end
    local top,bottom=heights[first-w],heights[last+w]
    if first==last or not (top and bottom) then return top,bottom end
    local each=(top-bottom)*w/(last-first+w)
    local at=top-each*(k-first)/w
    return at,at-each
end

function Ledges.heights(g,heights)
    for _,r in ipairs(g.gleaming and maps[g.id] or {}) do
        for z=r[3],r[4] do
            for x=r[1],r[2] do
                if heights[z*g.w+x] then heights[z*g.w+x]=r[5] or nil end
            end
        end
    end
end

-- The height of flat ground, which includes the strip along the fence.
local function level(g,heights,x,z)
    if x<0 or z<0 or x>=g.w or z>=g.h then return end
    local c=g:cell(x,z)
    if c.tiles[2]==Ledges.fence then x=x-1 end
    return heights[z*g.w+x]
end
local function corner(g,heights,x,z)
    local best=z==0 and 96 or z==g.h and 16 or nil
    for i=0,3 do
        local y=level(g,heights,x-i%2,z-math.floor(i/2))
        if y and (not best or y>best) then best=y end
    end
    return best
end
-- Between two known corners the rock is one even slope.
local function between(g,heights,x,z,dx,dz)
    local a,b,n,m
    for i=1,8 do
        a=corner(g,heights,x-dx*i,z-dz*i)
        if a then n=i;break end
    end
    for i=1,8 do
        b=corner(g,heights,x+dx*i,z+dz*i)
        if b then m=i;break end
    end
    if a and b then return a+(b-a)*n/(n+m) end
end
local function height(g,heights,x,z)
    return corner(g,heights,x,z) or between(g,heights,x,z,0,1) or between(g,heights,x,z,1,0) or 0
end

-- One slope over the cell. A steep one shows the drawing once every two
-- levels, or its stones would come out as long streaks.
local function slope(m,beds,g,c,nw,ne,sw,se)
    local function at(u,v) return ((nw+(ne-nw)*u)*(1-v)+(sw+(se-sw)*u)*v)/16 end
    local n=math.max(1,math.floor(math.max(math.abs(ne-nw),math.abs(se-sw))/32+.5))
    local x,z=c.x,c.z
    for j=0,1 do
        local v,V=j/2,j/2+.5
        for i=0,2*n-1 do
            local u,U=i/2/n,(i+1)/2/n
            m:quad({x+u,at(u,v),z+v},{x+U,at(U,v),z+v},{x+U,at(U,V),z+V},{x+u,at(u,V),z+V},
                x+i%2/2,z+v,.5,.5,1)
        end
        for i=0,1 do
            beds[(2*z+j)*2*g.w+2*x+i]={at(i/2,v),at(i/2,V),at(i/2+.5,v),at(i/2+.5,V)}
        end
    end
end

function Ledges.open(g,c,heights)
    return maps[g.id] and (c.coll==0 or c.coll==0xb2) and not heights[c.z*g.w+c.x]
end

-- Draws a cell of those walls. False for any other rock.
function Ledges.wall(m,beds,g,c,heights)
    local own=maps[g.id]
    local b=own and own.block
    local t=c.tiles
    if not own or t[2]==Ledges.fence or t[1]==Ledges.rail or t[1]==12
        or c.x>=b[1] and c.x<=b[2] and c.z>=b[3] and c.z<=b[4] then return false end
    slope(m,beds,g,c,height(g,heights,c.x,c.z),height(g,heights,c.x+1,c.z),
        height(g,heights,c.x,c.z+1),height(g,heights,c.x+1,c.z+1))
    return true
end

local function plate(p,x,X,y,Y,z,Z,art)
    p:top(x,X,z,Z,Y,art[1],art[2],art[3],art[4],1)
    p:front(x,X,y,Y,Z,art[1],art[2]+art[4],art[3],art[5],1)
    p:plane(p:pt(x,Y,z),p:pt(x,Y,Z),p:pt(x,y,Z),p:pt(x,y,z),art[1],art[2],1,art[4],.82)
    p:plane(p:pt(X,Y,Z),p:pt(X,Y,z),p:pt(X,y,z),p:pt(X,y,Z),art[1]+art[3]-1,art[2],1,art[4],.78)
end

-- The fence at the edge of the upper path runs away from whoever looks.
local function fence(base,front,beds,g,c,heights,surface)
    local y=(level(g,heights,c.x,c.z) or 0)/16
    surface(base,beds,g,c.x,c.z,y,c.x-1)
    plate(Parts.at(front,nil,c.x,c.z,nil,nil,y),9,14,0,9,0,16,{9,0,5,16,0})
end

-- Low bars across the room, and the counter where Team Rocket sells: two
-- arms, a front with its cloth, and the mat inside.
local function bars(base,front,beds,g,c,surface)
    surface(base,beds,g,c.x,c.z,0,c.x,c.z-1)
    local p=Parts.at(front,nil,c.x,c.z)
    p:front(0,16,0,13,14,0,0,16,16,1)
    p:front(16,0,0,13,12,0,0,16,16,.8)
    p:top(0,16,12,14,13,0,0,16,1,1)
end
local function desk(front,g,c)
    if c.x+3>=g.w or g:cell(c.x+3,c.z).tiles[1]~=Ledges.desk then return end
    local p=Parts.at(front,nil,c.x,c.z-2)
    local y,foot=13,48
    plate(p,0,16,0,y,8,foot,{0,8,16,32,8})
    plate(p,48,64,0,y,8,foot,{48,8,16,32,8})
    plate(p,16,48,0,y,38,foot,{16,32,32,8,8})
end

function Ledges.stone(base,front,beds,g,c,heights,surface)
    local t=c.tiles
    if t[2]==Ledges.fence then fence(base,front,beds,g,c,heights,surface)
    elseif t[1]==Ledges.rail then bars(base,front,beds,g,c,surface)
    elseif t[1]==Ledges.desk then
        surface(base,beds,g,c.x,c.z,0)
        desk(front,g,c)
    else return false end
    return true
end
return Ledges
