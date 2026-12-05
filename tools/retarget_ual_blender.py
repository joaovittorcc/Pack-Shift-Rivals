"""PACK SHIFT RIVALS | Retarget próprio das animações UAL (Quaternius, CC0) para os personagens riggados.

Por que existe: o retarget automático da Godot (SkeletonProfileHumanoid + rest fixer) mapeava a pose T da UAL
sobre o rig em pose A dos nossos personagens e os braços entravam no corpo / iam para trás das costas.
Aqui o retarget é feito no Blender, osso a osso, pela DIREÇÃO de cada segmento (articulação -> próxima
articulação) em espaço de mundo:

    alvo_mundo(t) = fonte_mundo(t) * fonte_repouso^-1 * C * alvo_repouso

onde C é a menor rotação que leva a direção de repouso do osso do personagem até a direção de repouso do
mesmo osso na UAL. Assim cada braço, perna e coluna aponta exatamente para onde aponta na animação original,
seja qual for a pose de repouso (A ou T) do personagem. A pelve recebe a translação da UAL escalada pela
altura do quadril.

Entrada: GLB do personagem já riggado (assets/models/npcs/characters/<id>.glb, nomes de osso iguais aos da UAL).
Não lê nem altera a pasta NOVOS MODELOS 3D.

Uso:
  blender -b --python tools/retarget_ual_blender.py -- <personagem.glb> <UAL1_Standard.glb> <saida.glb>
"""
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

# Ação da UAL -> nome final da animação no jogo
ANIMS = {
    "Idle_Loop": "Idle",
    "Idle_Talking_Loop": "Idle_Talking",
    "Walk_Loop": "Walk",
    "Walk_Formal_Loop": "Walk_Formal",
    "Jog_Fwd_Loop": "Jog_Fwd",
    "Sprint_Loop": "Sprint",
    "Sitting_Enter": "Sitting_Enter",
    "Sitting_Idle_Loop": "Sitting_Idle",
    "Sitting_Talking_Loop": "Sitting_Talking",
    "Sitting_Exit": "Sitting_Exit",
    "Interact": "Interact",
    "PickUp_Table": "PickUp_Table",
    "Dance_Loop": "Dance",
    "Driving_Loop": "Driving",
    "Fixing_Kneeling": "Fixing_Kneeling",
    "Crouch_Idle_Loop": "Crouch_Idle",
    "Push_Loop": "Push",
    "Hit_Chest": "Hit_Chest",
    "Jump_Start": "Jump_Start",
}

# Osso -> osso cuja cabeça define a direção do segmento (fonte UAL / alvo personagem)
CHILD_SRC = {
    "pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01",
    "neck_01": "Head",
    "clavicle_l": "upperarm_l", "upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l", "hand_l": "middle_01_l",
    "clavicle_r": "upperarm_r", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r", "hand_r": "middle_01_r",
    "thigh_l": "calf_l", "calf_l": "foot_l", "foot_l": "ball_l", "ball_l": "ball_leaf_l",
    "thigh_r": "calf_r", "calf_r": "foot_r", "foot_r": "ball_r", "ball_r": "ball_leaf_r",
}


# Ossos mantidos em repouso (seguem o pai): a clavícula curta do rig automático tem direção de repouso muito
# diferente da UAL e girava até 80 graus, alargando o tronco. O braço recebe a direção certa mesmo assim.
KEEP_REST = {"clavicle_l", "clavicle_r"}


def rot_of(m: Matrix) -> Quaternion:
    return m.to_3x3().normalized().to_quaternion()


def is_t_pose(arm, max_drop_deg: float = 30.0) -> bool:
    """True quando os dois braços em repouso estão perto da horizontal."""
    import math
    for side in ("l", "r"):
        ua = arm.data.bones.get("upperarm_" + side)
        if ua is None:
            return False
        d = (arm.matrix_world @ ua.tail_local) - (arm.matrix_world @ ua.head_local)
        if math.degrees(math.atan2(-d.z, abs(d.x))) > max_drop_deg:
            return False
    return True


