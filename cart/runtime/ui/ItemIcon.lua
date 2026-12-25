-- Polished's item icon in the overworld text box.
--
-- engine/items/item_icons.asm (ShowItemIcon, ShowKeyItemIcon, ShowTMHMIcon,
-- PrintOverworldItemIcon): when a script gives the player an item, Polished
-- prints the "received" line, then decompresses the item's 3x3-tile icon and
-- writes its nine tiles over hlcoord 16,13 to 18,15, inside the text box, in
-- BG palette 7 with the icon's two colours (LoadItemIconPalette and friends:
-- white, colour 1, colour 2, black).  The tiles stand in the tilemap until
-- the next text page redraws the box, so the icon goes with the page that
-- showed it.  It is drawn over whatever text sits in those cells, as the
-- tilemap write does on the cartridge.
--
-- Where the cartridge shows it, measured on the ROM's bytecode:
--   * GiveItemScript, GiveKeyItemScript and GiveTMHMScript, the scripts
--     behind `verbosegiveitem`, `verbosegivekeyitem` and `verbosegivetmhm`:
--     received line, the special, the jingle, then the pocket line.  The
--     engine's VM runs these commands itself, so the cart arms the icon for
--     the first text box the command opens.
--   * FindItemInBallScript, FindKeyItemInBallScript and HiddenItemScript
--     (the item balls and the hidden items): the found line, the special,
--     then the pocket line.  The engine runs its own transcriptions of these
--     (src/world/gen2/HiddenItems.lua), through the same `script.command`
--     hook; their found line is a `rawtext` row in a list that ends in
--     `itemnotify`, with a `getitemname` row naming the item.
--   * Eleven map scripts that call the special themselves, right after a
--     `writetext` (the vending machines, the hidden grotto's item, a few key
--     items).  The engine's text lookahead (Vm:textFlows) only keeps a box
--     standing for a following sound, and a `special` in between would take
--     the box down first, so the special row is folded into the text row at
--     load (`cartItemIcon`) and the text arms the icon itself.
--
-- The icons and colours are summary_ui.lua's (src/polished/Graphics.lua):
-- itemIcons and itemColors for an item, keyItemIcons and keyItemColors for a
-- key item, and tmIcon with tmColors by the move's type for a TM or HM.

local Patch = require((debug.getinfo(1, "S").source:match("([%w_/\\.]-runtime)[/\\]") or "cart/runtime")
  :gsub("^%./", ""):gsub("[/\\]", ".") .. ".Patch")
local HookOrder = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "HookOrder")
local Addresses = require(((...) or "cart.runtime."):match("^(.-runtime%.)") .. "Addresses")
local MODULE = ...
local ItemIcon = {}

ItemIcon.SPECIALS = { ShowItemIcon = true, ShowKeyItemIcon = true, ShowTMHMIcon = true }
ItemIcon.GIVES = {
  verbosegiveitem = true, verbosegiveitemvar = true,
  verbosegivekeyitem = true, verbosegivetmhm = true,
}
ItemIcon.NOTIFIES = { itemnotify = true, keyitemnotify = true, tmhmnotify = true }
-- The `callasm` routines that print an icon, by address.  ShowParkBallIcon (Route 35's gate, after
-- "received 20 Park Balls") draws ParkBallIcon in ParkBallIconPalette,
-- which is ItemIconPalettes' row 0 (items.pal's "PARK BALL", NO_ITEM's).
ItemIcon.ASM = { [Addresses.routines.ShowParkBallIcon] = "ShowParkBallIcon" }

-- The address a `callasm` row calls.
function ItemIcon.asmAddress(row)
  return Addresses.far(type(row) == "table" and row.args or nil)
end
-- hlcoord 16,13 with the box's top row at 12: three tiles in, one down.
ItemIcon.TILE_X, ItemIcon.TILE_Y = 16, 1
ItemIcon.WHITE, ItemIcon.BLACK = { 255, 255, 255 }, { 0, 0, 0 }

-- The icon the box is waiting for: set by a command that shows one, taken by
-- the first text box that command opens.
ItemIcon.armed = nil

-- Folds `special ShowItemIcon` (and the key item and TM forms) into the
-- `writetext` row before it.  Returns how many were folded.
function ItemIcon.foldSpecials(scripts)
  local folded = 0
  for _, list in pairs(scripts or {}) do
    if type(list) == "table" then
      local i = 2
      while i <= #list do
        local row, prev = list[i], list[i - 1]
        local name = type(row) == "table"
          and ((row.op == "special" and ItemIcon.SPECIALS[row.special] and row.special)
            or (row.op == "callasm" and ItemIcon.ASM[ItemIcon.asmAddress(row)]))
        if name and type(prev) == "table" and (prev.op == "writetext" or prev.op == "farwritetext") then
          prev.cartItemIcon = name
          table.remove(list, i)
          folded = folded + 1
        else
          i = i + 1
        end
      end
    end
  end
  return folded
end

