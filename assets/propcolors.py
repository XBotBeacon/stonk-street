"""
Regenerate src/shared/PropColors.luau from assets/colormap/*.json.

ASSETS.md has always said this file is generated and must never be hand-edited,
but the generator itself was never committed - it was done ad hoc, which meant
the next person adding props had the choice of hand-editing 400 lines or
guessing. This is that generator.

    python assets/propcolors.py

It reads every colormap JSON (written by bs.build() from each mesh's ACTUAL
material RGB, so it is exactly what was authored) and emits:

  PropColors.Map          object name -> Color3, with the palette key in a
                          trailing comment
  PropColors.Glassy       every object authored with the "glass" key. In-game
                          these get Material.Glass at 0.55.
  PropColors.Glowing      every object authored with a *_glow key (batch 10:
                          the marquee's bulbs, the rental's LEDs). In-game
                          these get Material.Neon.
  PropColors.Shiny        object -> Reflectance, for the palette keys in SHINY
                          (chrome, gloss_black).
  PropColors.Translucent  objects that are not glass-coloured but still have to
                          be seen through - anything whose name ends in
                          "_Water". Added for the fishbowl: an opaque disc on
                          top of the bowl hid the fish, which is the entire
                          point of that prop.

Run it after any rebuild. If an object disappears from a colormap the entry
disappears here too, which is correct - a stale name silently does nothing at
runtime and is worse than a missing one.
"""
import json
import glob
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CMAP = os.path.join(ROOT, "assets", "colormap")
OUT = os.path.join(ROOT, "src", "shared", "PropColors.luau")

HEADER = '''--!strict
-- AUTO-GENERATED from the Blender sources (assets/colormap/*.json).
-- Do NOT hand-edit: rebuild the props, then re-run `python assets/propcolors.py`.
-- RGB is read straight off each mesh material, so this is exactly what was
-- authored rather than a hand-guessed mapping of hundreds of object names.

local PropColors = {}

PropColors.Map = {
'''

FOOTER = '''
function PropColors.apply(root: Instance): (number, number)
\tlocal coloured, missed = 0, 0
\tfor _, d in ipairs(root:GetDescendants()) do
\t\tif d:IsA("BasePart") then
\t\t\tlocal c = PropColors.Map[d.Name]
\t\t\tif c then
\t\t\t\td.Color = c
\t\t\t\tcoloured += 1
\t\t\t\tif PropColors.Glassy[d.Name] then
\t\t\t\t\td.Material = Enum.Material.Glass
\t\t\t\t\td.Transparency = 0.55
\t\t\t\t\td.Reflectance = 0.05
\t\t\t\telseif PropColors.Translucent[d.Name] then
\t\t\t\t\td.Material = Enum.Material.Glass
\t\t\t\t\td.Transparency = 0.45
\t\t\t\t\td.Reflectance = 0.02
\t\t\t\telseif PropColors.Glowing[d.Name] then
\t\t\t\t\td.Material = Enum.Material.Neon
\t\t\t\telse
\t\t\t\t\td.Material = Enum.Material.SmoothPlastic
\t\t\t\t\td.Reflectance = PropColors.Shiny[d.Name] or 0
\t\t\t\tend
\t\t\telse
\t\t\t\tmissed += 1
\t\t\tend
\t\tend
\tend
\treturn coloured, missed
end

return PropColors
'''


# palette key -> Reflectance (batch 10: the rental's chrome and paint)
SHINY = {"chrome": 0.3, "gloss_black": 0.12, "ice": 0.35}   # ice: the watch stones (2026-10-10)


def main():
    entries = {}
    for path in sorted(glob.glob(os.path.join(CMAP, "*.json"))):
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
        for name, rec in data.get("colors", {}).items():
            prev = entries.get(name)
            if prev and prev != (tuple(rec["rgb"]), rec["key"]):
                print("CONFLICT %s: %s vs %s (%s)"
                      % (name, prev, rec["rgb"], os.path.basename(path)))
            entries[name] = (tuple(rec["rgb"]), rec["key"])

    glassy = sorted(n for n, (_, k) in entries.items() if k == "glass")
    watery = sorted(n for n in entries if n.endswith("_Water"))
    glowing = sorted(n for n, (_, k) in entries.items() if k.endswith("_glow"))
    shiny = {n: SHINY[k] for n, (_, k) in entries.items() if k in SHINY}

    lines = [HEADER]
    for name in sorted(entries):
        (r, g, b), key = entries[name]
        lines.append('\t["%s"] = Color3.fromRGB(%d, %d, %d), -- %s\n'
                     % (name, r, g, b, key))
    lines.append("}\n\n")

    lines.append("-- authored with the glass key; needs real transparency in-game\n")
    lines.append("PropColors.Glassy = {\n")
    for n in glassy:
        lines.append('\t["%s"] = true,\n' % n)
    lines.append("}\n\n")

    lines.append("-- not glass-coloured, but must still be seen through\n")
    lines.append("PropColors.Translucent = {\n")
    for n in watery:
        lines.append('\t["%s"] = true,\n' % n)
    lines.append("}\n\n")

    lines.append("-- authored with a *_glow key: lit, Material.Neon\n")
    lines.append("PropColors.Glowing = {\n")
    for n in glowing:
        lines.append('\t["%s"] = true,\n' % n)
    lines.append("}\n\n")

    lines.append("-- polished finishes: SmoothPlastic with this Reflectance\n")
    lines.append("PropColors.Shiny = {\n")
    for n in sorted(shiny):
        lines.append('\t["%s"] = %s,\n' % (n, shiny[n]))
    lines.append("}\n")
    lines.append(FOOTER)

    with open(OUT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("".join(lines))
    print("WROTE %s  objects=%d  glassy=%d  translucent=%d  glowing=%d  shiny=%d"
          % (OUT, len(entries), len(glassy), len(watery), len(glowing), len(shiny)))


main()
