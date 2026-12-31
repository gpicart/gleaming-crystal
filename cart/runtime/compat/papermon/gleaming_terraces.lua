-- Terraces people walk on, for the outdoor maps of Polished that draw stairs
-- on their cliffs. Each flight says how far apart the ground above and below
-- it are. A map whose stairs do not add up stays flat, and ground that goes on
-- into the next map keeps the height the next map has.
local _,module=...
local Parts=module("parts")
local Shores,Cliffs=module("crystal_shores"),module("gleaming_cliffs")
local Terraces={stair=90070,planks=90080,rise=16}
local floor,max=math.floor,math.max
local around={{1,0},{-1,0},{0,1},{0,-1}}

-- The same walls as crystal_land's `reach`: 0xb2 closes the north side of a
-- cell, 0xb0 and 0xb1 its sides.
local function wall(c,o,dx,dz)
    -- The game shuts the ends of a bridge while people are under it.
    if dz==0 and c.tiles[1]==Terraces.planks and o.tiles[1]==Terraces.planks then return false end
    return dz==1 and o.coll==0xb2 or dz==-1 and c.coll==0xb2
        or dx==1 and (c.coll==0xb0 or o.coll==0xb1) or dx==-1 and (c.coll==0xb1 or o.coll==0xb0)
end

-- Falling water counts as ground people cannot climb, not as water.
local function flowing(c) return c.water or c.coll==0x33 or c.coll==0x3b end

-- A bridge people go under is water or open ground to the game meanwhile, and
-- one they walk on has both its sides shut (0xb2, 0xb3). It hangs at the
-- height of its ends all the same. An end stands on the bank: it has planks on
-- one side only.
local over=setmetatable({},{__mode="k"})
local function crossing(c) return over[c] end
local function planked(c) return c and c.tiles[1]==Terraces.planks end

-- What goes on under a bridge: the open cell before or behind it.
local function beneath(g,c)
    for i=1,4 do
        for z=c.z+i,c.z-i,-2*i do
            local o=g:cell(c.x,z)
            if o and not planked(o) and (flowing(o) or o.walkable) then return o end
        end
    end
end

-- Falls with a river above them: they climb like stairs.
local rivers={YELLOW_FOREST=true}
local fall=setmetatable({},{__mode="k"})
local function survey(g)
    for k=0,g.w*g.h-1 do
        local c=g:cell(k%g.w,floor(k/g.w))
        over[c]=planked(c) and planked(g:cell(c.x-1,c.z)) and planked(g:cell(c.x+1,c.z)) and beneath(g,c) and
            true or nil
        fall[c]=rivers[g.id] and c.coll==0x33 or nil
    end
end
local function wet(c) return c.water and not crossing(c) end

local function isStair(c)
    if c and fall[c] then return true end
    if not c or not c.walkable then return false end
    for i=1,4 do if c.tiles[i]==Terraces.stair then return true end end
    return false
end

-- Faraway Island is one hill drawn over two maps, and most of its ledges have
-- no stairs. The levels were counted by hand: {x, z, level} of one cell each,
-- and the levels of the other map's cells along the seam.
local known={
    FARAWAY_ISLAND_NORTH={rise=12,face={[44]="front"},south={[0]=0,[1]=0,[3]=1,[5]=2,[7]=3,[10]=3,[11]=3,[12]=3,
        [13]=3,[14]=3,[16]=2,[17]=2,[18]=2,[19]=2,[20]=2,[24]=0,[25]=0},
        {3,0,3},{30,0,3},{9,2,5},{14,2,5},{20,3,5},{12,6,5},{27,9,5},{25,11,5},{24,16,4},{5,18,4},{7,20,4},{14,20,4},
        {16,20,3},{28,20,2},{3,22,2},{16,24,2},{19,24,3},{22,24,2},{3,26,1}},
    FARAWAY_ISLAND_SOUTH={rise=12,face={[44]="front"},north={[0]=0,[1]=0,[3]=1,[5]=2,[7]=3,[12]=3,[13]=3,[14]=3,
        [16]=2,[17]=2,[24]=0,[25]=0},
        {3,0,1},{5,0,2},{7,0,3},{10,0,3}},
    ROUTE_48={rise=16,all=6,{2,20,2}},
    NAVEL_ROCK_OUTSIDE={rise=16,{12,16,1},{10,9,1},{12,10,2},{10,15,1},{15,15,1}},
}

