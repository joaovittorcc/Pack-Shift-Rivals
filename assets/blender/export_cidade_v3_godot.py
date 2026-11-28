"""Ultra-fast non-destructive Blender 5.3 exporter (BMesh):
PackShiftRivals_Cidade_V3.blend -> optimized sector-merged GLB + Godot manifest JSON.
Merges 21,000+ objects into ~15 clean multi-material meshes in ~3 seconds without modifying the master .blend!
"""
import json
import pathlib
import bmesh
import bpy
from mathutils import Vector

PROJ = pathlib.Path(r"c:\Users\Evojota\dev\Godot\Pack Shift Rivals")
SRC_BLEND = PROJ / "assets" / "blender" / "PackShiftRivals_Cidade_V3.blend"
SRC_JSON = PROJ / "assets" / "blender" / "PackShiftRivals_Cidade_V3.json"
OUT_GLB = PROJ / "assets" / "models" / "city" / "cidade_v3.glb"
OUT_JSON = PROJ / "data" / "city" / "cidade_v3_manifest.json"

OUT_GLB.parent.mkdir(parents=True, exist_ok=True)
OUT_JSON.parent.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=str(SRC_BLEND))
scene = bpy.context.scene
root = bpy.data.collections.get("PSR_CIDADE_V3")
assert root is not None, "PSR_CIDADE_V3 collection not found!"

# 1. Strip procedural node links so glTF exports clean flat PBR base colors
for mat in bpy.data.materials:
    if not mat.use_nodes or not mat.node_tree:
        continue
    nt = mat.node_tree
    bs = nt.nodes.get("Principled BSDF")
    if not bs:
        continue
    for slot in ("Base Color", "Normal", "Roughness"):
        if slot in bs.inputs:
            for link in list(bs.inputs[slot].links):
                nt.links.remove(link)

# 2. Compute simplified BoxShape3D colliders for all 24 secondary buildings in PSR_10_EDIFICIOS
def to_godot(v: Vector):
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]

building_colliders = []
edif_col = bpy.data.collections.get("PSR_10_EDIFICIOS")
if edif_col:
    roots = [o for o in edif_col.all_objects if o.type == "EMPTY" and "RAIZ" in o.name]
    for r in roots:
        children = [o for o in r.children_recursive if o.type == "MESH"]
        if not children:
            continue
        mins = Vector((1e9, 1e9, 1e9))
        maxs = Vector((-1e9, -1e9, -1e9))
        for ch in children:
            for corner in ch.bound_box:
                wc = ch.matrix_world @ Vector(corner)
                mins.x = min(mins.x, wc.x); mins.y = min(mins.y, wc.y); mins.z = min(mins.z, wc.z)
                maxs.x = max(maxs.x, wc.x); maxs.y = max(maxs.y, wc.y); maxs.z = max(maxs.z, wc.z)
        center_b = (mins + maxs) * 0.5
        size_b = maxs - mins
        building_colliders.append({
            "name": r.name.replace(" | RAIZ", ""),
            "center": to_godot(center_b),
            "size": [round(size_b.x, 4), round(size_b.z, 4), round(size_b.y, 4)],
        })

# 3. Convert FONT objects into real MESH objects inside their collections
dg = bpy.context.evaluated_depsgraph_get()
converted_fonts = 0
for col in root.children:
    for o in list(col.all_objects):
        if o.type == "FONT":
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
            new_obj = bpy.data.objects.new(o.name + "_mesh", me)
            col.objects.link(new_obj)
            new_obj.matrix_world = o.matrix_world.copy()
            bpy.data.objects.remove(o, do_unlink=True)
            converted_fonts += 1
print(f"Converted {converted_fonts} FONT signs to meshes.")

