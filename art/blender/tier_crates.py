"""Gold, Diamond, and Cosmic variants of the One Piece prize chest (Op_Crate), matching onepiece.py's exact geometry,
pivot (CRATE_PIVOT above base, scaled by CRATE_SCALE), and baked 1024px colour texture pipeline.

Run headless (or import & call build_all() from Blender MCP):
    blender -b --factory-startup -P art/blender/tier_crates.py -- Gold
    blender -b --factory-startup -P art/blender/tier_crates.py -- Diamond
    blender -b --factory-startup -P art/blender/tier_crates.py -- Cosmic
    blender -b --factory-startup -P art/blender/tier_crates.py -- all

Exports:
    art/export/CA_OnePieceCrate_Gold.glb    + .json  (mesh: Op_Crate_Gold)
    art/export/CA_OnePieceCrate_Diamond.glb + .json  (mesh: Op_Crate_Diamond)
    art/export/CA_OnePieceCrate_Cosmic.glb  + .json  (mesh: Op_Crate_Cosmic)
    art/textures/onepiece/Op_Crate_<Tier>_Color.png
    build/CA_OnePieceCrate_<Tier>.blend
"""
import os
import sys

import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import kit  # noqa: E402
import onepiece as op  # noqa: E402
from kit import box, prism, tube  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
TEX = os.path.join(ROOT, "art", "textures", "onepiece")

# Tier colour palettes for each chest material zone
TIER_PALETTES = {
    "Gold": {
        "wood": ("#8E5A12", "#D49B24", "#FFE26A"),
        "worn": "#FFF0A8",
        "dark": ("#3D2406", "#5E380B", "#7A4B10"),
        "iron": ("#A86E08", "#FFC928", "#FFF3A0"),
        "stud": ("#C98C12", "#FFE066", "#FFFFFF"),
        "brass": ("#B87A08", "#FFD84A", "#FFF7BD"),
        "hemp": ("#A87B22", "#E5B748", "#FFE89A"),
        "wood_ao": 0.68,
        "roughness": 0.28,
        "metallic": 0.72,
    },
    "Diamond": {
        "wood": ("#1B6E8C", "#42B6D9", "#9EEBFF"),
        "worn": "#DCF9FF",
        "dark": ("#0D2C3D", "#17465E", "#226180"),
        "iron": ("#1F7AA8", "#73E8FF", "#E8FCFF"),
        "stud": ("#59C4E8", "#C4F6FF", "#FFFFFF"),
        "brass": ("#3EA8E0", "#9CEEFF", "#FFFFFF"),
        "hemp": ("#4A8BA8", "#8AD6EE", "#D9F7FF"),
        "wood_ao": 0.58,
        "roughness": 0.18,
        "metallic": 0.55,
    },
    "Cosmic": {
        "wood": ("#3A146B", "#7A36C9", "#C57BFF"),
        "worn": "#FF9BE5",
        "dark": ("#16072B", "#260F4A", "#38186B"),
        "iron": ("#6E24B8", "#C45BFF", "#FFA6EB"),
        "stud": ("#B84CE0", "#FF7AD9", "#FFFFFF"),
        "brass": ("#8F36D4", "#FF6BD0", "#FFE0F8"),
        "hemp": ("#4E2680", "#9A4EE0", "#EB9BFF"),
        "wood_ao": 0.64,
        "roughness": 0.22,
        "metallic": 0.62,
    },
}


