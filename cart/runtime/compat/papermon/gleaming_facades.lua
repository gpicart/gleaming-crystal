-- The buildings of Polished Crystal, which Crystal never drew: Gyms, Marts and
-- Centers with a crest on the roof, city blocks, two-storey houses, the towers.
-- gleaming_buildings.lua says where each one stands. This gives it a design for
-- crystal_facades.lua, and the outline of its art.
local _,module=...
local cut=module("catalogue_cutouts")
local buildings=module("gleaming_buildings")
local G={}

-- Outlines: half-open bands {row,row,x,X} of what belongs to the building.
local function walls(w,h,split,inset)
    if split<h then return {{split,h,inset,w-inset}} end
    return {}
end
-- Corners cut by `n` pixels, a pixel narrower on every row down.
local function chamfer(spans,w,n,step)
    for y=0,n-1 do
        local x=(n-y)*(step or 1)
        spans[#spans+1]={y,y+1,x,w-x}
    end
    return spans
end
local function johto(w,h,split) return walls(w,h,split,3) end
local function crest(w,h,split) return chamfer(walls(w,h,split,4),w,3) end
local function mound(w,h,split) return chamfer(walls(w,h,split,5),w,4) end
local function octagon(w,h,split) return chamfer(walls(w,h,split,2),w,9) end
local function slate(w,h,split)
    local spans=walls(w,h,split,5)
    spans[#spans+1]={0,split,3,w-3}
    return spans
end
local function hood(w,h,split)
    local spans=walls(w,h,split,5)
    for y=0,7 do spans[#spans+1]={y,y+1,15-2*y,w-15+2*y} end
    return spans
end
-- A gable seen from the front. `first` is the row of its point.
local function gable(first,wide,eave,split,h)
    local spans={{0,first,0,0}}
    for y=first,wide-1 do
        local half=2+(y-first)/(wide-first)*20
        spans[#spans+1]={y,y+1,math.floor(32-half),math.ceil(32+half)}
    end
    spans[#spans+1]={wide,eave,8,56}
    spans[#spans+1]={split,h-8,8,56}
    spans[#spans+1]={h-8,h,11,53}
    return spans
end
local function temple(_,h,split) return gable(0,12,20,split,h) end
local function tower(_,h)
    local spans=gable(8,20,36,h-16,h)
    return spans
end
local function towerTop() return gable(8,20,36,64,72) end
local function towerFoot(_,h) return {{h-16,h-8,8,56},{h-8,h,11,53}} end
local function porch()
    return {{0,4,0,0},{4,6,17,47},{6,8,13,51},{8,25,9,55},{25,28,3,61}}
end

local function roof(name,lip,extra)
    return function(split)
        local design={roof=name,split=split,lip=lip}
        for k,v in pairs(extra or {}) do design[k]=v end
        return design
    end
end
local drawn={whole=true}
local kinds={
    shed={roof("shed",2),johto},rim={roof("shed",3,drawn),johto},awning={roof("shed",5,drawn),johto},
    crest={roof("shed",5,drawn),crest},shingle={roof("shed",3,drawn),johto},
    mound={roof("shed",8,{whole=true,pitch=.12}),mound},league={roof("shed",6,{whole=true,depth=72}),johto},
    hip={roof("hip",4),johto},hall={roof("hip",4),johto},
    slate={roof("flat",3),slate},hood={roof("gable",3),hood},
    octagon={roof("deck",3),octagon},temple={roof("temple",0),temple},
    spire={roof("spire",0,{depth=48,cap={8,48}}),tower},
    spire_foot={roof("spire",0,{depth=48,open=true}),towerFoot},
    spire_top={roof("spire",0,{depth=48,cap={8,48},lift=32}),towerTop},
    porch={roof("porch",0,{depth=26}),porch}
}
-- Drawn as on Crystal: the design and the outline are the ones it has here.
local same={radio_tower="radio_tower",battle_tower="battle_tower",burned_tower="burned_tower"}
local over={slate_over="slate",hip_over="hip"}
local fronts={gate_front=3,gate_front_kanto=5}

local function crop(w,h,spans,dx,dz) return {dx,dz,w,h,spans,x=dx,y=dz,w=w,h=h,spans=spans} end
local function dress(o,kind,w,h,split,dx,dz)
    if same[kind] then
        o.key,o.art=kind,cut[kind]
        return
    elseif fronts[kind] then
        o.key,o.art,o.open=kind,crop(w,h,walls(w,h,0,fronts[kind]),dx,dz),true
        return
    elseif kind=="lighthouse" then
        o.key,o.art=kind,crop(w,h,{{0,3,4,60},{36,64,1,63},{64,h,3,61}},dx,dz)
        return
    end
    -- The walls of a roof on the last rows of a map are on the map to the south.
    if over[kind] then
        o.over,o.base=32,32
        kind=over[kind]
    end
    local entry=kinds[kind]
    o.design=entry[1](split)
    o.art=crop(w,h,entry[2](w,h,split),dx,dz)
end

-- The buildings of a map, as placements of crystal_facades.lua, or nil.
function G.list(id)
    local list=buildings[id]
    if not list then return end
    local out={}
    for i,b in ipairs(list) do
        local x,z=math.floor(b[1]/2),math.floor(b[2]/2)
        local o={key="polished",x=x,z=z,w=math.ceil((b[1]+b[3])/2)-x,h=math.ceil((b[2]+b[4])/2)-z,order=i}
        dress(o,b[6],b[3]*8,b[4]*8,b[5]*8,b[1]*8-x*16,b[2]*8-z*16)
        out[i]=o
    end
    return out
end
return G
