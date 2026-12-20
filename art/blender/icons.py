# Clawanime UI icon set (fwjelaa "glossy pointer" style): chunky beveled shapes, two-tone toon shading,
# white specular glint, thick navy outline, soft offset shadow. Renders 512x512 transparent PNGs to art/icons/.
# Run inside Blender: exec(open(r"<repo>/art/blender/icons.py").read())  -> builds scene "Icons" and renders all.
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix

# When exec'd, the caller sets ICONS_OUT; run as a file, renders land next to this script in ../icons
OUT = globals().get("ICONS_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "icons")
os.makedirs(OUT, exist_ok=True)

INK = (0x1C / 255, 0x24 / 255, 0x40 / 255)
SIZE = 512
OUTLINE_PX = 22


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i : i + 2], 16) / 255 for i in (0, 2, 4))


def srgb_to_lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


# ---------------------------------------------------------------- scene
def get_scene():
    sc = bpy.data.scenes.get("Icons") or bpy.data.scenes.new("Icons")
    for o in list(sc.collection.all_objects):
        bpy.data.objects.remove(o, do_unlink=True)
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x = sc.render.resolution_y = SIZE
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = bpy.data.worlds.get("IconsWorld") or bpy.data.worlds.new("IconsWorld")
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[1].default_value = 0.0
    sc.world = w

    cam_data = bpy.data.cameras.new("IconCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.85
    cam = bpy.data.objects.new("IconCam", cam_data)
    cam.location = (0, -10, 0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam

    sun_data = bpy.data.lights.new("IconSun", "SUN")
    sun_data.energy = 4.0
    sun_data.angle = math.radians(3)
    sun = bpy.data.objects.new("IconSun", sun_data)
    # light from top-left, in front
    # sun travels down-right and away from the camera: lit from the top-left front
    sun.rotation_euler = Vector((0.5, 0.75, -0.55)).normalized().to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(sun)
    return sc


# ---------------------------------------------------------------- toon material
def toon(name, base, shade, gloss=True):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    e = ramp.color_ramp.elements
    e[0].position = 0.0
    e[0].color = (*srgb_to_lin(hexc(shade)), 1)
    e[1].position = 0.32
    e[1].color = (*srgb_to_lin(hexc(base)), 1)
    nt.links.new(dif.outputs[0], s2r.inputs[0])
    nt.links.new(s2r.outputs[0], ramp.inputs[0])
    col = ramp.outputs[0]
    if gloss:
        gl = nt.nodes.new("ShaderNodeBsdfGlossy")
        gl.inputs["Roughness"].default_value = 0.18
        s2 = nt.nodes.new("ShaderNodeShaderToRGB")
        r2 = nt.nodes.new("ShaderNodeValToRGB")
        r2.color_ramp.interpolation = "CONSTANT"
        r2.color_ramp.elements[0].color = (0, 0, 0, 1)
        r2.color_ramp.elements[1].position = 0.55
        r2.color_ramp.elements[1].color = (1, 1, 1, 1)
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        nt.links.new(gl.outputs[0], s2.inputs[0])
        nt.links.new(s2.outputs[0], r2.inputs[0])
        nt.links.new(r2.outputs[0], mix.inputs[0])
        nt.links.new(ramp.outputs[0], mix.inputs[6])
        mix.inputs[7].default_value = (1, 1, 1, 1)
        col = mix.outputs[2]
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(col, em.inputs[0])
    nt.links.new(em.outputs[0], out.inputs[0])
    return m


def flat(name, color):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (*srgb_to_lin(hexc(color)), 1)
    nt.links.new(em.outputs[0], out.inputs[0])
    return m


# ---------------------------------------------------------------- shape helpers (front plane = XZ, depth = Y)
def link(sc, ob):
    sc.collection.objects.link(ob)
    return ob


def slab(sc, name, pts, depth, bevel, mat, y=0.0, res=3):
    """Extruded rounded slab from a 2D polygon (x, z) using a curve with bevel."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = depth
    cu.bevel_depth = bevel
    cu.bevel_resolution = res
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for p, (x, z) in zip(sp.points, pts):
        p.co = (x, z, 0, 1)
    sp.use_cyclic_u = True
    ob = bpy.data.objects.new(name, cu)
    ob.rotation_euler = (math.radians(90), 0, 0)  # curve XY -> world XZ
    ob.location = (0, y, 0)
    cu.materials.append(mat)
    return link(sc, ob)


def text(sc, name, body, size, mat, x=0.0, z=0.0, y=-0.3, depth=0.05, bevel=0.03):
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.extrude = depth
    cu.bevel_depth = bevel
    cu.bevel_resolution = 3
    font = next((f for f in bpy.data.fonts if "Bold" in f.name or "bold" in f.name), None)
    if font is None:
        for path in (r"C:\Windows\Fonts\arialbd.ttf", r"C:\Windows\Fonts\seguibl.ttf"):
            if os.path.exists(path):
                font = bpy.data.fonts.load(path, check_existing=True)
                break
    if font:
        cu.font = font
    ob = bpy.data.objects.new(name, cu)
    ob.rotation_euler = (math.radians(90), 0, 0)
    ob.location = (x, y, z)
    cu.materials.append(mat)
    return link(sc, ob)


def disc(sc, name, r, depth, mat, y=0.0, seg=64):
    pts = [(r * math.cos(t), r * math.sin(t)) for t in np.linspace(0, 2 * math.pi, seg, endpoint=False)]
    return slab(sc, name, pts, depth, min(0.12, depth * 0.9), mat, y=y, res=4)


def rounded_rect(w, h, r, seg=8):
    pts = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(seg + 1):
            a = math.radians(a0 + 90 * i / seg)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts


def star_pts(ro, ri, n=5, rot=90):
    pts = []
    for i in range(n * 2):
        r = ro if i % 2 == 0 else ri
        a = math.radians(rot + i * 180 / n)
        pts.append((r * math.cos(a), r * math.sin(a)))
    return pts


def faceted(sc, name, pts, height, depth, mat, apex=(0.0, 0.0)):
    """Polygon (x, z) with its front raised to an apex: each fan face takes its own toon tone."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    front = [bm.verts.new((x, 0.0, z)) for x, z in pts]
    back = [bm.verts.new((x, depth, z)) for x, z in pts]
    top = bm.verts.new((apex[0], -height, apex[1]))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], top))
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bm.faces.new(list(reversed(back)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    return link(sc, bpy.data.objects.new(name, me))


def ball(sc, name, r, loc, mat):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=r)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return link(sc, ob)


def tube(sc, name, pts3, radius, mat):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 6
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts3) - 1)
    for p, (x, y, z) in zip(sp.points, pts3):
        p.co = (x, y, z, 1)
    ob = bpy.data.objects.new(name, cu)
    cu.materials.append(mat)
    return link(sc, ob)


