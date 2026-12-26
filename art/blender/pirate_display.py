"""Run Blender in background with --factory-startup --python art/blender/pirate_display.py.

One stud per unit. The bottom centre is the slot pivot, with the front at -Y.
"""
from pathlib import Path
import sys

import bpy
import bmesh

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART / "blender"))
import kit


# Inset atlas regions in design coordinates, measured from the top left.
RECT = {
    "mural": (4, 4, 508, 1020),
    "exterior": (518, 7, 1018, 1017),
    "waves": (1032, 259, 1528, 491),
    "planks": (1032, 506, 1528, 739),
    "grain": (1032, 589, 1528, 655),
    "gold": (1032, 754, 1528, 854),
    "steel": (1032, 877, 1528, 1013),
    "roof": (1542, 6, 2042, 506),
    "ceiling": (1542, 518, 2042, 1018),
}


def paint(obj, pattern, upright=False):
    """Project solid trim by dominant axis. Map each broad platform panel separately."""
    mesh = obj.data
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    lo, hi = kit.bounds(obj)
    for face in mesh.polygons:
        normal = face.normal
        axis = max(range(3), key=lambda i: abs(normal[i]))
        horizontal, vertical = [(1, 2), (0, 2), (0, 1)][axis]
        region = pattern
        # Leave the fascia and bevels on the narrow horizontal grain strip.
        if pattern in ("roof", "ceiling"):
            outward = 1 if pattern == "roof" else -1
            if normal.z * outward < .99:
                region = "grain"
        if pattern == "mural" and axis == 1 and normal.y > 0:
            region = "exterior"
        if (pattern == "mural" or pattern.startswith("crest")) and axis != 1:
            region = "grain"
        if pattern == "waves" and axis == 2:
            region = "planks"
        left, top, right, bottom = RECT[region]
        x0, x1 = lo[horizontal], hi[horizontal]
        if region == "waves":
            xs = [mesh.vertices[i].co[horizontal] for i in face.vertices]
            x0, x1 = min(xs), max(xs)
            if x1 - x0 < 1:
                left, right = 1220, 1355
        for loop in face.loop_indices:
            p = mesh.vertices[mesh.loops[loop].vertex_index].co
            u = (p[horizontal] - x0) / max(0.00001, x1 - x0)
            v = (p[vertical] - lo[vertical]) / (hi[vertical] - lo[vertical])
            if (axis == 1 and normal.y > 0) or (axis == 0 and normal.x < 0):
                u = 1 - u
            if upright:
                u, v = v, u
            uv.data[loop].uv = ((left + u * (right-left)) / 2048,
                                1 - (bottom + v * (top-bottom)) / 1024)
    mesh.color_attributes.remove(mesh.color_attributes["Col"])
    return obj


