-- The cartridge (docs/dev/full-cart-plan.md, PR 1): cart/export_g1rcart.lua
-- writes a sealed+ cart pinning Gmarc's Voxel Mod (first, on) and Gleaming
-- Crystal, with the Voxel pin taken from tools/voxel_mod.sh, the one place it
-- lives.  The file is read back with the engine's own CartManifest, and the
-- engine's Loader.planCart says what a player's launcher does with it.
package.path = "./?.lua;./?/init.lua;.upstream/?.lua;.upstream/?/init.lua;" .. package.path
love = love or require("tests.love_stub")

local CartManifest = require("src.carts.CartManifest")
local Json = require("src.link.Json")

local passed, total = 0, 0
local function eq(a, b, label)
  total = total + 1
  if a == b then passed = passed + 1
  else print(("FAIL: %s (got %s, want %s)"):format(label, tostring(a), tostring(b))) end
end

local function read(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

local script = read("tools/voxel_mod.sh")
local function shellValue(name) return script:match("\n" .. name .. '="([^"$]+)"') end
local VOXEL = {
  id = shellValue("VOXEL_ID"), repo = shellValue("VOXEL_REPO"),
  version = shellValue("VOXEL_VERSION"), sha256 = shellValue("VOXEL_SHA256"),
  commit = shellValue("VOXEL_COMMIT"),
}
local mod = assert(Json.decode(read("cart/manifest.json")))

-- tools/voxel_mod.sh holds the whole pin, in shapes the launcher accepts.
eq(VOXEL.id, "gmarcs_gen2_voxel_mod", "the Voxel Mod's id")
eq(mod.github, "gpicart/gleaming-crystal", "the manifest names the public repository (launcher updates, index)")
eq(VOXEL.repo, "gmarcmods/gmarcs_gen2_voxel_mod", "his repository")
eq(VOXEL.version ~= nil and VOXEL.version:match("^%d+%.%d+%.%d+$") ~= nil, true, "a plain version")
eq(VOXEL.sha256 ~= nil and VOXEL.sha256:match("^%x+$") ~= nil and #VOXEL.sha256, 64, "a sha256")
eq(VOXEL.commit ~= nil and #VOXEL.commit, 40, "the tag's commit, recorded")
-- The runtime's "checked on" version says the same.
local tested = read("cart/runtime/compat/Voxel.lua"):match('Voxel%.TESTED = "([^"]+)"')
eq(tested, VOXEL.version, "compat/Voxel.lua's TESTED is the pinned version")

-- Export both ways, from the engine checkout as tools/release.sh does.
local tmp = os.tmpname()
local OURS = string.rep("ab", 32)
local function export(out, ...)
  local args = table.concat({ ... }, " ")
  local cmd = ("cd .upstream && %s ../cart/export_g1rcart.lua %s %s >/dev/null")
    :format(os.getenv("LUA") or "luajit", out, args)
  local ok = os.execute(cmd)
  return ok == true or ok == 0
end
eq(export(tmp .. ".pub", "--github", "gpicart/gleaming-crystal", OURS), true, "the published cart exports")
eq(export(tmp .. ".local"), true, "the local cart exports")
-- The same cart as cartkit's cart.json, for the index's Lua-free bundle.
eq(export(tmp .. ".pub2", "--github", "gpicart/gleaming-crystal", OURS, "--cart-json", tmp .. ".json"), true,
  "the cart.json exports beside it")
local bundle = Json.decode(read(tmp .. ".json"))
eq(bundle and bundle.schema, 1, "cart.json schema 1")
eq(bundle and bundle.seal, "sealed+", "cart.json is sealed+")
eq(bundle and bundle.engine, mod.game_version, "cart.json carries the engine range")
eq(bundle and #bundle.mods, 2, "cart.json pins two mods")
eq(bundle and bundle.mods[1].sha256, VOXEL.sha256, "cart.json's Voxel pin")
eq(bundle and bundle.mods[2].sha256, OURS, "cart.json's mod pin")
eq(bundle and table.concat(bundle.load_order, ","), VOXEL.id .. ",gleaming_crystal", "cart.json's order")
eq(bundle and bundle.label, "label.png", "cart.json names the label art, which the bundle holds beside it")
eq(bundle and bundle.finish, "sparkle+holo", "cart.json carries the finish")
eq(read(tmp .. ".pub2"), read(tmp .. ".pub"), "--cart-json leaves the .g1rcart as it was")
os.remove(tmp .. ".pub2")
os.remove(tmp .. ".json")

local cart = assert(CartManifest.decode(read(tmp .. ".pub")))
eq(cart.id, "gleaming_crystal", "the cart's id is the mod's (saves stay in saves/cart_gleaming_crystal)")
eq(cart.version, mod.version, "the cart's version is the mod's")
eq(cart.seal, "sealed+", "sealed+: fixed versions, each pin switchable")
eq(cart.engine, mod.game_version, "the engine range is the mod's own")
eq(cart.base, "crystal", "on Crystal")
-- The label (cart/label.png, drawn by tools/cart_label.py): the cartridge
-- carries the PNG itself, in the size of the launcher's own labels and well
-- under what cartkit calls heavy (256 KB).
local png = read("cart/label.png")
eq(cart.label, "label.png", "the cart names its label art")
eq(cart.finish, "sparkle+holo", "glitter in the shell and a holographic label")
eq(CartManifest.labelArtBytes(cart), png, "the .g1rcart carries cart/label.png byte for byte")
eq(png:sub(1, 8), "\137PNG\r\n\26\10", "a PNG")
local function be32(at) local a, b, c, d = png:byte(at, at + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
eq(be32(17) .. "x" .. be32(21), "500x441", "500x441, as the launcher's Game Boy Color labels")
eq(#png < 64 * 1024, true, "a few KB, not a photo")
eq(#cart.mods, 2, "two pins")
eq(cart.load_order[1], VOXEL.id, "the Voxel Mod loads first")
eq(cart.load_order[2], "gleaming_crystal", "then Gleaming Crystal")
eq(#cart.load_order, 2, "nothing else in the order")
local pins = {}
for _, pin in ipairs(cart.mods) do pins[pin.id] = pin end
local v, g = pins[VOXEL.id], pins.gleaming_crystal
eq(v and v.source, "github", "the Voxel pin downloads from GitHub")
eq(v and v.repo, VOXEL.repo, "from his own repository")
eq(v and v.version, VOXEL.version, "at the pinned version")
eq(v and v.sha256, VOXEL.sha256, "checked against the pinned zip's hash")
eq(v and CartManifest.modEnabled(v), true, "the 3D is on by default")
eq(g and g.source, "github", "Gleaming Crystal from GitHub")
eq(g and g.repo, "gpicart/gleaming-crystal", "from the repository given")
eq(g and g.version, mod.version, "at the mod's version")
eq(g and g.sha256, OURS, "with the zip's hash given")
eq(g and CartManifest.modEnabled(g), true, "Gleaming Crystal on")
eq(CartManifest.publishable(cart) and true or false, true, "the published cart is publishable")

local dev = assert(CartManifest.decode(read(tmp .. ".local")))
local devPins = {}
for _, pin in ipairs(dev.mods) do devPins[pin.id] = pin end
eq(devPins.gleaming_crystal and devPins.gleaming_crystal.source, "local", "the local cart pins the installed mod")
eq(devPins[VOXEL.id] and devPins[VOXEL.id].sha256, VOXEL.sha256, "and still the Voxel Release")
eq(CartManifest.publishable(dev) and true or false, false, "the local cart is not publishable")
os.remove(tmp .. ".pub")
os.remove(tmp .. ".local")
os.remove(tmp)

-- What the launcher does with it (src/mods/Loader.lua, planCart).
local okLoader, Loader = pcall(require, "src.mods.Loader")
if okLoader then
  local function installed(voxel)
    local mods = { gleaming_crystal = { manifest = { id = "gleaming_crystal", version = mod.version } } }
    if voxel then mods[VOXEL.id] = { manifest = { id = VOXEL.id, version = voxel } } end
    return mods
  end
  local report = Loader.planCart(cart, installed(VOXEL.version))
  eq(report.refused, false, "both pins at their versions: the cart runs")
  eq(report.enforced, true, "and its pins are enforced")
  eq(Loader.pinTogglable(report, v), true, "the player may switch the 3D off")
  eq(Loader.pinTogglable(report, g), true, "(sealed+ hands every pin over)")
  report = Loader.planCart(cart, installed("1.0.20"))
  eq(report.refused, true, "a newer Voxel Mod installed: the cart is refused until the pinned one is put back")
  eq(#report.mismatched, 1, "reported as a mismatch (the launcher's \"install the pinned mods\")")
  report = Loader.planCart(cart, installed(nil))
  eq(report.refused, true, "no Voxel Mod: refused too")
  eq(#report.missing, 1, "reported as missing, which the launcher fills from his Release")
else
  print("skip: the engine's Loader did not load here (" .. tostring(Loader) .. ")")
end

print(("%d/%d passed"):format(passed, total))
if passed ~= total then os.exit(1) end
