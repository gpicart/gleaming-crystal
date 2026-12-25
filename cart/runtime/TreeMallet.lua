-- The Tree Mallet (docs/dev/tree-mallet-plan.md).
--
-- Not Polished's: the cart's key item that shakes a Headbutt tree without a
-- Pokemon that knows Headbutt.  Its record is a row of Items.EXTRA.
--
--   * Who may shake: FieldMoveRules' `fieldmove.eligibility` wrap answers
--     HEADBUTT with the first party mon that is not an egg when the bag
--     holds the mallet and nothing before it found anybody
--     (FieldMoveRules.malletUser).  Every tree path asks that seam: the A
--     press facing a tree (World:tryHeadbuttOW) and the DexNav's tree call
--     (DexNav.lua, callTree and the page's `headbutt` gate).  A mon that
--     knows Headbutt always comes first.
--   * What it looks like: a Headbutt carried by a mon that does not know the
--     move is the mallet's (FieldMoveRules.malletUse).  It asks its own
--     question and prints its own line, with no Pokemon picture and no cry
--     (World:runHeadbutt runs with no mon, so ui/Pokepic.lua has none to
--     show).  The tree, its sets, its lists and its roll are the engine's.
--   * The question once a map: after the first Headbutt on a map the next
--     tree skips "Want to Headbutt it?" (AutoHeadbuttScript,
--     ENGINE_HEADBUTT_ACTIVE), for the move and the mallet alike.  The
--     engine's TryHeadbuttOW always asked; FieldMoveRules' skip only covered
--     the field moves that run through World:runOverworldFieldMove.
--   * Who gives it: the Ilex Forest Headbutt tutor.  His offer
--     (TreeMallet.OFFER, the script both of his talks reach after the Wing
--     Case) first checks the bag and, with no mallet in it, hands one over
--     with the key item jingle.  The bag, not an event flag, so a save that
--     met him before this PR gets the mallet the next time it talks to him.
local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local MODULE = ...
local ROOT = (MODULE or "cart.runtime.TreeMallet"):gsub("TreeMallet$", "")
local PLACE = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "RomPlaces").keys
local TreeMallet = {}

TreeMallet.ID = "TREE_MALLET"
-- The tutor's offer (maps/IlexForest.asm,
-- IlexForestHeadbuttGuyScript's .AlreadyGotWingCase): "I can teach your
-- Pokemon to use Headbutt..." and the tutor special.
TreeMallet.OFFER = PLACE["IlexForestTutorHeadbuttScript"]
TreeMallet.OFFER_TEXT = PLACE["Text_IlexForestTutorHeadbutt"]
TreeMallet.MOVED = "cart:tree_mallet_offer"
TreeMallet.CHECK_OP = "cart_tree_mallet_check"
TreeMallet.GIVE_OP = "cart_tree_mallet_give"

-- The lines, in the ROM's text format: \n the second line, \11 a scroll,
-- \12 a new box.
TreeMallet.TEXT = {
  -- The tutor, before the mallet.
  gift = { key = "cart:tree_mallet_gift", text = "And here's my old\nmallet. Take it!{DONE}" },
  -- The tutor, after it.
  after = { key = "cart:tree_mallet_after",
    text = "Swing it at a\ntree and see what\11falls out!\12No Headbutt\nneeded!{DONE}" },
}
-- The tree's question and the use line (World:romLine's labels).
TreeMallet.ASK = "_CartAskTreeMalletText"
TreeMallet.USE = "_CartUseTreeMalletText"
TreeMallet.LINES = {
  [TreeMallet.ASK] = "This tree could\nbe shaken.\12Swing the Tree\nMallet?{DONE}",
  [TreeMallet.USE] = "{PLAYER} swung the\nTree Mallet!{PROMPT}",
}

-- Whether the list at `key` is the tutor's offer: it opens on his line and
-- calls the move tutor.
function TreeMallet.isOffer(list)
  if type(list) ~= "table" or type(list[1]) ~= "table" then return false end
  if list[1].op ~= "writetext" or list[1].text ~= TreeMallet.OFFER_TEXT then return false end
  for _, row in ipairs(list) do
    if type(row) == "table" and row.op == "special" and row.special == "Special_MoveTutor" then return true end
  end
  return false
end

-- Puts the mallet in front of the tutor's offer: the offer moves to
-- TreeMallet.MOVED and TreeMallet.OFFER checks the bag first.  Answers true
-- when the scripts changed.
function TreeMallet.patchScripts(scripts, text)
  if type(scripts) ~= "table" or not TreeMallet.isOffer(scripts[TreeMallet.OFFER]) then return false end
  scripts[TreeMallet.MOVED] = scripts[TreeMallet.OFFER]
  scripts[TreeMallet.OFFER] = {
    { op = TreeMallet.CHECK_OP },
    { op = "iftrue", script = TreeMallet.MOVED },
    { op = "writetext", text = TreeMallet.TEXT.gift.key },
    { op = "promptbutton" },
    { op = TreeMallet.GIVE_OP },
    { op = "writetext", text = TreeMallet.TEXT.after.key },
    { op = "waitbutton" },
    { op = "continue", script = TreeMallet.MOVED },
  }
  if type(text) == "table" then
    for _, line in pairs(TreeMallet.TEXT) do text[line.key] = line.text end
  end
  return true
