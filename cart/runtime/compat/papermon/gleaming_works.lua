-- Outdoor things of Polished Crystal that no box cut from the drawing makes:
-- the steel tower and the boats of Goldenrod Harbor, Olivine's bunting, the
-- big cherry tree of Cherrygrove Bay and the galleries of Route 23.
-- Known by the tiles of Polished's sheet. Numbers only: no picture is kept here.
local _,module=...
local Shores=module("crystal_shores")
local Works={}

-- {kind, width in tiles, rows, the tiles of its first rows}; false is any tile.
local lists={
    TILESET_JOHTO_COAST={
        {"steel",4,24,0x120,0x121,0x122,0x123,0x125,0x131},{"steel",4,12,0x120,0x121,0x122,0x123,0x142,0x131},
        {"boat",4,2,0x150,0x151,0x152,0x153},{"boat",4,2,0x170,0x171,0x172,0x173},
        {"bunting",12,4,0x1c5,0x194},{"stub",1,1,0x174},
        {"stall",8,8,0x126,0x127,0x128,0x127,0x128,0x127,0x128,0x129},{"tub",2,2,0x101,0x102,0x111,0x112},
        {"plank",6,2,0x15b,0x15c,0x15c,0x15c,0x15c,0x15b}
    },
    TILESET_KANTO={{"ruin",4,8,0x100,0xd,0x100,0x103,0x110,0x121,0x112,0x113}},
    TILESET_JOHTO_TRADITIONAL={{"blossom",6,6,false,0x146,0x147,0x148,0x149,false,0x146,0x156,0x157,0x158,0x159,0x149}}
}
local function matches(at,rule,x,z)
    for i=4,#rule do
        local want=rule[i]
        if want and want~=at(x+(i-4)%rule[2],z+math.floor((i-4)/rule[2])) then return false end
    end
    return true
end
-- Olivine's street goes on under the flags, and the keeper of a stall stands
-- between its posts.
local function room(rule,claim,x,z)
    if rule[1]=="stall" then return claim(x,z,8,4) and claim(x,z+4,2,3) and claim(x+6,z+4,2,3) end
    if rule[1]~="bunting" then return claim(x,z,rule[2],rule[3]) end
    return claim(x,z,1,4) and claim(x+11,z,1,4) and claim(x+1,z,10,1)
end

-- No bank goes around what is over the water: `f.boats` has its tiles, with
-- how far to its right there is water to copy (edits.crystal_shores).
local afloat={boat=2,stall=4}
local function float(f,x,z,rule)
    f.boats=f.boats or {}
    for i=0,rule[2]*afloat[rule[1]]-1 do
        local u=i%rule[2]
        -- Between two stalls there are only four tiles of water.
        f.boats[(z+math.floor(i/rule[2]))*f.w+x+u]=(rule[2]-math.floor(u/4)*4)*8
    end
end

-- Route 23's long roofs of slabs between columns. Each ends to the south in a
-- wall four rows high, or in a statue before the last of its columns.
local wall,statue={[0x139]=true,[0x142]=true},{[0x13e]=true}
local roof={[0x102]=true,[0x109]=true,[0x112]=true,[0x122]=true,[0x132]=true}
local function strip(at,x,z)
    local t=at(x,z)
    if not (wall[t] or statue[t]) then return end
    local top=z-3
    while top>0 and roof[at(x,top-1)] and at(x,top)~=0x102 do top=top-1 end
    if top<z-3 then return {top=top,open=statue[t]} end
end

-- In slices, so that people beside a long roof are drawn in their turn.
local slice=32
local function lay(s,x,z,w,push)
    local last=(z+1-s.top)*8-(s.open and 12 or 0)
    local from=s.top>0 and 16 or 0
    local rows=(z-3-s.top)*8
    for a=from,last-1,slice do
        local b=math.min(last,a+slice)
        push({kind="gallery",x=x,z=s.top,w=w,h=z+1-s.top,foot=s.top*8+b,from=a,to=b,
            rows={(a-from)/(last-from)*rows,(b-from)/(last-from)*rows},face=b==last and (s.open and rows-16 or rows),
            tall=s.open and 16 or 32})
    end
end
local function galleries(f,at,claim,push)
    for z=4,f.h-1 do
        local x=0
        while x<f.w do
            local s,w=strip(at,x,z),2
            if s then
                while x+w<f.w do
                    local n=strip(at,x+w,z)
                    if not n or n.top~=s.top or n.open~=s.open then break end
                    w=w+2
                end
                if claim(x,s.top,w,z+1-s.top-(s.open and 4 or 0)) then lay(s,x,z,w,push) end
            end
            x=x+w
        end
    end