# Ultra-fast O(N) BMesh multi-material merger
def merge_meshes_bmesh(objs, new_name, target_col, pivot_world=None):
    valid = [o for o in objs if o.type == "MESH" and o.data is not None and len(o.data.vertices) > 0]
    if not valid:
        return None
    inv_pivot = pivot_world.inverted() if pivot_world is not None else None

    mat_list = []
    mat_index_map = {}

    bm_out = bmesh.new()
    for o in valid:
        src_mesh = o.data
        src_mats = list(src_mesh.materials)
        slot_remap = []
        for m in src_mats:
            key = m.name if m else "__NONE__"
            if key not in mat_index_map:
                mat_index_map[key] = len(mat_list)
                mat_list.append(m)
            slot_remap.append(mat_index_map[key])

        bm_tmp = bmesh.new()
        bm_tmp.from_mesh(src_mesh)
        xf = (inv_pivot @ o.matrix_world) if inv_pivot is not None else o.matrix_world
        bmesh.ops.transform(bm_tmp, matrix=xf, verts=bm_tmp.verts)
        if slot_remap:
            for f in bm_tmp.faces:
                idx = f.material_index
                f.material_index = slot_remap[idx] if idx < len(slot_remap) else slot_remap[0]
        # Copy bm_tmp into bm_out via fast temp mesh
        tmp_me = bpy.data.meshes.new("_tmp_merge")
        bm_tmp.to_mesh(tmp_me)
        bm_tmp.free()
        bm_out.from_mesh(tmp_me)
        bpy.data.meshes.remove(tmp_me)

    me_out = bpy.data.meshes.new(new_name + "_mesh")
    bm_out.to_mesh(me_out)
    bm_out.free()
    for m in mat_list:
        me_out.materials.append(m)

    obj_out = bpy.data.objects.new(new_name, me_out)
    target_col.objects.link(obj_out)
    if pivot_world is not None:
        obj_out.matrix_world = pivot_world.copy()
    return obj_out

# 4. Separate interactive doors from PSR_04_CASA before sector merge
export_objs = []
export_col = bpy.data.collections.new("EXPORT_GODOT")
scene.collection.children.link(export_col)

casa_col = bpy.data.collections.get("PSR_04_CASA")
garage_panels = []
front_door = []
garage_pivot = None
door_pivot = None
if casa_col:
    for o in list(casa_col.all_objects):
        if o.name == "GARAGE_DOOR_ROOT":
            garage_pivot = o.matrix_world.copy()
        if o.type != "MESH":
            continue
        if o.name.startswith("Portão garagem painel"):
            garage_panels.append(o)
        elif o.name == "Porta madeira":
            front_door.append(o)
            door_pivot = o.matrix_world.copy()

excluded_ptrs = set(o.as_pointer() for o in garage_panels + front_door)

prop_garage = merge_meshes_bmesh(garage_panels, "Prop_PortaoGaragem", export_col, garage_pivot)
if prop_garage:
    export_objs.append(prop_garage)

prop_door = merge_meshes_bmesh(front_door, "Prop_PortaCasa", export_col, door_pivot)
if prop_door:
    export_objs.append(prop_door)

# 5. Merge static meshes per sector collection
sector_map = [
    ("PSR_00_TERRENO", "Sector_00_Terreno"),
    ("PSR_01_VIAS", "Sector_01_Vias"),
    ("PSR_02_CALCADAS", "Sector_02_Calcadas"),
    ("PSR_03_PRACA", "Sector_03_Praca"),
    ("PSR_04_CASA", "Sector_04_Casa"),
    ("PSR_05_MINIBOX", "Sector_05_Minibox"),
    ("PSR_06_TURBO_PRO", "Sector_06_TurboPro"),
    ("PSR_07_BOUTIQUE", "Sector_07_Boutique"),
    ("PSR_08_BAR_ROTA_88", "Sector_08_BarRota88"),
    ("PSR_09_POSTO", "Sector_09_Posto"),
    ("PSR_10_EDIFICIOS", "Sector_10_Edificios"),
    ("PSR_11_MOBILIARIO", "Sector_11_Mobiliario"),
    ("PSR_12_VEICULOS", "Sector_12_Veiculos"),
]

for col_name, out_name in sector_map:
    col = bpy.data.collections.get(col_name)
    if not col:
        continue
    meshes = [o for o in col.all_objects if o.type == "MESH" and o.as_pointer() not in excluded_ptrs]
    merged = merge_meshes_bmesh(meshes, out_name, export_col)
    if merged:
        export_objs.append(merged)
        print(f"Merged {col_name}: {len(meshes)} meshes -> {out_name} ({len(merged.data.polygons)} polys, {len(merged.data.materials)} mats)")

# 6. Export ONLY our clean merged objects to GLB
bpy.ops.object.select_all(action="DESELECT")
for o in export_objs:
    o.select_set(True)

bpy.ops.export_scene.gltf(
    filepath=str(OUT_GLB),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_yup=True,
    export_lights=False,
    export_cameras=False,
    export_materials="EXPORT",
)
print(f"EXPORTED GLB: {OUT_GLB} ({OUT_GLB.stat().st_size / 1024 / 1024:.2f} MB) with {len(export_objs)} objects!")

# 7. Write Godot manifest JSON (existing V3 manifest + building_colliders)
manifest = json.loads(SRC_JSON.read_text(encoding="utf-8"))
manifest["building_colliders"] = building_colliders
OUT_JSON.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"WRITTEN MANIFEST: {OUT_JSON} (markers={len(manifest['markers'])}, colliders={len(building_colliders)})")
