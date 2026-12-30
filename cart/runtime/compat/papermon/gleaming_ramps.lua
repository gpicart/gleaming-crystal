-- High ground that goes on into a map which lies flat. Its last cells slope
-- down to the edge, or the ground and whoever walks on it would jump there.
local floor,min,max=math.floor,math.min,math.max
local Ramps={cells=3}

-- The side of each map where its ground goes on into a flat one.
local sides={CERULEAN_CAPE="west",LAKE_OF_RAGE="south",ROUTE_16_WEST="east"}

-- Cells from the edge, and the place along it, of a point in cells.
local function measure(g,side)
    if side=="west" then return function(x,z) return x,z end end
    if side=="east" then return function(x,z) return g.w-x,z end end
    return function(x,z) return g.h-z,x end
end

-- How high the ground stands along the edge, by cell. Rock takes the height
-- of the nearest ground.
local function rim(f,terrace,side)
    local g,tall,open=f.g,{},{}
    local count=side=="south" and g.w or g.h
    for i=0,count-1 do
        local x=side=="west" and 0 or side=="east" and g.w-1 or i
        local z=side=="south" and g.h-1 or i
        local c=g:cell(x,z)
        if c.walkable or c.water then open[i]=max(terrace.level(x*2,z*2),terrace.level(x*2+1,z*2+1)) end
    end
    for i=0,count-1 do
        for d=0,count do
            local a,b=open[i-d],open[i+d]
            if a or b then tall[i]=max(a or 0,b or 0) break end
        end
    end
    return tall
end

-- How far the ground comes down at a point, in pixels, or nil on a map with
-- no such side.
local function fall(f,terrace)
    local side=sides[f.g.id]
    if not side then return end
    local away,tall=measure(f.g,side),rim(f,terrace,side)
    return function(x,z)
        local off,along=away(x,z)
        if off>=Ramps.cells then return 0 end
        local i=floor(along)
        local high=max(tall[i] or 0,along==i and tall[i-1] or 0)
        return high*(1-max(0,off)/Ramps.cells)
    end
end

local function lower(mesh,drop)
    for _,v in ipairs(mesh.vertices) do
        if v[2]>0 then v[2]=v[2]-min(v[2],drop(v[1],v[3])/16) end
    end
end

-- Slopes the meshes, and answers the height functions that go with them.
function Ramps.join(f,terrace,base,front,lift,follow)
    local drop=fall(f,terrace)
    if not drop then return lift,follow end
    lower(base,drop)
    lower(front,drop)
    local function sloped(height)
        return function(wx,wz)
            local y=height(wx,wz)
            return y>0 and y-min(y,drop(wx/16,(wz-8)/16)) or y
        end
    end
    return sloped(lift),sloped(follow)
end
return Ramps
