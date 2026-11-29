"""Constrói a atendente da Turbo Pro (npc_garagem.glb) em estilo Low-Poly Facetado (Flat-Shaded).

Fiel à direção de arte Low-Poly Facetada aprovada:
- Planos geométricos limpos (flat shading) em rosto, braços contínuos, tronco, calça cargo e tênis.
- Cachos volumosos em fitas prismáticas zig-zag com 4 tons (raiz escura, castanho, caramelo e mel).
- Óculos de armação clara/translúcida low-poly, argolas douradas poligonais, polo vermelho/grafite
  com faixa branca, gola dobrada, crachá xadrez, pulseiras escuras, bolsos cargo e tênis com sola creme.
- Rig completo com animações Idle_A (pose natural relaxada) e Interact (aceno simpático).

Uso:
  blender -b --python assets/blender/build_npc_garagem_lowpoly.py -- \
    --output assets/models/npcs/npc_garagem.glb
"""

import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:])


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_lin(hex_str):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b))


def hex_srgb_arr(hex_str):
    h = hex_str.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32) / 255.0


def make_mat(name, color_hex, roughness=0.90, metallic=0.0, specular=0.14, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*hex_lin(color_hex), 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def make_tex_mat(name, pixels_rgba_srgb, roughness=0.88, specular=0.14):
    h, w, _ = pixels_rgba_srgb.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=True)
    flipped = np.ascontiguousarray(pixels_rgba_srgb[::-1, :, :], dtype=np.float32)
    img.pixels.foreach_set(flipped.ravel())
    img.pack()

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = roughness
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def build_textures():
    """Gera texturas do crachá xadrez e da camisa polo (vermelho em cima, faixa branca, grafite embaixo)."""
    red = hex_srgb_arr("#D92B24")
    dark = hex_srgb_arr("#27252C")
    charcoal = hex_srgb_arr("#35333B")
    cream = hex_srgb_arr("#F0EAE2")

    w, h = 160, 240
    buf = np.ones((h, w, 4), dtype=np.float32)
    buf[:, :, :3] = dark
    buf[14:118, 14:w - 14, :3] = red
    gx0, gx1 = 14, w - 14
    gy0, gy1 = 126, h - 16
    cw = (gx1 - gx0) / 4.0
    ch = (gy1 - gy0) / 3.0
    yy, xx = np.indices((h, w))
    in_chk = (xx >= gx0) & (xx < gx1) & (yy >= gy0) & (yy < gy1)
    ix = np.floor((xx - gx0) / cw).astype(np.int32)
    iy = np.floor((yy - gy0) / ch).astype(np.int32)
    is_light = ((ix + iy) % 2) == 0
    buf[in_chk & is_light, :3] = cream
    buf[in_chk & (~is_light), :3] = dark
    mat_badge = make_tex_mat("Cracha_Frente_LP", buf, roughness=0.72)

    # Polo Turbo Pro: v=0 topo (ombros vermelhos), v=1 base (cintura grafite + laterais vermelhas)
    uw, uh = 512, 512
    ubuf = np.ones((uh, uw, 4), dtype=np.float32)
    ubuf[:, :, :3] = red
    uy, ux = np.indices((uh, uw), dtype=np.float32)
    u = ux / uw  # 0 = costas, 0.5 = frente, 1 = costas
    v = uy / uh  # 0 = ombros (topo da imagem), 1 = cintura (base da imagem)
    front_d = np.abs(u - 0.5)
    stripe_y = 0.44 + 0.045 * np.cos(front_d * math.tau)
    on_stripe = (v >= stripe_y) & (v <= stripe_y + 0.062)
    below_stripe = v > (stripe_y + 0.062)
    # Painéis laterais vermelhos na cintura (igual à referência!)
    side_red_panel = (front_d > 0.145) & (front_d < 0.325) & (v > stripe_y + 0.19)
    ubuf[below_stripe, :3] = charcoal
    ubuf[side_red_panel, :3] = red
    ubuf[on_stripe, :3] = cream
    mat_polo = make_tex_mat("Polo_TurboPro_LP", ubuf, roughness=0.88)
    return mat_badge, mat_polo


def smoothstep(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


class LowPolyBuilder:
    def __init__(self, rig):
        self.rig = rig
        self.objects = []

    def add_mesh(self, name, bm, mat, bone=None, weight_fn=None, flat=True):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = not flat
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mat)
        mesh.update()

        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = self.rig
        groups = {b.name: obj.vertex_groups.new(name=b.name) for b in self.rig.data.bones}
        if bone is not None:
            groups[bone].add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        elif weight_fn is not None:
            for v in obj.data.vertices:
                weights = weight_fn(v.co)
                tot = sum(w for w in weights.values() if w > 1e-4)
                if tot > 0:
                    for bname, w in weights.items():
                        if w > 1e-4 and bname in groups:
                            groups[bname].add([v.index], w / tot, "REPLACE")
        arm = obj.modifiers.new("Armature", "ARMATURE")
        arm.object = self.rig
        arm.use_deform_preserve_volume = True
        self.objects.append(obj)
        return obj


def bm_loft(rings, cap_bottom=True, cap_top=True, cyl_uv=False):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify() if cyl_uv else None
    v_rings = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n_seg = len(v_rings[0])
    n_r = len(v_rings)
    for i in range(n_r - 1):
        r0, r1 = v_rings[i], v_rings[i + 1]
        for j in range(n_seg):
            nj = (j + 1) % n_seg
            f = bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
            if cyl_uv:
                # i=0 (base/cintura) -> v=0 (base da imagem); i=n_r-1 (ombros) -> v=1 (topo da imagem)
                v0 = i / max(1, n_r - 1)
                v1 = (i + 1) / max(1, n_r - 1)
                u0 = j / n_seg
                u1 = (j + 1) / n_seg
                for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                    loop[uv_layer].uv = uv
    if cap_bottom:
        bm.faces.new(list(reversed(v_rings[0])))
    if cap_top:
        bm.faces.new(v_rings[-1])
    return bm


def ring_poly(cx, cy, cz, rx, ry, n=8, phase=0.0, front_push=0.0, back_push=0.0):
    pts = []
    for i in range(n):
        a = phase + i * math.tau / n
        sa, ca = math.sin(a), math.cos(a)
        lx = rx * sa
        ly = ry * ca
        if ca < 0:
            ly += front_push * ca
        else:
            ly += back_push * ca
        pts.append((cx + lx, cy + ly, cz))
    return pts


