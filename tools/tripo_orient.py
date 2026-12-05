"""Orienta um GLB do Tripo em pose T para o rig: braços ao longo de X, rosto para -Y.
Uso: blender -b --python tools/tripo_orient.py -- <entrada.glb> <saida.glb>"""
import sys, math
import bpy
from mathutils import Matrix

src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
m = [o for o in bpy.data.objects if o.type == "MESH"][0]
mw = m.matrix_world.copy()
m.parent = None
for o in list(bpy.data.objects):
    if o != m:
        bpy.data.objects.remove(o)
m.data.transform(mw)
m.matrix_world = Matrix.Identity(4)
xs = [v.co.x for v in m.data.vertices]
ys = [v.co.y for v in m.data.vertices]
sx, sy = max(xs) - min(xs), max(ys) - min(ys)
if sy > sx:  # braços ao longo de Y: gira -90 em Z (o rig corrige frente/costas sozinho)
    m.data.transform(Matrix.Rotation(math.radians(-90), 4, "Z"))
    print("ORIENT girou -90")
else:
    print("ORIENT sem giro")
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
print("ORIENT ok", round(sx, 3), round(sy, 3))
