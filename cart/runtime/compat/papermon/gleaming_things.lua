-- The small things that stand outdoors on Polished Crystal's maps and that
-- Crystal has not: berry trees, mailboxes, street lamps, lanterns, tombs,
-- statues, cherry trees. Crystal draws some of them as people (its fruit
-- trees) and the others not at all, so no rule of its own raises them.
-- A thing is known by the tiles of Polished's sheet, wherever it starts.
-- Numbers only: no picture is kept here.
local _,module=...
local Mesh=module("mesh")
local Works=module("gleaming_works")
local Things={}
local rise,slope=Mesh.indoorRise,Mesh.indoorDepth
local floor,ceil=math.floor,math.ceil

-- Shapes as pieces of the drawing: {left, right, top, bottom, depth, how far
-- behind the foot, rows of lid}. All in pixels; the foot is the last row.
local mailbox={foot=15,{6,10,13,16,3,1},{2,14,4,13,6},{3,13,2,4,6},{4,12,1,2,6},{6,10,0,1,6}}
local lamp={foot=32,{0,8,24,32,6},{2,6,16,24,3,2},{2,6,14,16,4,1},{0,8,4,14,6},{2,6,3,4,4,1}}
local lantern={foot=16,{3,13,14,16,7},{4,12,11,14,6},{3,13,10,11,7},{1,14,8,10,8},{2,13,1,8,7},{6,8,0,1,3,2}}
local statue={foot=32,{0,16,16,32,11},{1,15,0,16,4,3}}
local guard={foot=32,{2,14,30,32,9,1},{0,16,16,30,11},{1,15,0,16,4,3}}
local shapes={
    mailbox=mailbox,lamp=lamp,lantern=lantern,statue=statue,guard=guard,
    cub={foot=24,{2,14,22,24,9,1},{0,16,8,22,11},{0,14,0,8,8,2}},
    shisa={foot=16,{0,16,13,16,10},{1,15,1,13,7,1}},
    moon={foot=32,{3,13,29,32,8},{2,14,27,29,8},{4,12,17,27,6,1},{5,11,7,17,4,2},{2,14,3,7,5,1},{1,15,0,3,5,1}},
    post={foot=16,{0,8,2,16,6},{1,7,1,2,5},{2,6,0,1,4,1}},
    rung={foot=16,{0,8,0,15,6}},
    tomb={foot=16,{0,14,6,16,10,0,6},{2,12,2,9,3,3},{3,11,1,2,3,3},{4,10,0,1,3,3}},
    plaque={foot=16,{9,15,13,16,3},{2,15,3,13,4},{0,15,0,3,4}},
    exhibit={foot=16,{2,5,13,16,3},{11,14,13,16,3},{0,16,0,13,5}},
    logs={foot=15,{1,13,4,15,10},{4,11,2,4,9},{6,9,0,2,8}},
    hut={foot=24,{4,28,8,24,14},{4,28,4,8,13},{8,24,0,4,12}},
    dragon={foot=32,{1,15,26,32,10},{3,13,17,26,8,1},{0,15,13,17,7,1},{3,16,10,13,5,2},{3,13,6,10,4,2},{3,8,1,6,3,2},
        {5,8,0,1,3,2},{9,13,1,6,3,2}},
    bare={foot=31,{4,13,26,31,7},{6,11,14,26,4,2},{5,12,20,22,3,2},{6,15,18,20,3,2},{5,12,12,14,3,2},{6,15,10,12,3,2},
        {6,11,8,10,4,2},{1,16,6,8,3,2},{0,7,5,6,2,3},{8,15,5,6,2,3},{1,5,4,5,2,3},{8,12,3,5,2,3},{9,16,1,3,2,3}},
    shrub={foot=15,{3,13,11,15,7},{5,11,8,11,4,2},{1,16,6,8,3,2},{0,7,5,6,2,3},{8,15,5,6,2,3},{1,5,4,5,2,3},
        {8,12,3,5,2,3},{9,16,1,3,2,3}},
    hoops={foot=8,{2,5,4,8,2},{10,15,6,8,2},{0,8,3,6,2},{11,16,3,6,2},{4,13,1,3,2},{6,10,0,1,2}},
    arches={foot=8,{4,15,7,8,2},{0,16,2,7,2},{1,7,1,2,2},{9,15,1,2,2}},
    pipe={foot=32,{1,8,22,32,6},{8,13,11,23,6},{1,8,11,22,6},{3,13,8,11,6},{3,16,3,8,6},{6,16,1,3,6}},
    pipeRight={foot=32,{9,16,22,32,6},{3,9,11,23,6},{9,16,11,22,6},{3,13,8,11,6},{0,13,3,8,6},{0,10,1,3,6}}
}