def bm_faceted_tube_path(points_and_radii, n_sides=7, phase=0.0, cap_bottom=True, cap_top=True):
    """Cria tubo contínuo facetado ao longo de uma polilinha (sem falhas nas articulações!)."""
    pts = [Vector(p) for p, _ in points_and_radii]
    rads = [r for _, r in points_and_radii]
    rings = []
    prev_right = None
    for i, (c, r) in enumerate(zip(pts, rads)):
        if i == 0:
            tang = (pts[1] - pts[0]).normalized()
        elif i == len(pts) - 1:
            tang = (pts[-1] - pts[-2]).normalized()
        else:
            t1 = (pts[i] - pts[i - 1]).normalized()
            t2 = (pts[i + 1] - pts[i]).normalized()
            tang = (t1 + t2).normalized()
        if prev_right is None:
            ref = Vector((0.0, -1.0, 0.0)) if abs(tang.y) < 0.85 else Vector((1.0, 0.0, 0.0))
            right = tang.cross(ref).normalized()
        else:
            right = (prev_right - tang * prev_right.dot(tang)).normalized()
        up = right.cross(tang).normalized()
        prev_right = right
        rings.append([c + (right * math.cos(phase + s * math.tau / n_sides) + up * math.sin(phase + s * math.tau / n_sides)) * r for s in range(n_sides)])
    return bm_loft(rings, cap_bottom=cap_bottom, cap_top=cap_top)


def bm_faceted_limb(p0, p1, r0, r1, n_sides=7, n_rings=3, phase=0.0):
    p0, p1 = Vector(p0), Vector(p1)
    pts = [(p0.lerp(p1, i / n_rings), r0 * (1.0 - i / n_rings) + r1 * (i / n_rings)) for i in range(n_rings + 1)]
    return bm_faceted_tube_path(pts, n_sides=n_sides, phase=phase)


def bm_box(center, size, rot_euler=(0, 0, 0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES")
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if any(abs(a) > 1e-5 for a in rot_euler):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot_euler, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    return bm


def bm_zigzag_curl(start, end, amp_x, amp_y, waves, phase, w_base, d_base, n_pts=11):
    """Cria fita cacheada prismática zig-zag facetada."""
    start, end = Vector(start), Vector(end)
    axis = end - start
    fwd = axis.normalized()
    ref = Vector((0.0, -1.0, 0.0)) if abs(fwd.y) < 0.85 else Vector((1.0, 0.0, 0.0))
    right = fwd.cross(ref).normalized()
    up = right.cross(fwd).normalized()

    centers = []
    for i in range(n_pts):
        t = i / (n_pts - 1)
        ang = phase + t * waves * math.tau
        zig_x = math.sin(ang) + 0.20 * math.sin(3.0 * ang)
        zig_y = math.cos(ang)
        env = 0.45 + 0.55 * math.sin(min(1.0, t * 1.15) * math.pi * 0.85)
        c = start + axis * t + right * (amp_x * zig_x * env) + up * (amp_y * zig_y * env)
        centers.append(c)

    rings = []
    for i, c in enumerate(centers):
        t = i / (n_pts - 1)
        taper = (0.72 + 0.28 * math.sin(min(1.0, t * 3.0) * math.pi * 0.5)) * (1.0 - 0.65 * (t ** 2.1))
        w = max(0.004, w_base * taper)
        d = max(0.003, d_base * taper)
        if i == 0:
            tang = (centers[1] - centers[0]).normalized()
        elif i == n_pts - 1:
            tang = (centers[-1] - centers[-2]).normalized()
        else:
            tang = (centers[i + 1] - centers[i - 1]).normalized()
        n1 = tang.cross(right)
        if n1.length < 1e-4:
            n1 = tang.cross(up)
        n1.normalize()
        n2 = tang.cross(n1).normalized()
        profile = [(1.0, 0.0), (0.35, 1.0), (-0.85, 0.65), (-0.85, -0.65), (0.35, -1.0)]
        rings.append([c + n1 * (px * w) + n2 * (py * d) for px, py in profile])
    return bm_loft(rings, cap_bottom=True, cap_top=True)


def bm_polygonal_ring(center, radius, tube_r, major_seg=10, minor_seg=5, rot_euler=(0, 0, 0)):
    bm = bmesh.new()
    rings = []
    rot_m = Euler(rot_euler, "XYZ").to_matrix()
    c_vec = Vector(center)
    for i in range(major_seg):
        a = i * math.tau / major_seg
        radial = Vector((math.cos(a), 0.0, math.sin(a)))
        ring = []
        for j in range(minor_seg):
            b = j * math.tau / minor_seg
            local = radial * (radius + tube_r * math.cos(b)) + Vector((0.0, tube_r * math.sin(b), 0.0))
            ring.append(bm.verts.new(c_vec + (rot_m @ local)))
        rings.append(ring)
    for i in range(major_seg):
        r0, r1 = rings[i], rings[(i + 1) % major_seg]
        for j in range(minor_seg):
            nj = (j + 1) % minor_seg
            bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
    return bm


def bm_glasses_rim(cx, cy, cz, rx, rz, tube_r, s_sign):
    pts_2d = [
        (-rx * 0.92, rz * 0.62),
        (-rx * 0.35, rz * 0.96),
        (rx * 0.45, rz * 1.00),
        (rx * 1.00, rz * 0.76),
        (rx * 0.92, -rz * 0.44),
        (rx * 0.38, -rz * 0.94),
        (-rx * 0.42, -rz * 0.90),
        (-rx * 0.96, -rz * 0.34),
    ]
    if s_sign < 0:
        pts_2d = [(-px, pz) for px, pz in reversed(pts_2d)]

    pts_3d = [Vector((cx + px, cy + 0.008 * ((px / rx) ** 2), cz + pz)) for px, pz in pts_2d]
    bm_frame = bmesh.new()
    n = len(pts_3d)
    minor = 4
    rings = []
    for i in range(n):
        p_prev, p_cur, p_next = pts_3d[(i - 1) % n], pts_3d[i], pts_3d[(i + 1) % n]
        tang = ((p_next - p_cur).normalized() + (p_cur - p_prev).normalized()).normalized()
        out_y = Vector((0.0, -1.0, 0.0))
        out_r = tang.cross(out_y).normalized()
        rings.append([
            bm_frame.verts.new(p_cur + (out_r * math.cos(math.pi * 0.25 + j * math.tau / minor) + out_y * math.sin(math.pi * 0.25 + j * math.tau / minor)) * tube_r)
            for j in range(minor)
        ])
    for i in range(n):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for j in range(minor):
            nj = (j + 1) % minor
            bm_frame.faces.new((r0[j], r0[nj], r1[nj], r1[j]))

    bm_lens = bmesh.new()
    bm_lens.faces.new([bm_lens.verts.new(p + Vector((0, 0.001, 0))) for p in pts_3d])
    return bm_frame, bm_lens


def bm_uv_quad(corners_3d):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    verts = [bm.verts.new(Vector(p)) for p in corners_3d]
    f = bm.faces.new(verts)
    for loop, uv in zip(f.loops, ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0))):
        loop[uv_layer].uv = uv
    return bm