def group(sc, objs, rot_y_deg=0.0, tilt_x_deg=0.0, scale=1.0, offset=(0, 0), yaw_deg=0.0):
    """rot_y = in-plane roll (camera looks along +Y), yaw = turn around the vertical, tilt = nod."""
    root = bpy.data.objects.new("Root", None)
    link(sc, root)
    for o in objs:
        o.parent = root
    root.rotation_euler = (math.radians(tilt_x_deg), math.radians(rot_y_deg), math.radians(yaw_deg))
    root.scale = (scale, scale, scale)
    root.location = (offset[0], 0, offset[1])
    return root


# ---------------------------------------------------------------- icons
GOLD = ("#FFD84D", "#E8961C")
DARKGOLD = ("#E8A21F", "#B86A0A")


def icon_star(sc):
    m = toon("I_Gold", *GOLD)
    s = faceted(sc, "Star", star_pts(1.12, 0.52), 0.42, 0.18, m)
    return group(sc, [s], rot_y_deg=-12)


def icon_coin(sc):
    m = toon("I_Gold", *GOLD)
    m2 = toon("I_DarkGold", *DARKGOLD)
    c = disc(sc, "Coin", 0.98, 0.16, m)
    rim = disc(sc, "CoinInner", 0.72, 0.06, m2, y=-0.2)
    t = text(sc, "CoinSign", "$", 1.05, m, y=-0.36, z=-0.02)
    return group(sc, [c, rim, t], rot_y_deg=-12, tilt_x_deg=0)


def icon_cash(sc):
    g = toon("I_Green", "#5BE07A", "#22A04C")
    g2 = toon("I_GreenDark", "#2FB65A", "#1A7A3A")
    back = slab(sc, "NoteBack", rounded_rect(1.9, 1.08, 0.14), 0.06, 0.06, g2, y=0.25)
    back.location.x, back.location.z = 0.14, 0.16
    front = slab(sc, "Note", rounded_rect(1.9, 1.08, 0.14), 0.06, 0.06, g)
    front.location.x, front.location.z = -0.1, -0.1
    seal = disc(sc, "Seal", 0.36, 0.04, g2, y=-0.15)
    seal.location.x, seal.location.z = -0.1, -0.1
    t = text(sc, "Sign", "$", 0.56, g, x=-0.1, z=-0.12, y=-0.26)
    return group(sc, [back, front, seal, t], rot_y_deg=-8)