end

function Works.place(f,at,claim,push)
    local base=f.g.ts.base
    if base=="TILESET_INDIGO_PLATEAU" then return galleries(f,at,claim,push) end
    for _,rule in ipairs(lists[base] or {}) do
        for z=0,f.h-rule[3] do
            for x=0,f.w-rule[2] do
                if matches(at,rule,x,z) and room(rule,claim,x,z) then
                    local boat=rule[1]=="boat"
                    if afloat[rule[1]] then float(f,x,z,rule) end
                    push({kind=rule[1],pier=boat and not Shores.kind(f,x,z-1),x=x,z=z,
                        w=rule[2],h=rule[3],foot=math.ceil((z+rule[3])/2)*16})
                end
            end
        end
    end
end

-- {left, right, top, bottom, depth, how far behind the foot, rows of lid}
local shapes={
    boat={foot=15,{7,25,1,15,11,0,9},{3,7,3,13,11,0,7},{25,29,3,13,11,0,7},{0,3,4,11,11,0,6},{29,32,4,11,11,0,6}},
    stub={foot=8,{2,6,5,8,4,1},{0,8,0,5,6,0,3}},
    stall={foot=56,{0,16,26,56,10,1},{49,65,26,56,10,1},{16,24,26,34,3,1},{41,49,26,34,3,1},{0,64,0,26,22,0,20}},
    tub={foot=16,{0,14,0,16,12,0,8}},plank={foot=15,{2,8,11,15,3,1},{40,46,11,15,3,1},{0,48,0,12,9,0,9}},
    bunting={foot=32,{0,8,27,32,6},{2,6,5,27,4,1},{0,8,0,5,6},{88,96,27,32,6},{90,94,5,27,4,1},{88,96,0,5,6},
        {8,32,0,1,1,3},{32,64,1,2,1,3},{64,88,0,1,1,3},
        {9,16,1,7,1,3},{17,24,1,7,1,3},{25,31,1,6,1,3},{28,31,6,7,1,3},{41,48,2,8,1,3},{57,64,2,8,1,3},
        {65,71,1,6,1,3},{68,71,6,7,1,3},{73,80,1,7,1,3},{81,87,1,6,1,3},{84,87,6,7,1,3},
        {33,40,2,4,1,3},{33,38,4,6,1,3},{34,37,6,7,1,3},{35,37,7,8,1,3},
        {49,56,2,4,1,3},{49,54,4,6,1,3},{50,53,6,7,1,3},{51,53,7,8,1,3}}
}

function Works.install(props,turned,block,piece)
    for name,shape in pairs(shapes) do
        props[name]=function(p) for _,b in ipairs(shape) do piece(p,block,shape.foot,b) end end
    end
    -- On the water, which is lower than the paths.
    local hull=props.boat
    function props.boat(p,o)
        local list=p.m.vertices
        local first=#list+1
        if o.pier then p:front(0,32,0,-Shores.low,.1,32,0,32,-Shores.low,.8) end
        hull(p)
        for i=first,#list do list[i][2]=list[i][2]+Shores.low/16 end
    end
    -- Its top is a plate from between two rows of windows.
    function props.steel(p,o)
        local foot=o.h*8
        block(p,0,32,0,foot,foot-40,foot,0,0,32,0,foot)
        p:top(0,32,foot-40,foot,foot+.3,8,17,16,6,1)
    end
    -- What is left of the Cinnabar Lab: its front, and its floor under the lava.
    function props.ruin(p)
        block(p,0,32,0,32,20,64,0,0,32,32,32)
    end
    function props.blossom(p,_,segments)
        turned(p,{16,34,16,12},24,41,{{0,5,.6},{16,3.4,.5}},.8,8)
        turned(p,{0,0,48,38},24,40,{{13,14,.6},{19,22,.78},{29,21,.9},{39,16,1},{48,9,1.06},{54,4,1.12,1}},.6,segments)
    end
    function props.gallery(p,o)
        local w,high=o.w*8,32
        local lid=o.rows[2]-o.rows[1]
        block(p,0,w,0,high,o.from,o.to,0,o.rows[1],w,lid,1)
        if o.face then p:front(0,w,0,high,o.to+.1,0,o.face,w,o.tall,1) end
    end
end
return Works