def build():
    body, iron, glass, light = [], [], [], []

    def wood(size, at, texture="grain", bevel=.035, upright=False):
        body.append(paint(kit.box(size, at, bevel=bevel), texture, upright))

    def steel(size, at):
        iron.append(kit.box(size, at, "tint", bevel=.045))

    def stud(at, rot, radius=.064):
        body.append(paint(kit.cyl(radius, .056, at, segs=7, bevel=0, rot=rot), "gold"))

    # Separate rails frame the inset wooden fascia and the glass edge.
    wood((5.44, 4.94, .49), (0, 0, .355), "planks", .055)
    wood((5.34, 4.84, .075), (0, 0, .625), "planks", .018)
    for z, pattern in ((9.02, "ceiling"), (10.28, "roof")):
        wood((5.47, 4.97, .295), (0, 0, z), pattern, bevel=.045)
    wood((5.31, 4.78, 1.02), (0, 0, 9.65), "planks")
    # Expand only the wood flanking the gold emblem, keeping the skull round.
    for a, b, start, end in [(-2.41, -.57, 1032, 1141), (-.57, .57, 1141, 1419),
                             (.57, 2.41, 1419, 1528)]:
        key = f"crest{start}"
        RECT[key] = (start, 7, end, 243)
        wood((b-a, .08, .99), ((a+b)/2, -2.407, 9.65), key, 0)

    # Painted inside and outside back, with full-height posts only at the rear.
    wood((4.63, .21, 8.24), (0, 2.246, 4.76), "mural", .012)
    # The rail sits proud of the rear planks. Only the T plates take the tier tint.
    rail_z = 4.81
    wood((4.82, .166, .465), (0, 2.407, rail_z), bevel=.032)
    bracket = [(0, -.60), (.34, -.60), (.34, -.21), (.78, -.21),
               (.78, .21), (.34, .21), (.34, .60), (0, .60)]
    for sx in (-1, 1):
        iron.append(kit.prism([(-sx*x, z) for x, z in bracket], .103,
                              (sx*2.674, 2.522, rail_z), "tint", .025, (90, 0, 0)))
        for dz in (-.403, 0, .403):
            stud((sx*2.507, 2.576, rail_z+dz), (90, 0, 0))
        stud((sx*2.096, 2.576, rail_z), (90, 0, 0))
        for direction in (-1, 1):
            ear = [(-sx*a, direction*b) for a, b in
                   [(0, 0), (.38, 0), (.38, .12), (.23, .24), (.12, .34), (0, .34)]]
            body.append(paint(kit.prism(ear, .084, (sx*2.37, 2.48, rail_z+.17*direction),
                                        bevel=.012, rot=(90, 0, 0)), "gold"))
            stud((sx*2.20, 2.524, rail_z+.345*direction), (90, 0, 0), .043)
        # The taller top and bottom straps wrap around the rear posts.
        for z in (1.055, 8.515):
            steel((.13, .55, .74), (sx*2.71, 2.235, z))
            stud((sx*2.778, 2.195, z), (0, 90, 0))
        wood((.435, .415, 8.35), (sx*2.49, 2.235, 4.77), upright=True)
        wood((.071, .071, 8.3), (sx*2.498, -2.255, 4.76), "steel", .012, True)
        glass.append(kit.box((.033, 4.345, 8.28), (sx*2.5, -.075, 4.76), "#B9EBFA", 0))
    glass.append(kit.box((4.97, .033, 8.28), (0, -2.255, 4.76), "#C6EFFF", 0))

    # Scalloped brass angle plates sit over the glass on both sides of each corner.
    profile = [(0, 0), (.69, 0), (.69, .135), (.625, .225), (.455, .255),
               (.355, .31), (.29, .4), (.245, .61), (.17, .69), (0, .69)]
    for sx in (-1, 1):
        for sy in (-1, 1):
            wood((.46, .46, 1.1), (sx*2.481, sy*2.22, 9.65), upright=True)
            for z, height in ((.37, .74), (9.02, .37), (10.315, .37)):
                steel((.88, .8, height), (sx*2.414, sy*2.203, z))
                for h in ((.20, .54) if z == .37 else (z,)):
                    for dx in (-.225, .225):
                        stud((sx*(2.414+dx), sy*2.606, h), (90, 0, 0))
                        stud((sx*2.857, sy*(2.203+dx*.85), h), (0, 90, 0))
            for z, sz in ((.678, 1), (8.882, -1)):
                x, y = sx*2.545, sy*(2.305 if sy < 0 else 2.47)
                for axis in (0, 1):
                    side = sx if axis == 0 else sy
                    pts = [(-side*(a-.045), sz*b) for a, b in profile]
                    rot = (90, 0, 90*axis)
                    loc = (x, y, z)
                    body.append(paint(kit.prism(pts, .106, loc, bevel=0, rot=rot), "gold"))
                    # Smaller brass tabs frame the front and side fascia boards.
                    tab = [(-side*a*.64, sz*b*.64) for a, b in profile]
                    pos = (sx*2.27, sy*2.454, 9.65-.47*sz) if axis == 0 else (
                        sx*2.67, sy*2.015, 9.65-.47*sz)
                    body.append(paint(kit.prism(tab, .053, pos, bevel=0, rot=rot), "gold"))
                    for a, b in ((.185, .182), (.53, .106), (.106, .53)):
                        at = (x-sx*a, y+sy*.056, z+sz*b) if axis == 0 else (
                            x+sx*.056, y-sy*a, z+sz*b)
                        r = .079 if a == .185 else .038
                        body.append(paint(kit.cyl(r, .022, at, segs=7, bevel=0, rot=rot), "steel"))
                        if r > .05:
                            stud(at, rot, .057)

    # A clipped-square dais has room for the circular chibi stand, radius 1.58.
    def octagon(x, y):
        d = .59
        return [(-x+d, -y), (x-d, -y), (x, -y+d), (x, y-d),
                (x-d, y), (-x+d, y), (-x, y-d), (-x, -y+d)]

    for z in (.775, 1.805):
        iron.append(kit.prism(octagon(2.12, 1.918), .21, (0, 0, z), "tint", .032))
        for s in (-1, 1):
            for d in (-1, 0, 1):
                stud((d*1.32, s*1.92, z), (90, 0, 0), .042)
                stud((s*2.12, d*1.136, z), (0, 90, 0), .042)
    outline = octagon(2.054, 1.855)
    body.append(paint(kit.prism(outline, .89, (0, 0, 1.29), bevel=0), "waves"))
    for x, y in outline:
        body.append(paint(kit.cyl(.071, .87, (x, y, 1.29), segs=8, bevel=0), "gold"))
    body.append(paint(kit.prism(octagon(1.98, 1.795), .066, (0, 0, 1.907),
                                 bevel=.018), "planks"))
    body.append(paint(kit.torus(1.68, .062, (0, 0, 1.924), segs=56, rsegs=6), "gold"))
    # Brass bezel with a warm inset lens, lit independently of the case tint.
    for radius, depth, z, material in ((.79, .088, 8.843, "steel"), (.714, .113, 8.796, "gold")):
        body.append(paint(kit.cyl(radius, depth, (0, 0, z), segs=32, bevel=.03), material))
    light.append(kit.cyl(.578, .066, (0, 0, 8.735), "tint", segs=32, bevel=.025))
    parts = [kit.join("PirateShowcase"+name, items) for name, items in
             (("Body", body), ("Trim", iron), ("Glass", glass), ("Lamp", light))]
    for ob in parts:
        ob.modifiers.clear()
        for face in ob.data.polygons:
            face.use_smooth = False
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        assert all(e.is_manifold for e in bm.edges)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(ob.data)
        bm.free()
        assert kit.tris(ob) <= 20000
        print(ob.name, kit.tris(ob), kit.bounds(ob))
    mat = bpy.data.materials.new("PirateDisplayPaint")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(str(ART / "textures/onepiece/PirateDisplay.png"))
    tex.image.pack()
    tex.location = (-360, 280)
    mat.node_tree.links.new(tex.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
    parts[0].data.materials.clear()
    parts[0].data.materials.append(mat)
    return parts


if __name__ == "__main__":
    assert bpy.app.background, "Run as a background export in a fresh Blender process"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces = build()
    bpy.context.view_layer.update()
    kit.export_glb(pieces, str(ART / "export/CA_PirateDisplay.glb"))
    build_dir = ART.parent / "build"
    build_dir.mkdir(exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(build_dir / "PirateDisplay.blend"))