def split_armpit(mesh, arm, band_deg: float = 7.0) -> None:
    """Separa braço e tronco na axila. Os modelos vêm em pose A com o braço quase colado no corpo;
    o rig automático divide os vértices da lateral entre braço e coluna e a pele estica quando o
    braço desce ou balança. Aqui cada vértice perto do ombro vira braço ou tronco conforme o lado do
    plano que divide ao meio o ângulo entre o braço e a lateral do tronco (vista de frente),
    com uma faixa curta de transição suave."""
    import math
    vg = {g.name: g for g in mesh.vertex_groups}
    torso_names = ["spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01", "pelvis"]
    changed = 0
    for side in ("l", "r"):
        ua = arm.data.bones.get("upperarm_" + side)
        if ua is None or ("upperarm_" + side) not in vg:
            continue
        arm_names = ["upperarm_" + side, "lowerarm_" + side, "hand_" + side]
        sh = arm.matrix_world @ ua.head_local
        el = arm.matrix_world @ ua.tail_local
        sgn = 1.0 if sh.x > 0 else -1.0
        arm_ang = math.degrees(math.atan2(el.z - sh.z, (el.x - sh.x) * sgn))
        bis = (arm_ang + -90.0) / 2.0
        radius = (el - sh).length * 1.05
        idx_arm = {vg[n].index for n in arm_names if n in vg}
        idx_torso = {vg[n].index for n in torso_names if n in vg}
        spine3 = vg.get("spine_03")
        for v in mesh.data.vertices:
            co = mesh.matrix_world @ v.co
            if (co.x - 0.0) * sgn < 0.0:
                continue
            dx, dz = (co.x - sh.x) * sgn, co.z - sh.z
            if dz > 0.0 or math.hypot(dx, dz) > radius:
                continue
            ang = math.degrees(math.atan2(dz, dx))
            if ang > 0:
                continue
            t = (ang - bis) / band_deg  # >0 lado do braço
            w_arm = min(1.0, max(0.0, 0.5 + 0.5 * t))
            w_arm = w_arm * w_arm * (3 - 2 * w_arm)
            a_tot = sum(g.weight for g in v.groups if g.group in idx_arm)
            t_tot = sum(g.weight for g in v.groups if g.group in idx_torso)
            if a_tot + t_tot <= 1e-6:
                continue
            if a_tot <= 1e-6 and w_arm > 0.0:
                vg["upperarm_" + side].add([v.index], 1e-3, "REPLACE"); a_tot = 1e-3
            if t_tot <= 1e-6 and w_arm < 1.0:
                tgt_g = spine3 if spine3 is not None else vg["clavicle_" + side]
                tgt_g.add([v.index], 1e-3, "REPLACE"); t_tot = 1e-3
            items = [(mesh.vertex_groups[g.group].name, g.group, g.weight) for g in v.groups]
            for name, gi, gw in items:
                if gi in idx_arm:
                    nw = gw / a_tot * w_arm
                elif gi in idx_torso:
                    nw = gw / t_tot * (1.0 - w_arm)
                else:
                    continue
                if nw < 1e-4:
                    vg[name].remove([v.index])
                else:
                    vg[name].add([v.index], nw, "REPLACE")
            changed += 1
        print("AXILA", side, "angulo_braco %.1f bissetor %.1f" % (arm_ang, bis))
    # normaliza (vértices podem ter outros grupos, ex. perna)
    for v in mesh.data.vertices:
        tot = sum(g.weight for g in v.groups)
        if tot > 1e-6 and abs(tot - 1.0) > 1e-4:
            for g in v.groups:
                g.weight /= tot
    print("AXILA_VERTICES", changed)


