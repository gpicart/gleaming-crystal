-- Writes gleaming_crystal.g1rcart: the launcher's cartridge, the game as it is
-- tested (docs/dev/full-cart-plan.md).  It pins two mods: Gmarc's Gen 2 Voxel
-- Mod at the Release tools/voxel_mod.sh names (version, repository, zip
-- sha256), loaded first and on by default, and Gleaming Crystal at the version
-- in cart/manifest.json.  The seal is sealed+: the launcher refuses any other
-- version of either and runs no other mod, and the player may still switch
-- each pin (the 3D) off and on.
--
-- Run from a gen1recomp checkout (it uses the engine's own CartManifest, so
-- the file is exactly what the launcher reads back):
--   cd .upstream && luajit ../cart/export_g1rcart.lua <out.g1rcart>
--   cd .upstream && luajit ../cart/export_g1rcart.lua <out.g1rcart> --github <owner/name> <sha256>
--
-- With no option Gleaming Crystal's pin is `local`: it names the mod
-- installed in this launcher's mods/ folder (cart/build.sh), with no download,
-- so the cartridge cannot be published.  With --github the pin names the
-- public repository whose Release v<version> carries the mod's zip, and the
-- zip's sha256 (tools/release.sh prints it): the launcher downloads that zip
-- and refuses it if the hash differs.  That is the cartridge to publish.  The
-- Voxel Mod's pin is always `github`: his Release is public.
--
-- --cart-json also writes the same cart as cartkit's cart.json (the engine's
-- tools/cartkit.py), which with the label art beside it is the Lua-free cart
-- bundle the mod index's cart listing points at (docs/dev/index-listing/,
-- tools/release.sh).
--
-- The label is cart/label.png (tools/cart_label.py draws it): the launcher
-- shows it on the cartridge.  The .g1rcart carries the PNG itself, as base64;
-- cart.json only names it, and the bundle holds the file.
package.path = "./?.lua;./?/init.lua;" .. package.path
love = love or require("tests.love_stub")

local USAGE = "usage: luajit ../cart/export_g1rcart.lua <out.g1rcart>"
  .. " [--github <owner/name> <sha256>] [--cart-json <cart.json>]"
local out = assert(arg[1], USAGE)
local github, cartJson
local i = 2
while arg[i] ~= nil do
  if arg[i] == "--github" then
    assert(arg[i + 1] and arg[i + 2], USAGE)
    github = { repo = arg[i + 1], sha256 = arg[i + 2]:lower() }
    i = i + 3
  elseif arg[i] == "--cart-json" then
    cartJson = assert(arg[i + 1], USAGE)
    i = i + 2
  else
    error(USAGE)
  end
end
local here = arg[0]:match("^(.*)[/\\]") or "."

local CartManifest = require("src.carts.CartManifest")
local Json = require("src.link.Json")
local Base64 = require("src.core.Base64")

local f = assert(io.open(here .. "/manifest.json", "rb"))
local mod = assert(Json.decode(f:read("*a")))
f:close()

-- The Voxel Mod's pin lives in tools/voxel_mod.sh, nowhere else.
f = assert(io.open(here .. "/../tools/voxel_mod.sh", "rb"))
local script = f:read("*a")
f:close()
local function shellValue(name)
  return assert(script:match("\n" .. name .. '="([^"$]+)"'), name .. " not found in tools/voxel_mod.sh")
end
local voxel = {
  id = shellValue("VOXEL_ID"),
  source = "github",
  repo = shellValue("VOXEL_REPO"),
  version = shellValue("VOXEL_VERSION"),
  sha256 = shellValue("VOXEL_SHA256"):lower(),
}

-- The label art: its name in the cart, and the PNG's bytes for the .g1rcart.
local LABEL = "label.png"
f = assert(io.open(here .. "/" .. LABEL, "rb"))
local labelBytes = f:read("*a")
f:close()

