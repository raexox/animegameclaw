"""One Piece ("Grand Crew") claw machine, prize chest and figure display case, from the user's reference pictures.
Paint first (onepiece_paint.py), then run headless, one model per process (they can run side by side):
    blender -b --factory-startup -P art/blender/onepiece.py -- machine   -> art/export/CA_OnePieceMachine.glb
    blender -b --factory-startup -P art/blender/onepiece.py -- crate     -> art/export/CA_OnePieceCrate.glb
    blender -b --factory-startup -P art/blender/onepiece.py -- case      -> art/export/CA_OnePieceCase.glb

Origins: cabinet = bottom centre (same play volume as cabinet.py: bed top 4.25, glass 4.2..11.8). Crate (the chest in
the claw machine) = the claw hang point, CRATE_PIVOT above its base (ArtConfig.Rosters.OnePiece mirrors it).
Case (the glass box a placed figure stands in) = bottom centre; its pedestal top is ArtConfig's CaseFigureY.
Op_CabBody / Op_CabFrame / Op_Crate / Op_CaseBody carry baked colour textures. Op_CabIron / Op_CaseIron are
vertex-coloured light grey so the game tints them (tier / case level). Op_ChuteBox / Op_CaseGlass are clear panes."""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kit  # noqa: E402
from kit import box, cyl, prism, sphere, tube, uvsphere  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
TEX = os.path.join(ROOT, "art", "textures", "onepiece")
CRATE_SCALE = 0.2  # crate is modelled 5x oversize so bevel/AO radii behave
CRATE_PIVOT = 3.5  # above the crate base, in oversize units (0.7 studs, same as a capsule)
RNG = random.Random(11)
MATS = {}


