-- High walls outdoors. Polished draws a drop of six levels in the same two
-- rows as a drop of one, so on a high wall the drawing starts over every
-- sixteen pixels: stretched, its stones would come out as long bars.
local Cliffs={}
local abs,floor,max=math.abs,math.floor,math.max
local function times(height) return floor(height/16+.5) end

-- A tile of rock, `u`,`v` in its cell, by the heights of its corners from the
-- far left one clockwise. False when it is no higher than it is drawn.
function Cliffs.rock(p,u,v,a,b,c,d)
    local down,across=abs(a+b-c-d)/2,abs(a+d-b-c)/2
    local n=times(max(down,across))
    if n<2 then return false end
    local function at(x,z)
        local y=(a+(b-a)*x)*(1-z)+(d+(c-d)*x)*z
        return p:pt(u+x*8,y,v+z*8)
    end
    for i=0,n-1 do
        local s,t=i/n,(i+1)/n
        if down>=across then p:plane(at(0,s),at(1,s),at(1,t),at(0,t),u,v,8,8,1)
        else p:plane(at(s,0),at(t,0),at(t,1),at(s,1),u,v,8,8,1) end
    end
    return true
end

-- The side of raised ground: `drop` pixels down from the edge between two
-- points {x, z} of a cell, with `strip` = {u, v, w, h} of its own drawing for
-- a side of one level and the tile's whole square for a higher one.
function Cliffs.side(p,x,z,X,Z,drop,strip,u,v,light)
    local n=max(1,times(-drop))
    local s=n>1 and {u,v,8,8} or strip
    for i=0,n-1 do
        local y,Y=drop*i/n,drop*(i+1)/n
        p:plane(p:pt(x,y,z),p:pt(X,y,Z),p:pt(X,Y,Z),p:pt(x,Y,z),s[1],s[2],s[3],s[4],light)
    end
end
return Cliffs
