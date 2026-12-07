# The variant forms' types as the player's own ROM holds them, for
# tests/fixtures/form_types_rom.lua (tests/polished_cart_form_types_test.lua
# holds them against the main series' types).
#
#   python3 tools/rom/form_types.py polishedcrystal-3.2.3.gbc polishedcrystal-3.2.3.sym
#
# No emulator: VariantSpeciesAndFormTable names each variant's species and
# form (a `dp`: the species' low byte, then the ninth bit at $20 and the
# form in the low five bits), and its data row is numSpecies + i in
# BaseData (src/polished/Pokemon.lua, the extractor's own reading).  The
# species' own types are printed beside the form's.  Prints the Lua table.
import json, os, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")


def symbols(path):
    out = {}
    for line in open(path):
        parts = line.split()
        if len(parts) == 2 and ":" in parts[0]:
            bank, addr = parts[0].split(":")
            out[parts[1]] = (int(bank, 16), int(addr, 16))
    return out


def offset(bank, addr):
    return addr if bank == 0 else bank * 0x4000 + (addr - 0x4000)


def main(rom_path, sym_path):
    consts = json.load(open(os.path.join(ROOT, "tools", "rom_manifest_polishedcrystal.json")))["constants"]
    rom = open(rom_path, "rb").read()
    sym = symbols(sym_path)
    layout = consts["dataLayout"]["baseData"]
    names = {v: k for k, v in consts["types"].items()}
    order = consts["speciesOrder"]
    by_species = consts["forms"]["bySpecies"]
    regional = {r["form"]: r["name"] for r in consts["forms"].get("regional", [])}
    base = offset(*sym["BaseData"])
    table = offset(*sym["VariantSpeciesAndFormTable"])
    num_species = consts["species"]["numSpecies"]

    def types(row):
        at = base + row * layout["size"] + layout["types"]
        return names[rom[at]], names[rom[at + 1]]

    print("-- Read from Polished Crystal 3.2.3 by tools/rom/form_types.py: each variant")
    print("-- form's types (BaseData), and its species' own.")
    print("return {")
    for i in range(consts["species"]["numVariantForms"]):
        low, high = rom[table + i * 2], rom[table + i * 2 + 1]
        index = low + (256 if high & 0x20 else 0)
        species, number = order[index - 1], high & 0x1F
        form = next((r["name"] for r in by_species.get(species, []) if r["form"] == number),
                    regional.get(number, number))
        t1, t2 = types(num_species + i)
        p1, p2 = types(index - 1)
        print(f'  {{ species = "{species}", form = "{form}", types = {{ "{t1}", "{t2}" }},'
              f' plain = {{ "{p1}", "{p2}" }} }},')
    print("}")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
