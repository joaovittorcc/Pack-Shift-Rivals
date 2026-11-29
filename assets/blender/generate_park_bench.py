import bpy
import os

bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name: str, color: tuple, roughness: float, metallic: float = 0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return m

mat_wood_warm = make_mat("BenchWoodWarm", (0.58, 0.34, 0.16), 0.62, 0.0)
mat_wood_trim = make_mat("BenchWoodAccent", (0.48, 0.27, 0.12), 0.66, 0.0)
mat_iron = make_mat("BenchIron", (0.14, 0.16, 0.20), 0.45, 0.45)

objs = []

def add_box(name: str, loc: tuple, scale: tuple, mat, rot_x: float = 0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    if rot_x != 0.0:
        obj.rotation_euler = (rot_x, 0.0, 0.0)
    obj.data.materials.append(mat)
    # Bevel slightly for cozy stylized silhouette
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.012
    bev.segments = 2
    objs.append(obj)
    return obj

# Orientation in Blender: +Z = Up, -Y = Front (becomes Godot +Z), +Y = Backrest (becomes Godot -Z)
# Seat slats (3 warm wood planks at height ~0.44m)
for i, y_pos in enumerate([-0.16, -0.02, 0.12]):
    add_box(f"SeatSlat_{i}", (0.0, y_pos, 0.44), (1.84, 0.11, 0.045), mat_wood_warm if i != 1 else mat_wood_trim)

# Backrest slats (3 planks angled softly toward +Y / backrest)
for i, (y_pos, z_pos) in enumerate([(0.20, 0.63), (0.23, 0.76), (0.26, 0.89)]):
    add_box(f"BackSlat_{i}", (0.0, y_pos, z_pos), (1.84, 0.045, 0.10), mat_wood_warm if i != 1 else mat_wood_trim, rot_x=-0.20)

# Metal side frames, front/back legs, under-seat bar, backrest uprights & cozy armrests
for side_name, sx in [("L", -0.82), ("R", 0.82)]:
    # Front leg (from floor Z=0 up to armrest Z=0.60)
    add_box(f"FrontLeg_{side_name}", (sx, -0.20, 0.30), (0.06, 0.06, 0.60), mat_iron)
    # Back leg + upright post (slightly reclined toward +Y)
    add_box(f"BackLeg_{side_name}", (sx, 0.17, 0.22), (0.06, 0.06, 0.44), mat_iron)
    add_box(f"BackPost_{side_name}", (sx, 0.23, 0.69), (0.055, 0.055, 0.54), mat_iron, rot_x=-0.20)
    # Horizontal seat rail
    add_box(f"SeatRail_{side_name}", (sx, -0.02, 0.405), (0.05, 0.42, 0.05), mat_iron)
    # Armrest
    add_box(f"ArmRest_{side_name}", (sx, -0.01, 0.61), (0.08, 0.46, 0.045), mat_iron)

# Center support bracket
add_box("CenterSupport", (0.0, -0.02, 0.405), (0.05, 0.40, 0.05), mat_iron)
add_box("UnderBar", (0.0, 0.0, 0.22), (1.62, 0.04, 0.04), mat_iron)

bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
bpy.ops.object.convert(target="MESH")

out_path = os.path.abspath("assets/city_props/urban/prop_park_bench.glb")
os.makedirs(os.path.dirname(out_path), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=out_path,
    export_format="GLB",
    use_selection=True,
    export_yup=True,
    export_apply=True,
)
print("EXPORTED_PARK_BENCH:", out_path)
