"""
Automated humanoid rigging pipeline for Pack Shift Rivals 3D characters (Blender 5.3).
Imports a static Tripo .glb mesh, measures anatomical landmarks directly from the mesh,
builds an armature matching UAL1_Standard bone names (for Godot SkeletonProfileHumanoid
retargeting), applies heat-diffusion skinning with anatomical anti-bleed cleanup,
and exports a clean rigged .glb ready for Godot 4.7.2.

Usage:
  blender --background --python tools/rig_character_ual.py -- \
      --input "NOVOS MODELOS 3D/dante.glb" \
      --output "assets/models/npcs/characters/dante.glb" \
      --height 1.82
"""

import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1:]
    else:
        argv = []
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True, help="Source static .glb path")
    parser.add_argument("--output", required=True, help="Target rigged .glb path")
    parser.add_argument("--height", type=float, default=1.75, help="Target character height in meters")
    parser.add_argument("--symmetrize-arms", action="store_true", help="Mirror narrower arm side to avoid waist prop skew")
    parser.add_argument("--strict-hand-cutoff", action="store_true", help="Tighten arm-to-leg/strap anti-bleed below wrists")
    parser.add_argument("--mirror-arm-from", choices=["l", "r"], default=None, help="Mirror arm landmarks from this side (use when hair/props confuse one side)")
    parser.add_argument("--cut-arm-bridges", action="store_true", help="Remove AI-fused bridge faces directly linking hands/forearms to thighs/hips")
    return parser.parse_args(argv)


