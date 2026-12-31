-- The laboratory on Cinnabar Island and the mansion above it: one tileset of
-- Polished Crystal that Crystal has nothing for. `solids` and `mixed` say how
-- high each of its tiles stands, in the terms of crystal_mask; the tanks, the
-- wall of machines, the platform, the benches and the stools are built here.
local _,module=...
local Geometry=module("catalogue_geometry")
local Lab={id=90,base="TILESET_POKEMON_MANSION"}
local floor,max,min,sqrt=math.floor,math.max,math.min,math.sqrt

-- By the tile of Polished's sheet. The broken edge of a floor has no name
-- here: it stays a low rim.
Lab.solids={
    void="0",flat="90 91 118 119",
    wall={13,"7-10 292-297 305 307 | 11 12 25 304 306"},
    rock={8,"| 67 68 83 84"},rubble={2,"| 69 70 85 86"},
    barrel={10,"| 22-24 38-41"},crate={8,"16 | 32"},
    desk={6,"55-57 71-73 298-303 | 87-89"},
    machine={16,"30 31 60 61 | 46 47 62 63 76-79 92-95"},
    statue={20,"26-29 42-44 58 | 59 74 75"}
}

-- Its tiles keep the numbers of Polished's sheet.
function Lab.sheet(ts)
    local tiles={}
    for i,source in ipairs(ts.sources) do tiles[i-1]=source end
    return {name=Lab.base,id=Lab.id,tiles=tiles}
end

-- Cells with the wall in their upper half and the top of a machine below.
local function machines()
    local out={}
    for _,wall in ipairs({"9,9","9,8","8,9","8,296","9,296","296,297","297,9","297,8","293,293","305,305"}) do
        for _,top in ipairs({"30,31","60,61"}) do out[wall..","..top]={"machine",8} end
    end
    return out
end
Lab.mixed=machines()

-- A thing is a list of boxes {left, right, bottom, top, near, far}: heights
-- over the floor and distances behind its last row, in rows of the drawing.
local function disc(out,mid,r,deep,y,Y,behind)
    for x=floor(mid-r),math.ceil(mid+r)-1 do
        local n=(x+.5-mid)/r
        local half=max(.6,deep*sqrt(max(0,1-n*n)))
        out[#out+1]={x,x+1,y,Y,behind+deep-half,behind+deep+half}
    end
end

local function tank()
    local out={{0,8,0,8,15,20},{42,48,0,8,15,20}}
    disc(out,26,16,9,0,19,0)
    return out
end
local function bank()
    local out={}
    for x=8,56,24 do out[#out+1]={x,x+16,0,16,0,16} end
    for x=24,48,24 do out[#out+1]={x,x+8,0,14,1,16} end
    for x=0,72,72 do out[#out+1]={x,x+8,0,5,12,16} end
    return out
end
local function platform()
    local out={{8,40,0,8,0,24}}
    for i=0,7 do
        local near,far=max(0,6-.8*i),24-(7-i)
        out[#out+1]={i,i+1,0,8,near,far}
        out[#out+1]={47-i,48-i,0,8,near,far}
    end
    return out
end
local function stool()
    local out={{6,10,0,6,3,5}}
    disc(out,8,7,4,6,8,0)
    disc(out,8,5,2,0,2,0)
    return out
end

-- {the tiles of its left column top to bottom, first tile east of it, cells
-- wide, rows down from there, rows, a plain pixel, boxes}.
local things={
    tank={tiles={0x130,0x68,0x78},w=3,y=1,rows=37,body={26,14},boxes=tank()},
    bank={tiles={0x130,0x69,0x79},next=0x11,w=5,y=0,rows=32,body={12,20},boxes=bank()},
    pipe={tiles={0x130,0x69,0x79},next=0x130,w=1,y=11,rows=9,body={4,2},boxes={{0,16,0,5,0,4}}},
    platform={tiles={0x103,0x113,0x114},w=3,y=0,rows=32,body={24,14},boxes=platform()},
    benchWest={tiles={0x6b,0x2d},w=1,y=5,rows=51,body={4,12},boxes={{0,16,0,8,0,43}}},
    benchEast={tiles={0x6d,0x10c},w=1,y=1,rows=55,body={4,30},boxes={{0,16,0,8,0,47}}},
    stool={tiles={0x106,0x108},w=1,y=0,rows=16,body={8,4},boxes=stool()}
}

-- The rows of the drawing the boxes cover, as the runs of a cutout.
local function spans(thing)
    local out={}
    for row=0,thing.rows-1 do
        local runs={}
        for _,b in ipairs(thing.boxes) do
            if row+.5>thing.rows-b[4]-b[6] and row+.5<thing.rows-b[3]-b[5] then runs[#runs+1]={b[1],b[2]} end
        end
        table.sort(runs,function(a,b) return a[1]<b[1] end)
        local last
        for _,run in ipairs(runs) do
            if last and run[1]<=last[4] then last[4]=max(last[4],run[2])
            else last={row,row+1,run[1],run[2]} out[#out+1]=last end
        end
        if not last then out[#out+1]={row,row+1,0,0} end
    end
    return out
end

local function builder(thing)
    return function(p)
        local g,rows=Geometry.new(p,thing.rows),thing.rows
        local body=Geometry.pixel(thing.body[1],thing.body[2])
        for _,b in ipairs(thing.boxes) do
            local x,w=b[1],b[2]-b[1]
            local front=max(0,rows-b[4]-b[5])
            local lid=max(0,rows-b[4]-b[6])
            g:box(x,b[2],b[3],b[4],b[5],b[6],body,{x,front,w,min(b[4]-b[3],rows-front)},{x,lid,w,b[6]-b[5]},
                {x+(x<8 and 0 or w-1),front,1,b[4]-b[3]})
        end
    end
end

local function matches(at,thing,x,z)
    for i,tile in ipairs(thing.tiles) do
        if at(x,z+i-1)~=tile then return false end
    end
    return not thing.next or at(x+1,z)==thing.next
end

-- Things of this tileset found on the map, added to `all`.
function Lab.list(g,at,all)
    if g.ts.base~=Lab.base then return end
    for z=0,g.h*2-1 do
        for x=0,g.w*2-2,2 do
            for name,thing in pairs(things) do
                if matches(at,thing,x,z) then
                    local top=z*8+thing.y
                    local y=top%16
                    all[#all+1]={key="gleaming_"..name,builder="gleaming."..name,floor="keep",x=x/2,z=floor(top/16),
                        w=thing.w,h=math.ceil((y+thing.rows)/16),art={0,y,thing.w*16,thing.rows,thing.spans}}
                end
            end
        end
    end
end

function Lab.install(registry)
    for name,thing in pairs(things) do registry["gleaming."..name]=builder(thing) end
end
for _,thing in pairs(things) do thing.spans=spans(thing) end
return Lab
