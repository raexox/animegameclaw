"""Clawanime art kit helpers for Blender (5.2). 1 Blender unit = 1 stud. Front of every model = -Y.

Pieces are built from primitives, each bevelled and painted with a flat vertex colour, then joined into one
mesh per module. Exported as GLB with vertex colours (set MeshPart.Color = white in Roblox, or a tint colour
for modules whose paint is white).

Load inside Blender:
    import sys; sys.path.append(r"C:/Users/rayfl/Downloads/Clawanime/art/blender")
    import importlib, kit; importlib.reload(kit)
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

PAL = {
    "ink": "#160F2B", "dusk": "#2D2852", "duskhi": "#4A437A", "white": "#FFFCF7", "tint": "#FFFFFF",
    "gold": "#FFD24A", "golddark": "#E89E20", "steel": "#E2E6F2", "chrome": "#B9C3D8",
    "sakura": "#FFAAD0", "sakuralight": "#FFD4E8", "lilac": "#C4B2FF", "paver": "#FFF3DE", "paveralt": "#F6E2C6",
    "grass": "#62CC56", "grassdark": "#4AB246", "earth": "#EDA56A", "earthdark": "#D98C55", "trunk": "#7A4E3E",
    "leaf": "#54BC5C", "red": "#FF5A6E", "torii": "#FF6078", "glassdark": "#2A3A66", "cream": "#FFF8EC",
    "skin": "#FFE0C4", "blush": "#FF9FB0", "eye": "#2A2350",
}
_SCENE = "ClawanimeKit"
_COLL = None


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def scene():
    """Work in a dedicated scene so the user's own scene is never touched."""
    global _COLL
    sc = bpy.data.scenes.get(_SCENE) or bpy.data.scenes.new(_SCENE)
    bpy.context.window.scene = sc
    sc.unit_settings.system = "NONE"
    sc.unit_settings.scale_length = 1.0
    return sc


def clear(prefix):
    for ob in list(bpy.data.objects):
        if ob.name.startswith(prefix):
            bpy.data.objects.remove(ob, do_unlink=True)


def _link(ob):
    bpy.context.scene.collection.objects.link(ob)


def _paint(ob, color):
    rgb = hex_rgb(PAL.get(color, color)) if isinstance(color, str) else color
    me = ob.data
    att = me.color_attributes.get("Col") or me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for d in att.data:
        d.color_srgb = (rgb[0], rgb[1], rgb[2], 1.0)
    me.color_attributes.active_color = att


def _new_from_bm(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    _link(ob)
    return ob


def _bevel(ob, width, segments=1, angle=40):
    if width <= 0:
        return
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > math.radians(angle)]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=width, segments=segments, profile=0.5, affect="EDGES",
                        clamp_overlap=True)
    bm.to_mesh(ob.data)
    bm.free()