def build_tier_crate_parts(tier_name):
    """Builds the chest geometry using onepiece.py's exact dimensions, painted with the tier palette."""
    pal = TIER_PALETTES[tier_name]
    op.MATS.clear()  # fresh materials per tier so colours never collide

    p = tier_name.lower()
    red = op.wood(f"{p}_chestw", chip=0.35, edge=0.2, tones=pal["wood"], worn=pal["worn"], ao=pal["wood_ao"])
    front = op.wood(f"{p}_chestf", decal=("chest_front", "x", -2.58, 0.7, 5.16, 3.05),
                    chip=0.35, edge=0.14, tones=pal["wood"], worn=pal["worn"], ao=pal["wood_ao"])
    right = op.wood(f"{p}_chestr", decal=("chest_side", "y", -2.48, 0.7, 4.96, 3.05),
                    chip=0.35, edge=0.14, tones=pal["wood"], worn=pal["worn"], ao=pal["wood_ao"])
    left = op.wood(f"{p}_chestl", decal=("chest_side", "-y", -2.48, 0.7, 4.96, 3.05),
                   chip=0.35, edge=0.14, tones=pal["wood"], worn=pal["worn"], ao=pal["wood_ao"])
    dark = op.wood(f"{p}_dark", pal["dark"], worn=pal["worn"], wear=0.35)
    fe = op.iron(f"{p}_cfe", *pal["iron"], ao=0.45)
    stud = op.iron(f"{p}_stud", *pal["stud"], ao=0.35)
    brass = op.iron(f"{p}_brass", *pal["brass"], ao=0.4)
    hemp = op.iron(f"{p}_hemp", *pal["hemp"], ao=0.65)

    M = op.M
    ALL4 = op.ALL4
    hx, hy = 3.2, 3.1

    c = [M(box((hx * 2 - 0.9, hy * 2 - 0.9, 5.8), (0, 0, 2.95), bevel=0), dark, "x")]
    op.crate_floor(c, hx, hy, red)
    # body: rails, posts, recessed plank panels
    op.frame_boards(c, hx, hy, 0.35, 0.7, 0.62, red, 0.07)
    op.frame_boards(c, hx, hy, 4.05, 0.6, 0.62, red, 0.07)
    for sx, sy in ALL4:
        c.append(M(box((0.62, 0.62, 3.1), (sx * (hx - 0.31), sy * (hy - 0.31), 2.2), bevel=0.06), red, "z"))
    bh = 3.05 / 4
    for i in range(4):
        for sy, mat in ((-1, front), (1, red)):
            c.append(M(box((5.2, 0.2, bh - 0.04), (0, sy * (hy - 0.3), 0.7 + bh * (i + 0.5)), bevel=0), mat, "x"))
    op.planks(c, "y", hx - 0.3, -2.48, 2.48, 0.7, 3.75, 5, right, th=0.2, bevel=0)
    op.planks(c, "y", -hx + 0.3, -2.48, 2.48, 0.7, 3.75, 5, left, th=0.2, bevel=0)
    # lid
    op.frame_boards(c, hx - 0.12, hy - 0.12, 4.8, 0.74, 0.5, red, 0.07)
    op.frame_boards(c, hx, hy, 5.66, 0.94, 0.66, red, 0.09)
    w = (hy - 0.66) * 2 / 5
    for i in range(5):
        c.append(M(box((hx * 2 - 1.3, w - 0.04, 0.2), (0, -hy + 0.66 + w * (i + 0.5), 5.94), bevel=0), red, "x"))
    # tier-plated corners: chest foot, chest rim, lid
    K = dict(mat=fe, th=0.18, bevel=0.04, rv=0.13, rsegs=5, corners=ALL4, steps=3, back_rivets=False, stud=stud)
    op.corner_plates(c, hx + 0.03, hy + 0.03, 0.0, 1, w=0.68, wide=1.35, tall=1.25, arm=0.6, **K)
    op.corner_plates(c, hx + 0.03, hy + 0.03, 4.34, -1, w=0.68, wide=1.3, tall=1.1, arm=0.55, **K)
    op.corner_plates(c, hx + 0.03, hy + 0.03, 6.2, -1, w=0.72, wide=1.4, tall=1.45, arm=0.65, **K)
    for sx, sy in ALL4:
        P = [(sx * (hx + 0.1 - u), sy * (hy + 0.1 - v)) for u, v in op.gusset(0.72, 1.45, 1.45, 0.72, 3)]
        if sx * sy < 0:
            P.reverse()
        c.append(M(prism(P, 0.18, (0, 0, 6.14), "white", 0.04), fe))
        for u, v in ((0.4, 1.2), (0.4, 0.4), (1.2, 0.4)):
            c.append(op.rivet((sx * (hx + 0.1 - u), sy * (hy + 0.1 - v), 6.23), "z", 0.13, stud, 5))
    # lock: plate on lid, plate on chest, ring & anchor
    import math
    y = -hy - 0.03
    for z0, z1 in ((4.42, 5.5), (3.5, 4.34)):
        c.append(M(box((1.4, 0.2, z1 - z0), (0, y, (z0 + z1) / 2), bevel=0.05), fe))
        for sx in (-1, 1):
            for z in (z0 + 0.2, z1 - 0.2):
                c.append(op.rivet((sx * 0.52, y - 0.1, z), "-y", 0.1, stud, 4))
    ring = [(math.sin(math.radians(a)) * 0.2, y - 0.24, 5.06 + math.cos(math.radians(a)) * 0.24)
            for a in range(0, 361, 45)]
    c.append(M(tube(ring, 0.07, segs=4), fe))
    op.anchor(c, y - 0.24, 4.92, 1.42, brass)
    # rope handles
    for s in (-1, 1):
        X = s * (hx - 0.16)
        for hy2 in (-0.95, 0.95):
            c.append(M(box((0.18, 0.8, 1.05), (X, hy2, 3.05), bevel=0.05), fe))
            for dy in (-0.25, 0.25):
                for dz in (-0.38, 0.38):
                    c.append(op.rivet((X + s * 0.09, hy2 + dy, 3.05 + dz), "x" if s > 0 else "-x", 0.08, stud, 4))
            loop = [(X + s * (0.05 + 0.32 * math.sin(math.radians(a))), hy2,
                     3.12 + 0.24 * math.cos(math.radians(a))) for a in range(0, 181, 45)]
            c.append(M(tube(loop, 0.08, segs=4), fe))
        pts = []
        for i in range(15):
            a = math.pi * i / 14
            pts.append((X + s * (0.3 + 0.06 * math.sin(a)), -0.95 * math.cos(a),
                        3.02 - 1.35 * math.sin(a) ** 0.8))
        op.rope(c, pts, 0.2, hemp, 3)
    return c


