
"""Exporta a atendente a partir do .blend aprovado e dos clipes da MiniBox.

blender -b atendente_turbo_pro_cachos.blend --python export_npc_garagem.py -- --output npc_garagem.glb
"""
import argparse
import sys
from pathlib import Path

import bpy
from mathutils import Quaternion

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--output", type=Path, required=True)
parser.add_argument("--animation-source", type=Path,
                    default=Path(__file__).resolve().parents[1] / "models/npcs/npc_minibox.glb")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
scene = bpy.context.scene
character = next(c for c in scene.collection.children if c.name.startswith("Turbo Pro"))
hair = next(c for c in scene.collection.children if c.name.startswith("Cabelo"))
objects = list(character.objects) + list(hair.objects)


def select_only(items):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in items:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = items[0]


def bake_surface_color(material, obj, resolution, margin):
    tree = material.node_tree
    surface = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"]
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    base = shader.inputs["Base Color"]
    color = base.links[0].from_socket
    emission = tree.nodes.new("ShaderNodeEmission")
    tree.links.new(color, emission.inputs["Color"])
    tree.links.new(emission.outputs["Emission"], surface)
    width, height = resolution
    image = bpy.data.images.new(material.name, width=width, height=height, alpha=False)
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    uv = tree.nodes.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    tree.links.new(uv.outputs["UV"], texture.inputs["Vector"])
    tree.nodes.active = texture
    select_only([obj])
    bpy.ops.object.bake(type="EMIT", margin=margin)
    image.pack()
    tree.nodes.remove(emission)
    tree.links.new(shader.outputs["BSDF"], surface)
    tree.links.new(texture.outputs["Color"], base)


scene.cycles.samples = 1
bpy.ops.mesh.primitive_plane_add()
plane = bpy.context.object
for material in sorted({obj.data.materials[0] for obj in hair.objects}, key=lambda m: m.name):
    if material.name.startswith("Cachos"):
        plane.data.materials.clear()
        plane.data.materials.append(material)
        bake_surface_color(material, plane, (256, 256), 0)
bpy.data.objects.remove(plane, do_unlink=True)