-- {shape or kind, width in tiles, tiles row by row}. A table is any of them.
local berry={"berry",2,0x4c,0x4d,0x5c,0x5d}
local apricorn={"apricorn",2,0x100,0x101,0x110,0x111}
local shade={"lantern",2,0x128,0x129,0x138,0x139}
local round={"boulder",2,0x58,0x59,{0x5a,0x130},0x5b}
local plaque={"plaque",2,0x58,0x59,0x5a,0x5b}
local street={"lamp",1,{0x10d,0x109,0x119},0x11d,{0x10e,0x16e},0x11e}
local posts={{"post",1,0x1b0,0x1af},{"post",1,0x1b1,0x1af},{"rung",1,0x1b1,0x1b2}}
local cherry={"cherry",4,0x146,0x147,0x148,0x149,0x156,0x157,0x158,0x159}
local basket={"crate",2,0x101,0x102,0x111,0x112}
-- Firs that Crystal's rule leaves flat: dark ones, those over water, and the
-- halves that the edge of the map or a fence cuts. `tall` ones show a trunk.
local crown,side={0x1e,0x148,0x199},{0x1f,0x149,0x19a}
local mid,edge={0x2e,0x19b},{0x2f,0x19c}
local firs={{"fir",2,crown,side,mid,edge,mid,edge,{0x3e,0x6e},{0x3f,0x6f},tall=true},
    {"fir",2,crown,side,{0x2e,0x19b,0x3e},{0x2f,0x19c,0x3f}},{"fir",2,mid,edge,{0x3e,0x6e},{0x3f,0x6f}}}
local lists={
    TILESET_JOHTO_TRADITIONAL={berry,apricorn,shade,street,cherry,{"mailbox",2,0x12a,0x12a,0x13a,0x13b},
        {"lantern",2,0x1b3,0x1b4,0x1b5,0x1b6},{"tomb",2,0x12e,0x12f,0x13e,0x13f},round,
        {"bare",2,0x10b,0x10c,0x11b,0x11c,0x11b,0x11c,0x12b,0x12c},{"shrub",2,0x10b,0x10c,0x12b,0x12c},unpack(posts)},
    TILESET_JOHTO_MODERN={berry,street,round,basket},
    TILESET_JOHTO_COAST={berry,street,round,basket,{"boulder",2,0x17a,0x17b,0x17c,0x17d},
        {"crate",2,0x175,0x176,0x177,0x178},{"searock",2,0x187,0x188,0x189,0x18a,wet=true}},
    TILESET_JOHTO_OUTLANDS={berry,apricorn,round,{"boulder",2,0x120,0x121,0x130,0x131},
        {"logs",2,0x10a,0x10b,0x11a,0x11b},{"dragon",2,0x10c,0x10d,0x11c,0x11d,0x10e,0x10f,0x11e,0x11f}},
    TILESET_JOHTO_ANCIENT={{"guard",2,0x138,0x139,0x148,0x149,0x136,0x136,0x146,0x147},
        {"cub",2,0x14a,0x14b,0x136,0x136,0x146,0x147}},
    TILESET_JOHTO_SACRED={berry,shade,cherry,{"shisa",2,0x196,0x197,0x198,0x199},unpack(posts)},
    TILESET_KANTO={berry,plaque,{"mailbox",2,0x10a,0x10a,0x11a,0x11b},{"exhibit",2,0x10e,0x10f,0x11e,0x11f},
        {"boulder",2,0x104,0x105,0x114,0x115},{"moon",2,0x130,0x131,0x132,0x133,0x134,0x135,0x136,0x137}},
    TILESET_KANTO_NORTH={berry,plaque},
    TILESET_KANTO_URBAN={berry,plaque,{"crate",2,0x154,0x155,0x156,0x157}},
    TILESET_INDIGO_PLATEAU={berry,{"statue",2,0x10e,0x10f,0x11e,0x11f,0x12e,0x12f,0x13e,0x13f},
        {"bollard",2,0x127,0x128,0x137,0x138},{"boulder",2,0x145,0x146,0x147,0x148},
        {"pipe",2,0x100,0x101,0x140,0x61,0x120,0x71,0x130,0x136},
        {"pipeRight",2,0x110,0x111,0x60,0x141,0x70,0x121,0x136,0x130}},
    TILESET_PARK={{"lamp",1,{0x5f,0x60,0x63},0x66,{0x61,0x64},0x62},{"hoops",2,0x23,0x24},{"arches",2,0x25,0x26}},
    TILESET_FOREST={{"cherry",4,0x114,0x115,0x116,0x117,0x124,0x125,0x126,0x127}},
    TILESET_SHAMOUTI_ISLAND={{"berry",2,0x102,0x122,0x112,0x132},
        {"hut",4,0x103,0x104,0x105,0x106,0x113,0x114,0x115,0x116,0x123,0x124,0x124,0x126}},
    TILESET_FARAWAY_ISLAND={{"searock",2,0x7a,0x7b,0x7c,0x7d,wet=true}}
}

