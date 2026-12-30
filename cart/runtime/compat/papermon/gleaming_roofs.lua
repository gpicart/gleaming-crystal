-- The roofs of Polished Crystal's own buildings, for crystal_facades.lua. A
-- roof that carries a drawing (the crest of a Gym) is laid down once, whole:
-- its rows are not repeated to fill the depth. Units are those of the pen `d`.
return function(F,roofs,tools)
    local rows=tools.rows

    -- Runs of rows with the same outline: {first,last,x,X}.
    local function bands(item,b,first,last)
        local runs,out=rows(item.art,b.w,b.h),{}
        for y=first,last-1 do
            local r=runs[y][1]
            local q=out[#out]
            if r and q and q[2]==y and q[3]==r[1] and q[4]==r[2] then q[2]=y+1
            elseif r then out[#out+1]={y,y+1,r[1],r[2]} end
        end
        return out
    end

    -- The roof from the rear wall down to the front eave, as it is drawn.
    local function lay(d,item,b,g,last)
        local run=g.Z-g.z
        for _,q in ipairs(bands(item,b,0,last)) do
            local t,e=q[1]/last,q[2]/last
            local a,c=g.y+g.up*(1-t),g.y+g.up*(1-e)
            local z,Z=g.z+run*t,g.z+run*e
            d.quad({q[3],a,z},{q[4],a,z},{q[4],c,Z},{q[3],c,Z},{q[3],q[1],q[4]-q[3],q[2]-q[1]},1.03)
        end
    end

    function F.drawn(p,d,item,b,g)
        local w,split,lip=b.w,g.split,g.lip
        local wall,run,up=g.y-lip,g.Z-g.z,g.up
        lay(d,item,b,g,split-lip)
        d.front(0,w,wall,g.y,g.Z,{0,split-lip,w,lip},1.02)
        d.under(0,w,b.front,g.Z,wall,{8,split-1})
        local edge={0,split-2}
        d.face({0,wall,g.z},{0,0,1},{0,-1,0},{{0,-up-lip},{run,-lip},{run,0},{0,-up}},edge,.92)
        d.face({w,wall,g.Z},{0,0,-1},{0,-1,0},{{0,-lip},{run,-up-lip},{run,-up},{0,0}},edge,.88)
        d.back(0,w,wall+up,g.y+up,g.z,edge)
        tools.body(p,d,item,b,{{b.front,wall+up*(g.Z-b.front)/run},{b.rear,wall+up}})
    end

    -- A level roof with its corners cut.
    function roofs.deck(p,d,item,b)
        local lip=b.design.lip
        local z,Z=b.rear-1,b.front+1
        local y=b.top+lip
        lay(d,item,b,{y=y,up=0,z=z,Z=Z},b.design.split)
        d.back(b.left,b.right,b.top,y,z,{b.left+2,b.design.split+2})
        d.front(b.left+8,b.right-8,b.top,y,Z,{b.left+12,b.design.split-1},1)
        tools.body(p,d,item,b,{{b.front,y},{b.rear,y}})
    end

    -- Both slopes of a gable, laid in courses of `tiles` along the ridge.
    local function slopes(d,g,line,tiles)
        local y,z,Z=g.y,g.z,g.Z
        for i=1,2 do
            local a,c=line[i],line[i+1]
            local n=math.ceil(math.sqrt((c[1]-a[1])^2+(c[2]-a[2])^2)/7)
            for k=1,n do
                local t,e=(k-1)/n,k/n
                local x,X=a[1]+(c[1]-a[1])*t,a[1]+(c[1]-a[1])*e
                local h,H=y+a[2]+(c[2]-a[2])*t,y+a[2]+(c[2]-a[2])*e
                local f,F2=Z-a[3]-(c[3]-a[3])*t-.3,Z-a[3]-(c[3]-a[3])*e-.3
                d.quad({x,h,z},{X,H,z},{X,H,F2},{x,h,f},tiles,.98)
                d.quad({64-X,H,z},{64-x,h,z},{64-x,h,f},{64-X,H,F2},tiles,.93)
            end
        end
    end

    -- A steep gable with its point to the front: the drawing leans back from
    -- the eave, and two slopes run from it to the rear.
    local function pointed(p,d,item,g)
        local first,last=g.rows[1],g.rows[2]
        local tall,lean=(last-first)*.7,14
        local y,z,Z=g.y,g.z,g.Z
        F.fold(p,item.art,{{first,-lean},{last,0}},{front=Z,base=y,scale=.7,body=true})
        local top=y+tall-2
        slopes(d,g,{{0,0,0},{10,tall*.42,lean*.42},{31,tall-2,lean}},{24,first+12,6,4})
        d.quad({31,top,z},{33,top,z},{33,top,Z-lean},{31,top,Z-lean},{24,last-6,2,2},1)
        d.face({64,y,z},{-1,0,0},{0,-1,0},{{0,0},{10,-tall*.42},{31,-tall+2},{33,-tall+2},{54,-tall*.42},{64,0}},
            {24,last-10},.8)
    end

    function roofs.temple(p,d,item,b)
        local z,Z=b.rear-2,b.front+3
        d.under(0,64,z,Z,b.top,{24,b.design.split-10})
        pointed(p,d,item,{rows={0,b.design.split},y=b.top,z=z,Z=Z})
        tools.body(p,d,item,b,{{b.front,b.top},{b.rear,b.top}})
    end

    -- One storey of a tower: a ledge, a skirt that leans back, and the wall.
    local function storey(d,row,y,z,Z,k)
        local plank,pale={24,row+9},{24,row+2}
        local top=y+4*k
        d.box(0,64,y,top,z-1.5,Z+1.5,{16,row+13},plank)
        d.under(0,64,z-1.5,Z+1.5,y,plank)
        d.show(0,64,y,top,Z+1.55,{0,row+12,64,4},1.03)
        local wall=top+4*k
        d.quad({3,wall,Z},{61,wall,Z},{64,top,Z+1.5},{0,top,Z+1.5},{3,row+8,58,4},1.02)
        d.slope("west",{z,Z,wall,8},{z-1,Z+1,top,0},plank,.95)
        d.slope("east",{z,Z,wall,56},{z-1,Z+1,top,64},plank,.9)
        local up=wall+8*k
        d.show(8,56,wall,up,Z,{8,row,48,8},1)
        d.back(8,56,top,up,z,pale)
        d.left(8,z,Z,wall,up,pale)
        d.right(56,z,Z,wall,up,pale)
        return up
    end

    -- A tower of any number of storeys, or the part of it on this map.
    function roofs.spire(p,d,item,b)
        local design,h=b.design,b.h
        local shift=design.lift or 0
        local z,Z=b.rear+4+shift,b.front-3+shift
        local y,last=shift,h
        if not design.lift then
            F.fold(p,item.art,{{h-16,0},{h,0}},{front=Z,scale=1,body=true})
            d.box(11,53,0,16,z,Z-.1,{40,h-12})
            y,last=16,h-16
        end
        for row=last-16,design.cap and design.cap[2] or 0,-16 do y=storey(d,row,y,z,Z,1) end
        if design.cap then
            d.under(0,64,z-3,Z+3,y,{24,design.cap[2]-6})
            pointed(p,d,item,{rows=design.cap,y=y,z=z-3,Z=Z+3})
        end
    end

    -- The arch of the League stands out from its front.
    function roofs.porch(p,_,item,b)
        F.fold(p,item.art,{{4,0},{b.h,0}},{front=b.front,depth=b.depth,scale=1})
    end
end