def icon_gem(sc):
    m = toon("I_Gem", "#7FE8FF", "#2A9BE0")
    me = bpy.data.meshes.new("Gem")
    bm = bmesh.new()
    n = 8
    top, crown, girdle, tip = 0.62, 0.42, 0.18, -1.0
    rt, rg = 0.55, 1.0
    vt = [bm.verts.new((rt * math.cos(2 * math.pi * i / n), rt * math.sin(2 * math.pi * i / n) * 0.5, top)) for i in range(n)]
    vg = [bm.verts.new((rg * math.cos(2 * math.pi * (i + 0.5) / n), rg * math.sin(2 * math.pi * (i + 0.5) / n) * 0.5, girdle)) for i in range(n)]
    vp = bm.verts.new((0, 0, tip))
    bm.faces.new(vt)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vt[i], vg[i], vt[j]))
        bm.faces.new((vg[i], vg[j], vt[j]))
        bm.faces.new((vg[j], vg[i], vp))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    ob = link(sc, bpy.data.objects.new("Gem", me))
    ob.location.z = 0.12
    return group(sc, [ob], yaw_deg=18, tilt_x_deg=-12, scale=1.12)


def icon_boost(sc):
    m = toon("I_Blue", "#7CC8FF", "#2F74E6")
    arrow = [(0, 1.08), (0.95, 0.06), (0.42, 0.06), (0.42, -1.0), (-0.42, -1.0), (-0.42, 0.06), (-0.95, 0.06)]
    a = faceted(sc, "Arrow", arrow, 0.38, 0.18, m, apex=(0.0, 0.1))
    return group(sc, [a], rot_y_deg=-14, offset=(0, -0.02))


def icon_crown(sc):
    m = toon("I_Gold", *GOLD)
    red = toon("I_Ruby", "#FF6B8B", "#D02A55")
    body = [(-1.0, -0.62), (1.0, -0.62), (1.05, 0.55), (0.52, 0.05), (0, 0.78), (-0.52, 0.05), (-1.05, 0.55)]
    b = slab(sc, "Crown", body, 0.16, 0.1, m)
    band = slab(sc, "Band", rounded_rect(2.0, 0.34, 0.1), 0.08, 0.06, toon("I_DarkGold", *DARKGOLD), y=-0.12)
    band.location.z = -0.46
    balls = [ball(sc, f"Tip{i}", 0.17, (x, -0.02, z), m) for i, (x, z) in enumerate(((-1.05, 0.6), (0, 0.84), (1.05, 0.6)))]
    gem = disc(sc, "Ruby", 0.17, 0.06, red, y=-0.26)
    gem.location.z = -0.46
    return group(sc, [b, band, gem, *balls], rot_y_deg=-10, offset=(0, -0.05), scale=0.88)


def icon_lock(sc):
    m = toon("I_Gold", *GOLD)
    steel = toon("I_Steel", "#E9EEF7", "#9AA8C2")
    ink = flat("I_Ink", "#1C2440")
    body = slab(sc, "LockBody", rounded_rect(1.6, 1.15, 0.22), 0.22, 0.12, m)
    body.location.z = -0.38
    arc = [(0.48 * math.cos(t), 0.0, 0.2 + 0.52 * math.sin(t)) for t in np.linspace(0, math.pi, 24)]
    arc = [(0.48, 0, -0.1)] + arc + [(-0.48, 0, -0.1)]
    sh = tube(sc, "Shackle", arc, 0.15, steel)
    hole = slab(sc, "Keyhole", [(-0.1, -0.35), (0.1, -0.35), (0.06, -0.05)] + [(0.16 * math.cos(t), 0.08 + 0.16 * math.sin(t)) for t in np.linspace(-0.3, math.pi + 0.3, 12)] + [(-0.06, -0.05)], 0.02, 0.0, ink, y=-0.4)
    hole.location.z = -0.38
    return group(sc, [body, sh, hole], rot_y_deg=-10, offset=(0, 0.08))


def _badge(sc, name, glyph_pts_list):
    g = toon("I_GreenBadge", "#6BEB8F", "#1FA552")
    white = toon("I_White", "#FFFFFF", "#C9D3E6")
    d = disc(sc, name, 1.0, 0.18, g)
    parts = [d]
    for i, pts in enumerate(glyph_pts_list):
        parts.append(slab(sc, f"{name}Glyph{i}", pts, 0.08, 0.06, white, y=-0.3))
    return group(sc, parts, rot_y_deg=-10)


def icon_check(sc):
    t = 0.21
    a, b, c = Vector((-0.5, 0.02)), Vector((-0.12, -0.38)), Vector((0.55, 0.42))
    def bar(p, q):
        d = (q - p).normalized()
        nrm = Vector((-d.y, d.x)) * t / 2
        return [tuple(p - d * 0.05 + nrm), tuple(q + d * 0.05 + nrm), tuple(q + d * 0.05 - nrm), tuple(p - d * 0.05 - nrm)]
    return _badge(sc, "Check", [bar(a, b), bar(b, c)])


