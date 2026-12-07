-- Polished's physical/special split, per move.
--
-- Crystal decides physical or special by the move's TYPE, and the engine's
-- damage formula asks Damage.isPhysical(opts.moveType, opts.types), which
-- reads the type's category.  Polished gives every move its own category
-- (moves.lua in the cache: PHYSICAL, SPECIAL or STATUS).  The public
-- `battle.damage` hook hands a mod the move and the opts the formula runs
-- on, so the cart gives that call a copy of `types` where the move's type
-- carries the move's own category: no engine function copied, nothing
-- patched.  Reflect and Light Screen were picked by the type's category
-- before the hook ran, so the screen is asked again with the move's.
--
-- This came from the phase 1 cart spike (experiments/, deleted with the
-- fork), which measured it working on unmodified gen1recomp.
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local MoveSplit = {}

-- { move id -> "physical" | "special" } from the cache's moves.lua.
function MoveSplit.categories(moves)
  local out, count = {}, 0
  for id, move in pairs(moves or {}) do
    local category = type(move) == "table" and move.category and move.category:lower()
    if category == "physical" or category == "special" then
      out[id] = category
      count = count + 1
    end
  end
  return out, count
end

-- The hook body: (next, c) as battle.damage passes it.  `stats` counts the
-- calls it changed.
function MoveSplit.hook(categories, stats)
  return function(next, c)
    local move = c.move
    local category = move and categories[move.id or c.moveId or ""]
    local opts = c.opts
    if category and opts and opts.types and opts.moveType then
      local current = opts.types[opts.moveType]
      local was = current and current.category
      if was ~= category then
        local types = {}
        for k, v in pairs(opts.types) do types[k] = v end
        local patched = {}
        for k, v in pairs(current or {}) do patched[k] = v end
        patched.category = category
        types[opts.moveType] = patched
        opts.types = types
        if c.battle and c.battle.screenActive and c.target then
          local ok, screen = pcall(c.battle.screenActive, c.battle, c.target, category == "physical")
          if ok then opts.screen = screen end
        end
        stats.changed = stats.changed + 1
      end
      stats.calls = stats.calls + 1
    end
    return next(c)
  end
end

function MoveSplit.apply(mod, cache)
  local categories, count = MoveSplit.categories(cache:data("moves"))
  local stats = { calls = 0, changed = 0, moves = count }
  mod.hooks:wrap("battle.damage", MoveSplit.hook(categories, stats), HookOrder.of("battle.damage", "MoveSplit"))
  return stats
end

return MoveSplit