end

-- Whether the save's bag holds the mallet.
function TreeMallet.has(save)
  local inv = type(save) == "table" and save.inventory
  return type(inv) == "table" and (tonumber(inv[TreeMallet.ID]) or 0) > 0
end

-- The label World:romLine reads for `label` during a mallet use.
function TreeMallet.label(label, mallet)
  if not mallet then return label end
  if label == "_AskHeadbuttText" then return TreeMallet.ASK end
  if label == "_UseHeadbuttText" then return TreeMallet.USE end
  return label
end

function TreeMallet.apply(mod, link, Log)
  local World = require("src.world.gen2.World")
  local FieldMoveRules = require(ROOT .. "FieldMoveRules")
  local ScriptLink = require(ROOT .. "ScriptLink")
  local game = mod.game
  local data = game and game.data

  -- The lines.
  if data then
    data.text = data.text or {}
    for label, line in pairs(TreeMallet.LINES) do data.text[label] = line end
  end

  -- The tutor.
  local patched = TreeMallet.patchScripts(data and data.gen2Scripts, data and data.gen2Text)
  if link and link.OWN then
    link.OWN[TreeMallet.CHECK_OP] = function(_, ctx)
      local vm = ctx and ctx.vm
      if vm then vm.scriptVar = TreeMallet.has(mod.game and mod.game.save) and 1 or 0 end
      return nil
    end
    -- GiveKeyItemScript: the engine's verbosegiveitem on the mallet's own
    -- index, with SFX_KEY_ITEM for the jingle (ScriptLink's
    -- verbosegivekeyitem does the same for Polished's key items).
    link.OWN[TreeMallet.GIVE_OP] = function(next, ctx)
      local vm = ctx and ctx.vm
      local g = mod.game
      local def = g and g.data and g.data.items and g.data.items[TreeMallet.ID]
      if not (vm and def and def.index) then return nil end
      local world = g.world
      if world and world.playSfxNamed then
        vm.specialSound = function()
          require("src.core.Sound").waitSfxDone()
          world:playSfxNamed("Sfx_KeyItem", ScriptLink.SFX_KEY_ITEM)
        end
      end
      local row = { op = "verbosegiveitem", item = def.index, quantity = 1 }
      local results = { link.call(next, ctx, "verbosegiveitem", { def.index, 1 }, row) }
      vm.specialSound = nil
      if Log then Log.say("tree mallet: the Ilex Forest tutor gave it") end
      return unpack(results)
    end
  end

  -- The lines of a mallet use.
  local romLine = Patch.original(World, "romLine")
  Patch.wrap(World, "romLine", function(self, label, ...)
    return romLine(self, TreeMallet.label(label, self.cartTreeMallet), ...)
  end)

  -- HeadbuttScript: a mon that does not know Headbutt is the mallet; the
  -- engine's script runs with no mon (no nickname, no picture, no cry) and
  -- the mallet's line.  Any Headbutt marks the map for the next question.
  local runHeadbutt = Patch.original(World, "runHeadbutt")
  Patch.wrap(World, "runHeadbutt", function(self, cx, cy, mon, ...)
    self.cartAutoFieldMoves = self.cartAutoFieldMoves or {}
    self.cartAutoFieldMoves.headbutt = true
    if not FieldMoveRules.malletUse(mon) then return runHeadbutt(self, cx, cy, mon, ...) end
    self.cartTreeMallet = true
    local ok, r = pcall(runHeadbutt, self, cx, cy, nil, ...)
    self.cartTreeMallet = nil
    if not ok then error(r, 0) end
    if Log then Log.say("tree mallet: swung at %d,%d", cx or -1, cy or -1) end
    return r
  end)

  -- TryHeadbuttOW: the question once a map, and the mallet's own question.
  local tryHeadbuttOW = Patch.original(World, "tryHeadbuttOW")
  Patch.wrap(World, "tryHeadbuttOW", function(self, cx, cy, ...)
    if not (self.map and self.player)
        or not World.isHeadbuttTree(self:cellCollisionAcross(self.map, cx, cy)) then
      return tryHeadbuttOW(self, cx, cy, ...)
    end
    local mon = self:partyMoveUser("HEADBUTT")
    if not mon then return false end
    local auto = self.cartAutoFieldMoves and self.cartAutoFieldMoves.headbutt
    if auto then
      self:runHeadbutt(cx, cy, mon)
      return true
    end
    local mallet = FieldMoveRules.malletUse(mon)
    if not mallet then return tryHeadbuttOW(self, cx, cy, ...) end
    self.cartTreeMallet = true
    local ask = self:romLine("_AskHeadbuttText")
    self.cartTreeMallet = nil
    self:showText(ask, function()
      self:askYesNo(function(yes)
        if yes then self:runHeadbutt(cx, cy, mon) end
      end)
    end)
    return true
  end)

  if Log then
    Log.say("tree mallet: %s, the Ilex Forest tutor's offer %s", TreeMallet.ID,
      patched and "checks the bag" or "NOT FOUND (no mallet from him)")
  end
  return patched
end

return TreeMallet