def icon_plus(sc):
    return _badge(sc, "Plus", [rounded_rect(0.26, 1.1, 0.1), rounded_rect(1.1, 0.26, 0.1)])


def icon_close(sc):
    white = toon("I_White", "#FFFFFF", "#C9D3E6")
    bars = []
    for i, ang in enumerate((45, -45)):
        s = slab(sc, f"X{i}", rounded_rect(0.42, 2.0, 0.18), 0.14, 0.1, white)
        s.rotation_euler = (math.radians(90), math.radians(ang), 0)
        bars.append(s)
    return group(sc, bars, scale=0.92)


def icon_rebirth(sc):
    m = toon("I_Orange", "#FFC24D", "#F0711C")
    parts = []
    for k, (a0, a1) in enumerate(((20, 160), (200, 340))):
        arc = [(0.72 * math.cos(math.radians(t)), 0.0, 0.72 * math.sin(math.radians(t))) for t in np.linspace(a0, a1, 20)]
        parts.append(tube(sc, f"Arc{k}", arc, 0.2, m))
        # arrowhead at the arc end, pointing along the tangent
        end = math.radians(a1)
        tip_dir = Vector((-math.sin(end), math.cos(end)))
        base = Vector((0.72 * math.cos(end), 0.72 * math.sin(end)))
        nrm = Vector((math.cos(end), math.sin(end)))
        head = [tuple(base + nrm * 0.4), tuple(base + tip_dir * 0.46), tuple(base - nrm * 0.3)]
        parts.append(slab(sc, f"Head{k}", head, 0.14, 0.08, m, y=0.07))
    return group(sc, parts, rot_y_deg=-8, scale=0.86)


ICONS = {
    "star": icon_star,
    "coin": icon_coin,
    "cash": icon_cash,
    "gem": icon_gem,
    "boost": icon_boost,
    "crown": icon_crown,
    "lock": icon_lock,
    "check": icon_check,
    "plus": icon_plus,
    "close": icon_close,
    "rebirth": icon_rebirth,
}


# ---------------------------------------------------------------- outline + shadow (numpy, on the rendered PNG)
def _dilate(mask, r):
    out = mask.copy()
    for i in range(r):
        p = np.pad(out, 1)
        if i % 2 == 0:  # cross then square alternation -> near-circular growth
            out = np.maximum.reduce([p[1:-1, 1:-1], p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]])
        else:
            out = np.maximum.reduce([p[a : a + mask.shape[0], b : b + mask.shape[1]] for a in range(3) for b in range(3)])
    return out


def _blur(a, r=1):
    for _ in range(r):
        p = np.pad(a, 1, mode="edge")
        a = (p[1:-1, 1:-1] * 4 + p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 8
    return a


def finish_png(path):
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    alpha = px[..., 3]
    solid = (alpha > 0.5).astype(np.float32)
    ring = _blur(_dilate(solid, OUTLINE_PX), 2)
    shadow = np.zeros_like(ring)
    dx, dy = 10, -12  # down-right (image rows go bottom-up in Blender)
    shadow[max(0, dy) : h + min(0, dy), max(0, dx) : w + min(0, dx)] = ring[max(0, -dy) : h - max(0, dy), max(0, -dx) : w - max(0, dx)]
    shadow = _blur(shadow, 4) * 0.28
    ink = np.array(INK, dtype=np.float32)
    # layer: shadow (ink) < outline (ink) < render
    base_a = np.maximum(ring, shadow)
    base_rgb = np.broadcast_to(ink, (h, w, 3))
    a = alpha[..., None]
    out_rgb = px[..., :3] * a + base_rgb * (1 - a)
    out_a = alpha + base_a * (1 - alpha)
    out = np.dstack([out_rgb, out_a])
    img.pixels[:] = out.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render_all(names=None):
    sc = get_scene()
    win_scene = bpy.context.window.scene
    bpy.context.window.scene = sc
    try:
        for name, fn in ICONS.items():
            if names and name not in names:
                continue
            for o in list(sc.collection.all_objects):
                if o.type not in ("CAMERA", "LIGHT"):
                    bpy.data.objects.remove(o, do_unlink=True)
            fn(sc)
            path = os.path.join(OUT, f"icon_{name}.png")
            sc.render.filepath = path
            bpy.ops.render.render(write_still=True, scene=sc.name)
            finish_png(path)
            print("rendered", path)
    finally:
        bpy.context.window.scene = win_scene