-- The engine's item record at `index` (the VM's wCurItem), by a map built
-- once per items table.
local byIndex, byIndexOf
local function recordAt(items, index)
  if type(items) ~= "table" or not index then return nil end
  if byIndexOf ~= items then
    byIndex, byIndexOf = {}, items
    for id, def in pairs(items) do
      if type(def) == "table" and def.index then
        byIndex[def.index] = def
        if def.id == nil then def.id = id end
      end
    end
  end
  return byIndex[index]
end
ItemIcon.recordAt = recordAt

-- The icon for an engine item record: { label, colors } or nil.  `ui` is
-- summary_ui, `moves` the cache's moves, `types` the constants' type numbers.
function ItemIcon.lookup(ui, moves, def)
  if type(ui) ~= "table" or type(def) ~= "table" then return nil end
  local id = def.polishedId or def.id
  local label, pair
  if def.cartIconFrom then
    -- The cart's own items (Items.EXTRA), key items too: another item's
    -- picture in colours of their own.
    label, pair = (ui.itemIcons or {})[def.cartIconFrom], def.cartColors
  elseif def.pocket == "KEY_ITEM" then
    label, pair = (ui.keyItemIcons or {})[id], (ui.keyItemColors or {})[id]
  elseif def.pocket == "TM_HM" then
    local move = moves and def.teaches and moves[def.teaches]
    label, pair = ui.tmIcon, move and (ui.tmColors or {})[move.type]
  else
    label, pair = (ui.itemIcons or {})[id], (ui.itemColors or {})[id]
  end
  if not (label and pair and pair[1] and pair[2]) then return nil end
  return { label = label, colors = { ItemIcon.WHITE, pair[1], pair[2], ItemIcon.BLACK } }
end

-- ShowParkBallIcon's icon: ParkBallIcon in ItemIconPalettes' row 0.
function ItemIcon.parkBall(ui)
  local pair = type(ui) == "table" and (ui.itemColors or {}).NO_ITEM
  if not (pair and pair[1] and pair[2]) then return nil end
  return { label = "ParkBallIcon", colors = { ItemIcon.WHITE, pair[1], pair[2], ItemIcon.BLACK } }
end

-- ShowBadgeIcon's icon for `givebadge n`: the badge's four
-- tiles out of BadgeGFX (Johto) or BadgeGFX2 (Kanto), tiles 4 * badge on,
-- two by two at hlcoord 17,13, in the badge's own palette.  The sheets are
-- two tiles wide, so a badge is the 16x16 square at row 16 * badge.
ItemIcon.BADGE_X = 17
function ItemIcon.badge(ui, n)
  if type(ui) ~= "table" then return nil end
  local index = n >= 0x10 and n - 0x08 or n
  local colors = (ui.badgeColors or {})[index + 1]
  if not (colors and colors[4]) then return nil end
  local label = index < 8 and "BadgeGFX" or "BadgeGFX2"
  return { label = label, quad = { 0, (index % 8) * 16, 16, 16 }, tileX = ItemIcon.BADGE_X,
    plain = true, colors = { colors[1], colors[2], colors[3], colors[4] } }
end

-- The engine's own pickup scripts: a found line in a list that ends in the
-- pocket line, and the item its `getitemname` row names.
function ItemIcon.pickupItem(list, at)
  if type(list) ~= "table" then return nil end
  local notifies, item = false, nil
  for n = at + 1, #list do
    local row = list[n]
    if type(row) == "table" and ItemIcon.NOTIFIES[row.op] then notifies = true break end
  end
  if not notifies then return nil end
  for n = at - 1, 1, -1 do
    local row = list[n]
    if type(row) == "table" and row.op == "getitemname" and row.item then item = row.item break end
  end
  return item
end

-- The image for a label, white where the sheet is clear and in the four
-- corners (WhiteOutDecompressedItemIconCorners).
local images = {}
local function imageFor(ctx, label, plain)
  local key = plain and (label .. "/plain") or label
  if images[key] ~= nil then return images[key] or nil end
  images[key] = false
  local record = ctx.graphics[label]
  if not (record and record.image) then return nil end
  local ok, image = pcall(function()
    local data = love.image.newImageData(ctx.cache:assetPath(record.image))
    data:mapPixel(function(_, _, r, g, b, a)
      if a < 0.5 then return 1, 1, 1, 1 end
      return r, g, b, 1
    end)
    -- A badge sheet keeps its corners (ShowBadgeIcon whites nothing out).
    local w, h = data:getDimensions()
    if not plain then
      for _, p in ipairs({ { 0, 0 }, { w - 1, 0 }, { 0, h - 1 }, { w - 1, h - 1 } }) do
        data:setPixel(p[1], p[2], 1, 1, 1, 1)
      end
    end
    local img = love.graphics.newImage(data)
    img:setFilter("nearest", "nearest")
    return img
  end)
  if ok and image then images[key] = image return image end
  return nil
end

-- The icon's image (white where the sheet is clear), for the pack screen.
ItemIcon.image = function(ctx, label) return imageFor(ctx, label) end