def percentile(vals, p):
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = max(0, min(len(s) - 1, int(round((len(s) - 1) * p))))
    return s[idx]


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def dist_point_to_segment(pt: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    ab_len_sq = ab.length_squared
    if ab_len_sq < 1e-10:
        return (pt - a).length
    t = clamp((pt - a).dot(ab) / ab_len_sq, 0.0, 1.0)
    proj = a + ab * t
    return (pt - proj).length


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_and_normalize_mesh(input_path: str, target_height: float):
    bpy.ops.import_scene.gltf(filepath=input_path)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError(f"No mesh found in {input_path}")

    # Deselect all, select meshes, join into one clean mesh
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh_obj = bpy.context.view_layer.objects.active
    mesh_obj.name = "CharacterMesh"

    # Unparent from any empty nodes while keeping world transform
    if mesh_obj.parent is not None:
        mw = mesh_obj.matrix_world.copy()
        mesh_obj.parent = None
        mesh_obj.matrix_world = mw

    # Remove leftover non-mesh empties
    for o in list(bpy.data.objects):
        if o != mesh_obj:
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Check raw bounds & facing direction
    verts = [v.co.copy() for v in mesh_obj.data.vertices]
    min_z = min(v.z for v in verts)
    max_z = max(v.z for v in verts)
    raw_h = max(max_z - min_z, 1e-4)

    # Check if toes point toward -Y (expected) or +Y (needs 180 deg Z rotation)
    foot_verts = [v for v in verts if v.z < min_z + 0.06 * raw_h]
    ankle_verts = [v for v in verts if min_z + 0.09 * raw_h <= v.z <= min_z + 0.15 * raw_h]
    if foot_verts and ankle_verts:
        ankle_y = sum(v.y for v in ankle_verts) / len(ankle_verts)
        front_neg = ankle_y - min(v.y for v in foot_verts)
        front_pos = max(v.y for v in foot_verts) - ankle_y
        if front_pos > front_neg * 1.15:
            mesh_obj.rotation_euler.z = math.pi
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
            verts = [v.co.copy() for v in mesh_obj.data.vertices]
            print("  Rotated character 180 deg around Z to face -Y")

    # Scale to target_height and center X/Y at origin with feet on Z=0
    scale_f = target_height / raw_h
    mesh_obj.scale = (scale_f, scale_f, scale_f)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    verts = [v.co.copy() for v in mesh_obj.data.vertices]
    min_z = min(v.z for v in verts)
    max_z = max(v.z for v in verts)
    H = max_z - min_z
    torso_verts = [v for v in verts if min_z + 0.48 * H <= v.z <= min_z + 0.72 * H]
    cx = percentile([v.x for v in torso_verts], 0.5) if torso_verts else 0.0
    cy = percentile([v.y for v in torso_verts], 0.5) if torso_verts else 0.0

    mesh_obj.location = (-cx, -cy, -min_z)
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    # Clean duplicate vertices gently and fix normals for heat weighting
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(mesh_obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.update_edit_mesh(mesh_obj.data)
    bpy.ops.object.mode_set(mode="OBJECT")

    return mesh_obj


def slice_verts(verts, z_center, half_band):
    z0, z1 = z_center - half_band, z_center + half_band
    return [v for v in verts if z0 <= v.z <= z1]


def detect_arm_side(verts, H, z_shoulder, side_sign: float):
    """
    Traces arm centerline for left (side_sign=+1) or right (side_sign=-1).
    Returns dict with shoulder, elbow, wrist, hand_tip Vector positions and torso_boundary_x.
    """
    # Shoulder band
    sh_band = [v for v in slice_verts(verts, z_shoulder, 0.025 * H) if v.x * side_sign > 0.02 * H]
    if not sh_band:
        sx = side_sign * 0.105 * H
        sy = 0.0
    else:
        outer_x = percentile([v.x * side_sign for v in sh_band], 0.96)
        sx = side_sign * clamp(outer_x * 0.74, 0.072 * H, 0.145 * H)
        sh_outer = [v for v in sh_band if v.x * side_sign >= abs(sx) * 0.80]
        sy = sum(v.y for v in sh_outer) / max(1, len(sh_outer))
    shoulder = Vector((sx, sy, z_shoulder))

    # Measure leg/hip outer width at thigh level (0.34*H) to know where hands end
    thigh_band = [v for v in slice_verts(verts, 0.34 * H, 0.025 * H) if v.x * side_sign > 0.0]
    thigh_outer = percentile([v.x * side_sign for v in thigh_band], 0.96) if thigh_band else 0.095 * H

    # Also measure torso width just below armpit by scanning for an X-gap between torso and arm
    armpit_z = z_shoulder - 0.08 * H
    torso_edge_samples = []
    arm_samples = []  # (z, arm_cx, arm_cy, outer_x)

    for step in range(18):
        z = (z_shoulder - 0.04 * H) - step * (0.022 * H)
        if z < 0.38 * H:
            break
        band = [v for v in slice_verts(verts, z, 0.015 * H) if v.x * side_sign > 0.01 * H]
        if len(band) < 6:
            continue
        xs = sorted(v.x * side_sign for v in band)
        outer_x = percentile(xs, 0.97)
        # Check if there is a clear gap between torso and arm in this slice
        best_gap = 0.0
        gap_mid = None
        for i in range(len(xs) - 1):
            if xs[i] < 0.04 * H or xs[i + 1] > outer_x - 0.015 * H:
                continue
            g = xs[i + 1] - xs[i]
            if g > best_gap:
                best_gap = g
                gap_mid = 0.5 * (xs[i] + xs[i + 1])

        if best_gap > 0.008 * H and gap_mid is not None:
            torso_edge_samples.append(gap_mid)
            arm_pts = [v for v in band if v.x * side_sign >= gap_mid]
        else:
            # No air gap (tight coat or sleeve close to body): take outer 0.042*H strip as arm
            strip_in = max(0.065 * H, outer_x - 0.044 * H)
            arm_pts = [v for v in band if v.x * side_sign >= strip_in]

        if arm_pts:
            # Arm terminates once outer silhouette drops down to thigh width below 0.52*H
            if z < 0.52 * H and outer_x < thigh_outer + 0.018 * H and best_gap <= 0.008 * H:
                break
            ax = sum(v.x for v in arm_pts) / len(arm_pts)
            ay = sum(v.y for v in arm_pts) / len(arm_pts)
            arm_samples.append((z, ax, ay, outer_x))

    # Determine wrist & hand tip height
    if arm_samples:
        z_tip_raw = min(s[0] for s in arm_samples)
    else:
        z_tip_raw = 0.44 * H
    z_hand_tip = clamp(z_tip_raw, 0.40 * H, 0.47 * H)
    z_wrist = clamp(z_hand_tip + 0.048 * H, 0.45 * H, 0.52 * H)
    z_elbow = 0.52 * z_shoulder + 0.48 * z_wrist

    def interp_arm(target_z, fallback_x, fallback_y):
        near = [s for s in arm_samples if abs(s[0] - target_z) <= 0.035 * H]
        if near:
            ax = sum(s[1] for s in near) / len(near)
            ay = sum(s[2] for s in near) / len(near)
            return ax, ay
        return fallback_x, fallback_y

    ex, ey = interp_arm(z_elbow, sx * 1.18, sy + 0.01 * H)
    wx, wy = interp_arm(z_wrist, sx * 1.32, sy - 0.005 * H)

    # Ensure arm stays outside torso core and elbow has slight backward bend (+Y) for clean FK/IK
    min_arm_x = abs(sx) * 0.98
    ex = side_sign * max(abs(ex), min_arm_x)
    wx = side_sign * max(abs(wx), min_arm_x)
    ey = max(ey, 0.5 * (sy + wy) + 0.006 * H)

    elbow = Vector((ex, ey, z_elbow))
    wrist = Vector((wx, wy, z_wrist))
    hand_dir = (wrist - elbow).normalized()
    hand_tip = wrist + hand_dir * (0.055 * H)

    # Estimate torso-arm boundary X
    if torso_edge_samples:
        torso_boundary_x = percentile(torso_edge_samples, 0.5)
    else:
        torso_boundary_x = clamp(abs(sx) * 0.92, 0.075 * H, 0.135 * H)

    return {
        "shoulder": shoulder,
        "elbow": elbow,
        "wrist": wrist,
        "hand_tip": hand_tip,
        "torso_boundary_x": torso_boundary_x,
        "armpit_z": armpit_z,
    }


def detect_arm_side_tpose(verts, H, z_shoulder, side_sign: float):
    """Pose T: braço na horizontal. Segue o centro do braço em fatias verticais (X) do ombro à ponta da mão."""
    # Meia-largura do tronco: mínimo entre fatias abaixo do ombro. Em jaquetas largas ou braço caído a fatia do peito
    # pega a manga e o limite do tronco vai longe demais (ombro e cotovelo ficam fora do braço).
    halves = []
    for off in (0.10, 0.14, 0.18, 0.22):
        sl = [v for v in slice_verts(verts, z_shoulder - off * H, 0.015 * H) if v.x * side_sign > 0.0]
        if sl:
            halves.append(percentile([v.x * side_sign for v in sl], 0.97))
    torso_half = min(halves) * 1.08 if halves else 0.12 * H
    upper = [v for v in verts if v.z > z_shoulder - 0.16 * H and v.z < z_shoulder + 0.10 * H and v.x * side_sign > torso_half]
    tip_x = percentile([v.x * side_sign for v in upper], 0.995)

    def center_at(x_abs, fallback_z):
        sl = [v for v in upper if abs(v.x * side_sign - x_abs) < 0.012 * H]
        if len(sl) < 4:
            return Vector((side_sign * x_abs, 0.0, fallback_z))
        zs = sorted(v.z for v in sl)
        zc = 0.5 * (percentile(zs, 0.05) + percentile(zs, 0.95))
        yc = sum(v.y for v in sl) / len(sl)
        return Vector((side_sign * x_abs, yc, zc))

    sx = torso_half * 0.80
    shoulder = center_at(sx, z_shoulder)
    shoulder.z = max(shoulder.z, z_shoulder - 0.02 * H)
    wx = tip_x - 0.10 * H
    wrist = center_at(wx, shoulder.z)
    ex = sx + 0.52 * (wx - sx)
    elbow = center_at(ex, shoulder.z)
    elbow.y = max(elbow.y, 0.5 * (shoulder.y + wrist.y) + 0.006 * H)
    hand_tip = center_at(tip_x - 0.01 * H, wrist.z)
    print(f"  T-pose arm {side_sign:+.0f}: shoulder x={sx:.3f} elbow x={ex:.3f} wrist x={wx:.3f} tip x={tip_x:.3f}")
    return {
        "shoulder": shoulder,
        "elbow": elbow,
        "wrist": wrist,
        "hand_tip": hand_tip,
        "torso_boundary_x": torso_half,
        "armpit_z": z_shoulder - 0.08 * H,
    }


def detect_landmarks(mesh_obj, H: float):
    verts = [v.co.copy() for v in mesh_obj.data.vertices]

    # 1. Neck height: narrowest X span between 0.78*H and 0.87*H
    best_neck_z = 0.83 * H
    best_neck_w = 1e9
    for step in range(10):
        z = (0.78 + step * 0.01) * H
        band = slice_verts(verts, z, 0.012 * H)
        if len(band) < 10:
            continue
        xs = [v.x for v in band]
        w = percentile(xs, 0.95) - percentile(xs, 0.05)
        if w < best_neck_w:
            best_neck_w = w
            best_neck_z = z
    z_neck = clamp(best_neck_z, 0.80 * H, 0.855 * H)
    neck_band = slice_verts(verts, z_neck, 0.015 * H)
    neck_y = sum(v.y for v in neck_band) / max(1, len(neck_band))

    # 2. Crotch height: highest slice in [0.35*H, 0.52*H] with center leg gap
    z_crotch = 0.455 * H
    for step in range(20):
        z = (0.35 + step * 0.009) * H
        band = slice_verts(verts, z, 0.010 * H)
        center = [v for v in band if abs(v.x) < 0.016 * H]
        if len(center) < 6:
            z_crotch = z
    z_crotch = clamp(z_crotch, 0.42 * H, 0.49 * H)

    # 3. Leg centerlines (left=+X, right=-X)
    def leg_center(z_lvl, side_sign, fallback_x):
        band = [v for v in slice_verts(verts, z_lvl, 0.022 * H) if v.x * side_sign > 0.01 * H]
        if not band:
            return Vector((side_sign * fallback_x, 0.0, z_lvl))
        lx = sum(v.x for v in band) / len(band)
        ly = sum(v.y for v in band) / len(band)
        lx = side_sign * clamp(abs(lx), 0.042 * H, 0.115 * H)
        return Vector((lx, ly, z_lvl))

    z_ankle = 0.062 * H
    z_knee = clamp(z_crotch * 0.58, 0.24 * H, 0.29 * H)
    z_hip = clamp(z_crotch + 0.045 * H, 0.47 * H, 0.53 * H)

    ankle_l = leg_center(z_ankle, +1.0, 0.068 * H)
    ankle_r = leg_center(z_ankle, -1.0, 0.068 * H)
    knee_l = leg_center(z_knee, +1.0, 0.068 * H)
    knee_r = leg_center(z_knee, -1.0, 0.068 * H)
    thigh_mid_l = leg_center(z_crotch - 0.04 * H, +1.0, 0.065 * H)
    thigh_mid_r = leg_center(z_crotch - 0.04 * H, -1.0, 0.065 * H)

    # Slight forward knee hint (-Y) for clean knee bend direction
    knee_l.y = min(knee_l.y, 0.5 * (thigh_mid_l.y + ankle_l.y) - 0.008 * H)
    knee_r.y = min(knee_r.y, 0.5 * (thigh_mid_r.y + ankle_r.y) - 0.008 * H)

    pelvis_band = slice_verts(verts, z_hip, 0.025 * H)
    pelvis_y = sum(v.y for v in pelvis_band) / max(1, len(pelvis_band))
    hip_l = Vector((clamp(thigh_mid_l.x * 0.92, 0.048 * H, 0.088 * H), pelvis_y, z_hip))
    hip_r = Vector((-clamp(abs(thigh_mid_r.x) * 0.92, 0.048 * H, 0.088 * H), pelvis_y, z_hip))

    # Feet / toes
    foot_l_verts = [v for v in verts if v.z < 0.045 * H and v.x > 0.0]
    foot_r_verts = [v for v in verts if v.z < 0.045 * H and v.x < 0.0]
    min_yl = min((v.y for v in foot_l_verts), default=-0.08 * H)
    min_yr = min((v.y for v in foot_r_verts), default=-0.08 * H)
    ball_l = Vector((ankle_l.x, ankle_l.y + 0.65 * (min_yl - ankle_l.y), 0.014 * H))
    toe_l = Vector((ankle_l.x, min_yl + 0.008 * H, 0.014 * H))
    ball_r = Vector((ankle_r.x, ankle_r.y + 0.65 * (min_yr - ankle_r.y), 0.014 * H))
    toe_r = Vector((ankle_r.x, min_yr + 0.008 * H, 0.014 * H))

    # Spine chain
    z_shoulder = clamp(z_neck - 0.045 * H, 0.74 * H, 0.805 * H)
    pelvis = Vector((0.0, pelvis_y, z_hip))
    spine_01 = Vector((0.0, pelvis_y * 0.8 + neck_y * 0.2, z_hip + 0.22 * (z_neck - z_hip)))
    spine_02 = Vector((0.0, pelvis_y * 0.5 + neck_y * 0.5, z_hip + 0.48 * (z_neck - z_hip)))
    spine_03 = Vector((0.0, pelvis_y * 0.2 + neck_y * 0.8, z_hip + 0.76 * (z_neck - z_hip)))
    neck = Vector((0.0, neck_y, z_neck))
    head_base = Vector((0.0, neck_y, z_neck + 0.032 * H))
    head_top = Vector((0.0, neck_y, 0.965 * H))

    # Arms
    sh_wide = [abs(v.x) for v in verts if abs(v.z - z_shoulder) < 0.06 * H]
    if sh_wide and percentile(sh_wide, 0.995) > 0.30 * H:
        print("  Pose T detectada (braços na horizontal)")
        arm_l = detect_arm_side_tpose(verts, H, z_shoulder, +1.0)
        arm_r = detect_arm_side_tpose(verts, H, z_shoulder, -1.0)
    else:
        arm_l = detect_arm_side(verts, H, z_shoulder, +1.0)
        arm_r = detect_arm_side(verts, H, z_shoulder, -1.0)

    clav_l_head = Vector((0.022 * H, neck_y - 0.01 * H, z_shoulder + 0.01 * H))
    clav_r_head = Vector((-0.022 * H, neck_y - 0.01 * H, z_shoulder + 0.01 * H))

    return {
        "H": H,
        "z_crotch": z_crotch,
        "z_neck": z_neck,
        "z_shoulder": z_shoulder,
        "pelvis": pelvis,
        "spine_01": spine_01,
        "spine_02": spine_02,
        "spine_03": spine_03,
        "neck": neck,
        "head_base": head_base,
        "head_top": head_top,
        "clav_l_head": clav_l_head,
        "clav_r_head": clav_r_head,
        "arm_l": arm_l,
        "arm_r": arm_r,
        "hip_l": hip_l,
        "hip_r": hip_r,
        "knee_l": knee_l,
        "knee_r": knee_r,
        "ankle_l": ankle_l,
        "ankle_r": ankle_r,
        "ball_l": ball_l,
        "ball_r": ball_r,
        "toe_l": toe_l,
        "toe_r": toe_r,
    }


def build_armature(lm):
    H = lm["H"]
    arm_data = bpy.data.armatures.new("Armature")
    arm_obj = bpy.data.objects.new("Armature", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    arm_obj.select_set(True)

    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent_name=None, deform=True):
        b = eb.new(name)
        b.head = head.copy()
        if (tail - head).length < 0.005:
            tail = head + Vector((0.0, 0.0, 0.04))
        b.tail = tail.copy()
        b.use_deform = deform
        if parent_name is not None:
            b.parent = eb[parent_name]
            b.use_connect = False
        return b

    # Exact UAL1_Standard bone names for shared ual_bonemap.tres
    add_bone("root", Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, 0.12 * H)), None, deform=False)
    add_bone("pelvis", lm["pelvis"], lm["spine_01"], "root", deform=True)
    add_bone("spine_01", lm["spine_01"], lm["spine_02"], "pelvis", deform=True)
    add_bone("spine_02", lm["spine_02"], lm["spine_03"], "spine_01", deform=True)
    add_bone("spine_03", lm["spine_03"], lm["neck"], "spine_02", deform=True)
    add_bone("neck_01", lm["neck"], lm["head_base"], "spine_03", deform=True)
    add_bone("Head", lm["head_base"], lm["head_top"], "neck_01", deform=True)

    # Left arm
    al = lm["arm_l"]
    add_bone("clavicle_l", lm["clav_l_head"], al["shoulder"], "spine_03", deform=True)
    add_bone("upperarm_l", al["shoulder"], al["elbow"], "clavicle_l", deform=True)
    add_bone("lowerarm_l", al["elbow"], al["wrist"], "upperarm_l", deform=True)
    add_bone("hand_l", al["wrist"], al["hand_tip"], "lowerarm_l", deform=True)

    # Right arm
    ar = lm["arm_r"]
    add_bone("clavicle_r", lm["clav_r_head"], ar["shoulder"], "spine_03", deform=True)
    add_bone("upperarm_r", ar["shoulder"], ar["elbow"], "clavicle_r", deform=True)
    add_bone("lowerarm_r", ar["elbow"], ar["wrist"], "upperarm_r", deform=True)
    add_bone("hand_r", ar["wrist"], ar["hand_tip"], "lowerarm_r", deform=True)

    # Left leg
    add_bone("thigh_l", lm["hip_l"], lm["knee_l"], "pelvis", deform=True)
    add_bone("calf_l", lm["knee_l"], lm["ankle_l"], "thigh_l", deform=True)
    add_bone("foot_l", lm["ankle_l"], lm["ball_l"], "calf_l", deform=True)
    add_bone("ball_l", lm["ball_l"], lm["toe_l"], "foot_l", deform=True)

    # Right leg
    add_bone("thigh_r", lm["hip_r"], lm["knee_r"], "pelvis", deform=True)
    add_bone("calf_r", lm["knee_r"], lm["ankle_r"], "thigh_r", deform=True)
    add_bone("foot_r", lm["ankle_r"], lm["ball_r"], "calf_r", deform=True)
    add_bone("ball_r", lm["ball_r"], lm["toe_r"], "foot_r", deform=True)

    # Align bone rolls cleanly for humanoid retargeting
    bpy.ops.armature.select_all(action="SELECT")
    bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm_obj


