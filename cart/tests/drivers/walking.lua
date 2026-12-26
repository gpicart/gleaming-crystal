-- Walking helpers shared by walk.lua and talk.lua.  Every step goes through
-- the engine's own input, movement, collision, warp and connection code.
--
--   local W = dofile(os.getenv("POLISHED_CART_DIR") .. "/tests/drivers/walking.lua")(L)
return function(L)
  local W = {}

  W.STEP_FRAMES = 60

  local Permissions = require("src.world.gen2.Permissions")
  local okSpin, SpinTiles = pcall(require, "mods.gleaming_crystal.runtime.SpinTiles")
  if not okSpin then SpinTiles = { next = function() return nil end } end
  local okStairs, SideStairs = pcall(require, "mods.gleaming_crystal.runtime.SideStairs")
  if not okStairs then SideStairs = { landing = function() return nil end } end
  local DELTA = { down = { 0, 1 }, up = { 0, -1 }, right = { 1, 0 }, left = { -1, 0 } }

  local function onIce(map, x, y)
    return map.cellCollision and Permissions.isIce(map:cellCollision(x, y)) or false
  end
  W.onIce = onIce
  -- A spin arrow (SpinTiles): a step onto one slides on, turning.
  function W.onSpin(map, x, y)
    return map.cellCollision and SpinTiles.next(nil, map:cellCollision(x, y)) ~= nil or false
  end

  function W.where(world)
    local p = world.player
    return world.map.id, p.cellX, p.cellY
  end

  -- A script that is waiting on the player: a text box or a yes/no box.
  function W.waiting(world)
    return world.textbox ~= nil or world.choicebox ~= nil
  end

  -- Waits until the world is idle.  With `scripts`, also returns as soon as
  -- a script stops to wait on the player, so a coord event that fires under
  -- the step does not stall the walk (W.talkThrough takes it from there).
  function W.settle(world, scripts)
    world = world.game and world.game.world or world
    -- On ice the slide picks its next step a frame after the last one ends,
    -- so a still player there counts only after a few still frames.
    local still = 0
    L.waitFor("the world to settle", function()
      if world.player and world.player.moving then still = 0; return false end
      local p = world.player
      if p and world.map and onIce(world.map, p.cellX, p.cellY) then
        still = still + 1
        if still < 4 then return false end
      end
      -- A spin tile's slide (SpinTiles) goes on until a stop tile or a bump.
      if world.cartSpinning then
        still = still + 1
        if still < 30 then return false end
      end
      if scripts and W.waiting(world) then return true end
      -- A battle screen up (a coord event's wild battle with no text before
      -- it, the Rocket Hideout's traps) waits on the player too.
      local top = scripts and world.game and world.game.stack and world.game.stack:top()
      if top and top.battle then return true end
      return not world:busy()
    -- 2400 frames: Burned Tower's beasts (Polished's pokemon_event objects,
    -- which jump about for some 1200 frames) are the longest scene so far.
    end, 2400)
    L.U.wait(4)
  end

  -- One step (or one warp) in `dir`.  Returns true when the player moved or
  -- changed maps, false when the step was refused.
  function W.step(game, dir, scripts)
    local world = game.world
    local map, x, y = W.where(world)
    -- One press edge, then the button held until something happens; a press
    -- left in the queue would become the next step's first move.
    local queue = game.input.pressQueue
    table.insert(queue, dir)
    for _ = 1, W.STEP_FRAMES do
      game.input.state[dir] = true
      coroutine.yield()
      -- Let go as soon as the step starts, or a held button walks on.
      local m2, x2, y2 = W.where(game.world)
      if game.world.player.moving or m2 ~= map or x2 ~= x or y2 ~= y then break end
    end
    game.input.state[dir] = false
    for i = #queue, 1, -1 do queue[i] = nil end
    W.settle(game.world, scripts)
    local m2, x2, y2 = W.where(game.world)
    return m2 ~= map or x2 ~= x or y2 ~= y
  end

  function W.walk(game, dir, n)
    for i = 1, n do
      if not W.step(game, dir) then
        local m, x, y = W.where(game.world)
        L.fail("step %d of %d %s refused at %s (%d,%d)", i, n, dir, m, x, y)
      end
    end
  end

  function W.at(world, map, x, y, what)
    local m, px, py = W.where(world)
    L.check(m == map and (x == nil or (px == x and py == y)),
      "%s: %s (%d,%d)", what, m, px, py)
  end

  -- The breadth-first search behind W.route: from the player's cell over
  -- walkable, unoccupied cells, stopping at `goal` (a cell index, or nil to
  -- reach everything).  Returns the `from` table: cell index -> { previous
  -- cell, direction }, false for the start.
  local function search(world, goal, avoid)
    local map = world.map
    local w, h = map.def.width * 2, map.def.height * 2
    local p = world.player
    local start = p.cellY * w + p.cellX
    local from, queue, head = { [start] = false }, { start }, 1
    local dirs = { { 0, 1, "down" }, { 0, -1, "up" }, { 1, 0, "right" }, { -1, 0, "left" } }
    while queue[head] do
      local cur = queue[head]; head = head + 1
      if cur == goal then break end
      local cx, cy = cur % w, math.floor(cur / w)
      for _, d in ipairs(dirs) do
        local nx, ny = cx + d[1], cy + d[2]
        local key = ny * w + nx
        local function openBy(ax, ay, bx, by, dname)
          return bx >= 0 and by >= 0 and bx < w and by < h
            and not (avoid and avoid[bx .. "," .. by])
            and map:isWalkableCell(bx, by) and not world:npcAt(bx, by)
            -- The side walls (COLL_UP_WALL and its kin): a walkable cell
            -- the step may not leave by that side (the Cliff Edge Gate).
            and not (map.stepPermitted and not map:stepPermitted(ax, ay, dname))
        end
        local function open(ax, ay, bx, by) return openBy(ax, ay, bx, by, d[3]) end
        if open(cx, cy, nx, ny) then
          -- A step onto ice slides on until the next cell is shut or the
          -- floor is not ice (Mahogany's gym, the Ice Path).
          while onIce(map, nx, ny) and open(nx, ny, nx + d[1], ny + d[2]) do
            nx, ny = nx + d[1], ny + d[2]
          end
          -- A step onto a spin arrow slides the arrows' way, turning on each
          -- arrow, until a stop tile or a bump (Viridian's gym, SpinTiles).
          local spin = SpinTiles.next(nil, map:cellCollision(nx, ny))
          for _ = 1, w * h do
            if not spin then break end
            local s = DELTA[spin]
            if not openBy(nx, ny, nx + s[1], ny + s[2], spin) then break end
            nx, ny = nx + s[1], ny + s[2]
            spin = SpinTiles.next(spin, map:cellCollision(nx, ny))
          end
          key = ny * w + nx
          if from[key] == nil then
            from[key] = { cur, d[3] }
            queue[#queue + 1] = key
          end
        else
          -- A ledge (.TryJump): standing on it, facing a way it hops, the
          -- refused step is a jump of two cells (Route 45's ledges).
          local hops = Permissions.ledgeFacings(map:cellCollision(cx, cy))
          local jx, jy = cx + 2 * d[1], cy + 2 * d[2]
          local hop = hops and hops[d[3]]
          -- Sideways stairs (.TryStairs): two cells across, one up or down.
          local sx, sy = SideStairs.landing(map:cellCollision(cx, cy), d[3], cx, cy)
          if sx then hop, jx, jy = true, sx, sy end
          if hop and open(cx, cy, jx, jy) then
            key = jy * w + jx
            if from[key] == nil then
              from[key] = { cur, d[3] }
              queue[#queue + 1] = key
            end
          end
        end
      end
    end
    return from
  end

  -- Every cell the player can walk to from where they stand, as a set of
  -- "x,y" keys (the same search as W.route; walkdiag.lua prints it).
  function W.reach(world, avoid)
    local w = world.map.def.width * 2
    local out = {}
    for key in pairs(search(world, nil, avoid)) do
      out[(key % w) .. "," .. math.floor(key / w)] = true
    end
    return out
  end

  -- A shortest path to (x, y) on the current map over walkable, unoccupied
  -- cells (breadth first), as a list of directions.  `avoid` is a set of
  -- "x,y" cells to keep off (coord events).
  function W.route(world, x, y, avoid)
    local w = world.map.def.width * 2
    local goal = y * w + x
    local from = search(world, goal, avoid)
    if from[goal] == nil then return nil end
    local path, cur = {}, goal
    while from[cur] do
      table.insert(path, 1, from[cur][2])
      cur = from[cur][1]
    end
    return path
  end

  function W.goTo(game, x, y, avoid)
    local world = game.world
    local map = world.map.id
    for _ = 1, 4 do
      local m, px, py = W.where(world)
      if px == x and py == y then return end
      local path = W.route(world, x, y, avoid)
      if not path then L.fail("no way from %s (%d,%d) to (%d,%d)", m, px, py, x, y) end
      for _, dir in ipairs(path) do
        if not W.step(game, dir) then break end
        if world.map.id ~= map then L.fail("left %s on the way to (%d,%d)", map, x, y) end
      end
    end
    local m, px, py = W.where(world)
    if not (px == x and py == y) then
      L.fail("stuck at %s (%d,%d) on the way to (%d,%d)", m, px, py, x, y)
    end
  end

  function W.refused(game, dir, what)
    local m, x, y = W.where(game.world)
    local moved = W.step(game, dir)
    local m2, x2, y2 = W.where(game.world)
    L.check(not moved, "%s: %s from (%d,%d) is refused (now %s (%d,%d), facing %s)", what, dir, x, y,
      m2, x2, y2, tostring(game.world.player.facing))
  end

  -- Steps `dir` until the map changes (a warp or a connection), at most n.
  function W.through(game, dir, n)
    local map = game.world.map.id
    for _ = 1, n do
      if game.world.map.id ~= map then return end
      -- `scripts`: a step across an edge can start a script that waits on
      -- the player (Route 17's slope runs the bike into a trainer's sight).
      if not W.step(game, dir, true) then break end
    end
  end

  -- Presses A through whatever the running script shows (text pages and
  -- yes/no boxes, which A answers YES) until the world is idle again.
  -- Returns the pages, in order, as World:showText received them.  With
  -- `shot`, the first box is captured there once it has finished typing.
  -- `since` is the page that was up before the script started (World's
  -- lastText then): a page counts once it differs from the one before it.
  function W.talkThrough(game, label, maxFrames, shot, since)
    local world = game.world
    local pages, last = {}, since
    if since == nil then last = world.lastText end
    local idle, busy = 0, 0
    for _ = 1, maxFrames or 3600 do
      world = game.world
      if world.lastText ~= last and world.lastText ~= nil then
        last = world.lastText
        pages[#pages + 1] = last
      end
      if W.waiting(world) then
        idle = 0
        if shot then
          L.U.wait(40)
          L.U.shot(game, shot)
          shot = nil
        end
        L.U.tap(game, "a")
        L.U.wait(6)
      elseif world:busy() or (world.player and world.player.moving) then
        -- A screen over the world with no text box (Mom's weekday wheel)
        -- waits on a press: A every 120 frames takes its default.
        idle = 0
        busy = busy + 1
        if busy % 120 == 0 then L.U.tap(game, "a") end
        L.U.wait(1)
      else
        idle = idle + 1
        if idle >= 30 then return pages end
        L.U.wait(1)
      end
    end
    L.fail("%s: the script did not finish (%d pages so far)", label, #pages)
  end

  -- Turns to `dir` without moving (a press against an occupied cell), then
  -- presses A.  Returns the pages the conversation showed.
  function W.talkTo(game, dir, label, shot)
    W.step(game, dir, true)
    local since = game.world.lastText or false
    L.U.tap(game, "a")
    L.U.wait(2)
    return W.talkThrough(game, label, nil, shot, since)
  end

  return W
end