def _place(ob, loc=(0, 0, 0), rot=(0, 0, 0)):
    m = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ \
        Matrix.Rotation(math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X")
    ob.data.transform(m)
    ob.data.update()


def box(size, loc=(0, 0, 0), color="white", bevel=0.12, rot=(0, 0, 0), name="box"):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    ob = _new_from_bm(name, bm)
    _bevel(ob, min(bevel, min(size) * 0.45))
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def rbox(size, radius, loc=(0, 0, 0), color="white", bevel=0.1, rot=(0, 0, 0), segs=3, name="rbox"):
    """Box with rounded vertical (Z) edges."""
    sx, sy, sz = size
    r = min(radius, sx / 2 - 1e-3, sy / 2 - 1e-3)
    pts = []
    for cx, cy, a0 in ((sx / 2 - r, sy / 2 - r, 0), (-sx / 2 + r, sy / 2 - r, 90), (-sx / 2 + r, -sy / 2 + r, 180),
                       (sx / 2 - r, -sy / 2 + r, 270)):
        for k in range(segs + 1):
            a = math.radians(a0 + 90 * k / segs)
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return prism(pts, sz, loc, color, bevel, rot, name)


def prism(pts2d, height, loc=(0, 0, 0), color="white", bevel=0.1, rot=(0, 0, 0), name="prism"):
    """Extrude a convex-or-simple 2D outline (XY, CCW) from z=-h/2 to h/2."""
    bm = bmesh.new()
    bot = [bm.verts.new((x, y, -height / 2)) for x, y in pts2d]
    top = [bm.verts.new((x, y, height / 2)) for x, y in pts2d]
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    n = len(pts2d)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_from_bm(name, bm)
    _bevel(ob, min(bevel, height * 0.45))
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def cyl(radius, depth, loc=(0, 0, 0), color="white", segs=16, bevel=0.08, rot=(0, 0, 0), r2=None, name="cyl"):
    """Z-axis cylinder (or cone/frustum with r2)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius,
                          radius2=radius if r2 is None else r2, depth=depth)
    ob = _new_from_bm(name, bm)
    _bevel(ob, min(bevel, depth * 0.4, radius * 0.4))
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def sphere(radius, loc=(0, 0, 0), color="white", scale=(1, 1, 1), subdiv=2, rot=(0, 0, 0), name="sph"):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    ob = _new_from_bm(name, bm)
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def uvsphere(radius, loc=(0, 0, 0), color="white", scale=(1, 1, 1), segs=16, rings=10, rot=(0, 0, 0),
             zmin=None, zmax=None, name="uvs"):
    """UV sphere, optionally cut to a z band (for hemispheres / domes). Cut faces are capped."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    if zmin is not None or zmax is not None:
        for plane_z, keep_above in ((zmin, True), (zmax, False)):
            if plane_z is None:
                continue
            geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
            res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, plane_z), plane_no=(0, 0, 1),
                                         clear_inner=keep_above, clear_outer=not keep_above)
            cut_edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            if cut_edges:
                bmesh.ops.holes_fill(bm, edges=cut_edges, sides=0)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_from_bm(name, bm)
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def torus(major, minor, loc=(0, 0, 0), color="white", segs=24, rsegs=8, rot=(0, 0, 0), name="tor"):
    bm = bmesh.new()
    for i in range(segs):
        a = 2 * math.pi * i / segs
        for j in range(rsegs):
            b = 2 * math.pi * j / rsegs
            r = major + minor * math.cos(b)
            bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b)))
    bm.verts.ensure_lookup_table()
    for i in range(segs):
        for j in range(rsegs):
            a = i * rsegs + j
            b = ((i + 1) % segs) * rsegs + j
            c = ((i + 1) % segs) * rsegs + (j + 1) % rsegs
            d = i * rsegs + (j + 1) % rsegs
            bm.faces.new((bm.verts[a], bm.verts[b], bm.verts[c], bm.verts[d]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_from_bm(name, bm)
    _place(ob, loc, rot)
    _paint(ob, color)
    return ob


def tube(points, radius, color="white", segs=8, name="tube"):
    """Swept circle along a polyline (for cables, fingers, branches)."""
    bm = bmesh.new()
    rings = []
    pts = [Vector(p) for p in points]
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        u = t.cross(up).normalized()
        w = t.cross(u).normalized()
        r = radius[i] if isinstance(radius, (list, tuple)) else radius
        rings.append([bm.verts.new(p + (u * math.cos(2 * math.pi * k / segs) + w * math.sin(2 * math.pi * k / segs)) * r)
                      for k in range(segs)])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _new_from_bm(name, bm)
    _paint(ob, color)
    return ob


def join(name, parts, smooth_angle=35):
    """Join parts into one mesh object with one white vertex-colour material."""
    parts = [p for p in parts if p is not None]
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    old = bpy.data.objects.get(name)
    if old and old != ob:
        bpy.data.objects.remove(old, do_unlink=True)
    ob.name = name
    ob.data.name = name
    me = ob.data
    for poly in me.polygons:
        poly.use_smooth = True
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(smooth_angle))
    except Exception:
        pass
    mat = bpy.data.materials.get("CA_VertexColor") or bpy.data.materials.new("CA_VertexColor")
    mat.use_backface_culling = True
    mat.use_nodes = True
    nt = mat.node_tree
    if not any(n.type == "VERTEX_COLOR" for n in nt.nodes):
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.55
    me.materials.clear()
    me.materials.append(mat)
    return ob


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def bounds(ob):
    pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def export_glb(objs, path):
    """One GLB holding several named meshes (each becomes a MeshPart). 1 unit = 1 stud."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, use_active_scene=True,
                              export_apply=True,
                              export_yup=True, export_normals=True, export_vertex_color="ACTIVE",
                              export_draco_mesh_compression_enable=False, export_materials="EXPORT")
    # Sidecar: each mesh's bbox centre (Blender coords). Roblox centres a MeshPart on its bbox, so Studio
    # needs this to put the pivot back on the Blender origin (see art/README.md).
    import json
    side = {o.name: [round(v, 4) for v in ((bounds(o)[0] + bounds(o)[1]) / 2)] for o in objs}
    with open(path[:-4] + ".json", "w") as f:
        json.dump(side, f, indent=1)
    return path