# ---------------------------------------------------------------- materials
def lin(h):
    return tuple(((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4) for v in kit.hex_rgb(h)) + (1.0,)


class Nodes:
    """Tiny shader-graph helper: every method returns an output socket."""

    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.t = self.mat.node_tree
        self.t.nodes.clear()

    def n(self, kind, **props):
        node = self.t.nodes.new("ShaderNode" + kind)
        for k, v in props.items():
            setattr(node, k, v)
        return node

    def put(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.t.links.new(v, sock)
        else:
            sock.default_value = v

    def math(self, op, a, b=0.0, clamp=False):
        m = self.n("Math", operation=op, use_clamp=clamp)
        self.put(m.inputs[0], a)
        self.put(m.inputs[1], b)
        return m.outputs[0]

    def vmul(self, v, s):
        m = self.n("VectorMath", operation="MULTIPLY")
        self.put(m.inputs[0], v)
        self.put(m.inputs[1], s)
        return m.outputs[0]

    def noise(self, vec, detail=4.0, rough=0.6):
        m = self.n("TexNoise")
        self.put(m.inputs["Vector"], vec)
        self.put(m.inputs["Scale"], 1.0)
        self.put(m.inputs["Detail"], detail)
        self.put(m.inputs["Roughness"], rough)
        return next(o for o in m.outputs if o.type == "VALUE")

    def step(self, v, lo, hi):
        """Smoothstep; lo > hi gives a falling edge."""
        m = self.n("MapRange", interpolation_type="SMOOTHSTEP", clamp=True)
        self.put(m.inputs[0], v)
        self.put(m.inputs[1], min(lo, hi))
        self.put(m.inputs[2], max(lo, hi))
        if lo > hi:
            return self.math("SUBTRACT", 1.0, m.outputs[0])
        return m.outputs[0]

    def ramp(self, v, stops):
        m = self.n("ValToRGB")
        cr = m.color_ramp
        while len(cr.elements) < len(stops):
            cr.elements.new(0.5)
        for e, (pos, col) in zip(cr.elements, stops):
            e.position, e.color = pos, lin(col)
        self.put(m.inputs[0], v)
        return m.outputs[0]

    def mix(self, fac, a, b, mode="MIX"):
        m = self.n("MixRGB", blend_type=mode)
        self.put(m.inputs[0], fac)
        self.put(m.inputs[1], a)
        self.put(m.inputs[2], b)
        return m.outputs[0]

    def attr(self, name):
        return self.n("Attribute", attribute_type="GEOMETRY", attribute_name=name)

    def edge(self, radius):
        """0 on flat faces, towards 1 on convex and concave edges."""
        bv = self.n("Bevel", samples=4)
        self.put(bv.inputs["Radius"], radius)
        geo = self.n("NewGeometry")
        d = self.n("VectorMath", operation="DOT_PRODUCT")
        self.put(d.inputs[0], bv.outputs[0])
        self.put(d.inputs[1], geo.outputs["Normal"])
        return self.math("SUBTRACT", 1.0, d.outputs["Value"], True)

    def ao(self, dist, floor):
        a = self.n("AmbientOcclusion", samples=6)
        self.put(a.inputs["Distance"], dist)
        return self.math("ADD", self.math("MULTIPLY", self.math("POWER", a.outputs["AO"], 1.2), 1 - floor), floor)

    def finish(self, col, ao):
        comb = self.n("CombineColor")
        for i in range(3):
            self.put(comb.inputs[i], ao)
        out = self.mix(1.0, col, comb.outputs[0], "MULTIPLY")
        em = self.n("Emission")
        self.put(em.inputs[0], out)
        o = self.n("OutputMaterial")
        self.t.links.new(em.outputs[0], o.inputs[0])
        return self.mat

    def decal(self, img, axis, u0, v0, w, h, dv=0.0):
        """Project a PNG along an axis. axis: 'x' (front, u=+X), 'y' (right side, u=+Y), '-y' (left side, u=-Y)."""
        geo = self.n("NewGeometry")
        sep = self.n("SeparateXYZ")
        self.put(sep.inputs[0], geo.outputs["Position"])
        u = self.math("DIVIDE", self.math("SUBTRACT", sep.outputs[0 if axis == "x" else 1], u0), w)
        if axis == "-y":
            u = self.math("SUBTRACT", 1.0, u)
        v = self.math("ADD", self.math("DIVIDE", self.math("SUBTRACT", sep.outputs[2], v0), h), dv)
        c = self.n("CombineXYZ")
        self.put(c.inputs[0], u)
        self.put(c.inputs[1], v)
        im = self.n("TexImage", extension="CLIP", interpolation="Cubic")
        im.image = bpy.data.images.load(os.path.join(TEX, img + ".png"), check_existing=True)
        self.put(im.inputs[0], c.outputs[0])
        return im.outputs["Color"], im.outputs["Alpha"]


REDS = ("#842824", "#C04A3E", "#D9695A")  # a touch light: the game's lighting deepens them
CHEST = ("#7A221F", "#B03E35", "#C95A4C")
TANS = ("#5A4030", "#7E5E45", "#9A7857")


def wood(name, tones=REDS, worn="#B98A58", decal=None, carve=None, wear=1.0, ao=0.75, chip=0.62, edge=0.09):
    """Painted planks: grain follows each part's long axis (the 'grain' attribute), chipped at the edges."""
    if name in MATS:
        return MATS[name]
    N = Nodes("OP_" + name)
    g = N.attr("grain").outputs["Vector"]
    streak = N.noise(N.vmul(g, (0.35, 5, 5)), 6, 0.65)
    fibre = N.noise(N.vmul(g, (0.9, 26, 26)), 3, 0.5)
    blotch = N.noise(N.vmul(g, (0.6, 1.1, 1.1)), 5, 0.6)
    col = N.ramp(streak, [(0.3, tones[0]), (0.47, tones[1]), (0.72, tones[2])])
    tone = N.attr("tone").outputs["Fac"]
    col = N.mix(0.5, col, N.ramp(tone, [(0.0, tones[0]), (0.5, tones[1]), (1.0, tones[2])]))
    if carve:
        _, a0 = N.decal(*carve)
        _, a1 = N.decal(*carve, dv=0.022)
        col = N.mix(N.math("MULTIPLY", N.math("SUBTRACT", a1, a0, True), 0.75), col, lin("#E8735C"))
        col = N.mix(N.math("MULTIPLY", a0, 0.88), col, lin("#4A0D12"))
    chips = N.math("MULTIPLY", N.step(streak, 0.6, 0.68), N.step(blotch, 0.5, 0.62))
    if decal:
        dc, da = N.decal(*decal)
        keep = N.math("SUBTRACT", 1.0, N.math("MULTIPLY", chips, 0.55))
        col = N.mix(N.math("MULTIPLY", da, keep), col, dc)
    # fibre lines darken paint and artwork alike
    col = N.mix(N.math("MULTIPLY", N.step(fibre, 0.56, 0.7), 0.34), col, lin(tones[0]))
    col = N.mix(N.math("MULTIPLY", N.step(fibre, 0.45, 0.3), 0.12), col, lin("#FFD9C0"))
    e = N.edge(edge)
    chipped = N.step(N.math("ADD", N.math("MULTIPLY", e, 2.2), N.math("MULTIPLY", blotch, 0.9)), chip, chip + 0.24)
    mask = N.math("MULTIPLY", chipped, N.step(e, 0.015, 0.08))
    if not decal:
        mask = N.math("MAXIMUM", mask, N.math("MULTIPLY", chips, 0.5))
    col = N.mix(N.math("MULTIPLY", mask, 0.85 * wear), col, lin(worn))
    MATS[name] = N.finish(col, N.ao(1.1, 1 - ao))
    return MATS[name]


def iron(name, dark, base, light, ao=0.6):
    """Mottled metal with bright worn edges."""
    if name in MATS:
        return MATS[name]
    N = Nodes("OP_" + name)
    geo = N.n("NewGeometry").outputs["Position"]
    m = N.noise(N.vmul(geo, (1.6, 1.6, 1.6)), 6, 0.65)
    col = N.ramp(m, [(0.32, dark), (0.5, base), (0.75, base)])
    col = N.mix(N.math("MULTIPLY", N.step(N.edge(0.07), 0.03, 0.2), 0.8), col, lin(light))
    MATS[name] = N.finish(col, N.ao(0.7, 1 - ao))
    return MATS[name]


def flat(name, color, light=None):
    return iron(name, color, color, light or color)


def glow(name, color):
    if name not in MATS:
        N = Nodes("OP_" + name)
        MATS[name] = N.finish(N.mix(0.0, lin(color), lin(color)), 1.0)
    return MATS[name]


# ---------------------------------------------------------------- part helpers
def M(ob, mat, axis=None):
    """Assign a material and store the wood grain frame: long axis first, random offset per part."""
    me = ob.data
    me.materials.clear()
    me.materials.append(mat)
    for a in list(me.color_attributes):
        me.color_attributes.remove(a)
    cs = [v.co for v in me.vertices]
    size = [max(c[i] for c in cs) - min(c[i] for c in cs) for i in range(3)]
    a = "xyz".index(axis) if axis else size.index(max(size))
    order = [a] + [i for i in range(3) if i != a]
    off = [RNG.uniform(-60, 60) for _ in range(3)]
    tv = RNG.uniform(0.2, 0.85)
    vals = [[v.co[order[j]] + off[j] for j in range(3)] for v in me.vertices]
    me.attributes.new("grain", "FLOAT_VECTOR", "POINT")
    me.attributes.new("tone", "FLOAT", "POINT")
    for i, v in enumerate(vals):
        me.attributes["grain"].data[i].vector = v
        me.attributes["tone"].data[i].value = tv
    return ob


def rivet(loc, d, r, mat, segs=8):
    """Domed stud on a face; d = outward axis like '-y'."""
    rot = {"-y": (90, 0, 0), "y": (-90, 0, 0), "x": (0, 90, 0), "-x": (0, -90, 0), "z": (0, 0, 0)}[d]
    if segs < 8:
        return M(cyl(r, r * 0.7, loc, "white", segs=segs, bevel=0, rot=rot, r2=r * 0.55), mat)
    return M(uvsphere(r, loc, "white", segs=segs, rings=6, zmin=0.0, rot=rot, scale=(1, 1, 0.65)), mat)


def gusset(w, wide, tall, arm, steps):
    """L outline in (u, v): post leg w wide and `tall` high, rail arm `wide` long and `arm` high, with a concave
    quarter curve between them. u runs inwards from the corner, v away from the rail."""
    r = min(wide - w, tall - arm)
    pts = [(0, 0), (wide, 0), (wide, arm), (w + r, arm)]
    for i in range(1, steps):
        a = math.radians(90 * i / steps)
        pts.append((w + r - r * math.sin(a), arm + r - r * math.cos(a)))
    out = pts + [(w, arm + r), (w, tall), (0, tall)]
    return [p for i, p in enumerate(out) if i == 0 or math.dist(p, out[i - 1]) > 1e-4]


def corner_plates(parts, hx, hy, z, up, mat, w, wide, tall, arm, th, bevel, rv, rsegs, corners, steps=6, back_rivets=True, stud=None):
    """Riveted brackets wrapping the vertical corners of a hx/hy box. z = rail edge, up = +1/-1 growth direction."""
    for sx, sy in corners:
        for face in ("f", "s"):
            pts = gusset(w, wide, tall, arm, steps)
            if face == "f":  # plate on the front/back face
                P = [(sx * (hx - u), z + up * v) for u, v in pts]
                rot, loc, d = (90, 0, 0), (0, sy * hy, 0), "-y" if sy < 0 else "y"
            else:
                P = [(sy * (hy - u), z + up * v) for u, v in pts]
                rot, loc, d = (90, 0, 90), (sx * hx, 0, 0), "x" if sx > 0 else "-x"
            if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(P, P[1:] + P[:1])) < 0:
                P.reverse()
            parts.append(M(prism(P, th, loc, "white", bevel, rot), mat))
            if sy > 0 and not back_rivets:
                continue
            for u, v in ((w * 0.5, tall - w * 0.45), (w * 0.5, arm * 0.5), (wide - w * 0.4, arm * 0.5)):
                zz = z + up * v
                p = (sx * (hx - u), sy * (hy + th / 2), zz) if face == "f" else (sx * (hx + th / 2), sy * (hy - u), zz)
                parts.append(rivet(p, d, rv, stud or mat, rsegs))


def straw_hat(parts, x, y, z, r):
    st = iron("straw", "#C98A1E", "#EDB33A", "#FFDD80")
    red = flat("hatband", "#B3241F", "#D9463A")
    parts.append(M(uvsphere(r * 0.58, (x, y, z), "white", segs=16, rings=10, zmin=0.0, scale=(1, 1, 0.95)), st))
    parts.append(M(cyl(r * 0.6, r * 0.2, (x, y, z + r * 0.12), "white", segs=18, bevel=0), red))
    parts.append(M(cyl(r, r * 0.12, (x, y, z), "white", segs=20, bevel=r * 0.05), st))


def squash(ob, loc, sy):
    ob.data.transform(Matrix.Translation(Vector(loc)) @ Matrix.Diagonal((1, sy, 1, 1)))
    return ob


def skull3d(parts, cx, cy, cz, s):
    """Carved golden straw-hat skull over crossed bones, facing -Y. s = half height."""
    g = iron("gold", "#8A6230", "#C99B52", "#F3D592", ao=0.85)
    band = flat("goldband", "#A8322A", "#CF5A48")
    hole = flat("socket", "#2A170F")

    def P(x, y, z):
        return cx + x * s, cy + y * s, cz + z * s

    for sx in (-1, 1):
        a, b = P(-0.98 * sx, 0.05, 0.92), P(0.98 * sx, 0.05, -0.92)
        parts.append(M(tube([a, b], 0.12 * s, segs=8), g))
        for (x, y, z), sg in ((a, 1), (b, -1)):
            for ox, oz in ((-0.13 * sx * sg, -0.02 * sg), (0.05 * sx * sg, 0.12 * sg)):
                parts.append(M(sphere(0.17 * s, (x + ox * s, y, z + oz * s), subdiv=2), g))
    parts.append(M(sphere(0.62 * s, P(0, -0.1, 0.05), scale=(1, 0.62, 0.88), subdiv=3), g))
    parts.append(M(box((0.82 * s, 0.5 * s, 0.62 * s), P(0, -0.16, -0.58), bevel=0.14 * s), g))
    for sx in (-1, 1):
        parts.append(M(sphere(0.2 * s, P(sx * 0.27, -0.42, -0.02), scale=(1, 0.5, 1), subdiv=2), hole))
    parts.append(M(sphere(0.075 * s, P(0, -0.47, -0.22), scale=(1, 0.5, 1.2), subdiv=1), hole))
    for x in (-0.27, -0.09, 0.09, 0.27):  # two rows of teeth
        for z in (-0.47, -0.67):
            parts.append(M(box((0.16 * s, 0.1 * s, 0.18 * s), P(x, -0.42, z), bevel=0.035 * s), g))
    parts.append(M(box((0.72 * s, 0.06 * s, 0.42 * s), P(0, -0.395, -0.57), bevel=0), hole))
    # hat
    parts.append(M(uvsphere(0.6 * s, P(0, -0.1, 0.42), segs=20, rings=12, zmin=0.0, scale=(1, 0.75, 0.95)), g))
    parts.append(M(squash(cyl(0.615 * s, 0.17 * s, segs=22, bevel=0), P(0, -0.1, 0.5), 0.77), band))
    parts.append(M(squash(cyl(1.0 * s, 0.1 * s, segs=26, bevel=0.04 * s), P(0, -0.12, 0.4), 0.62), g))


def planks(parts, axis, fixed, lo, hi, z0, z1, n, mat, th=0.22, gap=0.05, bevel=0.03):
    """Row of vertical boards from lo to hi. axis 'x' = boards side by side along X at y=fixed."""
    w = (hi - lo) / n
    for i in range(n):
        c = lo + w * (i + 0.5)
        size = (w - gap, th, z1 - z0) if axis == "x" else (th, w - gap, z1 - z0)
        loc = (c, fixed, (z0 + z1) / 2) if axis == "x" else (fixed, c, (z0 + z1) / 2)
        parts.append(M(box(size, loc, bevel=bevel), mat, "z"))


def frame_boards(parts, hx, hy, z, h, t, mat, bevel):
    """Rectangular ring of four boards, outer half sizes hx/hy."""
    for s in (-1, 1):
        parts.append(M(box((hx * 2, t, h), (0, s * (hy - t / 2), z), bevel=bevel), mat, "x"))
        parts.append(M(box((t, hy * 2 - t * 2, h), (s * (hx - t / 2), 0, z), bevel=bevel), mat, "y"))


ALL4 = [(-1, -1), (1, -1), (-1, 1), (1, 1)]


# ---------------------------------------------------------------- models
def build_cabinet():
    red = wood("red")
    dark = wood("dark", ("#241210", "#3A1E19", "#4C2A22"), worn="#6B4632", wear=0.4)
    floor = wood("floor", TANS, worn="#B08E68", wear=0.5)
    front = wood("front", decal=("machine_front", "x", -5.8, 0.55, 11.6, 3.5))
    right = wood("right", decal=("machine_right", "y", -4.3, 0.55, 8.6, 3.5))
    left = wood("left", decal=("machine_left", "-y", -4.3, 0.55, 8.6, 3.5))
    metal = iron("metal", "#3B3F48", "#6A6F78", "#B9BEC6")
    brass = iron("brass", "#4F4632", "#857654", "#C9B888")

    b = []
    # base: corner posts, plank walls, dark core with the prize chute cut out of the front left
    for sx, sy in ALL4:
        b.append(M(box((0.85, 0.85, 3.5), (sx * 5.58, sy * 4.08, 2.1), bevel=0.07), red))
    ox0, ox1, oz0, oz1 = -4.75, -2.35, 0.8, 2.75
    cxm = (ox0 + ox1) / 2
    planks(b, "x", -4.25, ox1, 5.2, 0.4, 3.85, 6, front)
    planks(b, "x", -4.25, -5.2, ox0, 0.4, 3.85, 1, front, gap=0.02)
    planks(b, "x", -4.25, ox0, ox1, oz1, 3.85, 2, front)
    b.append(M(box((ox1 - ox0, 0.22, 0.4), (cxm, -4.25, 0.6), bevel=0.02), front, "z"))
    planks(b, "x", 4.25, -5.2, 5.2, 0.4, 3.85, 8, red)
    planks(b, "y", 5.75, -3.7, 3.7, 0.4, 3.85, 6, right)
    planks(b, "y", -5.75, -3.7, 3.7, 0.4, 3.85, 6, left)
    b.append(M(box((11.2, 6.6, 3.4), (0, 0.8, 2.1), bevel=0), dark, "x"))
    b.append(M(box((7.5, 1.8, 3.4), (1.6, -3.3, 2.1), bevel=0), dark, "x"))
    b.append(M(box((ox1 - ox0 + 0.3, 1.7, 0.12), (cxm, -3.3, oz0 + 0.12), bevel=0, rot=(12, 0, 0)), dark, "x"))
    b.append(M(box((ox1 - ox0 + 0.3, 1.7, 0.12), (cxm, -3.3, oz1), bevel=0), dark, "x"))
    b.append(M(box((0.12, 1.7, 2.2), (ox0, -3.3, 1.75), bevel=0), dark, "z"))
    # ledge and prize bed (bed top 4.25)
    frame_boards(b, 6.2, 4.7, 3.98, 0.46, 1.0, red, 0.07)
    for i in range(6):
        w = 7.6 / 6
        b.append(M(box((10.7, w - 0.04, 0.3), (0, -3.8 + w * (i + 0.5), 4.1), bevel=0.02), floor, "x"))
    # control deck (sloped box hung off the front left)
    dx0, dx1 = -4.9, 2.5
    prof = [(-4.35, 4.12), (-6.1, 3.72), (-6.1, 3.2), (-4.35, 3.12)]
    b.append(M(prism(prof, dx1 - dx0, ((dx0 + dx1) / 2, 0, 0), "white", 0.05, (90, 0, 90)), red, "x"))
    slope = math.degrees(math.atan2(0.4, 1.75))

    def top(y):
        return 3.72 + (y + 6.1) * 0.4 / 1.75

    # joystick with a straw hat knob
    jy = -5.25
    b.append(M(cyl(0.5, 0.14, (-3.3, jy, top(jy) + 0.05), segs=18, bevel=0.04, rot=(slope, 0, 0)), metal))
    b.append(M(cyl(0.3, 0.16, (-3.3, jy, top(jy) + 0.14), segs=14, bevel=0.05, r2=0.16), metal))
    b.append(M(cyl(0.11, 0.95, (-3.3, jy, top(jy) + 0.55), segs=10, bevel=0), metal))
    straw_hat(b, -3.3, jy, top(jy) + 1.0, 0.72)
    # green play button
    green = iron("green", "#1FA83A", "#35D455", "#A6FFB0", ao=0.3)
    b.append(M(cyl(0.72, 0.16, (0.45, jy, top(jy) + 0.05), segs=22, bevel=0.05, rot=(slope, 0, 0)), metal))
    b.append(M(uvsphere(0.55, (0.45, jy, top(jy) + 0.1), segs=20, rings=8, zmin=0.0, scale=(1, 1, 0.42),
                        rot=(slope, 0, 0)), green))
    # coin plate
    b.append(M(box((0.82, 0.12, 1.45), (3.75, -4.4, 2.98), bevel=0.05), brass))
    for z, h in ((3.35, 0.42), (2.55, 0.34)):
        b.append(M(box((0.34, 0.06, h + 0.12), (3.75, -4.47, z), bevel=0.02), brass))
        b.append(M(box((0.1, 0.06, h), (3.75, -4.49, z), bevel=0), flat("slot", "#120E0C")))
    b.append(M(box((0.5, 0.14, 0.16), (3.75, -4.48, 2.95), bevel=0.04), metal))

    # posts, marquee, ceiling
    f = []
    for sx, sy in ALL4:
        f.append(M(box((0.8, 0.8, 7.7), (sx * 5.58, sy * 4.08, 8.0), bevel=0.08), red))
        f.append(M(box((0.8, 0.8, 2.4), (sx * 5.68, sy * 4.18, 13.4), bevel=0.06), red))
    frame_boards(f, 6.4, 4.9, 12.0, 0.6, 0.95, red, 0.07)
    frame_boards(f, 6.25, 4.75, 14.75, 0.5, 0.9, red, 0.07)
    carve = wood("carved", carve=("marquee_carve", "x", -5.0, 12.42, 10.0, 1.98), wear=0.6)
    f.append(M(box((10.8, 0.25, 2.4), (0, -4.42, 13.4), bevel=0), carve, "x"))
    planks(f, "x", 4.42, -5.4, 5.4, 12.25, 14.55, 9, red)
    planks(f, "y", 5.92, -3.85, 3.85, 12.25, 14.55, 7, red)
    planks(f, "y", -5.92, -3.85, 3.85, 12.25, 14.55, 7, red)
    for i in range(7):  # roof and ceiling boards
        w = 7.8 / 7
        y = -3.9 + w * (i + 0.5)
        f.append(M(box((10.8, w - 0.05, 0.2), (0, y, 14.72), bevel=0.02), red, "x"))
        f.append(M(box((11.0, w - 0.04, 0.16), (0, y, 11.93), bevel=0.02), red, "x"))
    skull3d(f, 0, -4.95, 13.42, 1.42)
    f.append(M(cyl(1.15, 0.12, (0, 0, 11.82), segs=28, bevel=0.04), metal))
    f.append(M(cyl(0.92, 0.06, (0, 0, 11.76), segs=28, bevel=0), glow("lamp", "#FFF3D0")))

    # iron (tinted in game)
    fe = iron("fe", "#A8A8A8", "#D2D2D2", "#FFFFFF", ao=0.55)
    r = []
    frame_boards(r, 6.12, 4.62, 0.32, 0.64, 0.5, fe, 0.07)
    P = dict(mat=fe, th=0.2, bevel=0.05, rv=0.11, rsegs=7, corners=ALL4)
    corner_plates(r, 6.16, 4.66, 0.0, 1, w=1.0, wide=1.9, tall=1.55, arm=0.75, **P)
    corner_plates(r, 6.08, 4.58, 4.22, 1, w=0.98, wide=2.1, tall=1.75, arm=0.6, **P)
    corner_plates(r, 6.46, 4.96, 12.35, -1, w=1.05, wide=2.3, tall=2.0, arm=0.75, **P)
    corner_plates(r, 6.3, 4.8, 15.05, -1, w=1.0, wide=2.0, tall=1.75, arm=0.7, **P)
    # chute frame
    for x in (ox0 - 0.08, ox1 + 0.08):
        r.append(M(box((0.34, 0.24, oz1 - oz0 + 0.5), (x, -4.42, (oz0 + oz1) / 2), bevel=0.05), fe))
        for z in (oz0 - 0.08, oz1 + 0.08):
            r.append(rivet((x, -4.55, z), "-y", 0.09, fe, 7))
    for z in (oz0 - 0.08, oz1 + 0.08):
        r.append(M(box((ox1 - ox0 + 0.5, 0.26, 0.34), (cxm, -4.42, z), bevel=0.05), fe))
    # deck straps
    for z in (3.2, 3.7):
        r.append(M(box((dx1 - dx0 + 0.12, 0.24, 0.2), ((dx0 + dx1) / 2, -6.08, z), bevel=0.05), fe))
    for x in (dx0, dx1):
        r.append(M(box((0.24, 0.26, 0.66), (x, -6.08, 3.46), bevel=0.05), fe))
        r.append(M(box((0.24, 1.8, 0.2), (x, -5.24, 3.93), bevel=0.05, rot=(slope, 0, 0)), fe))
        r.append(M(box((0.24, 1.76, 0.2), (x, -5.24, 3.18), bevel=0.05), fe))
        for z in (3.22, 3.7):
            r.append(rivet((x, -6.21, z), "-y", 0.085, fe, 7))
        for y in (-5.8, -5.25, -4.75):
            r.append(rivet((x, y, top(y) + 0.14), "z", 0.085, fe, 7))
    return b, f, r


def build_case():
    """Glass display case, 5.5 x 5 x 10.5. Flat boards (seams are painted) to stay light: one stands per figure."""
    red = wood("cred")
    back = wood("cback", decal=("case_back", "x", -2.3, 2.3, 4.6, 7.0))
    bfront = wood("cfront", decal=("case_front", "x", -2.35, 0.45, 4.7, 1.3))
    bright = wood("cright", decal=("case_side", "y", -2.1, 0.45, 4.2, 1.3))
    bleft = wood("cleft", decal=("case_side", "-y", -2.1, 0.45, 4.2, 1.3))
    mfront = wood("cmf", decal=("case_boards", "x", -2.35, 9.1, 4.7, 1.2))
    mside = wood("cms", decal=("case_boards", "y", -2.1, 9.1, 4.2, 1.2))
    bback = wood("cbb", decal=("case_boards", "x", -2.35, 0.4, 4.7, 10.0))
    floor = wood("cfloor", TANS, worn="#B08E68", wear=0.5)
    fe = iron("fe", "#A8A8A8", "#D2D2D2", "#FFFFFF", ao=0.55)
    c, r = [], []

    def B(size, loc, mat, axis=None):
        (r if mat is fe else c).append(M(box(size, loc, bevel=0.05 if min(size) > 0.2 else 0), mat, axis))

    # base
    B((5.5, 5.0, 0.42), (0, 0, 0.21), fe)
    B((4.7, 0.1, 1.4), (0, -2.35, 1.1), bfront, "z")
    B((4.7, 0.1, 9.7), (0, 2.33, 5.25), bback, "z")
    B((0.1, 4.2, 1.4), (2.6, 0, 1.1), bright, "z")
    B((0.1, 4.2, 1.4), (-2.6, 0, 1.1), bleft, "z")
    B((5.6, 5.1, 0.42), (0, 0, 1.98), red, "x")
    B((4.6, 4.1, 0.06), (0, 0, 2.2), floor, "x")

    # octagonal pedestal
    def oct8(r):
        return [(r * math.cos(math.radians(22.5 + 45 * i)) * 1.08, r * math.sin(math.radians(22.5 + 45 * i)))
                for i in range(8)]

    r.append(M(prism(oct8(1.75), 0.42, (0, 0, 2.42), bevel=0.05), fe))
    c.append(M(prism(oct8(1.58), 0.06, (0, 0, 2.65), bevel=0), floor, "x"))
    # posts, painted back wall
    for sx, sy in ALL4:
        B((0.48, 0.48, 9.9), (sx * 2.42, sy * 2.17, 5.25), red, "z")
    B((4.5, 0.12, 7.0), (0, 2.2, 5.7), back, "z")
    # marquee
    B((5.65, 5.15, 0.42), (0, 0, 9.05), red, "x")
    B((4.7, 0.1, 1.1), (0, -2.35, 9.75), mfront, "z")
    for sx in (-1, 1):
        B((0.1, 4.2, 1.1), (sx * 2.6, 0, 9.75), mside, "z")
    B((5.5, 5.0, 0.34), (0, 0, 10.33), red, "x")
    r.append(M(cyl(0.62, 0.05, (0, -0.1, 8.82), segs=16, bevel=0), fe))
    c.append(M(cyl(0.48, 0.05, (0, -0.1, 8.79), segs=16, bevel=0), glow("lamp", "#FFF3D0")))
    K = dict(mat=fe, th=0.12, bevel=0.035, rv=0.1, rsegs=7, corners=ALL4, steps=4, back_rivets=False)
    corner_plates(r, 2.78, 2.53, 0.0, 1, w=0.62, wide=1.1, tall=0.95, arm=0.45, **K)
    corner_plates(r, 2.72, 2.47, 2.15, 1, w=0.6, wide=1.15, tall=1.0, arm=0.36, **K)
    corner_plates(r, 2.84, 2.59, 9.28, -1, w=0.62, wide=1.25, tall=1.15, arm=0.45, **K)
    corner_plates(r, 2.78, 2.53, 10.5, -1, w=0.6, wide=1.1, tall=0.95, arm=0.4, **K)
    return c, r


def rope(parts, pts, r, mat, turns):
    """Three twisted strands along pts (a curve lying near a plane x = const)."""
    n = len(pts)
    for k in range(3):
        strand = []
        for i, p in enumerate(pts):
            a, b = Vector(pts[max(0, i - 1)]), Vector(pts[min(n - 1, i + 1)])
            t = (b - a).normalized()
            u = t.cross(Vector((1, 0, 0))).normalized()
            w = 2 * math.pi * (k / 3 + turns * i / (n - 1))
            strand.append(tuple(Vector(p) + (u * math.cos(w) + t.cross(u) * math.sin(w)) * r * 0.55))
        parts.append(M(tube(strand, r * 0.62, segs=4), mat))


def anchor(parts, y, z, s, mat):
    """Brass anchor hanging from z, facing -Y. s = total height."""
    parts.append(M(tube([(0, y, z), (0, y, z - 0.9 * s)], 0.065 * s, segs=6), mat))
    parts.append(M(tube([(-0.26 * s, y, z - 0.2 * s), (0.26 * s, y, z - 0.2 * s)], 0.055 * s, segs=6), mat))
    arc = [(math.sin(math.radians(a)) * 0.42 * s, y, z - 0.5 * s - math.cos(math.radians(a)) * 0.42 * s)
           for a in range(-75, 76, 25)]
    parts.append(M(tube(arc, 0.07 * s, segs=6), mat))
    for e in (-1, 1):  # flukes
        tip = [(0.17, -0.1), (0.05, 0.17), (-0.13, -0.02)]
        P = [(e * (0.41 + u) * s, z + (-0.58 + v) * s) for u, v in tip]
        if e < 0:
            P.reverse()
        parts.append(M(prism(P, 0.12 * s, (0, y, 0), "white", 0, (90, 0, 0)), mat))


def build_crate():
    """The prize chest (up to 8 per machine, so kept light), modelled 5x oversize: 6.6 x 6.4 x 6.2 plus the rope handles, base at z=0."""
    red = wood("chestw", chip=0.38, edge=0.2, tones=CHEST)
    front = wood("chestf", decal=("chest_front", "x", -2.58, 0.7, 5.16, 3.05), chip=0.4, edge=0.14, tones=CHEST)
    right = wood("chestr", decal=("chest_side", "y", -2.48, 0.7, 4.96, 3.05), chip=0.4, edge=0.14, tones=CHEST)
    left = wood("chestl", decal=("chest_side", "-y", -2.48, 0.7, 4.96, 3.05), chip=0.4, edge=0.14, tones=CHEST)
    dark = wood("dark", ("#241210", "#3A1E19", "#4C2A22"), worn="#6B4632", wear=0.4)
    fe = iron("cfe", "#30476E", "#45628F", "#8FAEDB", ao=0.5)
    stud = iron("stud", "#6C7890", "#93A0B8", "#D5DEEC", ao=0.5)
    brass = iron("brass", "#6E5426", "#B08D45", "#EBCB82", ao=0.6)
    hemp = iron("hemp", "#8A6A40", "#B8935E", "#DDBE8A", ao=0.85)
    hx, hy = 3.2, 3.1
    c = [M(box((hx * 2 - 0.9, hy * 2 - 0.9, 5.8), (0, 0, 2.95), bevel=0), dark, "x")]
    crate_floor(c, hx, hy, red)
    # body: rails, posts, recessed plank panels
    frame_boards(c, hx, hy, 0.35, 0.7, 0.62, red, 0.07)
    frame_boards(c, hx, hy, 4.05, 0.6, 0.62, red, 0.07)
    for sx, sy in ALL4:
        c.append(M(box((0.62, 0.62, 3.1), (sx * (hx - 0.31), sy * (hy - 0.31), 2.2), bevel=0.06), red, "z"))
    bh = 3.05 / 4
    for i in range(4):
        for sy, mat in ((-1, front), (1, red)):
            c.append(M(box((5.2, 0.2, bh - 0.04), (0, sy * (hy - 0.3), 0.7 + bh * (i + 0.5)), bevel=0), mat, "x"))
    planks(c, "y", hx - 0.3, -2.48, 2.48, 0.7, 3.75, 5, right, th=0.2, bevel=0)
    planks(c, "y", -hx + 0.3, -2.48, 2.48, 0.7, 3.75, 5, left, th=0.2, bevel=0)
    # lid
    frame_boards(c, hx - 0.12, hy - 0.12, 4.8, 0.74, 0.5, red, 0.07)
    frame_boards(c, hx, hy, 5.66, 0.94, 0.66, red, 0.09)
    w = (hy - 0.66) * 2 / 5
    for i in range(5):
        c.append(M(box((hx * 2 - 1.3, w - 0.04, 0.2), (0, -hy + 0.66 + w * (i + 0.5), 5.94), bevel=0), red, "x"))
    # iron corners: chest foot, chest rim, lid (with plates on the lid's top)
    K = dict(mat=fe, th=0.18, bevel=0.04, rv=0.13, rsegs=5, corners=ALL4, steps=3, back_rivets=False, stud=stud)
    corner_plates(c, hx + 0.03, hy + 0.03, 0.0, 1, w=0.68, wide=1.35, tall=1.25, arm=0.6, **K)
    corner_plates(c, hx + 0.03, hy + 0.03, 4.34, -1, w=0.68, wide=1.3, tall=1.1, arm=0.55, **K)
    corner_plates(c, hx + 0.03, hy + 0.03, 6.2, -1, w=0.72, wide=1.4, tall=1.45, arm=0.65, **K)
    for sx, sy in ALL4:
        P = [(sx * (hx + 0.1 - u), sy * (hy + 0.1 - v)) for u, v in gusset(0.72, 1.45, 1.45, 0.72, 3)]
        if sx * sy < 0:
            P.reverse()
        c.append(M(prism(P, 0.18, (0, 0, 6.14), "white", 0.04), fe))
        for u, v in ((0.4, 1.2), (0.4, 0.4), (1.2, 0.4)):
            c.append(rivet((sx * (hx + 0.1 - u), sy * (hy + 0.1 - v), 6.23), "z", 0.13, stud, 5))
    # lock: a plate on the lid, one on the chest, ring and brass anchor
    y = -hy - 0.03
    for z0, z1 in ((4.42, 5.5), (3.5, 4.34)):
        c.append(M(box((1.4, 0.2, z1 - z0), (0, y, (z0 + z1) / 2), bevel=0.05), fe))
        for sx in (-1, 1):
            for z in (z0 + 0.2, z1 - 0.2):
                c.append(rivet((sx * 0.52, y - 0.1, z), "-y", 0.1, stud, 4))
    ring = [(math.sin(math.radians(a)) * 0.2, y - 0.24, 5.06 + math.cos(math.radians(a)) * 0.24) for a in range(0, 361, 45)]
    c.append(M(tube(ring, 0.07, segs=4), fe))
    anchor(c, y - 0.24, 4.92, 1.42, brass)
    # rope handles
    for s in (-1, 1):
        X = s * (hx - 0.16)
        for hy2 in (-0.95, 0.95):
            c.append(M(box((0.18, 0.8, 1.05), (X, hy2, 3.05), bevel=0.05), fe))
            for dy in (-0.25, 0.25):
                for dz in (-0.38, 0.38):
                    c.append(rivet((X + s * 0.09, hy2 + dy, 3.05 + dz), "x" if s > 0 else "-x", 0.08, stud, 4))
            loop = [(X + s * (0.05 + 0.32 * math.sin(math.radians(a))), hy2, 3.12 + 0.24 * math.cos(math.radians(a)))
                    for a in range(0, 181, 45)]
            c.append(M(tube(loop, 0.08, segs=4), fe))
        pts = []
        for i in range(15):
            a = math.pi * i / 14
            pts.append((X + s * (0.3 + 0.06 * math.sin(a)), -0.95 * math.cos(a), 3.02 - 1.35 * math.sin(a) ** 0.8))
        rope(c, pts, 0.2, hemp, 3)
    return c


def crate_floor(parts, hx, hy, mat):
    # Seat a solid wooden floor into the lower frame, covering the recessed opening.
    parts.append(M(box((2 * (hx - 0.17), 2 * (hy - 0.17), 0.16), (0, 0, 0.12), bevel=0), mat, "x"))


# ---------------------------------------------------------------- join, cull, unwrap, bake
def select(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def join(name, parts):
    select(parts[0])
    for p in parts:
        p.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = name
    return ob


def cull_hidden(ob, others=(), reach=0.35, keep_ground=False):
    """Delete faces nothing can see (glued or buried): every ray leaving them hits something close by."""
    verts, polys = [], []
    for o in (ob, *others):
        base = len(verts)
        verts += [v.co.copy() for v in o.data.vertices]
        polys += [[base + i for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    rng = random.Random(3)

    def seen(f):
        n, mid = f.normal, f.calc_center_median()
        for p in [mid] + [v.co.lerp(mid, t) for v in f.verts for t in (0.06, 0.5)]:
            for _ in range(14):
                d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
                d = ((d if d.dot(n) > 0 else -d) + n * 0.15).normalized()
                hit, normal, _, dist = tree.ray_cast(p + n * 0.004, d)
                # open space ahead, and not looking at the inside of a solid
                if hit is None or (dist > reach and normal.dot(d) < 0):
                    return True
        return False

    dead = [f for f in bm.faces if not seen(f) or (
        not keep_ground and f.normal.z < -0.9 and f.calc_center_median().z < 0.05
    )]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return len(dead)


def shade(ob, angle=40):
    select(ob)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))


def bake_texture(ob, px):
    select(ob)
    ob.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin_method="FRACTION", margin=2.5 / px, rotate=True, shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new(ob.name + "_Color", px, px, alpha=False)
    mats = {m.name: m for m in ob.data.materials}.values()
    for m in mats:
        n = m.node_tree.nodes.new("ShaderNodeTexImage")
        n.name, n.image = "BAKE", img
        for x in m.node_tree.nodes:
            x.select = x == n
        m.node_tree.nodes.active = n
    bpy.context.scene.render.bake.target = "IMAGE_TEXTURES"
    bpy.ops.object.bake(type="EMIT", margin=6, use_clear=True)
    for m in mats:
        m.node_tree.nodes.remove(m.node_tree.nodes["BAKE"])
    path = os.path.join(TEX, ob.name + "_Color.png")
    img.filepath_raw, img.file_format = path, "PNG"
    img.save()
    mat = bpy.data.materials.new(ob.name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    t = mat.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(path)
    mat.node_tree.links.new(t.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.6
    return mat


def paint_iron(ob):
    """Light-grey vertex paint the game multiplies by the tier colour: bright worn bevels, darker flats."""
    me = ob.data
    att = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    me.color_attributes.active_color = att
    for p in me.polygons:
        vs = [me.vertices[i].co for i in p.vertices]
        bevel = min((a - b).length for a, b in zip(vs, vs[1:] + vs[:1])) < 0.1 and p.area < 0.6
        v = 1.0 if bevel and max(abs(c) for c in p.normal) < 0.98 else 0.74
        if p.normal.z < -0.7:
            v *= 0.7
        for i in p.loop_indices:
            att.data[i].color_srgb = (v, v, v, 1.0)
    return vertex_mat()


def vertex_mat():
    mat = bpy.data.materials.get("OP_Vertex")
    if not mat:
        mat = bpy.data.materials.new("OP_Vertex")
        mat.use_nodes = True
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        v = mat.node_tree.nodes.new("ShaderNodeVertexColor")
        v.layer_name = "Col"
        mat.node_tree.links.new(v.outputs[0], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.5
    return mat


def set_mat(ob, mat):
    me = ob.data
    me.materials.clear()
    me.materials.append(mat)
    for p in me.polygons:
        p.material_index = 0
    for a in ("grain", "tone"):
        if a in me.attributes:
            me.attributes.remove(me.attributes[a])


def panes(name, boxes):
    ob = kit.join(name, [box(size, loc, "tint", bevel=0) for size, loc in boxes])
    for m in list(ob.modifiers):
        ob.modifiers.remove(m)
    set_mat(ob, vertex_mat())
    return ob


def main():
    sc = kit.scene()
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "OPTIX"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = d.type == "OPTIX"
    sc.cycles.device = "GPU"
    sc.cycles.samples = 20
    sc.view_settings.view_transform = "Standard"

    which = sys.argv[-1]
    if which == "crate":
        crate = join("Op_Crate", build_crate())
        cull_hidden(crate, reach=0.2, keep_ground=True)
        shade(crate)
        set_mat(crate, bake_texture(crate, 1024))
        crate.data.transform(Matrix.Scale(CRATE_SCALE, 4) @ Matrix.Translation((0, 0, -CRATE_PIVOT)))
        crate.data.update()
        out, name = [crate], "CA_OnePieceCrate"
    elif which == "case":
        c, r = build_case()
        body, fe = join("Op_CaseBody", c), join("Op_CaseIron", r)
        for o, other in ((body, fe), (fe, body)):
            cull_hidden(o, [other], reach=0.2)
            shade(o)
        for o, mat in ((body, bake_texture(body, 2048)), (fe, paint_iron(fe))):
            set_mat(o, mat)
        glass = panes("Op_CaseGlass", [((4.4, 0.06, 6.7), (0, -2.2, 5.5)), ((0.06, 3.9, 6.7), (2.45, 0, 5.5)),
                                       ((0.06, 3.9, 6.7), (-2.45, 0, 5.5))])
        out, name = [body, fe, glass], "CA_OnePieceCase"
    elif which == "machine":
        b, f, r = build_cabinet()
        group = [join("Op_CabBody", b), join("Op_CabFrame", f), join("Op_CabIron", r)]
        for o in group:
            cull_hidden(o, [x for x in group if x is not o])
            shade(o)
        for o, mat in [(o, bake_texture(o, 2048)) for o in group[:2]] + [(group[2], paint_iron(group[2]))]:
            set_mat(o, mat)
        cx, cy, h, w = -3.8, -2.5, 1.0, 2.6
        z = 4.25 + h / 2
        chute = panes("Op_ChuteBox", [((w, 0.06, h), (cx, cy + s * w / 2, z)) for s in (-1, 1)]
                      + [((0.06, w, h), (cx + s * w / 2, cy, z)) for s in (-1, 1)])
        out, name = group + [chute], "CA_OnePieceMachine"
    else:
        raise SystemExit("usage: ... -- machine | crate | case")
    bpy.context.view_layer.update()
    kit.export_glb(out, os.path.join(ROOT, "art", "export", name + ".glb"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "build", name + ".blend"))
    print("OP_STATS", {o.name: kit.tris(o) for o in out})


if __name__ == "__main__":
    main()
