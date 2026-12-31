-- Interiors as only Polished Crystal draws them: potted plants, the crib, a
-- counter or a table that Crystal's numbers split in two, the sky of a roof.
-- A thing is known by the tiles of Polished's sheet in its left column, top
-- to bottom, wherever it starts: some hang half a cell lower. Numbers only.
local _,module=...
local Geometry,Mask=module("catalogue_geometry"),module("crystal_mask")
local Cuts=module("catalogue_cutouts")
local Rooms={}
local floor,max,min,sqrt=math.floor,math.max,math.min,math.sqrt
local pixel=Geometry.pixel

-- Rows {top, bottom, left, right, ...}; the rows left out are full.
local function art(rows,bands,wide)
    local spans={}
    for _,b in ipairs(bands) do
        if #b==2 then spans[#spans+1]={b[1],b[2],0,0} end
        for i=3,#b,2 do spans[#spans+1]={b[1],b[2],b[i],b[i+1]} end
    end
    return {0,0,wide or 16,rows,spans}
end
local function from(cut) return art(cut[4],cut[5]) end
local pot={{16,18,2,14},{18,21,3,13},{21,22,4,12},{22,23,5,11}}
local function potted(crown)
    local bands={unpack(crown)}
    for _,b in ipairs(pot) do bands[#bands+1]=b end
    return art(23,bands)
end

-- `crown` is how many rows of leaves stand over the pot.
local kinds={
    palm={art=from(Cuts.palm_floor),builder="catalogue_house.palm"},
    bush={art=from(Cuts.bedroom_plant[1]),crown=16},
    fan={art=from(Cuts.bedroom_plant[2]),crown=16},
    fern={art=from(Cuts.bedroom_plant[3]),crown=24},
    sprig={art=art(15,{{0,1,2,16},{7,8,3,15},{8,10,2,14},{10,13,3,13},{13,14,4,12},{14,15,5,11}}),crown=7},
    lowPalm={art=potted({{0,1,2,4,7,9,12,14},{1,2,1,6,7,8,10,15},{2,3,0,8,9,16},{5,6,1,4,7,10,12,16},
        {6,7,1,15},{10,11,1,15},{15,16,1,3,4,15}}),crown=16},
    shrub={art=art(31,{{0,1,1,4,6,14},{1,2,1,15},{16,17,3,13},{17,19,6,10},{19,20,3,13},{20,25,2,14},
        {25,30,3,13},{30,31,4,12}}),crown=16,stem=true},
    potted={art=art(31,{{0,1,5,11},{1,2,3,13},{2,3,2,14},{3,5,1,15},{9,11,1,15},{11,12,2,15},{12,14,1,15},{14,15,1,14},
        {15,16,2,13},{16,17,3,10},{17,18,6,10},{18,19,4,12},{19,20,3,13},{20,24,2,14},{24,29,3,13},{29,30,4,12},
        {30,31,5,11}}),crown=16,stem=true},
    bin={art={2,1,11,14,{{0,1,4,7},{1,2,2,9},{2,3,1,10},{12,13,1,10},{13,14,2,9}}},
        builder="catalogue_objects_b.ship_bin"},
    crib={art=art(32,{})},
    onix={art=art(40,{
        {0,4},{4,5,2,5,19,26},{5,6,1,6,19,28},{6,7,0,7,18,28},{7,8,0,9,17,29},{8,9,0,11,14,30},{9,10,1,11,14,30},
        {10,11,1,30},{11,12,0,30},{12,14,0,29},{14,15,0,30},{15,16,1,31},{16,17,1,32},{17,18,3,32},{18,19,5,32},
        {19,20,10,31},{20,21,10,30},{21,23,9,30},{23,24,8,31},{24,29,8,32},{29,31,9,32},{31,32,9,31},
        {32,33,9,24,25,32},{33,34,10,24,27,32},{34,35,11,18,21,24,29,32},{35,36,12,17},{36,40}
    },32),w=2,floor={1,9}}
}

-- By tileset: {kind, the tiles its rows may start with...}.
local house={0x5c,0x5e}
local rim={0x4c,0x4e}
local gate={0x100,0x102,0x106}
local palms={{"palm",0x130,0x132,rim,house}}
local lists={
    TILESET_JOHTO_HOUSE={palms[1],{"bush",0x135,0x137,house},{"fan",0x12e,0x13e,house},
        {"fern",0x116,0x126,0x126,house},{"sprig",0x137,house},{"crib",0x140,0x144,0x3b,0x14e}},
    TILESET_KANTO_HOUSE={{"palm",0x116,0x126,rim,house}},
    TILESET_HOTEL={{"palm",0x0e,0x1e,{0x2c,0x2e},{0x3c,0x3e}}},
    TILESET_BATTLE_FACTORY={{"palm",0x0e,0x1e,0x2e,0x3e}},
    TILESET_BATTLE_TOWER_INSIDE={{"palm",0x28,0x38,0x48,0x58}},
    TILESET_POKECENTER={{"palm",0x0a,0x1a,0x2a,0x3a}},
    TILESET_POKECOM_CENTER={{"palm",0x06,0x16,0x26,0x36},{"lowPalm",0x06,0x16,0x36}},
    TILESET_GAME_CORNER={{"potted",0x20,0x30,0x40,0x50}},
    TILESET_LIGHTHOUSE={{"bin",0x48,0x58}},
    TILESET_GATE={{"shrub",0x60,0x70,gate,{0x7b,0x104}}},
    TILESET_MUSEUM={{"shrub",0x0c,0x1c,0x0e,0x1e}},
    TILESET_HOME_DECOR_STORE={{"fan",0x10,0x20,{0x30,0x40}},{"onix",0x55,0x05,0x25,0x44,0x44}}
}

-- The tile of Polished's sheet at a tile of the map.
local function reader(g)
    local width,blocks=g.def.width,g.ts.blocks
    return function(x,z)
        if x<0 or z<0 or x>=g.w*2 or z>=g.h*2 then return end
        local raw=g.blocks[floor(z/4)*width+floor(x/4)+1]
        local block=raw and blocks[raw+1]
        local tile=block and block[z%4*4+x%4+1]
        return tile and g.ts.sources[tile+1]
    end
end

Rooms.reader=reader

local function matches(at,rule,x,z)
    for i=2,#rule do
        local want,have=rule[i],at(x,z+i-2)
        if type(want)=="table" then
            local any
            for _,t in ipairs(want) do any=any or t==have end
            if not any then return false end
        elseif want~=have then return false end
    end
    return true
end

local function placed(name,x,z)
    local kind=kinds[name]
    local a,down=kind.art,z%2*8
    return {key="gleaming_"..name,builder=kind.builder or "gleaming."..name,floor=kind.floor or "clear",
        x=x/2,z=floor(z/2),w=kind.w or 1,h=math.ceil((down+a[2]+a[4])/16),art={a[1],down+a[2],a[3],a[4],a[5]}}
end

-- A tall piece of furniture (gleaming_tall.lua), one cell of it at a time.
local tall=module("gleaming_tall")
local function upright(rule,x,z)
    local down,t=z%2*8,rule.t or 0
    local bottom=rule.b or (#rule-1)*8
    return {key="gleaming_tall",builder=rule.builder,x=x/2,z=floor(z/2),w=1,h=math.ceil((down+bottom)/16),
        art={0,down+t,16,bottom-t,{}}}
end
local function stand(at,rules,all,g)
    for x=0,g.w*2-2,2 do
        local z=0
        while z<g.h*2-1 do
            local rows=1
            for _,rule in ipairs(rules) do
                if matches(at,rule,x,z) and not (rule.after and at(x,z-1)==rule.after) then
                    all[#all+1],rows=upright(rule,x,z),#rule-1
                    break
                end
            end
            z=z+rows
        end
    end
end

-- Side counters are longer than Crystal's: its short ones would stand on the
-- first two cells and leave a step.
local short={gate_stub=true,mart_counter_stub_l=true}
local function whole(g,list)
    local out={}
    for _,o in ipairs(list) do
        local below=short[o.key] and g:cell(o.x,o.z+o.h)
        if not below or below.walkable then out[#out+1]=o end
    end
    return out
end

-- What stays down though nobody walks on it: open sky seen over the edge of a
-- roof, and the last row of a hall's floor.
local sky={
    TILESET_CELADON_MANSION={[0x02]=true,[0x47]=true,[0x120]=true,[0x121]=true},
    TILESET_BATTLE_TOWER_INSIDE={[0x01]=true,[0x10]=true,[0x11]=true,[0x13]=true,[0x18]=true,[0x19]=true}
}
-- A tileset Crystal has nothing for knows a counter by its collision only.
-- Its corners do not have it, so they take it from the piece they touch.
local function joined(g,at,c)
    for _,d in ipairs({{0,-1},{0,1},{-1,0},{1,0}}) do
        local n=g:cell(c.x+d[1],c.z+d[2])
        if n and n.counter then
            for i=0,3 do
                for j=0,3 do
                    if at(c.x*2+i%2,c.z*2+floor(i/2))==at(n.x*2+j%2,n.z*2+floor(j/2)) then return true end
                end
            end
        end
    end
end
-- Polished left one cell of a counter open to walk on, out of reach.
local function mended(g,c)
    if not (c.walkable and c.tiles) or Mask.solid(g.tilesetId,c).name~="counter" then return end
    for d=-1,1,2 do
        local n=g:cell(c.x+d,c.z)
        if not (n and n.tiles) or n.walkable then return end
        for i=1,4 do if n.tiles[i]~=c.tiles[i] then return end end
    end
    c.walkable=false
end
local function mark(g,at)
    local open,own=sky[g.ts.base],module("gleaming").of(g.ts)
    local found={}
    for z=0,g.h-1 do
        for x=0,g.w-1 do
            local c=g:cell(x,z)
            c.sky=open and open[at(2*x,2*z)] and open[at(2*x+1,2*z)] and open[at(2*x,2*z+1)] and open[at(2*x+1,2*z+1)]
            if own then mended(g,c) end
            if not (own or c.sky) and c.coll==7 and z>0 and joined(g,at,c) then found[#found+1]=c end
        end
    end
    for _,c in ipairs(found) do c.counter=true end
end

-- The nearest wall of the row painted like the wall that shows over a table,
-- so the portholes stay where they are drawn.
function Rooms.twin(g,walls,x,z)
    local c=g.gleaming and g:cell(x,z)
    if not (c and c.tiles) then return end
    for d=1,g.w-1 do
        for _,i in ipairs({x-d,x+d}) do
            local wall=i>=0 and i<g.w and walls[z*g.w+i]
            local t=wall and not wall.filled and wall.sx==i and g:cell(i,z).tiles
            if t and t[1]==c.tiles[1] and t[2]==c.tiles[2] then return i end
        end
    end
end

-- The list of things to stand up, with this map's own.
function Rooms.list(g,given)
    if not (g.ts and g.ts.sources and g.ts.base) then return given end
    local at,all,rules=reader(g),whole(g,given),lists[g.ts.base] or {}
    mark(g,at)
    for x=0,g.w*2-2,2 do
        local z=0
        while z<g.h*2-1 do
            local rows=1
            for _,rule in ipairs(rules) do
                if matches(at,rule,x,z) then
                    all[#all+1],rows=placed(rule[1],x,z),#rule-1
                    break
                end
            end
            z=z+rows
        end
    end
    module("gleaming_lab").list(g,at,all)
    stand(at,tall[g.ts.base] or {},all,g)
    return all
end

-- A face shows the rows it covers on the flat drawing, or one plain pixel of
-- the thing where the floor would show.
local function chart(g,x,y,w,h,body)
    for v=floor(y+.501),floor(y+h-.499) do
        for u=floor(x+.501),floor(x+w-.499) do
            if not Mask.contains(g.mask,u,v) then return body end
        end
    end
    return {x,y,w,h}
end
local function block(g,x,X,y,Y,near,far,body)
    local front=chart(g,x,g.rows-Y-near,X-x,Y-y,body)
    g:box(x,X,y,Y,near,far,body,front,chart(g,x,g.rows-Y-far,X-x,far-near,body))
end

-- Something round standing on its last row: rows t to b, `r` deep at most
-- around a centre `mid` pixels behind the front. A run of rows is split
-- between a face and a lid, so it is never deeper than it is long.
local function round(g,t,b,mid,r,body)
    for x=0,15 do
        local n=(x-7.5)/8
        local deep=max(.6,r*sqrt(1-n*n))
        local v=t
        while v<b do
            local first=v
            while v<b and Mask.contains(g.mask,x,v) do v=v+1 end
            if v>first then
                local near=mid-min(deep,(v-first)/2-.2)
                local far=2*mid-near
                block(g,x,x+1,max(0,g.rows-v-near),g.rows-first-far,near,far,body)
            else v=v+1 end
        end
    end
end

local function plant(kind)
    return function(p)
        local g=Geometry.new(p,kind.art[4])
        g.mask=Mask.new({x=0,z=0,w=1,h=2,art=kind.art})
        local n=kind.crown
        local clay,leaf=pixel(7,n+(kind.stem and 6 or 4)),pixel(6,4)
        if kind.stem then
            block(g,6,10,4,g.rows-n+2,3,6,clay)
            round(g,n+3,g.rows,3.6,3.5,clay)
        else round(g,n,g.rows,3.6,3.5,clay) end
        -- Shells of leaves, one inside the other, for the dome on top.
        round(g,0,n,4,.15*n,leaf)
        round(g,floor(n*.13),n,4,.24*n,leaf)
        round(g,floor(n*.32),n-1,4,min(5,.33*n),leaf)
    end
end

-- The Big Onix on show, cut out and as deep as a doll.
local function onix(p)
    local g=Geometry.new(p,40)
    g.mask=Mask.new({x=0,z=0,w=2,h=3,art=kinds.onix.art})
    for x=0,31 do
        local v=0
        while v<40 do
            local first=v
            while v<40 and Mask.contains(g.mask,x,v) do v=v+1 end
            if v>first then
                local far=5+min(8,(v-first)/2)
                block(g,x,x+1,max(0,g.rows-v-5),g.rows-first-far,5,far,pixel(14,22))
            else v=v+1 end
        end
    end
end

local function crib(p)
    local g=Geometry.new(p,32)
    g.mask=Mask.new({x=0,z=0,w=1,h=2,art=kinds.crib.art})
    block(g,0,16,0,7,0,25,pixel(1,28))
end

-- A row of the drawing is always height plus distance from the front.
local function furniture(rule)
    local first,last=rule.t or 0,rule.b or (#rule-1)*8
    return function(p)
        local g=Geometry.new(p,last-first)
        for _,b in ipairs(rule.parts or {{0,16,first,last,rule[1]}}) do
            local l,r,t,bottom,lid=b[1],b[2],b[3]-first,b[4]-first,b[5]
            local near=last-first-bottom
            g:box(l,r,0,bottom-t-lid,near,near+lid,{l,t+lid,1,1},{l,t+lid,r-l,bottom-t-lid},{l,t,r-l,lid},
                {l,t+lid,1,bottom-t-lid})
        end
    end
end

local own={crib=crib,onix=onix}
function Rooms.install(registry)
    module("gleaming_lab").install(registry)
    for base,rules in pairs(tall) do
        for i,rule in ipairs(rules) do
            rule.builder="gleaming."..base.."_"..i
            registry[rule.builder]=furniture(rule)
        end
    end
    for name,kind in pairs(kinds) do
        if not kind.builder then registry["gleaming."..name]=own[name] or plant(kind) end
    end
end
return Rooms