def assign_fallback_weights(mesh_obj, arm_obj, lm, target_vert_indices=None):
    """Soft anatomical distance skinning used as fallback if Bone Heat leaves vertices unweighted."""
    H = lm["H"]
    bone_segs = {}
    for b in arm_obj.data.bones:
        if not b.use_deform:
            continue
        bone_segs[b.name] = (b.head_local.copy(), b.tail_local.copy())

    vgroups = {}
    for bname in bone_segs:
        vg = mesh_obj.vertex_groups.get(bname)
        if vg is None:
            vg = mesh_obj.vertex_groups.new(name=bname)
        vgroups[bname] = vg

    arm_l_names = {"upperarm_l", "lowerarm_l", "hand_l"}
    arm_r_names = {"upperarm_r", "lowerarm_r", "hand_r"}
    leg_l_names = {"thigh_l", "calf_l", "foot_l", "ball_l"}
    leg_r_names = {"thigh_r", "calf_r", "foot_r", "ball_r"}
    torso_names = {"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "clavicle_r"}

    tb_l = lm["arm_l"]["torso_boundary_x"]
    tb_r = lm["arm_r"]["torso_boundary_x"]
    armpit_z = min(lm["arm_l"]["armpit_z"], lm["arm_r"]["armpit_z"])
    z_crotch = lm["z_crotch"]

    indices = target_vert_indices if target_vert_indices is not None else range(len(mesh_obj.data.vertices))
    for vi in indices:
        co = mesh_obj.data.vertices[vi].co
        # Determine allowed bone subset anatomically
        if co.z > lm["z_neck"] + 0.015 * H:
            allowed = {"neck_01", "Head"}
        elif co.z < z_crotch - 0.01 * H:
            allowed = leg_l_names if co.x >= 0.0 else leg_r_names
        elif co.z < armpit_z and co.x > tb_l:
            allowed = arm_l_names
        elif co.z < armpit_z and co.x < -tb_r:
            allowed = arm_r_names
        elif co.z < armpit_z:
            allowed = torso_names | (leg_l_names if co.x >= 0.0 else leg_r_names)
        else:
            allowed = set(bone_segs.keys())
            if co.x > 0.01 * H:
                allowed -= (arm_r_names | leg_r_names | {"clavicle_r"})
            elif co.x < -0.01 * H:
                allowed -= (arm_l_names | leg_l_names | {"clavicle_l"})

        dists = []
        for bname in allowed:
            a, b = bone_segs[bname]
            d = dist_point_to_segment(co, a, b)
            dists.append((d, bname))
        dists.sort(key=lambda x: x[0])
        top = dists[:3]
        sigma = 0.035 * H
        weights = [(bname, math.exp(-((d / sigma) ** 2))) for d, bname in top]
        total = sum(w for _, w in weights)
        if total <= 1e-12:
            weights = [(top[0][1], 1.0)]
            total = 1.0
        for bname, w in weights:
            vgroups[bname].add([vi], w / total, "REPLACE")


def cleanup_weights_antibleed(mesh_obj, arm_obj, lm):
    """
    Prevents cross-leg bleed, left/right arm bleed, and narrow A-pose arm-to-hip bleed.
    Also enforces <= 4 bone weights per vertex and full normalization.
    """
    H = lm["H"]
    z_crotch = lm["z_crotch"]
    armpit_l = lm["arm_l"]["armpit_z"]
    armpit_r = lm["arm_r"]["armpit_z"]
    tb_l = lm["arm_l"]["torso_boundary_x"]
    tb_r = lm["arm_r"]["torso_boundary_x"]

    vg_by_idx = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    vg_by_name = {vg.name: vg for vg in mesh_obj.vertex_groups}

    arm_l_set = {"upperarm_l", "lowerarm_l", "hand_l"}
    arm_r_set = {"upperarm_r", "lowerarm_r", "hand_r"}
    leg_l_set = {"thigh_l", "calf_l", "foot_l", "ball_l"}
    leg_r_set = {"thigh_r", "calf_r", "foot_r", "ball_r"}
    core_set = {"pelvis", "spine_01", "spine_02", "spine_03", "thigh_l", "thigh_r", "calf_l", "calf_r"}

    bone_segs = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in arm_obj.data.bones if b.use_deform}

    def min_dist_chain(co, names):
        return min(dist_point_to_segment(co, bone_segs[n][0], bone_segs[n][1]) for n in names if n in bone_segs)

    unweighted = []
    for v in mesh_obj.data.vertices:
        co = v.co
        vi = v.index
        remove_groups = set()

        # 1. Strict left/right separation below crotch
        if co.z < z_crotch:
            if co.x > 0.004 * H:
                remove_groups |= leg_r_set | arm_r_set
            elif co.x < -0.004 * H:
                remove_groups |= leg_l_set | arm_l_set
        else:
            if co.x > 0.025 * H:
                remove_groups |= arm_r_set | leg_r_set | {"clavicle_r"}
            elif co.x < -0.025 * H:
                remove_groups |= arm_l_set | leg_l_set | {"clavicle_l"}

        # 2. Strict head/neck separation (hair/face never pulled by shoulders/hands)
        if co.z > lm["z_neck"] + 0.025 * H:
            remove_groups |= arm_l_set | arm_r_set | leg_l_set | leg_r_set | {"pelvis", "spine_01", "spine_02"}

        # 3. Narrow A-pose arm-vs-torso/hip separation below armpit
        if co.z < armpit_l and co.x > 0.0:
            d_arm = min_dist_chain(co, arm_l_set)
            d_core = min_dist_chain(co, core_set)
            if co.x > tb_l and d_arm < d_core * 1.15:
                # Clearly arm/hand vertex -> strip torso/hip/thigh pull
                remove_groups |= core_set | {"clavicle_l"}
            elif co.x <= tb_l * 0.96 or d_core < d_arm * 0.85:
                # Clearly torso/hip/leg vertex -> strip arm/hand pull
                remove_groups |= arm_l_set

        if co.z < armpit_r and co.x < 0.0:
            d_arm = min_dist_chain(co, arm_r_set)
            d_core = min_dist_chain(co, core_set)
            if co.x < -tb_r and d_arm < d_core * 1.15:
                remove_groups |= core_set | {"clavicle_r"}
            elif co.x >= -tb_r * 0.96 or d_core < d_arm * 0.85:
                remove_groups |= arm_r_set

        # 4. Never allow leg bones above waist or arm bones below fingertips
        if co.z > lm["pelvis"].z + 0.14 * H:
            remove_groups |= leg_l_set | leg_r_set
        hand_floor_l = lm["arm_l"]["hand_tip"].z - 0.045 * H
        hand_floor_r = lm["arm_r"]["hand_tip"].z - 0.045 * H
        if co.x >= 0.0 and co.z < hand_floor_l:
            remove_groups |= arm_l_set | arm_r_set
        if co.x < 0.0 and co.z < hand_floor_r:
            remove_groups |= arm_l_set | arm_r_set
        if lm.get("strict_hand_cutoff", False):
            # Cleanly separate dangling pant straps (inner X) from outer hands/fingers without clipping fingertips
            if co.z < lm["arm_l"]["elbow"].z and co.x > 0.0:
                d_hand_l = dist_point_to_segment(co, lm["arm_l"]["wrist"], lm["arm_l"]["hand_tip"])
                if co.x < lm["arm_l"]["torso_boundary_x"] * 1.04 and d_hand_l > 0.045 * H:
                    remove_groups |= arm_l_set
                elif co.x >= lm["arm_l"]["torso_boundary_x"] * 1.02 and d_hand_l <= 0.065 * H:
                    remove_groups |= core_set
            if co.z < lm["arm_r"]["elbow"].z and co.x < 0.0:
                d_hand_r = dist_point_to_segment(co, lm["arm_r"]["wrist"], lm["arm_r"]["hand_tip"])
                if abs(co.x) < lm["arm_r"]["torso_boundary_x"] * 1.04 and d_hand_r > 0.045 * H:
                    remove_groups |= arm_r_set
                elif abs(co.x) >= lm["arm_r"]["torso_boundary_x"] * 1.02 and d_hand_r <= 0.065 * H:
                    remove_groups |= core_set
        if co.z < 0.34 * H:
            remove_groups |= arm_l_set | arm_r_set | {"spine_01", "spine_02", "spine_03", "neck_01", "Head"}

        kept = []
        for g in v.groups:
            gname = vg_by_idx.get(g.group, "")
            if gname in remove_groups:
                vg_by_name[gname].remove([vi])
            elif g.weight > 1e-4:
                kept.append((gname, g.weight))

        if not kept:
            unweighted.append(vi)

    if unweighted:
        print(f"  Re-assigning {len(unweighted)} cleaned/unweighted vertices via anatomical fallback")
        assign_fallback_weights(mesh_obj, arm_obj, lm, target_vert_indices=unweighted)

    # Limit to 4 bone influences per vertex and normalize
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)