def create_rig():
    arm_data = bpy.data.armatures.new("TurboPro_Esqueleto")
    rig = bpy.data.objects.new("TurboProRig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        b = arm_data.edit_bones.new(name)
        b.head = head
        b.tail = tail
        if parent:
            b.parent = arm_data.edit_bones[parent]

    bone("hips", (0.0, 0.005, 0.88), (0.0, 0.005, 1.01))
    bone("spine", (0.0, 0.005, 1.01), (0.0, 0.004, 1.19), "hips")
    bone("chest", (0.0, 0.004, 1.19), (0.0, 0.004, 1.375), "spine")
    bone("neck", (0.0, 0.004, 1.375), (0.0, 0.002, 1.440), "chest")
    bone("head", (0.0, 0.002, 1.440), (0.0, 0.002, 1.695), "neck")

    for side, s in (("l", 1.0), ("r", -1.0)):
        shoulder = (s * 0.168, 0.005, 1.340)
        elbow = (s * 0.236, 0.016, 1.118)
        wrist = (s * 0.214, -0.044, 0.928)
        hand_tip = (s * 0.194, -0.076, 0.832)
        hip = (s * 0.095, 0.005, 0.875)
        knee = (s * 0.104, -0.015, 0.495)
        ankle = (s * 0.108, 0.005, 0.115)
        foot_tip = (s * 0.108, -0.140, 0.045)

        bone(f"upperarm.{side}", shoulder, elbow, "chest")
        bone(f"lowerarm.{side}", elbow, wrist, f"upperarm.{side}")
        bone(f"hand.{side}", wrist, hand_tip, f"lowerarm.{side}")
        bone(f"thigh.{side}", hip, knee, "hips")
        bone(f"shin.{side}", knee, ankle, f"thigh.{side}")
        bone(f"foot.{side}", ankle, foot_tip, f"shin.{side}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def build_character(rig):
    lp = LowPolyBuilder(rig)

    m_skin = make_mat("Pele_LP", "#EBA36F", roughness=0.88, specular=0.12)
    m_skin_ear = make_mat("Pele_Sombra_LP", "#D88B58", roughness=0.90, specular=0.10)
    m_hair_dark = make_mat("Cabelo_Raiz_LP", "#5E3115", roughness=0.92, specular=0.10)
    m_hair_mid = make_mat("Cabelo_Castanho_LP", "#9A5323", roughness=0.90, specular=0.12)
    m_hair_caramel = make_mat("Cabelo_Caramelo_LP", "#C97B35", roughness=0.88, specular=0.14)
    m_hair_honey = make_mat("Cabelo_Mel_LP", "#E8B565", roughness=0.86, specular=0.16)
    m_brow = make_mat("Sobrancelha_LP", "#6C3C1E", roughness=0.90, specular=0.10)
    m_lip = make_mat("Labios_LP", "#D15952", roughness=0.70, specular=0.22)
    m_sclera = make_mat("Esclera_LP", "#FAF6F1", roughness=0.52, specular=0.20)
    m_iris = make_mat("Iris_LP", "#542C16", roughness=0.42, specular=0.25)
    m_pupil = make_mat("Pupila_LP", "#171110", roughness=0.35, specular=0.30)
    m_catch = make_mat("Brilho_Olho_LP", "#FFFFFF", roughness=0.20, specular=0.30)
    m_lash = make_mat("Delineado_LP", "#241715", roughness=0.75, specular=0.15)
    m_glass_frame = make_mat("Oculos_Armacao_LP", "#D1AE92", roughness=0.34, metallic=0.18, specular=0.38)
    m_glass_lens = make_mat("Oculos_Lente_LP", "#F7EAE0", roughness=0.10, specular=0.48, alpha=0.14)
    m_gold = make_mat("Brinco_Ouro_LP", "#DDA632", roughness=0.30, metallic=0.74, specular=0.45)

    m_red = make_mat("Polo_Vermelho_LP", "#D92B24", roughness=0.88, specular=0.12)
    m_charcoal = make_mat("Grafite_Escuro_LP", "#34323A", roughness=0.90, specular=0.12)
    m_strap = make_mat("Cordao_Preto_LP", "#222026", roughness=0.86, specular=0.14)
    m_pants = make_mat("Calca_Cargo_LP", "#4E464A", roughness=0.92, specular=0.10)
    m_pants_pocket = make_mat("Calca_Bolso_LP", "#433C40", roughness=0.92, specular=0.10)
    m_belt = make_mat("Cinto_Couro_LP", "#2B282E", roughness=0.78, specular=0.18)
    m_metal = make_mat("Metal_Fivela_LP", "#BCB7BE", roughness=0.34, metallic=0.75, specular=0.40)
    m_shoe_upper = make_mat("Tenis_Cabedal_LP", "#3D3539", roughness=0.86, specular=0.14)
    m_shoe_cream = make_mat("Tenis_Sola_Creme_LP", "#EFE7DA", roughness=0.88, specular=0.12)
    m_shoe_sole = make_mat("Tenis_Borracha_LP", "#282226", roughness=0.92, specular=0.10)

    m_badge, m_polo = build_textures()

    def torso_weight(co):
        z = co.z
        w_sp = smoothstep(0.90, 1.04, z)
        w_ch = smoothstep(1.12, 1.26, z)
        return {"hips": 1.0 - w_sp, "spine": w_sp * (1.0 - w_ch), "chest": w_sp * w_ch}

    def neck_weight(co):
        w_h = smoothstep(1.41, 1.46, co.z)
        w_n = smoothstep(1.36, 1.41, co.z)
        return {"chest": 1.0 - w_n, "neck": w_n * (1.0 - w_h), "head": w_h}

    # =========================================================================
    # 1. PESCOÇO, CABEÇA FACETADA, ROSTO, ÓCULOS, BRINCOS E CACHOS ZIG-ZAG
    # =========================================================================
    neck_rings = [
        ring_poly(0.0, 0.005, 1.350, 0.056, 0.052, 8),
        ring_poly(0.0, 0.003, 1.402, 0.044, 0.044, 8),
        ring_poly(0.0, 0.002, 1.458, 0.045, 0.045, 8),
    ]
    lp.add_mesh("Pescoco", bm_loft(neck_rings), m_skin, weight_fn=neck_weight)

    # Cabeça facetada estilizada feminina (ajustada -2.4cm para pescoço com proporção natural!)
    hz = -0.024
    head_rings = [
        ring_poly(0.0, -0.020, 1.472 + hz, 0.034, 0.044, 10),
        ring_poly(0.0, -0.008, 1.504 + hz, 0.072, 0.084, 10, front_push=0.007),
        ring_poly(0.0, -0.002, 1.546 + hz, 0.098, 0.105, 10, front_push=0.007),
        ring_poly(0.0, 0.002, 1.595 + hz, 0.103, 0.112, 10, front_push=0.004),
        ring_poly(0.0, 0.006, 1.648 + hz, 0.100, 0.114, 10),
        ring_poly(0.0, 0.012, 1.696 + hz, 0.082, 0.096, 10),
        ring_poly(0.0, 0.014, 1.720 + hz, 0.042, 0.050, 10),
    ]
    lp.add_mesh("Cabeca", bm_loft(head_rings), m_skin, bone="head")

    # Nariz triangular facetado delicado
    bm_nose = bmesh.new()
    v_top = bm_nose.verts.new(Vector((0.0, -0.109, 1.602 + hz)))
    v_tip = bm_nose.verts.new(Vector((0.0, -0.128, 1.561 + hz)))
    v_bot = bm_nose.verts.new(Vector((0.0, -0.111, 1.551 + hz)))
    v_l = bm_nose.verts.new(Vector((0.015, -0.108, 1.558 + hz)))
    v_r = bm_nose.verts.new(Vector((-0.015, -0.108, 1.558 + hz)))
    bm_nose.faces.new((v_top, v_l, v_tip))
    bm_nose.faces.new((v_top, v_tip, v_r))
    bm_nose.faces.new((v_tip, v_l, v_bot))
    bm_nose.faces.new((v_tip, v_bot, v_r))
    lp.add_mesh("Nariz", bm_nose, m_skin, bone="head")

    for side_n, s in (("L", 1.0), ("R", -1.0)):
        lp.add_mesh(f"Orelha_{side_n}", bm_box((s * 0.102, 0.006, 1.566 + hz), (0.017, 0.025, 0.040), (0.0, s * 0.12, -s * 0.18), 0.22), m_skin_ear, bone="head")
        lp.add_mesh(
            f"Brinco_{side_n}",
            bm_polygonal_ring((s * 0.108, -0.008, 1.522 + hz), 0.027, 0.0046, major_seg=10, minor_seg=5, rot_euler=(0.0, 0.0, s * math.radians(74))),
            m_gold,
            bone="head",
        )

    for side_n, s in (("L", 1.0), ("R", -1.0)):
        ex, ey, ez = s * 0.041, -0.108, 1.588 + hz
        rot_eye = (0.0, 0.0, -s * math.radians(16))
        lp.add_mesh(f"Olho_Esclera_{side_n}", bm_box((ex, ey, ez), (0.036, 0.007, 0.022), rot_eye, 0.26), m_sclera, bone="head")
        lp.add_mesh(f"Olho_Iris_{side_n}", bm_box((ex * 0.96, ey - 0.0032, ez - 0.001), (0.020, 0.004, 0.020), rot_eye, 0.28), m_iris, bone="head")
        lp.add_mesh(f"Olho_Pupila_{side_n}", bm_box((ex * 0.96, ey - 0.0052, ez - 0.001), (0.011, 0.003, 0.011), rot_eye, 0.25), m_pupil, bone="head")
        lp.add_mesh(f"Olho_Brilho_{side_n}", bm_box((ex + 0.0048, ey - 0.0068, ez + 0.0044), (0.0050, 0.002, 0.0050), rot_eye, 0.15), m_catch, bone="head")
        lp.add_mesh(f"Olho_Delineado_{side_n}", bm_box((ex + s * 0.002, ey - 0.0042, ez + 0.0105), (0.040, 0.005, 0.0045), (0.0, s * math.radians(-4), -s * math.radians(16)), 0.15), m_lash, bone="head")
        lp.add_mesh(f"Sobrancelha_In_{side_n}", bm_box((s * 0.034, -0.111, 1.622 + hz), (0.034, 0.007, 0.0075), (0.0, s * math.radians(-4), -s * math.radians(13)), 0.14), m_brow, bone="head")
        lp.add_mesh(f"Sobrancelha_Out_{side_n}", bm_box((s * 0.062, -0.102, 1.618 + hz), (0.025, 0.007, 0.0062), (0.0, s * math.radians(14), -s * math.radians(26)), 0.14), m_brow, bone="head")

    lp.add_mesh("Labio_Sup", bm_box((0.0, -0.107, 1.526 + hz), (0.048, 0.010, 0.0070), (math.radians(-6), 0, 0), 0.26), m_lip, bone="head")
    lp.add_mesh("Labio_Inf", bm_box((0.0, -0.106, 1.519 + hz), (0.040, 0.010, 0.0085), (math.radians(8), 0, 0), 0.28), m_lip, bone="head")

    for side_n, s in (("L", 1.0), ("R", -1.0)):
        bm_f, bm_l = bm_glasses_rim(s * 0.046, -0.126, 1.586 + hz, 0.035, 0.026, 0.0032, s)
        lp.add_mesh(f"Oculos_Aro_{side_n}", bm_f, m_glass_frame, bone="head")
        lp.add_mesh(f"Oculos_Lente_{side_n}", bm_l, m_glass_lens, bone="head")
        lp.add_mesh(f"Oculos_Haste_{side_n}", bm_faceted_limb((s * 0.080, -0.118, 1.595 + hz), (s * 0.104, 0.004, 1.584 + hz), 0.0030, 0.0026, n_sides=4, n_rings=2), m_glass_frame, bone="head")
    lp.add_mesh("Oculos_Ponte", bm_faceted_limb((-0.014, -0.128, 1.594 + hz), (0.014, -0.128, 1.594 + hz), 0.0030, 0.0030, n_sides=4, n_rings=1), m_glass_frame, bone="head")

    hair_core_rings = [
        ring_poly(0.0, 0.068, 1.505 + hz, 0.086, 0.058, 8),
        ring_poly(0.0, 0.058, 1.595 + hz, 0.100, 0.078, 8),
        ring_poly(0.0, 0.036, 1.675 + hz, 0.098, 0.092, 8),
        ring_poly(0.0, 0.024, 1.716 + hz, 0.064, 0.068, 8),
    ]
    lp.add_mesh("Cabelo_Miolo_Nuca", bm_loft(hair_core_rings), m_hair_dark, bone="head")

    curl_specs = [
        # Coroa frontal & têmporas emoldurando a testa com contraste quente
        ((-0.01, 0.01, 1.748), (-0.115, -0.086, 1.635), 0.016, 0.010, 1.8, 0.3, 0.028, 0.015, m_hair_honey),
        ((0.01, 0.01, 1.748), (0.115, -0.086, 1.635), 0.016, 0.010, 1.8, 1.9, 0.028, 0.015, m_hair_caramel),
        ((0.00, 0.03, 1.758), (-0.062, -0.102, 1.648), 0.014, 0.009, 1.5, 1.1, 0.028, 0.015, m_hair_caramel),
        ((0.01, 0.03, 1.758), (0.068, -0.100, 1.646), 0.014, 0.009, 1.5, 2.5, 0.028, 0.015, m_hair_honey),
        ((-0.03, 0.04, 1.756), (-0.095, -0.055, 1.692), 0.015, 0.010, 1.5, 2.2, 0.029, 0.015, m_hair_mid),
        ((0.03, 0.04, 1.756), (0.095, -0.055, 1.692), 0.015, 0.010, 1.5, 0.6, 0.029, 0.015, m_hair_mid),
        ((-0.02, 0.00, 1.745), (0.022, -0.096, 1.656), 0.014, 0.009, 1.4, 0.1, 0.027, 0.014, m_hair_honey),
        ((-0.04, 0.03, 1.758), (-0.150, -0.048, 1.555), 0.019, 0.012, 2.4, 0.9, 0.028, 0.015, m_hair_caramel),
        ((0.04, 0.03, 1.758), (0.150, -0.048, 1.555), 0.019, 0.012, 2.4, 2.4, 0.028, 0.015, m_hair_honey),
        ((-0.07, 0.03, 1.748), (-0.170, -0.010, 1.460), 0.020, 0.013, 2.7, 1.7, 0.028, 0.015, m_hair_mid),
        ((0.07, 0.03, 1.748), (0.170, -0.010, 1.460), 0.020, 0.013, 2.7, 0.4, 0.028, 0.015, m_hair_caramel),
        # Laterais emoldurando rosto e brincos
        ((-0.11, -0.02, 1.69), (-0.178, -0.018, 1.40), 0.020, 0.014, 3.0, 0.5, 0.026, 0.014, m_hair_caramel),
        ((0.11, -0.02, 1.69), (0.178, -0.018, 1.40), 0.020, 0.014, 3.0, 2.1, 0.026, 0.014, m_hair_caramel),
        ((-0.13, 0.01, 1.66), (-0.200, 0.022, 1.36), 0.022, 0.015, 3.2, 1.4, 0.027, 0.015, m_hair_honey),
        ((0.13, 0.01, 1.66), (0.200, 0.022, 1.36), 0.022, 0.015, 3.2, 0.2, 0.027, 0.015, m_hair_mid),
        ((-0.14, 0.04, 1.66), (-0.198, 0.068, 1.35), 0.022, 0.015, 3.2, 2.6, 0.028, 0.015, m_hair_mid),
        ((0.14, 0.04, 1.66), (0.198, 0.068, 1.35), 0.022, 0.015, 3.2, 1.1, 0.028, 0.015, m_hair_honey),
        ((-0.11, 0.05, 1.56), (-0.148, 0.052, 1.38), 0.017, 0.012, 2.4, 0.7, 0.024, 0.013, m_hair_dark),
        ((0.11, 0.05, 1.56), (0.148, 0.052, 1.38), 0.017, 0.012, 2.4, 2.0, 0.024, 0.013, m_hair_dark),
        # Laterais traseiras médias
        ((-0.13, 0.08, 1.69), (-0.185, 0.118, 1.35), 0.021, 0.015, 3.2, 1.8, 0.028, 0.015, m_hair_caramel),
        ((0.13, 0.08, 1.69), (0.185, 0.118, 1.35), 0.021, 0.015, 3.2, 0.4, 0.028, 0.015, m_hair_caramel),
        ((-0.10, 0.11, 1.71), (-0.150, 0.160, 1.34), 0.021, 0.015, 3.3, 2.9, 0.028, 0.015, m_hair_mid),
        ((0.10, 0.11, 1.71), (0.150, 0.160, 1.34), 0.021, 0.015, 3.3, 1.2, 0.028, 0.015, m_hair_honey),
        # Costas cheias e volumosas
        ((-0.07, 0.12, 1.73), (-0.110, 0.185, 1.34), 0.021, 0.015, 3.4, 0.6, 0.028, 0.015, m_hair_honey),
        ((0.07, 0.12, 1.73), (0.110, 0.185, 1.34), 0.021, 0.015, 3.4, 2.2, 0.028, 0.015, m_hair_mid),
        ((-0.03, 0.13, 1.74), (-0.055, 0.195, 1.34), 0.021, 0.015, 3.5, 1.5, 0.028, 0.015, m_hair_caramel),
        ((0.03, 0.13, 1.74), (0.055, 0.195, 1.34), 0.021, 0.015, 3.5, 3.0, 0.028, 0.015, m_hair_caramel),
        ((0.00, 0.13, 1.74), (0.000, 0.198, 1.34), 0.020, 0.014, 3.4, 0.8, 0.028, 0.015, m_hair_mid),
        ((-0.11, 0.09, 1.54), (-0.135, 0.135, 1.35), 0.017, 0.012, 2.5, 2.4, 0.025, 0.013, m_hair_dark),
        ((0.11, 0.09, 1.54), (0.135, 0.135, 1.35), 0.017, 0.012, 2.5, 0.9, 0.025, 0.013, m_hair_dark),
        ((-0.05, 0.11, 1.54), (-0.065, 0.145, 1.35), 0.017, 0.012, 2.5, 1.7, 0.025, 0.013, m_hair_dark),
        ((0.05, 0.11, 1.54), (0.065, 0.145, 1.35), 0.017, 0.012, 2.5, 0.3, 0.025, 0.013, m_hair_dark),
        ((0.00, 0.11, 1.54), (0.000, 0.150, 1.35), 0.017, 0.012, 2.5, 2.8, 0.025, 0.013, m_hair_mid),
        # Topo extra
        ((-0.06, 0.05, 1.75), (-0.145, 0.075, 1.52), 0.018, 0.012, 2.5, 1.1, 0.027, 0.014, m_hair_mid),
        ((0.06, 0.05, 1.75), (0.145, 0.075, 1.52), 0.018, 0.012, 2.5, 2.5, 0.027, 0.014, m_hair_caramel),
        ((-0.03, 0.08, 1.76), (-0.095, 0.145, 1.48), 0.018, 0.012, 2.5, 0.2, 0.027, 0.014, m_hair_caramel),
        ((0.03, 0.08, 1.76), (0.095, 0.145, 1.48), 0.018, 0.012, 2.5, 1.9, 0.027, 0.014, m_hair_honey),
        ((0.00, 0.06, 1.762), (0.000, 0.140, 1.52), 0.017, 0.012, 2.4, 1.3, 0.028, 0.014, m_hair_honey),
    ]
    for idx, (s_pt, e_pt, ax, ay, wv, ph, wb, db, mat_c) in enumerate(curl_specs):
        s_adj = (s_pt[0], s_pt[1], s_pt[2] + hz)
        e_adj = (e_pt[0], e_pt[1], e_pt[2] + hz)
        lp.add_mesh(f"Cacho_{idx}", bm_zigzag_curl(s_adj, e_adj, ax, ay, wv, ph, wb, db), mat_c, bone="head")

    # =========================================================================
    # 2. TRONCO FEMININO FACETADO (POLO VERMELHA EM CIMA + FAIXA BRANCA + GRAFITE EMBAIXO)
    # =========================================================================
    polo_rings = [
        ring_poly(0.0, 0.006, 0.905, 0.148, 0.102, 12),
        ring_poly(0.0, 0.005, 0.995, 0.125, 0.094, 12),
        ring_poly(0.0, 0.003, 1.095, 0.142, 0.106, 12, front_push=0.014),
        ring_poly(0.0, 0.001, 1.195, 0.158, 0.114, 12, front_push=0.032),
        ring_poly(0.0, 0.003, 1.295, 0.160, 0.104, 12, front_push=0.014),
        ring_poly(0.0, 0.005, 1.362, 0.145, 0.086, 12),
        ring_poly(0.0, 0.006, 1.385, 0.066, 0.060, 12),
    ]
    lp.add_mesh("Polo_Torso", bm_loft(polo_rings, cyl_uv=True), m_polo, weight_fn=torso_weight)

    # Decote V em pele visível logo abaixo da gola (limpo, sem intersecção com o tronco)
    bm_vneck = bmesh.new()
    vn_fl = bm_vneck.verts.new(Vector((-0.034, -0.066, 1.392)))
    vn_fr = bm_vneck.verts.new(Vector((0.034, -0.066, 1.392)))
    vn_ml = bm_vneck.verts.new(Vector((-0.025, -0.098, 1.356)))
    vn_mr = bm_vneck.verts.new(Vector((0.025, -0.098, 1.356)))
    vn_fb = bm_vneck.verts.new(Vector((0.000, -0.120, 1.314)))
    vn_bl = bm_vneck.verts.new(Vector((-0.030, -0.044, 1.392)))
    vn_br = bm_vneck.verts.new(Vector((0.030, -0.044, 1.392)))
    vn_bb = bm_vneck.verts.new(Vector((0.000, -0.088, 1.314)))
    bm_vneck.faces.new((vn_fl, vn_ml, vn_mr, vn_fr))
    bm_vneck.faces.new((vn_ml, vn_fb, vn_mr))
    bm_vneck.faces.new((vn_bl, vn_br, vn_bb))
    bm_vneck.faces.new((vn_fl, vn_bl, vn_bb, vn_fb, vn_ml))
    bm_vneck.faces.new((vn_fr, vn_mr, vn_fb, vn_bb, vn_br))
    bm_vneck.faces.new((vn_fl, vn_fr, vn_br, vn_bl))
    lp.add_mesh("Decote_Pele", bm_vneck, m_skin, bone="chest")

    # Gola polo dobrada grafite (arco traseiro + duas lapelas nítidas sem clipping)
    bm_cback = bmesh.new()
    c_segs = 7
    cb_bot, cb_top, cb_in_b, cb_in_t = [], [], [], []
    for i in range(c_segs + 1):
        # Arco de -115° até +115° (aberto na frente sobre o decote V!)
        ang = math.radians(-118.0 + 236.0 * (i / c_segs))
        sa, ca = math.sin(ang), math.cos(ang)
        cb_bot.append(bm_cback.verts.new(Vector((0.074 * sa, 0.008 + 0.068 * ca, 1.366))))
        cb_top.append(bm_cback.verts.new(Vector((0.064 * sa, 0.008 + 0.060 * ca, 1.404))))
        cb_in_b.append(bm_cback.verts.new(Vector((0.052 * sa, 0.006 + 0.050 * ca, 1.366))))
        cb_in_t.append(bm_cback.verts.new(Vector((0.050 * sa, 0.006 + 0.048 * ca, 1.404))))
    for i in range(c_segs):
        bm_cback.faces.new((cb_bot[i], cb_bot[i + 1], cb_top[i + 1], cb_top[i]))
        bm_cback.faces.new((cb_top[i], cb_top[i + 1], cb_in_t[i + 1], cb_in_t[i]))
        bm_cback.faces.new((cb_in_t[i], cb_in_t[i + 1], cb_in_b[i + 1], cb_in_b[i]))
        bm_cback.faces.new((cb_in_b[i], cb_in_b[i + 1], cb_bot[i + 1], cb_bot[i]))
    bm_cback.faces.new((cb_bot[0], cb_top[0], cb_in_t[0], cb_in_b[0]))
    bm_cback.faces.new((cb_in_b[-1], cb_in_t[-1], cb_top[-1], cb_bot[-1]))
    lp.add_mesh("Gola_Traseira", bm_cback, m_charcoal, bone="chest")

    for side_n, s in (("L", 1.0), ("R", -1.0)):
        bm_lap = bmesh.new()
        # Quatro cantos da lapela dobrada bem acima da superfície vermelha da polo
        p0 = Vector((s * 0.064, -0.022, 1.396))
        p1 = Vector((s * 0.030, -0.078, 1.384))
        p2 = Vector((s * 0.011, -0.123, 1.318))
        p3 = Vector((s * 0.094, -0.090, 1.346))
        thick = Vector((s * 0.004, -0.010, 0.008))
        top_v = [bm_lap.verts.new(p + thick) for p in (p0, p1, p2, p3)]
        bot_v = [bm_lap.verts.new(p - thick * 0.45) for p in (p0, p1, p2, p3)]
        if s > 0:
            bm_lap.faces.new((top_v[0], top_v[1], top_v[2], top_v[3]))
            bm_lap.faces.new((bot_v[3], bot_v[2], bot_v[1], bot_v[0]))
            for i in range(4):
                ni = (i + 1) % 4
                bm_lap.faces.new((top_v[i], bot_v[i], bot_v[ni], top_v[ni]))
        else:
            bm_lap.faces.new((top_v[3], top_v[2], top_v[1], top_v[0]))
            bm_lap.faces.new((bot_v[0], bot_v[1], bot_v[2], bot_v[3]))
            for i in range(4):
                ni = (i + 1) % 4
                bm_lap.faces.new((top_v[ni], bot_v[ni], bot_v[i], top_v[i]))
        lp.add_mesh(f"Gola_Lapela_{side_n}", bm_lap, m_charcoal, bone="chest")

    # Cordão preto + crachá xadrez nítido
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        p_t = (s * 0.042, -0.086, 1.356)
        p_m = (s * 0.024, -0.142, 1.215)
        p_b = (0.0, -0.132, 1.115)
        lp.add_mesh(f"Cracha_Cordao_A_{side_n}", bm_faceted_limb(p_t, p_m, 0.0048, 0.0048, n_sides=4, n_rings=2), m_strap, weight_fn=torso_weight)
        lp.add_mesh(f"Cracha_Cordao_B_{side_n}", bm_faceted_limb(p_m, p_b, 0.0048, 0.0048, n_sides=4, n_rings=2), m_strap, weight_fn=torso_weight)
    lp.add_mesh("Cracha_Clipe", bm_box((0.0, -0.130, 1.112), (0.020, 0.012, 0.018)), m_metal, bone="spine")
    lp.add_mesh("Cracha_Corpo", bm_box((0.0, -0.128, 1.048), (0.066, 0.012, 0.104)), m_charcoal, bone="spine")
    lp.add_mesh(
        "Cracha_Frente",
        bm_uv_quad(((-0.029, -0.135, 1.096), (0.029, -0.135, 1.096), (0.029, -0.135, 1.000), (-0.029, -0.135, 1.000))),
        m_badge,
        bone="spine",
    )

    # =========================================================================
    # 3. BRAÇOS CONTÍNUOS FACETADOS (ZERO FENDA NO COTOVELO!), MANGAS, PULSEIRAS E MÃOS
    # =========================================================================
    for side_n, s in (("l", 1.0), ("r", -1.0)):
        b_up = f"upperarm.{side_n}"
        b_lo = f"lowerarm.{side_n}"
        b_ha = f"hand.{side_n}"

        p_sh_in = Vector((s * 0.112, 0.004, 1.326))
        p_sh = Vector((s * 0.152, 0.006, 1.304))
        p_sl = Vector((s * 0.214, 0.013, 1.186))
        p_el = Vector((s * 0.236, 0.016, 1.118))
        p_wr = Vector((s * 0.214, -0.044, 0.928))

        def arm_weight(co, _up=b_up, _lo=b_lo, _ha=b_ha):
            w_lo = 1.0 - smoothstep(1.08, 1.16, co.z)
            w_ha = 1.0 - smoothstep(0.90, 0.96, co.z)
            return {_up: 1.0 - w_lo, _lo: w_lo * (1.0 - w_ha), _ha: w_lo * w_ha}

        # Manga vermelha facetada embutida suavemente no ombro + punho escuro
        lp.add_mesh(
            f"Manga_{side_n}",
            bm_faceted_tube_path([(p_sh_in, 0.044), (p_sh, 0.054), (p_sh.lerp(p_sl, 0.55), 0.051), (p_sl, 0.049)], n_sides=8),
            m_red,
            bone=b_up,
        )
        p_cuff_0 = p_sl.lerp(p_sh, 0.16)
        p_cuff_1 = p_sl + (p_sl - p_sh).normalized() * 0.022
        lp.add_mesh(f"Manga_Barra_{side_n}", bm_faceted_limb(p_cuff_0, p_cuff_1, 0.051, 0.050, n_sides=8, n_rings=1), m_charcoal, bone=b_up)

        # Braço contínuo do ombro até o pulso passando pelo cotovelo (zero abertura na dobra!)
        arm_path = [
            (p_sh.lerp(p_sl, 0.72), 0.043),
            (p_sl, 0.042),
            (p_sl.lerp(p_el, 0.55), 0.040),
            (p_el, 0.038),
            (p_el.lerp(p_wr, 0.35), 0.036),
            (p_el.lerp(p_wr, 0.70), 0.033),
            (p_wr, 0.029),
        ]
        lp.add_mesh(f"Braco_Continuo_{side_n}", bm_faceted_tube_path(arm_path, n_sides=7, phase=0.2), m_skin, weight_fn=arm_weight)

        # Pulseira preta facetada
        p_wb0 = p_wr.lerp(p_el, 0.16)
        p_wb1 = p_wr.lerp(p_el, -0.04)
        lp.add_mesh(f"Pulseira_{side_n}", bm_faceted_limb(p_wb0, p_wb1, 0.034, 0.033, n_sides=8, n_rings=1), m_belt, bone=b_ha)

        # Mão low-poly estilizada elegante
        p_palm = p_wr + Vector((-s * 0.010, -0.018, -0.044))
        p_fing = p_palm + Vector((-s * 0.014, -0.014, -0.046))
        lp.add_mesh(f"Mao_Palma_{side_n}", bm_box(p_palm, (0.028, 0.054, 0.060), (math.radians(-16), s * math.radians(-10), 0)), m_skin, bone=b_ha)
        lp.add_mesh(f"Mao_Dedos_{side_n}", bm_box(p_fing, (0.022, 0.044, 0.050), (math.radians(-6), s * math.radians(-22), 0)), m_skin, bone=b_ha)
        p_th0 = p_palm + Vector((-s * 0.009, -0.026, 0.008))
        p_th1 = p_palm + Vector((-s * 0.020, -0.044, -0.030))
        lp.add_mesh(f"Mao_Polegar_{side_n}", bm_faceted_limb(p_th0, p_th1, 0.0105, 0.0075, n_sides=5, n_rings=2), m_skin, bone=b_ha)

    # =========================================================================
    # 4. CINTO, CALÇA CARGO FACETADA E TÊNIS ESPORTIVO CREME/VERMELHO
    # =========================================================================
    belt_rings = [
        ring_poly(0.0, 0.006, 0.870, 0.156, 0.109, 12),
        ring_poly(0.0, 0.006, 0.916, 0.155, 0.108, 12),
    ]
    lp.add_mesh("Cinto", bm_loft(belt_rings), m_belt, bone="hips")
    lp.add_mesh("Cinto_Fivela", bm_box((0.0, -0.112, 0.893), (0.054, 0.016, 0.046)), m_metal, bone="hips")
    lp.add_mesh("Cinto_Fivela_Miolo", bm_box((0.0, -0.116, 0.893), (0.034, 0.012, 0.028)), m_belt, bone="hips")
    for ang_deg in (-135, -52, 52, 135):
        ar = math.radians(ang_deg)
        lx = 0.154 * math.sin(ar)
        ly = 0.006 - 0.108 * math.cos(ar)
        lp.add_mesh(f"Passante_{ang_deg}", bm_box((lx, ly, 0.893), (0.018, 0.016, 0.054), (0, 0, -ar)), m_pants_pocket, bone="hips")

    # Quadril limpo sem degrau na virilha
    hip_rings = [
        ring_poly(0.0, 0.008, 0.740, 0.146, 0.104, 12),
        ring_poly(0.0, 0.008, 0.805, 0.168, 0.115, 12),
        ring_poly(0.0, 0.006, 0.875, 0.154, 0.108, 12),
    ]
    lp.add_mesh("Calca_Quadril", bm_loft(hip_rings), m_pants, bone="hips")

    for side_n, s in (("l", 1.0), ("r", -1.0)):
        lp.add_mesh(f"Calca_Bolso_Tras_{side_n}", bm_box((s * 0.068, 0.113, 0.802), (0.080, 0.008, 0.084), (math.radians(-6), 0, s * math.radians(14))), m_pants_pocket, bone="hips")

    for side_n, s in (("l", 1.0), ("r", -1.0)):
        b_th = f"thigh.{side_n}"
        b_sh = f"shin.{side_n}"
        b_ft = f"foot.{side_n}"

        def leg_weight(co, _th=b_th, _sh=b_sh):
            w_sh = 1.0 - smoothstep(0.43, 0.56, co.z)
            w_hi = smoothstep(0.75, 0.87, co.z)
            return {"hips": w_hi, _th: (1.0 - w_hi) * (1.0 - w_sh), _sh: (1.0 - w_hi) * w_sh}

        leg_rings = [
            ring_poly(s * 0.108, 0.004, 0.108, 0.066, 0.072, 8),
            ring_poly(s * 0.108, 0.002, 0.285, 0.072, 0.078, 8),
            ring_poly(s * 0.104, -0.012, 0.485, 0.082, 0.086, 8),
            ring_poly(s * 0.096, -0.002, 0.665, 0.092, 0.097, 8),
            ring_poly(s * 0.078, 0.006, 0.835, 0.102, 0.106, 8),
        ]
        lp.add_mesh(f"Calca_Perna_{side_n}", bm_loft(leg_rings), m_pants, weight_fn=leg_weight)

        lp.add_mesh(f"Bolso_Cargo_{side_n}", bm_box((s * 0.184, 0.000, 0.575), (0.032, 0.098, 0.132)), m_pants_pocket, bone=b_th)
        lp.add_mesh(f"Bolso_Cargo_Aba_{side_n}", bm_box((s * 0.189, 0.000, 0.626), (0.034, 0.104, 0.032), (0, s * math.radians(-6), 0)), m_pants, bone=b_th)

        fx = s * 0.108
        sole_dark = [
            ring_poly(fx, -0.045, 0.000, 0.066, 0.126, 8),
            ring_poly(fx, -0.045, 0.014, 0.068, 0.129, 8),
        ]
        lp.add_mesh(f"Tenis_Borracha_{side_n}", bm_loft(sole_dark), m_shoe_sole, bone=b_ft)

        sole_cream = [
            ring_poly(fx, -0.045, 0.014, 0.069, 0.130, 8),
            ring_poly(fx, -0.044, 0.040, 0.066, 0.126, 8),
        ]
        lp.add_mesh(f"Tenis_Entressola_{side_n}", bm_loft(sole_cream), m_shoe_cream, bone=b_ft)

        shoe_upper = [
            ring_poly(fx, -0.042, 0.040, 0.064, 0.120, 8),
            ring_poly(fx, -0.032, 0.078, 0.058, 0.100, 8),
            ring_poly(fx, -0.004, 0.118, 0.056, 0.068, 8),
        ]
        lp.add_mesh(f"Tenis_Cabedal_{side_n}", bm_loft(shoe_upper), m_shoe_upper, bone=b_ft)

        # Faixa lateral esportiva vermelha bem encaixada no perfil do tênis
        lp.add_mesh(f"Tenis_Faixa_Red_{side_n}", bm_box((fx + s * 0.058, -0.044, 0.055), (0.012, 0.092, 0.017), (math.radians(-9), 0, 0)), m_red, bone=b_ft)

    return lp.objects


def _push_nla_action(rig, track_name, action_name):
    slot = rig.animation_data.action_slot
    action = rig.animation_data.action
    action.name = action_name
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = track_name
    strip = track.strips.new(track_name, 0, action)
    strip.action_slot = slot
    track.mute = True


def animate_character(rig):
    bpy.context.scene.render.fps = 30
    rig.animation_data_create()
    poses = rig.pose.bones

    idle = bpy.data.actions.new("Idle_A")
    rig.animation_data.action = idle
    for frame in range(0, 181, 6):
        sec = frame / 30.0
        phase = math.tau * sec / 6.0
        breath = (1.0 - math.cos(2.0 * phase)) * 0.5
        glance = math.sin(phase) * (abs(math.sin(phase)) ** 2)
        angles = {
            "spine": (0.8 * breath, 0.0, 0.6 * math.sin(phase)),
            "chest": (-1.4 * breath, 1.5 * glance, -0.3 * math.sin(phase)),
            "neck": (0.0, 1.8 * glance, 0.0),
            "head": (1.5 * breath, 7.5 * glance, -2.2 * glance),
            "upperarm.l": (-1.5 * breath, 0.0, 1.0 * math.sin(phase)),
            "upperarm.r": (-1.5 * breath, 0.0, -1.0 * math.sin(phase)),
            "lowerarm.l": (-2.0 * breath, 0.0, 0.0),
            "lowerarm.r": (-2.0 * breath, 0.0, 0.0),
        }
        for bname, rot in angles.items():
            joint = poses[bname]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(a) for a in rot)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Idle_A", "TurboPro_Idle_A")

    interact = bpy.data.actions.new("Interact")
    rig.animation_data.action = interact
    end_f = 36
    for frame in range(0, end_f + 1, 3):
        t = frame / end_f
        bell = math.sin(math.pi * t) ** 1.3
        wave = math.sin(3.0 * math.pi * t) * bell
        angles = {
            "spine": (2.2 * bell, -1.5 * bell, 0.0),
            "chest": (3.0 * bell, -3.5 * bell, 0.0),
            "neck": (1.8 * bell, -2.0 * bell, 0.0),
            "head": (7.0 * bell, -4.5 * bell, 3.0 * wave),
            "upperarm.l": (-2.0 * bell, 0.0, 0.0),
            "upperarm.r": (-38.0 * bell, -8.0 * bell, 18.0 * bell + 5.0 * wave),
            "lowerarm.r": (-46.0 * bell, 0.0, -12.0 * wave),
            "hand.r": (6.0 * bell, 0.0, 14.0 * wave),
        }
        for bname, rot in angles.items():
            joint = poses[bname]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(a) for a in rot)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Interact", "TurboPro_Interact")

    for track in rig.animation_data.nla_tracks:
        track.mute = False
    bpy.context.scene.frame_set(0)


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)

    rig = create_rig()
    parts = build_character(rig)
    animate_character(rig)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig] + parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig

    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(args.output.resolve()),
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_frame_range=False,
        export_optimize_animation_size=True,
    )
    total_polys = sum(len(o.data.polygons) for o in parts)
    print(f"Turbo Pro Low-Poly Facetada exportada: {len(parts)} peças, {total_polys} polígonos, {len(rig.data.bones)} ossos.")


if __name__ == "__main__":
    main()
