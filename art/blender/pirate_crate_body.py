"""Split only the steel plates out of the original baked pirate chest."""
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "art/blender"))
import kit
from pirate_crate_trim import build_plates

bpy.ops.wm.read_factory_settings(use_empty=True)
out = ROOT / "art/export"
bpy.ops.import_scene.gltf(filepath=str(out / "CA_OnePieceCrate.glb"))
body = next(x for x in bpy.context.scene.objects if x.type == "MESH")
plates = build_plates()

# UV seams duplicate vertices, so compare positions in the original pivot frame.
tree = KDTree(len(plates.data.vertices))
for v in plates.data.vertices:
    tree.insert(v.co, v.index)
tree.balance()
bm = bmesh.new()
bm.from_mesh(body.data)
steel = {v for v in bm.verts if tree.find(v.co)[2] < 0.00001}
faces = [f for f in bm.faces if all(v in steel for v in f.verts)]
print("Steel faces", len(faces), "of", len(bm.faces), "plate triangles", kit.tris(plates))
assert 2000 < len(faces) <= kit.tris(plates)
bmesh.ops.delete(bm, geom=faces, context="FACES")

# The original has bolts only on the two front corners. Rotate their exposed
# faces around the chest centre, preserving winding and the baked silver UVs.
def front_bolt(v):
    x, y, z = v.co
    return (abs(x) > .36 and y < -.35 and z < .54
            and (abs(x) >= .65489 or y <= -.63489))


bolts = [f for f in bm.faces if all(front_bolt(v) for v in f.verts)]
print("Front bolt triangles", len(bolts))
assert len(bolts) == 36 * 16
copies = bmesh.ops.duplicate(bm, geom=bolts)["geom"]
for v in copies:
    if isinstance(v, bmesh.types.BMVert):
        v.co.x *= -1
        v.co.y *= -1
bm.normal_update()
bm.to_mesh(body.data)
bm.free()
body.name = body.data.name = "PirateCrateBody"
body.data.materials.clear()
mat = bpy.data.materials.new("crate")
mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(str(ROOT / "art/textures/onepiece/PirateCrate_Final_Normal.png"))
tex.image.pack()
mat.node_tree.links.new(tex.outputs["Color"], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
body.data.materials.append(mat)
for obj in (body, plates):
    print(obj.name, kit.tris(obj), obj.dimensions)
    assert kit.tris(obj) <= 20000
    kit.export_glb([obj], str(out / ("CA_" + obj.name + ".glb")))