def cut_fused_arm_leg_bridges(mesh_obj):
    """
    Removes tiny AI-scan fusion faces that directly connect hand/forearm vertices
    to thigh/pelvis/calf vertices, preventing chewing-gum stretching when arms lift.
    Also detaches any tiny isolated strap island left attached to a hand.
    """
    vg_by_idx = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    arm_distal = {"lowerarm_l", "hand_l", "lowerarm_r", "hand_r"}
    lower_body = {"pelvis", "spine_01", "thigh_l", "calf_l", "thigh_r", "calf_r"}

    v_arm_w = {}
    v_low_w = {}
    for v in mesh_obj.data.vertices:
        aw = 0.0
        lw = 0.0
        for g in v.groups:
            gname = vg_by_idx.get(g.group, "")
            if gname in arm_distal:
                aw += g.weight
            elif gname in lower_body:
                lw += g.weight
        v_arm_w[v.index] = aw
        v_low_w[v.index] = lw

    # Collect faces that span between distal arm and lower body (directly or via 1-ring transition)
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()

    bridge_faces = []
    for f in bm.faces:
        has_arm = any(v_arm_w.get(v.index, 0.0) > 0.45 for v in f.verts)
        has_low = any(v_low_w.get(v.index, 0.0) > 0.45 for v in f.verts)
        if has_arm and has_low:
            bridge_faces.append(f)

    # Also expand by 1 face ring ONLY where a face touches both a bridge edge and a high-contrast vertex
    if bridge_faces:
        bmesh.ops.delete(bm, geom=bridge_faces, context="FACES_ONLY")
        # Remove tiny orphaned floating shards (< 80 verts) left by severing AI bridges
        visited = set()
        orphan_verts = []
        for v in bm.verts:
            if v in visited:
                continue
            comp = []
            stack = [v]
            visited.add(v)
            while stack:
                cur = stack.pop()
                comp.append(cur)
                for e in cur.link_edges:
                    nxt = e.other_vert(cur)
                    if nxt not in visited:
                        visited.add(nxt)
                        stack.append(nxt)
            if len(comp) < 80:
                orphan_verts.extend(comp)
        if orphan_verts:
            bmesh.ops.delete(bm, geom=orphan_verts, context="VERTS")
            print(f"  Removed {len(orphan_verts)} tiny orphaned bridge shard vertices")
        bmesh.update_edit_mesh(mesh_obj.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    print(f"  Cut {len(bridge_faces)} AI-fused arm-to-leg bridge faces")


def rig_character(
    input_path: str,
    output_path: str,
    target_height: float,
    symmetrize_arms: bool = False,
    strict_hand_cutoff: bool = False,
    cut_arm_bridges: bool = False,
    mirror_arm_from: str = None,
):
    print(f"=== RIGGING {os.path.basename(input_path)} -> {os.path.basename(output_path)} (H={target_height:.2f}m) ===")
    clear_scene()
    mesh_obj = import_and_normalize_mesh(input_path, target_height)
    lm = detect_landmarks(mesh_obj, target_height)
    lm["strict_hand_cutoff"] = strict_hand_cutoff
    if mirror_arm_from:
        a_src = lm["arm_l"] if mirror_arm_from == "l" else lm["arm_r"]
        a_dst = lm["arm_r"] if mirror_arm_from == "l" else lm["arm_l"]
        for k in ("shoulder", "elbow", "wrist", "hand_tip"):
            a_dst[k] = Vector((-a_src[k].x, a_src[k].y, a_src[k].z))
        a_dst["torso_boundary_x"] = a_src["torso_boundary_x"]
        print(f"  Mirrored arm landmarks from side {mirror_arm_from}")
    elif symmetrize_arms:
        # Mirror the tighter (less prop-skewed) arm onto the wider side
        al, ar = lm["arm_l"], lm["arm_r"]
        if abs(al["wrist"].x) > abs(ar["wrist"].x):
            for k in ("shoulder", "elbow", "wrist", "hand_tip"):
                al[k] = Vector((-ar[k].x, ar[k].y, ar[k].z))
            al["torso_boundary_x"] = ar["torso_boundary_x"]
        else:
            for k in ("shoulder", "elbow", "wrist", "hand_tip"):
                ar[k] = Vector((-al[k].x, al[k].y, al[k].z))
            ar["torso_boundary_x"] = al["torso_boundary_x"]
        print("  Symmetrized arms using tighter side")
    print(
        f"  Landmarks: crotch={lm['z_crotch']:.3f} shoulder={lm['z_shoulder']:.3f} "
        f"neck={lm['z_neck']:.3f} L_hand=({lm['arm_l']['wrist'].x:+.3f},{lm['arm_l']['wrist'].z:.3f}) "
        f"R_hand=({lm['arm_r']['wrist'].x:+.3f},{lm['arm_r']['wrist'].z:.3f}) "
        f"tb=({lm['arm_l']['torso_boundary_x']:.3f},{lm['arm_r']['torso_boundary_x']:.3f})"
    )

    arm_obj = build_armature(lm)

    # Parent mesh to armature with automatic heat weights
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except Exception as exc:
        print(f"  ARMATURE_AUTO raised {exc}, falling back to empty groups + anatomical skinning")
        bpy.ops.object.parent_set(type="ARMATURE_NAME")

    # Verify how many vertices received weights from heat diffusion
    zero_count = sum(1 for v in mesh_obj.data.vertices if len(v.groups) == 0)
    total_verts = len(mesh_obj.data.vertices)
    print(f"  Heat weights result: {total_verts - zero_count}/{total_verts} weighted ({zero_count} zero)")
    if zero_count > total_verts * 0.05:
        print("  Heat weighting failed on mesh; applying full anatomical distance skinning")
        assign_fallback_weights(mesh_obj, arm_obj, lm)

    cleanup_weights_antibleed(mesh_obj, arm_obj, lm)
    if cut_arm_bridges:
        cut_fused_arm_leg_bridges(mesh_obj)

    # Export clean rigged GLB
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj

    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=False,
        export_animations=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_tangents=False,
    )
    print(f"  Exported rigged GLB: {output_path} ({os.path.getsize(output_path)/1024/1024:.2f} MB)")


if __name__ == "__main__":
    args = parse_args()
    rig_character(args.input, args.output, args.height, args.symmetrize_arms, args.strict_hand_cutoff, args.cut_arm_bridges, args.mirror_arm_from)