# A face usa uma textura derivada das cores pintadas na escultura aprovada.
# A costura dos UVs fica atrás da cabeça, escondida pelo cabelo.
face = next(obj for obj in character.objects if obj.name.startswith("Face"))
face_sides = 96
face_rings = len(face.data.vertices) // face_sides
uv = face.data.uv_layers.new(name="UVMap")
for polygon in face.data.polygons:
    columns = {(face.data.loops[k].vertex_index-face_sides//4) % face_sides
               for k in polygon.loop_indices}
    seam = columns == {0, face_sides-1}
    for k in polygon.loop_indices:
        row, column = divmod(face.data.loops[k].vertex_index, face_sides)
        column = (column-face_sides//4) % face_sides
        uv.data[k].uv = (1. if seam and column == 0 else column/face_sides,
                         .015+.97*row/(face_rings-1))
bake_surface_color(face.data.materials[0], face, (512, 256), 4)

# O glTF usa transparência alfa para o rosé das lentes.
lens = next(m for m in bpy.data.materials if m.name.startswith("Lente"))
lens_tree = lens.node_tree
lens_shader = next(n for n in lens_tree.nodes if n.type == "BSDF_PRINCIPLED")
lens_output = next(n for n in lens_tree.nodes if n.type == "OUTPUT_MATERIAL")
lens_tree.links.new(lens_shader.outputs["BSDF"], lens_output.inputs["Surface"])
lens_shader.inputs["Alpha"].default_value = .10
lens.surface_render_method = "BLENDED"
lens.use_backface_culling = False

# Importa os clipes já licenciados e adaptados da primeira loja.
bpy.ops.import_scene.gltf(filepath=str(args.animation_source.resolve()))
source_objects = list(bpy.context.selected_objects)
source = next(obj for obj in source_objects if obj.type == "ARMATURE")
source_actions = {name: bpy.data.actions[name] for name in ("Idle_A", "Interact")}
for track in list(source.animation_data.nla_tracks):
    source.animation_data.nla_tracks.remove(track)
source.animation_data.action = source_actions["Idle_A"]
source.animation_data.action_slot = source_actions["Idle_A"].slots[0]
scene.frame_set(0)
baseline = {b.name: b.rotation_quaternion.copy() for b in source.pose.bones}

armature = bpy.data.armatures.new("TurboProSkeleton")
rig = bpy.data.objects.new("TurboProRig", armature)
scene.collection.objects.link(rig)
select_only([rig])
bpy.ops.object.mode_set(mode="EDIT")
bone_specs = {
    "hips": (None, (0, .023, .738), (0, .023, .815)),
    "spine": ("hips", (0, .023, .815), (0, .024, 1.005)),
    "chest": ("spine", (0, .024, 1.005), (0, .023, 1.243)),
    "head": ("chest", (0, .023, 1.243), (0, .032, 1.528)),
}
for sign, side in ((1, "l"), (-1, "r")):
    shoulder = (sign*.171, .016, 1.137)
    elbow = (sign*.317, -.004, .926)
    wrist = (sign*.399, -.031, .779)
    finger = (sign*.444, -.036, .710)
    bone_specs[f"upperarm.{side}"] = ("chest", shoulder, elbow)
    bone_specs[f"lowerarm.{side}"] = (f"upperarm.{side}", elbow, wrist)
    bone_specs[f"hand.{side}"] = (f"lowerarm.{side}", wrist, finger)
for name, (parent, head, tail) in bone_specs.items():
    bone = armature.edit_bones.new(name)
    bone.head, bone.tail = head, tail
    if parent:
        bone.parent = armature.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")

identity = Quaternion()
rig.animation_data_create()
for name, action in source_actions.items():
    source.animation_data.action = action
    source.animation_data.action_slot = action.slots[0]
    end = int(action.frame_range[1])
    target_action = bpy.data.actions.new(f"TurboPro_{name}")
    rig.animation_data.action = target_action
    previous = {}
    for frame in range(end + 1):
        scene.frame_set(frame)
        for target in rig.pose.bones:
            original = source.pose.bones[target.name]
            source_axes = original.bone.matrix_local.to_quaternion()
            target_axes = target.bone.matrix_local.to_quaternion()
            change_of_basis = target_axes.inverted() @ source_axes
            delta = original.rotation_quaternion @ baseline[target.name].inverted()
            strength = .76 if target.name.startswith(("upperarm", "lowerarm")) else .84
            if name == "Interact":
                # Aproxima os extremos da pose de espera para a transição no jogo.
                strength *= min(1, frame/4, (end-frame)/5)
            rotation = identity.slerp(change_of_basis @ delta @ change_of_basis.inverted(), strength)
            if target.name in previous:
                rotation.make_compatible(previous[target.name])
            previous[target.name] = rotation.copy()
            target.rotation_quaternion = rotation
            target.keyframe_insert(data_path="rotation_quaternion", frame=frame)
    slot = rig.animation_data.action_slot
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 0, target_action)
    strip.action_slot = slot
    track.mute = True
for obj in source_objects:
    bpy.data.objects.remove(obj, do_unlink=True)


def smoothstep(start, end, z):
    k = min(1., max(0., (z-start)/(end-start)))
    return k*k*(3.-2.*k)


def assign_weights(obj, section, side):
    groups = {name: obj.vertex_groups.new(name=name) for name in bone_specs}
    for vertex in obj.data.vertices:
        z = (obj.matrix_world @ vertex.co).z
        if section == "head":
            weights = {"head": 1.}
        elif section == "arm":
            elbow = smoothstep(.887,.960,z)
            weights = {f"upperarm.{side}": elbow, f"lowerarm.{side}": 1.-elbow}
        elif section == "hand":
            weights = {f"hand.{side}": 1.}
        elif section == "wrist":
            wrist = smoothstep(.777,.807,z)
            weights = {f"hand.{side}": 1.-wrist, f"lowerarm.{side}": wrist}
        elif section == "shoulder":
            weights = {f"upperarm.{side}": 1.}
        else:
            waist = smoothstep(.759,.884,z)
            chest = smoothstep(.895,1.079,z)
            neck = smoothstep(1.199,1.296,z) if section == "neck" else 0.
            weights = {"hips": 1.-waist, "spine": waist*(1.-chest),
                       "chest": waist*chest*(1.-neck), "head": waist*chest*neck}
        for name, weight in weights.items():
            if weight > .0001:
                groups[name].add([vertex.index], weight, "REPLACE")


def simplify_curl(obj):
    # Cada mecha aprovada é um tubo de anéis de 12 vértices. Mantém as
    # extremidades e reduz a amostragem sem alterar o caminho ou os UVs.
    original = obj.data
    source_sides = 12
    rings = len(original.vertices) // source_sides
    assert rings * source_sides == len(original.vertices)
    rows = list(range(0, rings-1, 2)) + [rings-1]
    columns = (0, 1.5, 3, 4.5, 6, 7.5, 9, 10.5)
    sides = len(columns)
    vertices = []
    for row in rows:
        for column in columns:
            left = int(column)
            right = (left+1) % source_sides
            vertices.append(original.vertices[row*source_sides+left].co.lerp(
                original.vertices[row*source_sides+right].co, column-left))
    faces = [tuple(reversed(range(sides)))]
    for ring in range(len(rows)-1):
        for side in range(sides):
            base = ring*sides
            next_side = (side+1) % sides
            faces.append((base+side, base+next_side, base+next_side+sides, base+side+sides))
    faces.append(tuple(range(len(vertices)-sides,len(vertices))))
    mesh = bpy.data.meshes.new(original.name + " jogo")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(original.materials[0])
    mesh.update()
    uv = mesh.uv_layers.new(name="UVMap")
    for face in mesh.polygons:
        face.use_smooth = True
        sides_in_face = {mesh.loops[index].vertex_index % sides for index in face.loop_indices}
        seam = sides_in_face == {0, sides-1}
        for index in face.loop_indices:
            row, column = divmod(mesh.loops[index].vertex_index, sides)
            uv.data[index].uv = (1. if seam and column == 0 else columns[column]/source_sides,
                                 rows[row]/(rings-1))
    obj.data = mesh


buckets = {"Cabelo": [], "Rosto": [], "Lentes": [], "Uniforme e corpo": []}
hair_objects = set(hair.objects)
for obj in objects:
    name = obj.name
    section, bucket = "body", "Uniforme e corpo"
    if obj in hair_objects:
        section, bucket = "head", "Cabelo"
    elif name.startswith(("Lente transparente", "Plaqueta do nariz")):
        section, bucket = "head", "Lentes"
    elif name.startswith("Face"):
        section, bucket = "head", "Rosto"
    elif name.startswith("Pescoço"):
        section = "neck"
    elif name.startswith(("Manga", "Punho", "Bandeira xadrez")):
        section = "shoulder"
    elif name.startswith("Braço"):
        section = "arm"
    elif name.startswith(("Palma", "Dedo", "Polegar")):
        section = "hand"
    elif name.startswith("Pulseira"):
        section = "wrist"
    elif min((obj.matrix_world @ v.co).z for v in obj.data.vertices) > 1.267:
        section = "head"

    select_only([obj])
    if obj.data.users > 1:
        obj.data = obj.data.copy()
    if obj in hair_objects and obj.data.uv_layers.active is not None:
        simplify_curl(obj)
    elif obj in hair_objects:
        obj.data.uv_layers.new(name="UVMap")
    for modifier in list(obj.modifiers):
        if modifier.type == "SUBSURF":
            modifier.levels = 0 if obj in hair_objects or bucket == "Rosto" else min(1, modifier.levels)
        if modifier.type == "SUBSURF" and modifier.levels == 0:
            obj.modifiers.remove(modifier)
        else:
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    if obj.data.uv_layers.active is not None:
        obj.data.uv_layers.active.name = "UVMap"
    assign_weights(obj, section, "l" if name.partition(".")[0].endswith(" E") else "r")
    buckets[bucket].append(obj)

models = []
for name, items in buckets.items():
    select_only(items)
    if len(items) > 1:
        bpy.ops.object.join()
    part = bpy.context.object
    part.name = name
    if part.data.uv_layers.get("UVMap") is not None:
        part.data.uv_layers.active = part.data.uv_layers["UVMap"]
        part.data.uv_layers["UVMap"].active_render = True
    select_only([part])
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    part.parent = rig
    mod = part.modifiers.new("Turbo Pro", "ARMATURE")
    mod.object = rig
    models.append(part)
    print(name, "vertices:", len(part.data.vertices))

for track in rig.animation_data.nla_tracks:
    track.mute = False
scene.frame_set(0)
select_only([rig]+models)
bpy.ops.export_scene.gltf(
    filepath=str(args.output.resolve()), export_format="GLB", use_selection=True,
    export_animations=True, export_animation_mode="NLA_TRACKS", export_frame_range=False,
    export_all_influences=False, export_apply=False, export_optimize_animation_size=True,
)
