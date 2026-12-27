"""
Bundle every exported prop FBX into ONE file for a single Studio 3D Import.

Each prop keeps its own object names (CRT_Case, VM_Glass, ...), so a Luau script
can split the imported model back into per-prop Models by prefix afterwards.

Props are laid out on a grid with generous spacing so nothing overlaps in the
import preview and each is easy to identify.

Run:
  blender -b --python assets/blender/bundle.py
"""
import bpy
import os
import sys
import glob
import math

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "lib"))
import bs  # noqa: E402

EXPORT_DIR = bs.EXPORT_DIR
def _out_path():
    if SET_NAME:
        d = os.path.join(EXPORT_DIR, SET_NAME)
        os.makedirs(d, exist_ok=True)
        return os.path.join(d, "_BrokeStreet_%s.fbx" % SET_NAME)
    return os.path.join(EXPORT_DIR, "_BrokeStreet_AllProps.fbx")
SPACING = 22.0
COLS = 5

# Optional filter:  blender -b --python bundle.py -- NAME1 NAME2 ...
# With names given, only those props are bundled and the output is written to
# assets/export/<setname>/_BrokeStreet_<SetName>.fbx instead of the full bundle.
_argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SET_NAME = _argv[0] if _argv else None
ONLY = set(_argv[1:]) if len(_argv) > 1 else None


def main():
    bs.clear_scene()

    OUT = _out_path()
    fbxs = sorted(
        p for p in glob.glob(os.path.join(EXPORT_DIR, "*.fbx"))
        if not os.path.basename(p).startswith("_")
        and (ONLY is None or os.path.basename(p)[:-4] in ONLY)
    )
    if ONLY:
        missing = ONLY - {os.path.basename(p)[:-4] for p in fbxs}
        if missing:
            print("BUNDLE_MISSING " + ", ".join(sorted(missing)))
    if not fbxs:
        print("BUNDLE_FAIL no source FBXs found in " + EXPORT_DIR)
        return

    placed = []
    for i, path in enumerate(fbxs):
        name = os.path.basename(path)[:-4]
        before = set(bpy.data.objects)
        try:
            bpy.ops.import_scene.fbx(filepath=path)
        except Exception as exc:
            print("BUNDLE_SKIP %s (%s)" % (name, exc))
            continue
        new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
        if not new:
            print("BUNDLE_SKIP %s (no meshes)" % name)
            continue

        col, row = i % COLS, i // COLS
        dx, dy = col * SPACING, -row * SPACING
        for o in new:
            o.location.x += dx
            o.location.y += dy
        placed.append((name, len(new)))
        print("BUNDLE_ADD %-24s objects=%d  at (%.0f, %.0f)" % (name, len(new), dx, dy))

    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.select_set(True)

    bpy.ops.export_scene.fbx(
        filepath=OUT,
        use_selection=True,
        apply_unit_scale=True,
        global_scale=1.0,
        apply_scale_options="FBX_SCALE_UNITS",
        object_types={"MESH"},
        use_mesh_modifiers=False,   # modifiers were already baked on first export
        mesh_smooth_type="FACE",
        bake_space_transform=False,
        axis_forward="-Z",
        axis_up="Y",
    )

    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    faces = sum(len(o.data.polygons) for o in meshes)
    size_mb = os.path.getsize(OUT) / (1024 * 1024)
    print("BUNDLE_OK %s" % OUT)
    print("BUNDLE_STATS props=%d meshparts=%d faces=%d size=%.2fMB"
          % (len(placed), len(meshes), faces, size_mb))


main()