def setup_cycles(sc):
    sc.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "OPTIX"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = d.type == "OPTIX"
        sc.cycles.device = "GPU"
    except Exception:
        sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.view_settings.view_transform = "Standard"


def build_one(tier_name, save_blend=True):
    sc = kit.scene()
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    setup_cycles(sc)

    mesh_name = f"Op_Crate_{tier_name}"
    export_name = f"CA_OnePieceCrate_{tier_name}"
    crate = op.join(mesh_name, build_tier_crate_parts(tier_name))
    op.cull_hidden(crate, reach=0.2, keep_ground=True)
    op.shade(crate)
    mat = op.bake_texture(crate, 1024)
    pal = TIER_PALETTES[tier_name]
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = pal["roughness"]
    bsdf.inputs["Metallic"].default_value = pal["metallic"]
    op.set_mat(crate, mat)

    crate.data.transform(Matrix.Scale(op.CRATE_SCALE, 4) @ Matrix.Translation((0, 0, -op.CRATE_PIVOT)))
    crate.data.update()

    bpy.context.view_layer.update()
    glb_path = os.path.join(ROOT, "art", "export", export_name + ".glb")
    kit.export_glb([crate], glb_path)
    if save_blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "build", export_name + ".blend"))
    print("TIER_CRATE_STATS", tier_name, {"tris": kit.tris(crate), "glb": glb_path})
    return crate


def main():
    arg = sys.argv[-1] if "--" in sys.argv else "all"
    tiers = list(TIER_PALETTES.keys()) if arg == "all" else [arg]
    for t in tiers:
        if t not in TIER_PALETTES:
            raise SystemExit(f"Unknown tier '{t}'. Expected: Gold | Diamond | Cosmic | all")
        build_one(t)


if __name__ == "__main__":
    main()