def clavicle_to_upperarm(mesh, arm) -> None:
    """Como a clavícula fica parada, a pele que ela puxava além do ombro ficaria para trás quando o braço desce.
    Passa o peso da clavícula para o braço em todo vértice que já está do lado de fora da articulação do ombro."""
    vg = {g.name: g for g in mesh.vertex_groups}
    moved = 0
    for side in ("l", "r"):
        cl, ua = vg.get("clavicle_" + side), vg.get("upperarm_" + side)
        if cl is None or ua is None:
            continue
        sh_x = abs((arm.matrix_world @ arm.data.bones["upperarm_" + side].head_local).x)
        for v in mesh.data.vertices:
            w = 0.0
            for g in v.groups:
                if g.group == cl.index:
                    w = g.weight
            if w <= 0.0:
                continue
            co = mesh.matrix_world @ v.co
            if abs(co.x) > sh_x - 0.03:
                cl.remove([v.index])
                ua.add([v.index], w, "ADD")
                moved += 1
    print("CLAVICULA_PARA_BRACO", moved)


def cut_leg_bridges(mesh, pelvis_z: float) -> None:
    """Apaga faces finas que a IA de geração fundiu entre a perna esquerda e a direita (fios de calça)."""
    import bmesh
    names = {vg.index: vg.name for vg in mesh.vertex_groups}
    left = {"thigh_l", "calf_l", "foot_l", "ball_l"}
    right = {"thigh_r", "calf_r", "foot_r", "ball_r"}
    side = {}
    for v in mesh.data.vertices:
        lw = sum(g.weight for g in v.groups if names.get(g.group, "") in left)
        rw = sum(g.weight for g in v.groups if names.get(g.group, "") in right)
        side[v.index] = 1 if lw > 0.85 else (-1 if rw > 0.85 else 0)
    limit = pelvis_z * 0.80  # bem abaixo do gancho da calça
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bad = []
    for f in bm.faces:
        if max(v.co.z for v in f.verts) > limit:
            continue
        sides = {side[v.index] for v in f.verts}
        # ponte de verdade atravessa o vão entre as pernas: tem aresta longa (> 1,5 cm)
        if 1 in sides and -1 in sides and max(e.calc_length() for e in f.edges) > 0.015:
            bad.append(f)
    if bad:
        bmesh.ops.delete(bm, geom=bad, context="FACES_ONLY")
        bm.to_mesh(mesh.data)
    bm.free()
    print("PONTES_PERNA", len(bad))


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:]
    char_path, ual_path, out_path = args[0], args[1], args[2]

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=char_path)
    tgt = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    tgt_mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.parent == tgt)
    for o in list(bpy.data.objects):
        if o not in (tgt, tgt_mesh):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=ual_path)
    src = next(o for o in bpy.data.objects if o not in before and o.type == "ARMATURE")
    for o in list(bpy.data.objects):
        if o not in before and o is not src:
            bpy.data.objects.remove(o)
    ual_actions = list(bpy.data.actions)

    scene = bpy.context.scene
    tgt.animation_data_create()
    src.animation_data_create()
    for pb in tgt.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = Matrix.Identity(4)

    tw, sw = tgt.matrix_world, src.matrix_world
    tbones = tgt.data.bones
    sbones = src.data.bones
    names = [b.name for b in tbones if b.name in sbones]

    def head_w(obj, bone):
        return obj.matrix_world @ bone.head_local

    t_rest = {n: rot_of(tw @ tbones[n].matrix_local) for n in names}
    s_rest = {n: rot_of(sw @ sbones[n].matrix_local) for n in names}
    corr = {}
    for n in names:
        c = Quaternion()
        if n in CHILD_SRC and CHILD_SRC[n] in sbones:
            d_s = head_w(src, sbones[CHILD_SRC[n]]) - head_w(src, sbones[n])
            ch = CHILD_SRC[n]
            if ch in tbones:
                d_t = head_w(tgt, tbones[ch]) - head_w(tgt, tbones[n])
            else:  # mão / dedo do pé: o alvo não tem o osso filho, usa a ponta do próprio osso
                d_t = (tw @ tbones[n].tail_local) - head_w(tgt, tbones[n])
            if d_s.length > 1e-5 and d_t.length > 1e-5:
                c = d_t.normalized().rotation_difference(d_s.normalized())
        corr[n] = c

    # ordem hierárquica (pais antes dos filhos)
    def depth(b):
        d = 0
        while b.parent:
            b = b.parent
            d += 1
        return d

    order = sorted(names, key=lambda n: depth(tbones[n]))
    hip_ratio = head_w(tgt, tbones["pelvis"]).z / max(head_w(src, sbones["pelvis"]).z, 1e-4)
    s_pelvis_rest = head_w(src, sbones["pelvis"])

    made = 0
    for src_name, out_name in ANIMS.items():
        act = bpy.data.actions.get(src_name)
        if act is None:
            print("FALTA", src_name)
            continue
        src.animation_data.action = act
        if hasattr(src.animation_data, "action_slot") and act.slots:
            src.animation_data.action_slot = act.slots[0]
        f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
        new = bpy.data.actions.new("RT__" + out_name)
        new.use_fake_user = True
        tgt.animation_data.action = new
        prev = {}
        for f in range(f0, f1 + 1):
            scene.frame_set(f)
            pose_w = {}
            for n in order:
                par = tbones[n].parent
                if n in KEEP_REST and par is not None and par.name in pose_w:
                    rest_rel = t_rest[par.name].inverted() @ t_rest[n]
                    pose_w[n] = pose_w[par.name] @ rest_rel
                    pb = tgt.pose.bones[n]
                    pb.rotation_quaternion = Quaternion()
                    pb.keyframe_insert("rotation_quaternion", frame=f - f0)
                    continue
                s_now = rot_of(sw @ src.pose.bones[n].matrix)
                t_now = s_now @ s_rest[n].inverted() @ corr[n] @ t_rest[n]
                pose_w[n] = t_now
                if par is not None and par.name in pose_w:
                    rest_rel = t_rest[par.name].inverted() @ t_rest[n]
                    local = rest_rel.inverted() @ pose_w[par.name].inverted() @ t_now
                elif par is not None:
                    # pai sem correspondente (ex.: root): pai fica em repouso
                    local = t_rest[n].inverted() @ t_now
                else:
                    local = t_rest[n].inverted() @ t_now
                local.normalize()
                if n in prev and prev[n].dot(local) < 0.0:
                    local.negate()
                prev[n] = local
                pb = tgt.pose.bones[n]
                pb.rotation_quaternion = local
                pb.keyframe_insert("rotation_quaternion", frame=f - f0)
                if n == "pelvis":
                    s_p = (sw @ src.pose.bones[n].matrix).translation
                    delta_w = (s_p - s_pelvis_rest) * hip_ratio
                    loc = t_rest[n].inverted() @ delta_w
                    pb.location = loc
                    pb.keyframe_insert("location", frame=f - f0)
        made += 1
        print("ANIM", out_name, f1 - f0 + 1, "quadros")

    # remove TODAS as ações da UAL (senão o exportador leva as cruas junto) e dá o nome final às novas
    bpy.data.objects.remove(src)
    for a in ual_actions:
        bpy.data.actions.remove(a)
    for a in list(bpy.data.actions):
        if a.name.startswith("RT__"):
            a.name = a.name[4:]
    tgt.animation_data.action = bpy.data.actions.get("Idle")
    cut_leg_bridges(tgt_mesh, head_w(tgt, tbones["pelvis"]).z)
    # Ajustes de ombro/axila só valem para os modelos antigos (braço junto ao corpo). Em pose T eles
    # criam um corte duro no ombro e amassam o tecido.
    if not is_t_pose(tgt):
        clavicle_to_upperarm(tgt_mesh, tgt)
        if "--no-axila" not in sys.argv:
            split_armpit(tgt_mesh, tgt)
    for pb in tgt.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)

    bpy.ops.object.select_all(action="DESELECT")
    tgt.select_set(True)
    tgt_mesh.select_set(True)
    bpy.context.view_layer.objects.active = tgt
    bpy.ops.export_scene.gltf(
        filepath=out_path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
        export_skins=True, export_all_influences=False, export_def_bones=False,
        export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
        export_materials="EXPORT", export_image_format="AUTO", export_tangents=False,
    )
    print("EXPORTADO", out_path, "animacoes", made)


main()