-- Levels the drawing does not tell, {x, z, level}: the hill two maps share,
-- with the levels across the seam, and bridges high over the water.
local seams={
    ROUTE_47={rise=16,pins={{50,18,6},{18,14,6},{21,0,6},{24,10,5},{13,17,7},{33,0,6}},
        north={[21]=6,[22]=6,[23]=6,[24]=6,[25]=6,[26]=6,[27]=6,[28]=6,[29]=6,[30]=6,[31]=6,[32]=6,
        [33]=6,[34]=6,[35]=6}},
    RUGGED_ROAD_NORTH={rise=16,pins={{10,15,6},{24,15,6},{29,11,10},{0,0,10},{2,1,8},{0,8,8},{0,15,6},{18,2,10},
        {33,1,12},{30,17,8}},south={[0]=6,[1]=6,[2]=6,[30]=8,[31]=8,[32]=8,[33]=8,[4]=4,[5]=4,[6]=4,[7]=4,[9]=6,[10]=6,
        [11]=6,[12]=6,[13]=6,[14]=6,
        [16]=4,[17]=4,[18]=4,[19]=4,[20]=4,[21]=4,[23]=6,[24]=6,[25]=6,[26]=6,[27]=6}},
    SNOWTOP_MOUNTAIN_INSIDE={rise=16,pins={{31,1,5},{34,1,7},{35,16,7},{32,22,5}}},
    RUGGED_ROAD_SOUTH={rise=16,pins={{0,3,6}},north={[0]=6,[1]=6,[2]=6,[31]=8,[32]=8,[33]=8,[9]=6,[10]=6,[11]=6,
        [12]=6,[13]=6,[14]=6,
        [16]=4,[17]=4,[18]=4,[19]=4,[20]=4,[21]=4,[23]=6,[24]=6,[25]=6,[26]=6,[27]=6}}
}

