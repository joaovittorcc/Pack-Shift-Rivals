"""Troca Idle e Idle_Talking de um NPC por versões calmas, partindo da pose de repouso do próprio modelo.

Por que: o Idle retargetado da UAL abre as pernas como em posição de luta e puxa os braços para dentro do corpo.
O modelo parado, como foi gerado, é bom. Aqui só entra respiração, cabeça e um gesto leve de conversa.
Malha, pesos e textura não mudam.

Uso: blender -b --python tools/npc_calm_idle.py -- <entrada.glb> <saida.glb>
"""

import math
import sys

import bpy
from mathutils import Quaternion, Vector

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
FRAMES = 96
STEP = 8


def pose_for(bone: str, phase: float, talking: bool):
    """Rotação em eixos do mundo (eixo, graus) de um osso no instante `phase` (0..2pi)."""
    breath = math.sin(phase)
    if bone == "spine_02":
        return X, 0.8 * breath
    if bone == "spine_03":
        return X, 0.6 * breath
    if bone == "Head":
        if talking:
            return X, 3.0 * math.sin(2 * phase)
        return Z, 2.5 * math.sin(phase + 1.2)
    if bone == "upperarm_l":
        return Y, -0.9 * breath
    if bone == "upperarm_r":
        return Y, 0.9 * breath
    if talking and bone == "lowerarm_r":
        # personagem olha para -Y: rotação negativa em X leva o antebraço para a frente
        return X, -16.0 - 8.0 * math.sin(2 * phase)
    return None


def build_action(arm, name: str, talking: bool) -> None:
    old = bpy.data.actions.get(name)
    if old is not None:
        bpy.data.actions.remove(old)
    action = bpy.data.actions.new(name)
    arm.animation_data.action = action
    for frame in range(0, FRAMES + 1, STEP):
        phase = 2 * math.pi * frame / FRAMES
        for pb in arm.pose.bones:
            pb.rotation_mode = "QUATERNION"
            pose = pose_for(pb.name, phase, talking)
            if pose is None:
                pb.rotation_quaternion = Quaternion()
            else:
                rest = (arm.matrix_world @ pb.bone.matrix_local).to_quaternion()
                world = Quaternion(pose[0], math.radians(pose[1]))
                pb.rotation_quaternion = rest.inverted() @ world @ rest
            pb.location = (0, 0, 0)
            pb.keyframe_insert("rotation_quaternion", frame=frame)
        arm.pose.bones["pelvis"].keyframe_insert("location", frame=frame)


def main() -> None:
    source, target = sys.argv[sys.argv.index("--") + 1:]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=source)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == arm)
    count = len(bpy.data.actions)
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = None
    build_action(arm, "Idle", False)
    build_action(arm, "Idle_Talking", True)
    arm.animation_data.action = bpy.data.actions["Idle"]
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = arm
    # mesmos parâmetros de exportação do retarget
    bpy.ops.export_scene.gltf(
        filepath=target, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
        export_skins=True, export_all_influences=False, export_def_bones=False,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_materials="EXPORT", export_image_format="AUTO", export_tangents=False,
    )
    print("CALMO", target, "animacoes", count, "->", len(bpy.data.actions))


main()