function ItemIcon.draw(ctx, box)
  local icon = box.cartItemIcon
  if not (icon and (box.done or box.waiting)) then return end
  local image = imageFor(ctx, icon.label, icon.plain)
  if not image then return end
  local GbcPalette = require("src.render.GbcPalette")
  local x = ((box.boxTx or 0) + (icon.tileX or ItemIcon.TILE_X)) * 8
  local y = ((box.boxTy or 12) + ItemIcon.TILE_Y) * 8
  local G = love.graphics
  G.setColor(1, 1, 1, 1)
  local quad = icon.quad and love.graphics.newQuad(icon.quad[1], icon.quad[2], icon.quad[3], icon.quad[4],
    image:getDimensions())
  local function body() if quad then G.draw(image, quad, x, y) else G.draw(image, x, y) end end
  if GbcPalette.available() then GbcPalette.with(icon.colors, body) else body() end
  G.setColor(1, 1, 1, 1)
end

-- The icon the armed command shows, read when its box opens: the item the
-- command named, else the VM's wCurItem.
local function resolve(ctx, armed)
  local game = ctx.mod.game
  local items = game and game.data and game.data.items
  local index = armed.item or (armed.vm and armed.vm.curItem)
  return ItemIcon.lookup(ctx.ui, ctx.moves, recordAt(items, index))
end

function ItemIcon.patch(ctx, TextBox)
  local new = Patch.original(TextBox, "new")
  local draw = Patch.original(TextBox, "draw")
  Patch.wrap(TextBox, "new", function(...)
    local box = new(...)
    local armed = ItemIcon.armed
    if armed and not armed.used and type(box) == "table" then
      armed.used = true
      -- An `icon` is armed as is (the Wing Case's wings, WingCase.lua).
      box.cartItemIcon = armed.icon or resolve(ctx, armed)
    end
    return box
  end)
  Patch.wrap(TextBox, "draw", function(self, ...)
    local a, b = draw(self, ...)
    if self.cartItemIcon then pcall(ItemIcon.draw, ctx, self) end
    return a, b
  end)
end

-- The special itself, for a call the load-time fold did not catch: the
-- icon goes on the box standing now.
local function showNow(ctx, vm)
  local world = vm and vm.specials and vm.specials.world
  local stack = world and world.game and world.game.stack
  local top = stack and stack.top and stack:top()
  if type(top) == "table" and top.isTextBox then
    top.cartItemIcon = resolve(ctx, { vm = vm })
  end
end

function ItemIcon.apply(mod, cache, Log)
  local function load(name)
    local ok, value = pcall(cache.data, cache, name)
    return ok and value or nil
  end
  local ui = load("summary_ui")
  if not (ui and ui.itemIcons) then
    Log.say("item icons: none (no summary_ui)")
    return false
  end
  local ctx = {
    mod = mod, cache = cache, ui = ui, moves = load("moves") or {},
    graphics = (load("menu_gfx") or {}).graphics or {},
  }
  local data = mod.game and mod.game.data
  local folded = ItemIcon.foldSpecials(data and data.gen2Scripts)
  ItemIcon.patch(ctx, require("src.render.TextBox"))

  mod.hooks:wrap("script.command", function(nextFn, scriptCtx, op, args, cmd)
    local vm = scriptCtx and scriptCtx.vm
    local armed
    if cmd and cmd.cartItemIcon == "ShowParkBallIcon" then
      armed = { vm = vm, icon = ItemIcon.parkBall(ui) }
    elseif ItemIcon.GIVES[op] or (cmd and cmd.cartItemIcon) then
      armed = { vm = vm }
    elseif op == "rawtext" and cmd and cmd.args == nil and vm then
      local item = ItemIcon.pickupItem(vm.cmdList, vm.cmdIndex or 0)
      if item then armed = { vm = vm, item = item } end
    end
    if not armed then return nextFn(scriptCtx, op, args, cmd) end
    local outer = ItemIcon.armed
    ItemIcon.armed = armed
    local a, b, c = nextFn(scriptCtx, op, args, cmd)
    if ItemIcon.armed == armed then ItemIcon.armed = outer end
    return a, b, c
  end, HookOrder.of("script.command", "ItemIcon"))

  -- `givebadge` is ScriptLink's own command (it reaches the engine as a
  -- `setflag`), so ScriptLink asks for the badge's icon itself, just before
  -- it opens the badge's box.
  local ScriptLink = require((MODULE or ""):gsub("ui%.ItemIcon$", "") .. "ScriptLink")
  ScriptLink.armBadgeIcon = function(n)
    local icon = ItemIcon.badge(ui, n or 0)
    ItemIcon.armed = icon and { icon = icon } or nil
  end
  local Specials = require((MODULE or ""):gsub("ui%.ItemIcon$", "") .. "Specials")
  for name in pairs(ItemIcon.SPECIALS) do
    Specials.LATER[name] = nil
    Specials.HANDLERS[name] = function(vm) showNow(ctx, vm) end
  end
  Log.say("item icons: in the text box (%d specials folded into their text)", folded)
  return true
end

return ItemIcon