-- Land meets the water at its own height, except where the water lies behind
-- it: the drawing cannot show a drop there. `shores` are links of no height.
local function touch(shores,seen,c,o,r,q)
    local land,sea=wet(c) and q or r,wet(c) and r or q
    if not wet(c) and o.z<c.z or wet(c) and c.z<o.z then return end
    local key=land.id..":"..sea.id
    if not seen[key] then
        seen[key]=true
        shores[#shores+1]={above=land,below=sea,n=0}
    end
end

-- The rails of a pier close its sides, but it stands on the water. One that
-- crosses it from side to side is a bridge, at the height of its ends.
local function pier(f,c) return Shores.kind(f,c.x*2,c.z*2)=="deck" end
local function bridge(g,c)
    for i=1,2 do
        local o=g:cell(c.x,c.z-i)
        if not o then return false elseif wet(o) then return true
        elseif not (o.walkable or crossing(o)) then return false end
    end
    return false
end

local function meet(f,c,o,across)
    if across then return pier(f,wet(c) and o or c) or not wall(c,o,1,0) end
    return not wall(c,o,0,1) and not bridge(f.g,c)
end

local function shoreline(f,ids)
    local g=f.g
    local shores,seen={},{}
    for k=0,g.w*g.h-1 do
        local c=g:cell(k%g.w,floor(k/g.w))
        local r=c.z>0 and crossing(c) and ids[k-g.w]
        local last=k
        while r and g:cell(c.x,floor(last/g.w)) and crossing(g:cell(c.x,floor(last/g.w))) do last=last+g.w end
        local q=r and ids[last]
        if q and q~=r and r.water and q.water then shores[#shores+1]={above=r,below=q,n=0} end
    end
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local r=ids[z*g.w+x]
            for i=1,3,2 do
                local u,v=x+around[i][1],z+around[i][2]
                local q=u<g.w and ids[v*g.w+u]
                local c,o=g:cell(x,z),g:cell(u,v)
                if r and q and r~=q and not (r.pin or q.pin) and (not wet(c))~=(not wet(o)) and meet(f,c,o,i==1) then
                    touch(shores,seen,c,o,r,q)
                end
            end
        end
    end
    return shores
end

-- Whether the water of a region goes down a fall.
local function falls(g,region)
    for _,c in ipairs(region.cells) do
        local o=g:cell(c.x,c.z+1)
        if o and fall[o] then return true end
    end
    return false
end

-- Ground one can cross without stairs, by cell.
local function regions(f,T)
    local g=f.g
    local ids,list={},{}
    local function open(c)
        if not c or isStair(c) then return false end
        if T.mouth[c.tiles[1]] then return false end
        return c.walkable or c.water or c.ledge
    end
    for first=0,g.w*g.h-1 do
        local c=g:cell(first%g.w,floor(first/g.w))
        if open(c) and not ids[first] then
            local region={id=#list+1,cells={c}}
            list[region.id],ids[first]=region,region
            local i=1
            while region.cells[i] do
                c=region.cells[i]
                i=i+1
                for _,d in ipairs(around) do
                    local o=g:cell(c.x+d[1],c.z+d[2])
                    local k=o and o.z*g.w+o.x
                    if open(o) and not ids[k] and (not wet(c))==(not wet(o))
                        and not (d[1]==0 and crossing(c)~=crossing(o)) and not wall(c,o,d[1],d[2]) then
                        ids[k]=region
                        region.cells[#region.cells+1]=o
                    end
                    if not o then
                        region.edge=true
                        if Shores.beyond(f,(c.x+d[1])*2,(c.z+d[2])*2) then region.fixed=true end
                    end
                end
            end
            -- Small water inside the land is a pond, at the height of its banks.
            region.water=wet(c)
            region.wet=region.water and not falls(g,region) and (region.edge or #region.cells>60)
        end
    end
    return ids,list
end

-- Each unbroken run of stairs links the region above it to the one below.
local function flights(f,ids)
    local g,out=f.g,{}
    local sea={id=0,wet=true,cells={}}
    for x=0,g.w-1 do
        local z=0
        while z<g.h do
            local last=z
            while isStair(g:cell(x,last)) do last=last+1 end
            if last>z then
                local above,below=ids[(z-1)*g.w+x],ids[last*g.w+x]
                -- A flight can end on the first row of the next map.
                local rise=known[g.id] and known[g.id].rise*(last-z)
                if rise and above and last>=g.h then below={y=above.y-rise} end
                if seams[g.id] and seams[g.id].south and last>=g.h then below={id=-x,cells={}} end
                -- One that ends with a map nothing follows goes down to the sea.
                if not rise and above and last>=g.h and not Shores.beyond(f,x*2,g.h*2) then below=sea end
                if rise and below and z==0 then above={y=below.y+rise} end
                if above and below and above~=below then
                    -- A low step can start halfway down its cell.
                    local c=g:cell(x,z)
                    local t=c.tiles
                    local half=not fall[c] and last-z==1 and t[1]~=Terraces.stair and t[2]~=Terraces.stair
                    out[#out+1]={x=x,z=z,n=last-z,above=above,below=below,half=half,fall=fall[c]}
                end
            end
            z=last+1
        end
    end
    return out
end

-- With no sea, the ground that goes on into the next map tells the height, as
-- long as all of it agrees.
local function edge(group)
    local base
    for _,r in ipairs(group) do
        if r.fixed then
            if base and base~=r.y then return end
            base=r.y
        end
    end
    return base
end

-- Settle one group of linked regions. A group is `held` when it reaches the sea
-- or the next map. It stays level when two ways round give different heights,
-- or when a height would sink below the sea.
local function settle(first,links)
    local group,ok={first},true
    first.y,first.group=0,group
    local i=1
    while group[i] do
        local r=group[i]
        i=i+1
        for _,l in ipairs(links) do
            local o,dy
            if l.above==r then o,dy=l.below,-l.n elseif l.below==r then o,dy=l.above,l.n end
            if o and not o.y then o.y,o.group=r.y+dy,group;group[#group+1]=o
            elseif o and o.y~=r.y+dy then ok=false end
        end
    end
    local base,low=nil,math.huge
    for _,r in ipairs(group) do
        low=math.min(low,r.y)
        if r.wet then
            if base and base~=r.y then ok=false end
            base=base or r.y
        end
    end
    for _,r in ipairs(group) do if r.pin then base=r.y-r.pin end end
    base=base or edge(group)==low and low or nil
    group.held=base~=nil or not ok
    base=base or low
    if low<base then ok=false end
    for _,r in ipairs(group) do r.y=ok and (r.y-base)*Terraces.rise or 0 end
end

-- The face of a cliff also tells how far apart two terraces are, when people
-- go from one to the other through a cave. Each column of rock is one vote.
local face={TILESET_JOHTO={[75]="edge",[76]="front",[77]="edge"},TILESET_KANTO={[53]="edge",[54]="edge",[55]="front"},
    TILESET_FOREST={[42]="front"}}
local mouth={TILESET_JOHTO={[70]=true,[71]=true,[86]=true,[87]=true},
    TILESET_KANTO={[72]=true,[73]=true,[88]=true,[89]=true}}
local function cliffs(f,ids)
    local g,rock,votes,byKey=f.g,face[f.g.tileset],{},{}
    if not rock then return votes end
    local function solid(c)
        if not c or c.walkable then return false end
        for i=1,4 do if not rock[c.tiles[i]] then return false end end
        return true
    end
    for x=0,g.w-1 do
        local z=1
        while z<g.h do
            local last=z
            while solid(g:cell(x,last)) do last=last+1 end
            local above,below=ids[(z-1)*g.w+x],ids[last*g.w+x]
            if last>z and last-z<=6 and last<g.h and above and below and above~=below then
                local key=above.id..":"..below.id..":"..last-z
                local v=byKey[key]
                if not v then
                    v={above=above,below=below,n=last-z,count=0}
                    byKey[key],votes[#votes+1]=v,v
                end
                -- Only a face as wide as two cells: the sides of a hill are
                -- drawn with the same rock.
                if v.last==x-1 then v.count=v.count+(v.count>0 and 1 or 2) end
                v.last=x
            end
            z=last+1
        end
    end
    table.sort(votes,function(a,b)
        if a.count~=b.count then return a.count>b.count end
        if a.above.id~=b.above.id then return a.above.id<b.above.id end
        return a.below.id<b.below.id
    end)
    return votes
end

-- Move the group of `r` by `dy` into the group of `to`, unless it would sink.
local function merge(r,to,dy)
    local from,into=r.group,to.group
    if into.held then
        for _,o in ipairs(from) do if o.y+dy<0 then return end end
    end
    for _,o in ipairs(from) do
        o.y,o.group=o.y+dy,into
        into[#into+1]=o
    end
    return true
end

-- Hang the groups no stairs tie to the sea from the cliffs around them.
local function join(list,votes)
    for _,r in ipairs(list) do
        if not r.group then
            r.y,r.group=(r.pin or 0)*Terraces.rise,{r,held=r.wet or r.pin,lone=true}
        end
    end
    local again=true
    while again do
        again=false
        for _,v in ipairs(votes) do
            local a,b=v.above,v.below
            local dy=b.y+v.n*Terraces.rise-a.y
            if v.count>1 and a.group~=b.group then
                if not a.group.held then again=merge(a,b,dy) or again
                elseif not b.group.held then again=merge(b,a,-dy) or again end
            end
        end
    end
    for _,r in ipairs(list) do
        local group=r.group
        if group.lone and #group==1 and not group.held then r.y=nil
        elseif not group.held and not group.base then
            group.base=math.huge
            for _,o in ipairs(group) do group.base=math.min(group.base,o.y) end
        end
    end
    for _,r in ipairs(list) do if r.y and r.group.base then r.y=r.y-r.group.base end end
end

-- Spread the height of the ground over what stands on it, up to the rock.
-- Ground nobody can reach takes the height of the ground it touches.
local function spread(f,ids,rim)
    local g,level,queue=f.g,{},{}
    local function region(i) return ids[floor(i/f.w/2)*g.w+floor(i%f.w/2)] end
    local function seed(wanted)
        for i=0,f.w*f.h-1 do
            local r=region(i)
            if r and r.y and (r.y>0)==wanted and not level[i] and not rim[i] then
                level[i]=r.y
                queue[#queue+1]=i
            end
        end
    end
    local head=1
    local function flood()
        while queue[head] do
            local i=queue[head]
            head=head+1
            local x,z=i%f.w,floor(i/f.w)
            for _,d in ipairs(around) do
                local u,v=x+d[1],z+d[2]
                local k=v*f.w+u
                if u>=0 and v>=0 and u<f.w and v<f.h and not level[k] and not rim[k] and not isStair(f.cell(u,v)) then
                    local r=region(k)
                    if r and not r.y then r.y=level[i] end
                    if not r or r.y==level[i] then
                        level[k]=level[i]
                        queue[#queue+1]=k
                    end
                end
            end
        end
    end
    seed(true);seed(false);flood()
    for _,r in pairs(ids) do r.y=r.y or 0 end
    seed(false);flood()
    return level
end

-- Rock that touches no walkable ground takes the height around it.
local function relax(set,loose,W)
    for _=1,24 do
        for _,k in ipairs(loose) do
            local n,sum=0,0
            for _,o in ipairs({k-1,k+1,k-W,k+W}) do
                if set[o] then n,sum=n+1,sum+set[o] end
            end
            if n>0 then set[k]=sum/n end
        end
    end
end

-- Fill the open corners of a line with straight slopes from one known height
-- to the next. `ends` also carries the last height on to the end of the rock.
local function rule(set,open,first,step,count,ends)
    local from
    for i=0,count do
        local k=first+i*step
        if i==count or not set[k] and not open[k] then
            if from and ends then
                for j=from+1,i-1 do set[first+j*step]=set[first+from*step] end
            end
            from=nil
        elseif set[k] then
            local a=from and set[first+from*step]
            if not from and ends then
                for j=i-1,0,-1 do
                    if set[first+j*step] or not open[first+j*step] then break end
                    set[first+j*step]=set[k]
                end
            end
            for j=(from or i)+1,i-1 do set[first+j*step]=a+(set[k]-a)*(j-from)/(i-from) end
            from=i
        end
    end
end

-- Cliffs are flat walls: the face people see from the front climbs evenly
-- from its foot to its top, row by row, and the sides from left to right.
-- Only the few corners neither tells are smoothed.
local function straighten(f,set,loose)
    local W,open,front=f.w+1,{},{}
    local hill=known[f.g.id]
    local rock,cave=hill and hill.face or face[f.g.tileset] or {},mouth[f.g.tileset] or {}
    for _,k in ipairs(loose) do
        local x,z=k%W,floor(k/W)
        open[k]=true
        for i=0,3 do
            local t=f.tile(x-i%2,z-floor(i/2))
            if rock[t]=="front" or cave[t] then front[k]=true end
        end
    end
    for x=0,f.w do rule(set,front,x,W,f.h+1) end
    for z=0,f.h do rule(set,front,z*W,1,W,true) end
    for z=0,f.h do rule(set,open,z*W,1,W) end
    for x=0,f.w do rule(set,open,x,W,f.h+1) end
    local rest={}
    for _,k in ipairs(loose) do if not set[k] then rest[#rest+1]=k end end
    relax(set,rest,W)
end

-- Rock on the edge of a map that nothing follows goes down to the sea.
local function shore(f,x,z)
    local u,v=x==0 and -1 or x,z==0 and -1 or z
    return not known[f.g.id] and (x==0 or z==0 or x==f.w or z==f.h) and not Shores.beyond(f,u,v)
end

-- A thing that leans on a cliff, with rock on both sides, hides the rock
-- behind it: the wall goes on there as if nothing stood in front.
local function leaning(f,rim,x,z)
    local function bound(step)
        local i=x
        while i>=0 and i<f.w and not rim[z*f.w+i] do
            local c=f.cell(i,z)
            if c.walkable or c.water then return false end
            i=i+step
        end
        return i>=0 and i<f.w
    end
    if not (bound(-1) and bound(1)) then return false end
    while z>=0 and not rim[z*f.w+x] do
        if f.cell(x,z).walkable then return false end
        z=z-1
    end
    return z>=0
end

-- The ground's height at a corner, and whether rock touches it: the four
-- tiles around, and the next map's edge (`beyond`).
local function corner(f,level,rim,beyond,x,z)
    local y,rock
    for j=z-1,z do
        for i=x-1,x do
            if i>=0 and j>=0 and i<f.w and j<f.h then
                local k=j*f.w+i
                if rim[k] then rock=true elseif level[k] and not leaning(f,rim,i,j) then y=max(y or 0,level[k]) end
            elseif beyond(i,j) then y=max(y or 0,beyond(i,j))
            end
        end
    end
    return y,rock
end

-- Heights on the corners between tiles. Rock hangs between the ground at its
-- top and at its foot, and runs beside the stairs at their slope.
local function hang(f,level,rim,runs)
    local W=f.w+1
    local hill=known[f.g.id] or seams[f.g.id] or {}
    local function beyond(x,z)
        local seam=z<0 and hill.north or z>=f.h and hill.south
        local n=seam and seam[floor(x/2)]
        return n and n*hill.rise
    end
    local set,loose={},{}
    for z=0,f.h do
        for x=0,f.w do
            local y,rock=corner(f,level,rim,beyond,x,z)
            if rock and not y and shore(f,x,z) then y=0 end
            if rock then set[z*W+x]=y end
            if rock and not y then loose[#loose+1]=z*W+x end
        end
    end
    for _,l in ipairs(runs) do
        for j=0,l.n*2 do
            local y=l.above.y-(l.above.y-l.below.y)*(l.half and j<2 and 0 or j)/(l.n*2)
            for i=0,2 do set[(l.z*2+j)*W+l.x*2+i]=y end
        end
    end
    straighten(f,set,loose)
    return function(x,z)
        return set[z*W+x] or 0,set[z*W+x+1] or 0,set[(z+1)*W+x+1] or 0,set[(z+1)*W+x] or 0
    end
end

local function walkers(g,ids,runs)
    local levels,steps={},{}
    for k,r in pairs(ids) do
        local c=g:cell(k%g.w,floor(k/g.w))
        if crossing(c) and c.coll<0xb0 then
            local o=beneath(g,c)
            r=o and ids[o.z*g.w+o.x] or {y=0}
        end
        if r.y~=0 then levels[k]=r.y end
    end
    for _,l in ipairs(runs) do
        local drop=(l.above.y-l.below.y)/l.n
        for i=0,l.n-1 do
            local k=(l.z+i)*g.w+l.x
            local top=l.above.y-drop*i
            steps[k]={top=top,bottom=top-drop,rise=drop/4,half=l.half,fall=l.fall}
            levels[k]=top-drop/2
        end
    end
    local sample=module("crystal_caves").sample
    return steps,sample(g.w,g.h,levels,steps,true),sample(g.w,g.h,levels,steps,false)
end

-- Whether solid rock wider than the top of a loose rock goes on at a tile.
local function massif(f,high,k)
    if not high[k] then return false end
    local seen,queue={[k]=true},{k}
    for head=1,7 do
        local i=queue[head]
        if not i then return false end
        for _,d in ipairs(around) do
            local x,z=i%f.w+d[1],floor(i/f.w)+d[2]
            local o=z*f.w+x
            if x>=0 and z>=0 and x<f.w and z<f.h and high[o] and not seen[o] then
                seen[o],queue[#queue+1]=true,o
            end
        end
    end
    return true
end
-- One with rock on every side, by its first tile, and the ground behind it.
local leant={CINNABAR_ISLAND={x=28,z=4}}
local function leans(f,x,z)
    local one=leant[f.g.id]
    return one and one.x==x and one.z==z
end
local function loose(f,high,x,z)
    for i=0,3 do
        if x>0 and massif(f,high,(z+i)*f.w+x-1) or x+4<f.w and massif(f,high,(z+i)*f.w+x+4)
            or z>0 and massif(f,high,(z-1)*f.w+x+i) or z+4<f.h and massif(f,high,(z+4)*f.w+x+i) then return false end
    end
    return true
end

-- Mounds, four tiles square: rock on both sides and in front, ground on top.
-- They stand on whatever ground is around them. Returns their own corners.
function Terraces.mounds(f,T,rim,high,level)
    local W,out=f.w,{}
    local function mound(x,z)
        for j=0,3 do
            for i=0,3 do
                local k=(z+j)*W+x+i
                local c=f.cell(x+i,z+j)
                local side=i==0 or i==3 or j==3
                if c.walkable or c.water or c.warp or T.mouth[f.tiles[k]] then return end
                -- The top row can be drawn as the edge of the rock or as ground.
                if (side or j>0) and side~=(rim[k] and not high[k] or false) then return end
            end
        end
        return loose(f,high,x,z)
    end
    for z=0,f.h-4,2 do
        for x=0,f.w-4,2 do
            if mound(x,z) then
                local y=max(level(x-1,z+3),level(x+4,z+3),level(x+1,z+4),leans(f,x,z) and level(x,z-1) or 0)
                for n=0,15 do
                    local i,j=n%4,floor(n/4)
                    local k=(z+j)*W+x+i
                    local function at(a,b) return y+(a>0 and a<4 and b>0 and b<4 and T.height or 0) end
                    out[k]={at(i,j),at(i+1,j),at(i+1,j+1),at(i,j+1),y=y}
                    if i>0 and i<3 and j<3 then high[k]=true end
                end
            end
        end
    end
    return out
end

-- The heights known by hand, on their pieces of ground.
local function given(hill,ids,list,w)
    if not hill then return end
    for _,s in ipairs(hill) do
        local r=ids[s[2]*w+s[1]]
        if r then r.y=s[3]*hill.rise end
    end
    for _,r in ipairs(list) do r.y=r.y or hill.all and not r.wet and hill.all*hill.rise or 0 end
end

-- Gives every piece of ground its height; the flights that climb are left.
local function solve(f,ids,list,all,hill)
    for _,p in ipairs(seams[f.g.id] and seams[f.g.id].pins or {}) do ids[p[2]*f.g.w+p[1]].pin=p[3] end
    local links=shoreline(f,ids)
    for _,l in ipairs(all) do links[#links+1]=l end
    for _,l in ipairs(all) do if not l.above.y then settle(l.above,links) end end
    if not hill then join(list,cliffs(f,ids)) end
    local runs={}
    for _,l in ipairs(all) do if l.above.y~=l.below.y then runs[#runs+1]=l end end
    return runs
end

-- Raised ground people reach through a cave is no solid summit.
local function uncover(f,ids,level,high)
    for i in pairs(high) do
        local k=floor(i/f.w/2)*f.g.w+floor(i%f.w/2)
        if ids[k] and ids[k].y>0 or (level[i] or 0)>0 then high[i]=nil end
    end
end

-- What crystal_land asks for: `level` of a tile, `corners` of a rock tile,
-- `steps` by cell, and the two height functions of the scene. Nil when flat.
function Terraces.build(f,T,rim,high)
    if not f.g.gleaming then return end
    survey(f.g)
    local ids,list=regions(f,T)
    local hill=known[f.g.id]
    given(hill,ids,list,f.g.w)
    local all=flights(f,ids)
    if #all==0 and not hill then return end
    local runs=solve(f,ids,list,all,hill)
    if #runs==0 and not hill then return end
    for _,r in ipairs(list) do if r.wet or r.fixed then r.y=r.y or 0 end end
    local level=spread(f,ids,rim)
    uncover(f,ids,level,high)
    local steps,lift,follow=walkers(f.g,ids,runs)
    local function at(x,z) return x>=0 and z>=0 and x<f.w and z<f.h and level[z*f.w+x] or 0 end
    local mounds=Terraces.mounds(f,T,rim,high,at)
    local rock=setmetatable({},{__index=function(_,k) return rim[k] and not mounds[k] end})
    for k,m in pairs(mounds) do level[k]=m.y end
    return {level=at,mounds=mounds,
        corners=hang(f,level,rock,runs),steps=steps,lift=lift,follow=follow}
end

-- The level of the water at a point. A bank stands between two tiles.
local function wetLevel(f,level,x,z)
    local u,v=floor(x+.01),floor(z+.01)
    if not Shores.wet(f,u,v) then u,v=floor(x-.01),floor(z-.01) end
    return level(u,v)
end

-- Shores draws all water at the level of the sea: lift the ponds up there.
function Terraces.ponds(f,mesh,first,level)
    local at=mesh.indices
    for i=1,#at,3 do
        local a,b,c=mesh.vertices[at[i]],mesh.vertices[at[i+1]],mesh.vertices[at[i+2]]
        if at[i]>first and at[i+1]>first and at[i+2]>first then
            local y=wetLevel(f,level,(a[1]+b[1]+c[1])/3*2,(a[3]+b[3]+c[3])/3*2)
            for _,k in ipairs(y>0 and {at[i],at[i+1],at[i+2]} or {}) do
                local v=mesh.vertices[k]
                if not v.lifted then v[2],v.lifted=v[2]+y/16,true end
            end
        end
    end
end

-- Whether a tile is a bridge with water under it, or a fall that climbs: no
-- bank is drawn there.
function Terraces.hung(f)
    return function(x,z)
        local c=f.cell(x,z)
        if c and fall[c] then return true end
        local o=c and crossing(c) and beneath(f.g,c)
        return o and flowing(o) or false
    end
end

-- The ground or water under a bridge, drawn like the open cell beside it.
function Terraces.under(mesh,g,c,terrace)
    local o=crossing(c) and beneath(g,c)
    if not o then return end
    local y=terrace.level(o.x*2,o.z*2)+(flowing(o) and Shores.low or 0)
    local p=Parts.at(mesh,nil,c.x,c.z,o.x,o.z)
    p:top(0,16,0,16,y,0,0,16,16,1)
    -- Under a wide bridge the river falls between its two rows.
    local n=g:cell(c.x,c.z+1)
    local on=n and crossing(n) and beneath(g,n)
    local low=on and flowing(o) and flowing(on) and terrace.level(on.x*2,on.z*2)+Shores.low
    if low and low<y then
        local q=Parts.at(mesh,nil,c.x,c.z,o.x,o.z,y/16)
        for u=0,8,8 do Cliffs.side(q,u,16,u+8,16,low-y,{u,0,8,8},u,0,1) end
    end
end

-- Rock hangs from the highest ground it touches, so its edge can end in the
-- air over lower ground, or beside a loose rock. Close those sides down to
-- the sea; what falls under the ground is hidden by it.
local sides={{0,1,4,3,1,2,.9},{0,-1,2,1,4,3,.78},{-1,0,1,4,2,3,.82},{1,0,3,2,4,1,.8}}
local ends={{0,0},{1,0},{1,1},{0,1}}
local function pick(i,a,b,c,d) return i==1 and a or i==2 and b or i==3 and c or d end
function Terraces.skirts(f,terrace,corners,rim,high,queue)
    local mounds=terrace.mounds
    local function rocky(k) return rim[k] or high[k] or mounds[k] end
    -- How far a side comes down: the rock beside it, or the ground there.
    local function foot(u,v,i)
        if rocky(v*f.w+u) then return pick(i,corners(u,v)) end
        return terrace.level(u,v)
    end
    local function close(x,z,s,a,b)
        local u,v=x+s[1],z+s[2]
        if u<0 or v<0 or u>=f.w or v>=f.h or a==0 and b==0 then return end
        if a>foot(u,v,s[5])+1 or b>foot(u,v,s[6])+1 then
            local p,q=ends[s[3]],ends[s[4]]
            queue((floor(z/2)+1)*16,4,(x+p[1])/2,(z+p[2])/2,(x+q[1])/2,(z+q[2])/2,a,b,x/2,z/2,s[7])
        end
    end
    for k=0,f.w*f.h-1 do
        if rocky(k) then
            local x,z=k%f.w,floor(k/f.w)
            local a,b,c,d=corners(x,z)
            for i=1,4 do
                local s=sides[i]
                close(x,z,s,pick(s[3],a,b,c,d),pick(s[4],a,b,c,d))
            end
        end
    end
end

-- Four treads and four risers, two rows of the drawing each.
function Terraces.stairs(mesh,x,z,flight)
    local p=Parts.at(mesh,nil,x,z)
    if flight.fall then
        local y,Y=flight.bottom+Shores.low,flight.top+Shores.low
        return p:plane(p:pt(0,Y,0),p:pt(16,Y,0),p:pt(16,y,16),p:pt(0,y,16),0,0,16,16,1.04)
    end
    local start,deep=0,4
    if flight.half then
        start,deep=8,2
        p:top(0,16,0,8,flight.top,0,0,16,8,1)
    end
    for i=0,3 do
        local y,v=flight.top-i*flight.rise,start+i*deep
        p:top(0,16,v,v+deep,y,0,v,16,deep/2,1)
        p:front(0,16,y-flight.rise,y,v+deep,0,v+deep/2,16,deep/2,1)
        -- The rock beside them climbs straight: close the steps' sides.
        local w,foot=v+deep,y-flight.rise-1
        p:plane(p:pt(0,y,v),p:pt(0,y,w),p:pt(0,foot,w),p:pt(0,foot,v),0,v,1,deep,.8)
        p:plane(p:pt(16,y,w),p:pt(16,y,v),p:pt(16,foot,v),p:pt(16,foot,w),15,v,1,deep,.78)
    end
end

-- Close the drop beside a tile that has lower ground, not rock, next to it.
-- Under the end of a bridge the bank goes down.
local function outside(f,x,z) return x<0 or z<0 or x>=f.w or z>=f.h end
-- How far the ground beside a tile lies below it. The map after this one
-- brings its own ground; where there is none, the land ends in a drop.
local function drop(f,terrace,rim,tx,tz,dx,dz)
    local X,Z=tx+dx,tz+dz
    local c,y=f.cell(tx,tz),terrace.level(tx,tz)
    if wet(c) then y=y+Shores.low end
    if outside(f,X,Z) then return not Shores.beyond(f,X,Z) and -y end
    if rim[Z*f.w+X] and not terrace.mounds[Z*f.w+X] then return false end
    local o,planks=f.cell(X,Z),crossing(c)
    local low=crossing(o) and not planks and dz==0 and 0 or terrace.level(X,Z)
    -- A river that goes on lower down under a bridge falls behind it.
    local on=wet(c) and dz==1 and crossing(o) and beneath(f.g,o)
    if on then low=terrace.level(on.x*2,on.z*2) end
    if o.water or on then low=low+Shores.low end
    return low<y and not isStair(o) and (planks and max(low-y,-5) or low-y)
end
function Terraces.edges(p,terrace,rim,f,tx,tz)
    local u,v=tx%2*8,tz%2*8
    if terrace.level(tx,tz)==0 then return end
    local function side(dx,dz,x,z,X,Z,strip,light)
        local y=drop(f,terrace,rim,tx,tz,dx,dz)
        if y then Cliffs.side(p,x,z,X,Z,y,strip,u,v,light) end
    end
    side(0,1,u,v+8,u+8,v+8,{u,v+4,8,4},.8)
    side(0,-1,u+8,v,u,v,{u,v,8,4},.7)
    side(-1,0,u,v,u,v+8,{u,v,4,8},.75)
    side(1,0,u+8,v+8,u+8,v,{u+4,v,4,8},.75)
end

-- The rock behind a thing that leans on a cliff, from the ground up to the
-- foot of the wall above it, drawn like that wall.
function Terraces.back(mesh,terrace,rim,f,tx,tz)
    local above=(tz-1)*f.w+tx
    if tz<1 or rim[tz*f.w+tx] or not rim[above] or terrace.mounds[above] or not leaning(f,rim,tx,tz) then return end
    local y,u,v=terrace.level(tx,tz),tx%2*8,tz%2*8
    local a,b=select(3,terrace.corners(tx,tz-1))
    a,b=a-y,b-y
    if max(a,b)<=0 then return end
    local x,z=floor(tx/2),floor(tz/2)
    local p=Parts.at(mesh,nil,x,z,x,floor((tz-1)/2),y/16)
    p:plane(p:pt(u,b,v),p:pt(u+8,a,v),p:pt(u+8,0,v),p:pt(u,0,v),u,(tz-1)%2*8,8,8,.95)
end

function Terraces.append(to,from)
    local n,m=#to.vertices,#to.indices
    for i,v in ipairs(from.vertices) do to.vertices[n+i]=v end
    for i,k in ipairs(from.indices) do to.indices[m+i]=n+k end
end
return Terraces