local cart = {
  id = "gleaming_crystal",
  title = "Gleaming Crystal",
  version = mod.version,
  author = "gpicart",
  summary = "Polished Crystal 3.2.3 on the Crystal engine, from your own ROM, in 3D with Gmarc's Voxel Mod",
  shell = "#5b3f8c",
  -- Glitter in the shell and a holographic sweep over the label, as the
  -- launcher's own Crystal cartridge has.
  finish = "sparkle+holo",
  label = LABEL,
  base = "crystal",
  -- The engine versions the mod runs on (its own game_version).
  engine = mod.game_version,
  -- sealed+: both versions fixed, no other mod, each pin switchable by the
  -- player (the 3D off for a slow machine).  Whoever wants other mods takes
  -- the zip alone (docs/install.md).
  seal = "sealed+",
  repo = github and github.repo or nil,
  mods = {
    voxel,
    github
      and { id = mod.id, source = "github", repo = github.repo, version = mod.version, sha256 = github.sha256 }
      or { id = mod.id, source = "local", version = mod.version },
  },
  -- The Voxel Mod first, as the mod loads beside it today.
  load_order = { voxel.id, mod.id },
}
local parsed = assert(CartManifest.parse(cart))
parsed.labelArt = assert(CartManifest.parseLabelArt({
  name = LABEL, encoding = "base64", bytes = #labelBytes, data = Base64.encode(labelBytes),
}))
if github then assert(CartManifest.publishable(parsed)) end
local text = CartManifest.encode(parsed)
local back = assert(CartManifest.decode(text))
assert(CartManifest.hash(back) == CartManifest.hash(parsed), "the cart does not round-trip")
assert(CartManifest.labelArtBytes(back) == labelBytes, "the label art does not round-trip")

local w = assert(io.open(out, "wb"))
w:write(text)
w:close()
print(("wrote %s: %s %s, %s, pins %s %s (%s) and %s %s, hash %s"):format(out, parsed.id,
  parsed.version, parsed.seal, mod.id, mod.version, github and "github" or "local",
  voxel.id, voxel.version, CartManifest.hash(parsed)))

-- cart.json, in cartkit's key order (tools/cartkit.py CART_KEYS), two-space
-- indented: the same cart, for the mod index's cart bundle.
if cartJson then
  local function q(v) return Json.encode(v) end
  local lines = { "{", '  "schema": 1,' }
  local function field(key, value, last)
    lines[#lines + 1] = ("  %s: %s%s"):format(q(key), value, last and "" or ",")
  end
  for _, key in ipairs({ "id", "title", "version", "author", "repo", "summary", "shell", "finish", "label", "base", "engine", "seal" }) do
    if parsed[key] ~= nil then field(key, q(parsed[key])) end
  end
  local pins = {}
  for _, pin in ipairs(parsed.mods) do
    local row = {}
    for _, key in ipairs({ "id", "source", "repo", "version", "sha256" }) do
      if pin[key] ~= nil then row[#row + 1] = ("%s: %s"):format(q(key), q(pin[key])) end
    end
    if pin.enabled == false then row[#row + 1] = '"enabled": false' end
    pins[#pins + 1] = "    { " .. table.concat(row, ", ") .. " }"
  end
  lines[#lines + 1] = '  "mods": ['
  lines[#lines + 1] = table.concat(pins, ",\n")
  lines[#lines + 1] = "  ],"
  local order = {}
  for _, id in ipairs(parsed.load_order) do order[#order + 1] = q(id) end
  field("load_order", "[" .. table.concat(order, ", ") .. "]", true)
  lines[#lines + 1] = "}"
  local jsonText = table.concat(lines, "\n") .. "\n"
  assert(Json.decode(jsonText), "cart.json is not JSON")
  local jw = assert(io.open(cartJson, "wb"))
  jw:write(jsonText)
  jw:close()
  print(("wrote %s"):format(cartJson))
end