for base,rules in pairs(lists) do
    if base:find("^TILESET_JOHTO") then for _,rule in ipairs(firs) do rules[#rules+1]=rule end end
end

local function fits(want,have)
    if type(want)~="table" then return want==have end
    for _,t in ipairs(want) do if t==have then return true end end
    return false
end
local function matches(at,rule,x,z)
    for i=3,#rule do
        if not fits(rule[i],at(x+(i-3)%rule[2],z+floor((i-3)/rule[2]))) then return false end
    end
    return true
end

-- Adds what stands on this map. `claim` gives the tiles under a thing back to
-- the ground, or says that something else is there already.
function Things.place(f,claim,push)
    local g=f.g
    local rules=lists[g.ts.base]
    if not rules then return end
    local at=module("gleaming_rooms").reader(g)
    Works.place(f,at,claim,push)
    for z=0,f.h-1 do
        for x=0,f.w-1 do
            for _,rule in ipairs(rules) do
                if matches(at,rule,x,z) then
                    local name,w=rule[1],rule[2]
                    local h=(#rule-2)/w
                    if rule.wet or claim(x,z,w,h) then
                        push({kind=shapes[name] and "thing" or name,shape=shapes[name],x=x,z=z,w=w,h=h,
                            extra=rule.tall,foot=ceil((z+h)/2)*16})
                    end
                    break
                end
            end
        end
    end
end

-- One piece: its face keeps every row where the drawing has it.
local function piece(p,block,foot,b)
    local depth,back,lid=b[5],b[6] or 0,b[7] or 0
    local z=foot-back
    local function up(v) return math.max(0,(foot-v-back*slope)/rise) end
    block(p,b[1],b[2],up(b[4]),up(b[3]+lid),z-(lid>0 and lid/slope or depth),z,b[1],b[3],b[2]-b[1],lid,b[4]-b[3]-lid)
end

function Things.install(props,turned,block)
    Works.install(props,turned,block,piece)
    function props.thing(p,o)
        for _,b in ipairs(o.shape) do piece(p,block,o.shape.foot,b) end
    end
    function props.berry(p,_,segments)
        turned(p,{5,11,6,5},8,10,{{0,2.4},{6,2}},1,6)
        turned(p,{0,0,16,13},8,10,{{3.5,5,.78},{7,7.6,.9},{11,7,1},{15,3,1.08,1}},.85,segments)
    end
    function props.apricorn(p,_,segments)
        turned(p,{5,10,6,6},8,10,{{0,2.4},{8,2}},1,6)
        turned(p,{0,0,16,11},8,10,{{6,4,.78},{9,7.6,.9},{13,7.4,1},{17,4,1.08,1}},.85,segments)
    end
    -- The crown alone: the ring of earth and fallen petals stays painted.
    function props.cherry(p,_,segments)
        turned(p,{12,10,8,6},16,25,{{0,3.4,.6},{16,2.8,.5}},.8,8)
        turned(p,{0,0,32,16},16,25,{{13,11,.66},{17,15.4,.84},{23,14.6,.97},{29,10,1.06},{33,5,1.12,1}},.6,segments)
    end
end
return Things
