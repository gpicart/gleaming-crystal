-- The Orange Islands' talks.  Not in Polished Crystal
-- 3.2.3: gpicart's addition (his earlier port's Orange Islands plan;
-- docs/dev/phase15-plan.md, point 6).  The data is in
-- orange/Islanders.lua.
--
-- * Polished's "TODO" lines (Beautiful Beach's villa, Warm Beach's house, Ivy's
--   house, the Sightseers Cy and Vi on Shamouti Coast) are text keys of the
--   ROM: their text is replaced in the routed text table, so the objects and
--   scripts stay the ROM's.
-- * Fourteen new islanders in the empty interiors: objects added to the
--   routed maps, each with a one-line script (`jumptextfaceplayer`), and the
--   Tourist Center's guide, whose lines name every gym still missing its
--   Orange badge (OrangeGyms' `cart_orange` op, `what = "guide"`).  The
--   gyms take any order; only Cissy waits for the other three badges.
local MODULE = ...
local ROOT = (MODULE or ""):gsub("OrangeTalk$", "")

local OrangeTalk = {}

OrangeTalk.PREFIX = "cart:orangetalk:"

local function data()
  return require(ROOT .. "orange.Islanders")
end
OrangeTalk.data = data

function OrangeTalk.key(what)
  return OrangeTalk.PREFIX .. what
end

-- The guide's lines for this save: `start` (no badge) or `more`, then
-- every gym whose badge is missing, in the map's order; or just `done`.
function OrangeTalk.guideFor(save, gyms, hasBadge)
  local missing = {}
  for _, g in ipairs(gyms) do
    if not hasBadge(save, g.key) then missing[#missing + 1] = g.key end
  end
  if #missing == 0 then return { "done" } end
  table.insert(missing, 1, #missing == #gyms and "start" or "more")
  return missing
end

-- Writes into the routed tables.  Returns how many objects went in (0 on a
-- second call: each person is tagged).
function OrangeTalk.install(maps, scripts, text, sprites, OrangeGyms)
  local D = data()
  local romText = OrangeGyms.romText
  if text then
    for _, t in ipairs(D.todo) do text[t.key] = romText(t.text) end
    for what, line in pairs(D.guide) do text[OrangeTalk.key("guide:" .. what)] = romText(line) end
  end
  local added = 0
  for _, p in ipairs(D.people) do
    local def = maps and maps[p.map]
    if def then
      def.objects = def.objects or {}
      local there = false
      for _, o in ipairs(def.objects) do
        if o.cartOrangeTalk == p.key then there = true end
      end
      if not there then
        local index = #def.objects + 1
        def.objects[index] = OrangeGyms.object(index, p.at[1], p.at[2], p.sprite, p.facing, sprites,
          { scriptKey = OrangeTalk.key(p.key), cartOrangeTalk = p.key })
        added = added + 1
      end
      if scripts then
        if p.guide then
          scripts[OrangeTalk.key(p.key)] = { { op = OrangeGyms.OP, what = "guide" } }
        else
          scripts[OrangeTalk.key(p.key)] = { { op = "jumptextfaceplayer", text = OrangeTalk.key(p.key) } }
        end
      end
      if text and p.text then text[OrangeTalk.key(p.key)] = romText(p.text) end
    end
  end
  return added
end

-- The guide's scene: faces the player and says the lines for the save.
function OrangeTalk.guideScene(run, save, gyms, hasBadge)
  local which = OrangeTalk.guideFor(save, gyms, hasBadge)
  run("faceplayer", {})
  for _, what in ipairs(which) do
    run("showtext", { text = OrangeTalk.key("guide:" .. what) })
  end
  return which
end

return OrangeTalk
