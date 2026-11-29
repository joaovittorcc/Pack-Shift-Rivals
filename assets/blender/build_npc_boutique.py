"""Constrói o Treinador Rivals (Loja 3 Boutique) em 3D modular estilizado no Blender.

Malha 3D limpa em 360° fiel à prancha referencia.png: boné vermelho/branco com
bandeiras cruzadas, cabelo castanho, sobrancelhas expressivas, curativo na
bochecha, cavanhaque, moletom creme de manga curta com capuz e patch xadrez,
colete utilitário vermelho com travas amarelas e carrinho branco nas costas,
crachá, luvas sem dedos, cinto com rádio/bolsa, calça cargo e tênis cano alto.

Uso:
  blender -b --python assets/blender/build_npc_boutique.py -- \
    --output assets/models/npcs/npc_boutique.glb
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


def make_mat(name, color_hex, roughness=0.72, metallic=0.0, specular=0.35):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*hex_lin(color_hex), 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    return mat


def make_tex_mat(name, pixels_rgba_srgb, roughness=0.68, metallic=0.0, specular=0.30):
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
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def build_textures():
    """Gera texturas vetoriais nítidas para pele do rosto, boné, mangas, costas e crachá."""
    cream = hex_srgb_arr("#F0E4D6")
    red = hex_srgb_arr("#C62A32")
    charcoal = hex_srgb_arr("#272833")
    dark_flag = hex_srgb_arr("#22232D")
    white = np.array([0.97, 0.96, 0.93], dtype=np.float32)
    skin = hex_srgb_arr("#F0A476")
    blush = hex_srgb_arr("#E5775B")
    warm_shade = hex_srgb_arr("#D9875D")

    # 0. Textura de pele do rosto (512x256 mapeamento esférico equiretangular: u=0.5 frente)
    fw, fh = 512, 256
    fbuf = np.ones((fh, fw, 4), dtype=np.float32)
    fbuf[:, :, :3] = skin
    fyy, fxx = np.indices((fh, fw), dtype=np.float32)
    fu = fxx / fw
    fv = fyy / fh
    # Blush quente nas duas bochechas e leve rubor na ponta do nariz
    for cx in (0.435, 0.565):
        d2 = ((fu - cx) / 0.055) ** 2 + ((fv - 0.56) / 0.085) ** 2
        a = 0.30 * np.exp(-d2)
        fbuf[:, :, :3] = fbuf[:, :, :3] * (1.0 - a[:, :, None]) + blush * a[:, :, None]
    d_nose = ((fu - 0.50) / 0.032) ** 2 + ((fv - 0.53) / 0.055) ** 2
    an = 0.22 * np.exp(-d_nose)
    fbuf[:, :, :3] = fbuf[:, :, :3] * (1.0 - an[:, :, None]) + blush * an[:, :, None]
    # Sombra quente sutil sob a linha do boné e mandíbula inferior
    top_sh = np.clip((0.36 - fv) / 0.14, 0.0, 1.0) * 0.20
    fbuf[:, :, :3] = fbuf[:, :, :3] * (1.0 - top_sh[:, :, None]) + warm_shade * top_sh[:, :, None]
    mat_face = make_tex_mat("Pele_Rosto_Treinador", fbuf, roughness=0.50, specular=0.28)

    # 1. Bandeiras xadrez cruzadas no boné (256x256 sobre painel creme, bem centralizadas na testa)
    w, h = 256, 256
    buf = np.ones((h, w, 4), dtype=np.float32)
    buf[:, :, :3] = cream
    yy, xx = np.indices((h, w), dtype=np.float32)
    nx = (xx - w * 0.50) / (w * 0.44)
    ny = (yy - h * 0.62) / (h * 0.44)
    for sign in (-1.0, 1.0):
        ang = math.radians(sign * 25.0)
        ca, sa = math.cos(ang), math.sin(ang)
        rx = nx * ca - ny * sa
        ry = nx * sa + ny * ca
        pole = (np.abs(rx - sign * 0.08) < 0.036) & (ry > -0.40) & (ry < 0.52)
        buf[pole, :3] = dark_flag
        wave = 0.045 * np.sin((rx - sign * 0.08) * 9.5)
        in_x = (rx > 0.09) & (rx < 0.78) if sign > 0 else (rx < -0.09) & (rx > -0.78)
        in_y = (ry + wave > -0.42) & (ry + wave < 0.14)
        flag = in_x & in_y
        gx = np.floor((rx * sign - 0.09) / 0.145).astype(np.int32)
        gy = np.floor((ry + wave + 0.42) / 0.145).astype(np.int32)
        is_dark = ((gx + gy) % 2) == 0
        border = flag & (
            (np.abs(ry + wave + 0.42) < 0.035)
            | (np.abs(ry + wave - 0.14) < 0.035)
            | (np.abs(np.abs(rx) - 0.78) < 0.035)
        )
        buf[flag & is_dark, :3] = dark_flag
        buf[flag & (~is_dark), :3] = white
        buf[border, :3] = dark_flag
    mat_cap_front = make_tex_mat("Bone_Frente_Bandeiras", buf, roughness=0.66)

    # 2. Patch xadrez de corrida na manga (256x256, grande e nítido)
    buf2 = np.ones((h, w, 4), dtype=np.float32)
    buf2[:, :, :3] = cream
    u = (xx - w * 0.5) / (w * 0.42)
    v = (yy - h * 0.5) / (h * 0.30)
    wv = 0.18 * np.sin(u * 2.6)
    in_patch = (np.abs(u) <= 1.0) & (np.abs(v - wv) <= 1.0)
    cx = np.floor((u + 1.0) * 2.5).astype(np.int32)
    cy = np.floor((v - wv + 1.0) * 1.5).astype(np.int32)
    chk = ((cx + cy) % 2) == 0
    buf2[in_patch & chk, :3] = charcoal
    buf2[in_patch & (~chk), :3] = white
    mat_sleeve_patch = make_tex_mat("Manga_Xadrez", buf2, roughness=0.72)

    # 3. Silhueta de carro branco nas costas do colete + cartão do crachá
    def paint_car_icon(bg_col, car_col, win_col, scale_f=0.40):
        im = np.ones((h, w, 4), dtype=np.float32)
        im[:, :, :3] = bg_col
        x = (xx - w * 0.5) / (w * scale_f)
        y = (yy - h * 0.52) / (h * scale_f)
        body = (np.abs(x) < 0.90) & (y > -0.05) & (y < 0.36)
        roof = (y >= -0.45) & (y <= -0.03) & (np.abs(x) < (0.54 + (y + 0.45) * 0.56))
        glass = (y >= -0.35) & (y <= -0.07) & (np.abs(x) < (0.41 + (y + 0.35) * 0.48))
        wheel_l = ((x + 0.52) ** 2 + (y - 0.36) ** 2) < 0.19 ** 2
        wheel_r = ((x - 0.52) ** 2 + (y - 0.36) ** 2) < 0.19 ** 2
        hub_l = ((x + 0.52) ** 2 + (y - 0.36) ** 2) < 0.08 ** 2
        hub_r = ((x - 0.52) ** 2 + (y - 0.36) ** 2) < 0.08 ** 2
        im[body | roof | wheel_l | wheel_r, :3] = car_col
        im[glass | hub_l | hub_r, :3] = win_col
        return im

    mat_vest_back = make_tex_mat("Colete_Costas_Carro", paint_car_icon(red, cream, red, 0.43), roughness=0.70)
    mat_badge_card = make_tex_mat("Cracha_Cartao_Carro", paint_car_icon(cream, charcoal, cream, 0.38), roughness=0.48)

    return mat_face, mat_cap_front, mat_sleeve_patch, mat_vest_back, mat_badge_card


class PartBuilder:
    def __init__(self, rig):
        self.rig = rig
        self.objects = []

    def add_mesh(self, name, bm, mat, bone=None, weight_fn=None):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = True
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


def bm_loft(rings, cap_bottom=True, cap_top=True):
    bm = bmesh.new()
    v_rings = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n_seg = len(v_rings[0])
    for i in range(len(v_rings) - 1):
        r0, r1 = v_rings[i], v_rings[i + 1]
        for j in range(n_seg):
            nj = (j + 1) % n_seg
            bm.faces.new((r0[j], r0[nj], r1[nj], r1[j]))
    if cap_bottom:
        c_bot = sum((v.co for v in v_rings[0]), Vector()) / n_seg
        vb = bm.verts.new(c_bot)
        for j in range(n_seg):
            nj = (j + 1) % n_seg
            bm.faces.new((vb, v_rings[0][nj], v_rings[0][j]))
    if cap_top:
        c_top = sum((v.co for v in v_rings[-1]), Vector()) / n_seg
        vt = bm.verts.new(c_top)
        for j in range(n_seg):
            nj = (j + 1) % n_seg
            bm.faces.new((vt, v_rings[-1][j], v_rings[-1][nj]))
    return bm


def ring_ellipse(cx, cy, cz, rx, ry, n=24, front_bulge=0.0, back_bulge=0.0):
    pts = []
    for i in range(n):
        a = i * math.tau / n
        ca, sa = math.cos(a), math.sin(a)
        lx = rx * ca
        ly = ry * sa
        if sa < 0:
            ly += front_bulge * sa
        else:
            ly += back_bulge * sa
        pts.append((cx + lx, cy + ly, cz))
    return pts


def bm_sphere(center, radii, u_seg=24, v_seg=16, rot_euler=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u_seg, v_segments=v_seg, radius=1.0)
    bmesh.ops.scale(bm, vec=radii, verts=bm.verts)
    if any(abs(a) > 1e-5 for a in rot_euler):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot_euler, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    return bm


def bm_capsule(p0, p1, r0, r1=None, seg=18, rings=10):
    if r1 is None:
        r1 = r0
    p0, p1 = Vector(p0), Vector(p1)
    fwd = (p1 - p0).normalized()
    ref = Vector((0, -1, 0)) if abs(fwd.y) < 0.85 else Vector((1, 0, 0))
    right = fwd.cross(ref).normalized()
    up = right.cross(fwd).normalized()

    ring_list = []
    for k in range(3):
        ang = -math.pi * 0.5 + (k + 0.35) * (math.pi * 0.5) / 3.0
        r = r0 * math.cos(ang)
        c = p0 + fwd * (r0 * math.sin(ang))
        ring_list.append([c + (right * math.cos(s * math.tau / seg) + up * math.sin(s * math.tau / seg)) * r for s in range(seg)])
    for i in range(rings + 1):
        t = i / rings
        c = p0.lerp(p1, t)
        r = r0 * (1.0 - t) + r1 * t
        ring_list.append([c + (right * math.cos(s * math.tau / seg) + up * math.sin(s * math.tau / seg)) * r for s in range(seg)])
    for k in range(1, 4):
        ang = k * (math.pi * 0.5) / 3.3
        r = r1 * math.cos(ang)
        c = p1 + fwd * (r1 * math.sin(ang))
        ring_list.append([c + (right * math.cos(s * math.tau / seg) + up * math.sin(s * math.tau / seg)) * r for s in range(seg)])
    return bm_loft(ring_list, cap_bottom=True, cap_top=True)


def bm_bevel_box(center, size, rot_euler=(0, 0, 0), bevel=0.18, segments=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, affect="EDGES")
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if any(abs(a) > 1e-5 for a in rot_euler):
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler(rot_euler, "XYZ").to_matrix(), verts=bm.verts)
    bmesh.ops.translate(bm, vec=center, verts=bm.verts)
    return bm


def bm_curved_decal(u_grid, v_grid, point_fn):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    nu, nv = len(u_grid), len(v_grid)
    verts = [[bm.verts.new(Vector(point_fn(u, v))) for u in u_grid] for v in v_grid]
    for j in range(nv - 1):
        for i in range(nu - 1):
            f = bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
            f.smooth = True
            uvs = [
                (u_grid[i], 1.0 - v_grid[j]),
                (u_grid[i + 1], 1.0 - v_grid[j]),
                (u_grid[i + 1], 1.0 - v_grid[j + 1]),
                (u_grid[i], 1.0 - v_grid[j + 1]),
            ]
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
    return bm


def smoothstep(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def create_rig():
    arm_data = bpy.data.armatures.new("Treinador_Esqueleto")
    rig = bpy.data.objects.new("Treinador_Rig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        b = arm_data.edit_bones.new(name)
        b.head = head
        b.tail = tail
        if parent:
            b.parent = arm_data.edit_bones[parent]

    bone("root", (0, 0, 0), (0, 0, 0.20))
    bone("pelvis", (0, 0.0, 0.84), (0, 0.0, 0.98), "root")
    bone("spine", (0, 0.0, 0.98), (0, 0.0, 1.18), "pelvis")
    bone("chest", (0, 0.0, 1.18), (0, 0.0, 1.38), "spine")
    bone("neck", (0, 0.0, 1.38), (0, 0.0, 1.46), "chest")
    bone("head", (0, 0.0, 1.46), (0, 0.0, 1.74), "neck")

    for side, s in (("L", 1.0), ("R", -1.0)):
        shoulder = (s * 0.195, 0.005, 1.320)
        elbow = (s * 0.275, 0.012, 1.090)
        wrist = (s * 0.292, -0.020, 0.895)
        hand_tip = (s * 0.292, -0.034, 0.775)
        hip = (s * 0.105, 0.005, 0.835)
        knee = (s * 0.118, -0.012, 0.485)
        ankle = (s * 0.122, 0.005, 0.155)
        foot_tip = (s * 0.122, -0.145, 0.065)

        bone(f"upper_arm.{side}", shoulder, elbow, "chest")
        bone(f"forearm.{side}", elbow, wrist, f"upper_arm.{side}")
        bone(f"hand.{side}", wrist, hand_tip, f"forearm.{side}")
        bone(f"thigh.{side}", hip, knee, "pelvis")
        bone(f"shin.{side}", knee, ankle, f"thigh.{side}")
        bone(f"foot.{side}", ankle, foot_tip, f"shin.{side}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def build_character(rig):
    pb = PartBuilder(rig)

    m_skin = make_mat("Pele_Treinador", "#F0A476", roughness=0.50, specular=0.28)
    m_skin_blush = make_mat("Pele_Sombra", "#DF835C", roughness=0.56)
    m_hair = make_mat("Cabelo_Castanho", "#4E2815", roughness=0.60)
    m_brow = make_mat("Sobrancelha_Cavanhaque", "#33190D", roughness=0.62)
    m_lash = make_mat("Palpebra_Linha", "#24120A", roughness=0.45)
    m_red = make_mat("Colete_Vermelho", "#C62A32", roughness=0.64)
    m_red_dark = make_mat("Vermelho_Escuro", "#981D24", roughness=0.68)
    m_cream = make_mat("Moletom_Creme", "#F0E4D6", roughness=0.74)
    m_charcoal = make_mat("Grafite_Escuro", "#2A2B36", roughness=0.64)
    m_pants = make_mat("Calca_Cargo", "#3D3F50", roughness=0.78)
    m_pants_seam = make_mat("Calca_Detalhe", "#2F3140", roughness=0.76)
    m_yellow = make_mat("Amarelo_Detalhe", "#F5B71F", roughness=0.42, metallic=0.12)
    m_metal = make_mat("Metal_Prata", "#C2C6D2", roughness=0.26, metallic=0.84)
    m_white = make_mat("Branco_Tenis", "#F6F3EE", roughness=0.54)
    m_sclera = make_mat("Esclera", "#FAF7F4", roughness=0.24)
    m_iris = make_mat("Iris_Castanha", "#4B2512", roughness=0.20)
    m_iris_warm = make_mat("Iris_Ambar", "#7D431E", roughness=0.22)
    m_pupil = make_mat("Pupila", "#120D0C", roughness=0.14)
    m_catch = make_mat("Brilho_Olho", "#FFFFFF", roughness=0.10)
    m_lip = make_mat("Boca_Sorriso", "#9A4A36", roughness=0.48)
    m_teeth = make_mat("Dentes_Sorriso", "#FCF9F5", roughness=0.28)
    m_band = make_mat("Curativo_Base", "#D8A682", roughness=0.82)
    m_band_pad = make_mat("Curativo_Centro", "#EBC4A6", roughness=0.86)
    m_radio_screen = make_mat("Radio_Tela", "#3E92D6", roughness=0.24)

    m_face, m_cap_front, m_sleeve_patch, m_vest_back, m_badge_card = build_textures()

    def torso_weight(co):
        z = co.z
        w_spine = smoothstep(0.86, 1.00, z)
        w_chest = smoothstep(1.08, 1.24, z)
        return {
            "pelvis": 1.0 - w_spine,
            "spine": w_spine * (1.0 - w_chest),
            "chest": w_spine * w_chest,
        }

    def neck_weight(co):
        w_head = smoothstep(1.42, 1.49, co.z)
        w_neck = smoothstep(1.36, 1.43, co.z)
        return {"chest": 1.0 - w_neck, "neck": w_neck * (1.0 - w_head), "head": w_head}

    # =========================================================================
    # 1. CABEÇA COM BLUSH UV, OLHOS EXPRESSIVOS, SOBRANCELHAS, CAVANHAQUE E BONÉ
    # =========================================================================
    neck_rings = [
        ring_ellipse(0.0, 0.006, 1.355, 0.068, 0.066, 20),
        ring_ellipse(0.0, 0.004, 1.405, 0.058, 0.056, 20),
        ring_ellipse(0.0, 0.002, 1.465, 0.055, 0.055, 20),
        ring_ellipse(0.0, 0.000, 1.505, 0.060, 0.058, 20),
    ]
    pb.add_mesh("Pescoco", bm_loft(neck_rings), m_skin, weight_fn=neck_weight)

    bm_head = bmesh.new()
    bmesh.ops.create_uvsphere(bm_head, u_segments=36, v_segments=26, radius=1.0)
    uv_head = bm_head.loops.layers.uv.verify()
    for v in bm_head.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        sx = x * 0.118
        sy = y * 0.123
        sz = z * 0.132
        if z < 0.0:
            taper = 1.0 - 0.17 * ((-z) ** 1.35)
            sx *= taper
            if y < -0.15 and z < -0.35:
                sy -= 0.009 * (-z) * (-y)
        cheek = math.exp(-((z + 0.16) / 0.25) ** 2) * max(0.0, -y) * smoothstep(0.25, 0.72, abs(x))
        sx *= 1.0 + 0.075 * cheek
        sy -= 0.006 * cheek
        for side in (-1.0, 1.0):
            d_eye = ((x - side * 0.34) / 0.25) ** 2 + ((z - 0.05) / 0.18) ** 2
            if y < -0.55 and d_eye < 1.25:
                sy += 0.009 * math.exp(-d_eye * 1.5)
        v.co = Vector((sx, sy + 0.002, sz + 1.588))
    # UV esférico alinhado com -Y = u=0.5 para o blush nas bochechas
    for f in bm_head.faces:
        for loop in f.loops:
            p = loop.vert.co - Vector((0.0, 0.002, 1.588))
            ang = math.atan2(p.x, -p.y)  # 0 na frente (-Y)
            u = 0.5 + ang / math.tau
            v_coord = 0.5 + math.asin(max(-1.0, min(1.0, p.z / max(1e-4, p.length)))) / math.pi
            loop[uv_head].uv = (u, v_coord)
    pb.add_mesh("Cabeca", bm_head, m_face, bone="head")

    # Nariz amigável estilizado (arredondado, natural de lado!)
    pb.add_mesh("Nariz_Ponta", bm_sphere((0.0, -0.127, 1.576), (0.017, 0.019, 0.0145), 18, 12), m_skin, bone="head")
    pb.add_mesh("Nariz_Ponte", bm_capsule((0.0, -0.115, 1.602), (0.0, -0.125, 1.578), 0.0095, 0.0125, 14, 4), m_skin, bone="head")

    # Orelhas estilizadas
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Orelha_{side_n}", bm_sphere((s * 0.117, 0.006, 1.576), (0.017, 0.024, 0.032), 16, 12, (0.0, s * 0.15, -s * 0.22)), m_skin, bone="head")
        pb.add_mesh(f"Orelha_Concha_{side_n}", bm_sphere((s * 0.121, -0.003, 1.575), (0.009, 0.013, 0.018), 12, 10, (0.0, s * 0.15, -s * 0.22)), m_skin_blush, bone="head")

    # Olhos mais expressivos com pálpebra superior, íris ampla em dois tons, brilho e sobrancelha forte
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        ex, ey, ez = s * 0.040, -0.106, 1.595
        pb.add_mesh(f"Olho_Esclera_{side_n}", bm_sphere((ex, ey, ez), (0.022, 0.014, 0.0195), 20, 14, (0, 0, -s * 0.16)), m_sclera, bone="head")
        pb.add_mesh(f"Olho_Iris_{side_n}", bm_sphere((ex * 0.96, ey - 0.0098, ez - 0.001), (0.0142, 0.0068, 0.0148), 20, 14, (0, 0, -s * 0.16)), m_iris, bone="head")
        pb.add_mesh(f"Olho_Iris_Ambar_{side_n}", bm_sphere((ex * 0.96, ey - 0.0115, ez - 0.003), (0.0110, 0.0052, 0.0112), 18, 12, (0, 0, -s * 0.16)), m_iris_warm, bone="head")
        pb.add_mesh(f"Olho_Pupila_{side_n}", bm_sphere((ex * 0.96, ey - 0.0145, ez - 0.0005), (0.0080, 0.0038, 0.0086), 16, 12, (0, 0, -s * 0.16)), m_pupil, bone="head")
        pb.add_mesh(f"Olho_Brilho_{side_n}", bm_sphere((ex + 0.0055, ey - 0.0170, ez + 0.0060), (0.0038, 0.0024, 0.0038), 10, 8), m_catch, bone="head")
        # Linha superior de cílios/pálpebra dando charme Pixar aos olhos
        l0 = (ex - s * 0.020, ey - 0.010, ez + 0.010)
        l1 = (ex, ey - 0.0155, ez + 0.0175)
        l2 = (ex + s * 0.021, ey - 0.007, ez + 0.012)
        pb.add_mesh(f"Palpebra_In_{side_n}", bm_capsule(l0, l1, 0.0038, 0.0046, 10, 3), m_lash, bone="head")
        pb.add_mesh(f"Palpebra_Out_{side_n}", bm_capsule(l1, l2, 0.0046, 0.0042, 10, 3), m_lash, bone="head")

        # Sobrancelha grossa arqueada bem visível abaixo da franja
        b_p0 = (s * 0.016, -0.121, 1.622)
        b_p1 = (s * 0.047, -0.115, 1.630)
        b_p2 = (s * 0.072, -0.098, 1.618)
        pb.add_mesh(f"Sobrancelha_In_{side_n}", bm_capsule(b_p0, b_p1, 0.0092, 0.0088, 12, 4), m_brow, bone="head")
        pb.add_mesh(f"Sobrancelha_Out_{side_n}", bm_capsule(b_p1, b_p2, 0.0088, 0.0060, 12, 4), m_brow, bone="head")

    # Sorriso aberto simpático com cantos erguidos
    smile_pts = [
        (-0.036, -0.105, 1.544),
        (-0.019, -0.116, 1.537),
        (0.000, -0.119, 1.535),
        (0.019, -0.116, 1.537),
        (0.036, -0.105, 1.544),
    ]
    for i in range(len(smile_pts) - 1):
        pb.add_mesh(f"Sorriso_{i}", bm_capsule(smile_pts[i], smile_pts[i + 1], 0.0035, 0.0035, 10, 3), m_lip, bone="head")
    pb.add_mesh("Sorriso_Dentes", bm_sphere((0.0, -0.1155, 1.537), (0.025, 0.005, 0.0056), 16, 8), m_teeth, bone="head")

    # Cavanhaque aparado rente ao contorno do queixo (sem calombo projetado)
    pb.add_mesh("Cavanhaque_Centro", bm_sphere((0.0, -0.095, 1.495), (0.033, 0.017, 0.018), 18, 12, (0.30, 0, 0)), m_brow, bone="head")
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Cavanhaque_Lado_{side_n}", bm_capsule((s * 0.022, -0.097, 1.498), (s * 0.037, -0.088, 1.512), 0.009, 0.0045, 10, 3), m_brow, bone="head")

    # Curativo curvado sobre a bochecha direita (-X)
    def band_fn(u, v, rad_off):
        ang = math.radians(38.0)
        du = (u - 0.5) * 0.042
        dv = (v - 0.5) * 0.018
        lx = -0.068 + du * math.cos(ang) - dv * math.sin(ang)
        lz = 1.563 + du * math.sin(ang) + dv * math.cos(ang)
        dx = lx / 0.118
        dz = (lz - 1.588) / 0.132
        ly = -math.sqrt(max(0.05, 1.0 - dx * dx - dz * dz)) * (0.124 + rad_off) + 0.002
        return (lx, ly, lz)

    pb.add_mesh("Curativo", bm_curved_decal([i / 6 for i in range(7)], [j / 3 for j in range(4)], lambda u, v: band_fn(u, v, 0.004)), m_band, bone="head")
    pb.add_mesh(
        "Curativo_Centro",
        bm_curved_decal([0.32 + i * 0.36 / 3 for i in range(4)], [0.15 + j * 0.70 / 2 for j in range(3)], lambda u, v: band_fn(u, v, 0.0052)),
        m_band_pad,
        bone="head",
    )

    # Cabelo castanho esculpido de forma fluida (franja acima das sobrancelhas + mechas suaves na nuca)
    pb.add_mesh("Cabelo_Nuca_Base", bm_sphere((0.0, 0.036, 1.592), (0.124, 0.108, 0.102), 24, 16), m_hair, bone="head")
    hair_tufts = [
        # Franja dinâmica saindo sob a aba do boné sem cobrir as sobrancelhas
        ((-0.052, -0.098, 1.662), (-0.006, -0.124, 1.644), 0.024, 0.010),
        ((0.008, -0.104, 1.664), (0.064, -0.112, 1.640), 0.023, 0.009),
        ((-0.088, -0.072, 1.652), (-0.070, -0.108, 1.628), 0.022, 0.009),
        ((0.070, -0.080, 1.652), (0.102, -0.078, 1.622), 0.022, 0.009),
        # Costeletas e mechas laterais suaves acompanhando a curva da cabeça
        ((-0.104, -0.028, 1.634), (-0.124, -0.020, 1.588), 0.024, 0.012),
        ((0.104, -0.028, 1.634), (0.124, -0.020, 1.588), 0.024, 0.012),
        ((-0.108, 0.026, 1.610), (-0.132, 0.048, 1.556), 0.027, 0.013),
        ((0.108, 0.026, 1.610), (0.132, 0.048, 1.556), 0.027, 0.013),
        ((-0.088, 0.072, 1.584), (-0.105, 0.105, 1.532), 0.028, 0.014),
        ((0.088, 0.072, 1.584), (0.105, 0.105, 1.532), 0.028, 0.014),
        # Nuca cheia e organizada
        ((-0.048, 0.090, 1.576), (-0.058, 0.120, 1.522), 0.030, 0.015),
        ((0.048, 0.090, 1.576), (0.058, 0.120, 1.522), 0.030, 0.015),
        ((0.000, 0.096, 1.574), (0.000, 0.126, 1.518), 0.032, 0.016),
    ]
    for idx, (p0, p1, r0, r1) in enumerate(hair_tufts):
        pb.add_mesh(f"Cabelo_Mecha_{idx}", bm_capsule(p0, p1, r0, r1, 14, 5), m_hair, bone="head")

    # Boné vermelho e branco com bandeiras cruzadas frontais bem visíveis
    bm_cap = bmesh.new()
    bmesh.ops.create_uvsphere(bm_cap, u_segments=32, v_segments=20, radius=1.0)
    for v in bm_cap.verts:
        if v.co.z < -0.08:
            v.co.z = -0.08
        v.co = Vector((v.co.x * 0.132, v.co.y * 0.141, v.co.z * 0.118))
    bmesh.ops.rotate(bm_cap, cent=(0, 0, 0), matrix=Euler((math.radians(-10.0), 0, 0), "XYZ").to_matrix(), verts=bm_cap.verts)
    bmesh.ops.translate(bm_cap, vec=(0.0, 0.012, 1.664), verts=bm_cap.verts)
    pb.add_mesh("Bone_Copa", bm_cap, m_red, bone="head")
    pb.add_mesh("Bone_Botao", bm_sphere((0.0, 0.028, 1.780), (0.012, 0.012, 0.007), 12, 8), m_red_dark, bone="head")

    def cap_panel_fn(u, v):
        ang = (u - 0.5) * math.radians(102.0)
        elev = math.radians(2.0 + (1.0 - v) * 60.0)
        r = 0.1375
        lx = r * math.cos(elev) * math.sin(ang)
        ly = -r * math.cos(elev) * math.cos(ang) * 1.05
        lz = r * math.sin(elev) * 0.88
        pt = Euler((math.radians(-10.0), 0, 0), "XYZ").to_matrix() @ Vector((lx, ly, lz))
        return pt + Vector((0.0, 0.012, 1.664))

    pb.add_mesh("Bone_Painel_Frente", bm_curved_decal([i / 14 for i in range(15)], [j / 10 for j in range(11)], cap_panel_fn), m_cap_front, bone="head")

    bm_brim = bmesh.new()
    nu, nv = 18, 6
    top_grid, bot_grid = [], []
    for j in range(nv):
        tv = j / (nv - 1)
        t_row, b_row = [], []
        for i in range(nu):
            tu = i / (nu - 1)
            ang = (tu - 0.5) * math.radians(118.0)
            rad = 0.126 + tv * 0.098 * (1.0 - 0.28 * ((tu - 0.5) * 2.0) ** 2)
            lx = rad * math.sin(ang)
            ly = -rad * math.cos(ang) * 1.08 + 0.012
            arc = -0.018 * ((tu - 0.5) * 2.0) ** 2 + 0.014 * tv
            lz = 1.646 + arc
            thick = 0.009 * (1.0 - 0.35 * tv)
            t_row.append(bm_brim.verts.new(Vector((lx, ly, lz + thick * 0.5))))
            b_row.append(bm_brim.verts.new(Vector((lx, ly, lz - thick * 0.5))))
        top_grid.append(t_row)
        bot_grid.append(b_row)
    for j in range(nv - 1):
        for i in range(nu - 1):
            bm_brim.faces.new((top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]))
            bm_brim.faces.new((bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]))
    for i in range(nu - 1):
        bm_brim.faces.new((top_grid[-1][i], bot_grid[-1][i], bot_grid[-1][i + 1], top_grid[-1][i + 1]))
        bm_brim.faces.new((top_grid[0][i + 1], bot_grid[0][i + 1], bot_grid[0][i], top_grid[0][i]))
    for j in range(nv - 1):
        bm_brim.faces.new((top_grid[j][0], top_grid[j + 1][0], bot_grid[j + 1][0], bot_grid[j][0]))
        bm_brim.faces.new((top_grid[j + 1][-1], top_grid[j][-1], bot_grid[j][-1], bot_grid[j + 1][-1]))
    pb.add_mesh("Bone_Aba", bm_brim, m_red, bone="head")
    pb.add_mesh("Bone_Fecho_Fundo", bm_bevel_box((0.0, 0.146, 1.664), (0.068, 0.018, 0.032), (math.radians(-10), 0, 0), 0.18), m_hair, bone="head")
    pb.add_mesh("Bone_Fecho_Tira", bm_bevel_box((0.0, 0.151, 1.654), (0.074, 0.014, 0.013), (math.radians(-10), 0, 0), 0.18), m_red_dark, bone="head")

    # =========================================================================
    # 2. TRONCO: MOLETOM CREME (como na referência!), CAPUZ, COLETE VERMELHO, CRACHÁ
    # =========================================================================
    # Moletom creme inteiro por baixo do colete + gola pequena cinza-escura da camiseta interna
    torso_rings = [
        ring_ellipse(0.0, 0.004, 0.858, 0.165, 0.122, 28),
        ring_ellipse(0.0, 0.002, 0.945, 0.162, 0.122, 28),
        ring_ellipse(0.0, 0.000, 1.075, 0.170, 0.128, 28, front_bulge=0.012),
        ring_ellipse(0.0, 0.000, 1.225, 0.184, 0.132, 28, front_bulge=0.014),
        ring_ellipse(0.0, 0.004, 1.345, 0.172, 0.116, 28),
        ring_ellipse(0.0, 0.006, 1.388, 0.095, 0.086, 28),
    ]
    pb.add_mesh("Moletom_Tronco", bm_loft(torso_rings), m_cream, weight_fn=torso_weight)
    # Gola redonda escura discreta da camiseta interna encaixada dentro do capuz
    pb.add_mesh("Camiseta_Gola_V", bm_sphere((0.0, -0.006, 1.368), (0.066, 0.068, 0.024), 20, 12), m_charcoal, bone="chest")

    # Capuz creme fofinho nos ombros/nuca + cordões creme com ponteira escura
    pb.add_mesh("Capuz_Gola", bm_sphere((0.0, 0.036, 1.396), (0.140, 0.124, 0.052), 24, 14, (math.radians(16), 0, 0)), m_cream, bone="chest")
    pb.add_mesh("Capuz_Costas", bm_sphere((0.0, 0.118, 1.368), (0.126, 0.085, 0.070), 24, 14, (math.radians(-26), 0, 0)), m_cream, bone="chest")
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Capuz_Cordao_{side_n}", bm_capsule((s * 0.044, -0.102, 1.365), (s * 0.034, -0.141, 1.215), 0.0060, 0.0060, 10, 5), m_white, weight_fn=torso_weight)
        pb.add_mesh(f"Capuz_Ponteira_{side_n}", bm_capsule((s * 0.034, -0.141, 1.216), (s * 0.034, -0.141, 1.198), 0.0062, 0.0055, 8, 2), m_charcoal, weight_fn=torso_weight)

    # Colete utilitário vermelho aberto na frente com ombros ajustados
    vest_rings = []
    n_v = 32
    for cz, rx, ry, open_gap in (
        (0.922, 0.176, 0.132, 0.072),
        (1.035, 0.180, 0.138, 0.068),
        (1.165, 0.192, 0.145, 0.066),
        (1.295, 0.196, 0.140, 0.074),
        (1.368, 0.170, 0.118, 0.086),
    ):
        ring = []
        start_a = -math.pi * 0.5 + math.asin(min(0.9, open_gap / rx))
        end_a = 1.5 * math.pi - math.asin(min(0.9, open_gap / rx))
        for i in range(n_v):
            t = i / (n_v - 1)
            a = start_a + t * (end_a - start_a)
            lx = rx * math.cos(a)
            ly = ry * math.sin(a)
            if ly < 0:
                ly -= 0.009 * (-ly / ry)
            ring.append((lx, ly, cz))
        vest_rings.append(ring)

    bm_vest = bmesh.new()
    outer_v, inner_v = [], []
    for ring in vest_rings:
        o_row, i_row = [], []
        for p in ring:
            pv = Vector(p)
            n2 = Vector((pv.x, pv.y, 0.0)).normalized()
            o_row.append(bm_vest.verts.new(pv + n2 * 0.009))
            i_row.append(bm_vest.verts.new(pv - n2 * 0.010))
        outer_v.append(o_row)
        inner_v.append(i_row)
    nr = len(vest_rings)
    for r in range(nr - 1):
        for c in range(n_v - 1):
            bm_vest.faces.new((outer_v[r][c], outer_v[r][c + 1], outer_v[r + 1][c + 1], outer_v[r + 1][c]))
            bm_vest.faces.new((inner_v[r][c], inner_v[r + 1][c], inner_v[r + 1][c + 1], inner_v[r][c + 1]))
        bm_vest.faces.new((outer_v[r][0], outer_v[r + 1][0], inner_v[r + 1][0], inner_v[r][0]))
        bm_vest.faces.new((outer_v[r][-1], inner_v[r][-1], inner_v[r + 1][-1], outer_v[r + 1][-1]))
    for c in range(n_v - 1):
        bm_vest.faces.new((outer_v[0][c], inner_v[0][c], inner_v[0][c + 1], outer_v[0][c + 1]))
        bm_vest.faces.new((outer_v[-1][c], outer_v[-1][c + 1], inner_v[-1][c + 1], inner_v[-1][c]))
    pb.add_mesh("Colete_Vermelho", bm_vest, m_red, weight_fn=torso_weight)

    # Emblema grande do carrinho branco nas costas do colete
    def back_car_fn(u, v):
        lx = (0.5 - u) * 0.215
        lz = 1.292 - v * 0.205
        rx, ry = 0.202, 0.155
        ly = math.sqrt(max(0.1, 1.0 - (lx / rx) ** 2)) * ry + 0.0035
        return (lx, ly, lz)

    pb.add_mesh("Colete_Emblema_Costas", bm_curved_decal([i / 10 for i in range(11)], [j / 10 for j in range(11)], back_car_fn), m_vest_back, weight_fn=torso_weight)

    # Alças do arnês encostadas rente ao colete + travas amarelas + bolsos frontais com zíper amarelo
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Colete_Alca_{side_n}", bm_bevel_box((s * 0.118, -0.124, 1.245), (0.034, 0.018, 0.195), (math.radians(-8), s * math.radians(5), -s * math.radians(18)), 0.15), m_charcoal, weight_fn=torso_weight)
        pb.add_mesh(f"Colete_Trava_{side_n}", bm_bevel_box((s * 0.118, -0.135, 1.258), (0.040, 0.014, 0.030), (math.radians(-8), s * math.radians(5), -s * math.radians(18)), 0.18), m_yellow, bone="chest")
        pb.add_mesh(f"Colete_Trava_Fenda_{side_n}", bm_bevel_box((s * 0.118, -0.142, 1.258), (0.026, 0.005, 0.008), (math.radians(-8), s * math.radians(5), -s * math.radians(18)), 0.15), m_charcoal, bone="chest")
        pb.add_mesh(f"Colete_Bolso_{side_n}", bm_bevel_box((s * 0.120, -0.126, 1.030), (0.068, 0.022, 0.100), (0, 0, -s * math.radians(24)), 0.18), m_red_dark, weight_fn=torso_weight)
        pb.add_mesh(f"Colete_Ziper_{side_n}", bm_bevel_box((s * 0.110, -0.137, 1.030), (0.011, 0.010, 0.070), (0, 0, -s * math.radians(24)), 0.18), m_yellow, weight_fn=torso_weight)
        pb.add_mesh(f"Colete_Tira_Lat_{side_n}", bm_bevel_box((s * 0.184, 0.005, 1.028), (0.016, 0.088, 0.024), (0, 0, 0), 0.16), m_charcoal, weight_fn=torso_weight)

    # Crachá com cordão escuro contínuo por fora do moletom, borda vermelha e cartão com carrinho
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        p_top = (s * 0.056, -0.095, 1.372)
        p_mid = (s * 0.034, -0.145, 1.265)
        p_bot = (0.0, -0.144, 1.158)
        pb.add_mesh(f"Cracha_Cordao_A_{side_n}", bm_capsule(p_top, p_mid, 0.0052, 0.0052, 10, 4), m_charcoal, weight_fn=torso_weight)
        pb.add_mesh(f"Cracha_Cordao_B_{side_n}", bm_capsule(p_mid, p_bot, 0.0052, 0.0052, 10, 4), m_charcoal, weight_fn=torso_weight)
    pb.add_mesh("Cracha_Presilha", bm_bevel_box((0.0, -0.143, 1.156), (0.024, 0.014, 0.022), (0, 0, 0), 0.18), m_metal, bone="spine")
    pb.add_mesh("Cracha_Moldura", bm_bevel_box((0.0, -0.142, 1.088), (0.098, 0.012, 0.122), (0, 0, 0), 0.18), m_red, bone="spine")
    pb.add_mesh("Cracha_Cartao", bm_curved_decal([0.0, 1.0], [0.0, 1.0], lambda u, v: ((u - 0.5) * 0.082, -0.1495, 1.132 - v * 0.096)), m_badge_card, bone="spine")

    # =========================================================================
    # 3. BRAÇOS SEPARADOS, MANGAS AJUSTADAS COM PATCH XADREZ NÍTIDO E LUVAS
    # =========================================================================
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        b_up = f"upper_arm.{side_n}"
        b_lo = f"forearm.{side_n}"
        b_ha = f"hand.{side_n}"

        def arm_weight(co, _b_up=b_up, _b_lo=b_lo, _b_ha=b_ha):
            w_lo = 1.0 - smoothstep(1.04, 1.14, co.z)
            w_ha = 1.0 - smoothstep(0.86, 0.93, co.z)
            return {_b_up: 1.0 - w_lo, _b_lo: w_lo * (1.0 - w_ha), _b_ha: w_lo * w_ha}

        # Manga creme alinhada ao ombro (sem inchaço exagerado acima do colete)
        shoulder_p = Vector((s * 0.188, 0.005, 1.298))
        sleeve_end = Vector((s * 0.262, 0.011, 1.150))
        pb.add_mesh(f"Manga_Moletom_{side_n}", bm_capsule(shoulder_p, sleeve_end, 0.068, 0.064, 22, 6), m_cream, bone=b_up)
        pb.add_mesh(f"Manga_Dobra_{side_n}", bm_capsule(sleeve_end + Vector((0, 0, 0.022)), sleeve_end - Vector((0, 0, 0.012)), 0.071, 0.069, 22, 3), m_cream, bone=b_up)

        # Patch xadrez seguindo o eixo exato inclinado da manga com folga externa limpa (+3mm)
        s_axis = (sleeve_end - shoulder_p).normalized()
        s_front = Vector((0.0, -1.0, 0.0))
        s_out = s_front.cross(s_axis).normalized()
        if s_out.x * s < 0:
            s_out = -s_out
        s_tan = s_axis.cross(s_out).normalized()

        def sleeve_patch_fn(u, v, _p0=shoulder_p, _p1=sleeve_end, _out=s_out, _tan=s_tan, _ax=s_axis):
            t_along = 0.22 + v * 0.50
            center = _p0.lerp(_p1, t_along)
            r = (0.068 * (1.0 - t_along) + 0.064 * t_along) + 0.0045
            ang = (u - 0.5) * math.radians(74.0)
            return center + (_out * math.cos(ang) + _tan * math.sin(ang)) * r

        pb.add_mesh(
            f"Manga_Xadrez_{side_n}",
            bm_curved_decal([i / 10 for i in range(11)], [j / 6 for j in range(7)], sleeve_patch_fn),
            m_sleeve_patch,
            bone=b_up,
        )

        # Braço e antebraço atléticos livres
        elbow_p = Vector((s * 0.275, 0.012, 1.090))
        wrist_p = Vector((s * 0.292, -0.020, 0.905))
        pb.add_mesh(f"Braco_{side_n}", bm_capsule(shoulder_p.lerp(elbow_p, 0.48), elbow_p, 0.052, 0.048, 18, 6), m_skin, weight_fn=arm_weight)
        pb.add_mesh(f"Antebraco_{side_n}", bm_capsule(elbow_p, wrist_p, 0.048, 0.039, 18, 6), m_skin, weight_fn=arm_weight)

        # Luva sem dedos + pino amarelo + dedos naturais
        pb.add_mesh(f"Luva_Pulso_{side_n}", bm_capsule(wrist_p + Vector((0, 0, 0.028)), wrist_p - Vector((0, 0, 0.014)), 0.044, 0.043, 18, 3), m_charcoal, bone=b_ha)
        pb.add_mesh(f"Luva_Pino_{side_n}", bm_sphere((wrist_p.x + s * 0.041, wrist_p.y - 0.008, wrist_p.z + 0.010), (0.008, 0.008, 0.008), 10, 8), m_yellow, bone=b_ha)
        palm_c = Vector((s * 0.296, -0.026, 0.855))
        pb.add_mesh(f"Luva_Palma_{side_n}", bm_bevel_box(palm_c, (0.046, 0.070, 0.070), (0, s * math.radians(-6), 0), 0.25), m_charcoal, bone=b_ha)

        for fi, fy in enumerate((-0.023, -0.008, 0.008, 0.022)):
            f_len = 0.040 if fi in (1, 2) else 0.035
            f0 = Vector((s * 0.293, palm_c.y + fy, 0.822))
            f1 = Vector((s * 0.281, palm_c.y + fy - 0.004, 0.822 - f_len))
            pb.add_mesh(f"Dedo_{side_n}_{fi}", bm_capsule(f0, f1, 0.0092, 0.0080, 10, 3), m_skin, bone=b_ha)
        th0 = Vector((s * 0.273, palm_c.y - 0.030, 0.858))
        th1 = Vector((s * 0.261, palm_c.y - 0.042, 0.822))
        pb.add_mesh(f"Polegar_{side_n}", bm_capsule(th0, th1, 0.0105, 0.0088, 10, 3), m_skin, bone=b_ha)

    # =========================================================================
    # 4. CINTO, RÁDIO, CALÇA CARGO SEM COSTURA DURA NO QUADRIL E TÊNIS CANO ALTO
    # =========================================================================
    belt_rings = [
        ring_ellipse(0.0, 0.004, 0.838, 0.174, 0.130, 28),
        ring_ellipse(0.0, 0.004, 0.884, 0.174, 0.130, 28),
    ]
    pb.add_mesh("Cinto", bm_loft(belt_rings), m_charcoal, bone="pelvis")
    pb.add_mesh("Cinto_Fivela", bm_bevel_box((0.0, -0.134, 0.861), (0.056, 0.018, 0.052), (0, 0, 0), 0.18), m_metal, bone="pelvis")
    pb.add_mesh("Cinto_Fivela_Centro", bm_bevel_box((0.0, -0.138, 0.861), (0.032, 0.014, 0.030), (0, 0, 0), 0.15), m_charcoal, bone="pelvis")
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Cinto_Passante_{side_n}", bm_bevel_box((s * 0.068, 0.122, 0.861), (0.020, 0.018, 0.054), (0, 0, 0), 0.16), m_yellow, bone="pelvis")

    # Rádio walkie-talkie + porta-ferramentas nos quadris
    pb.add_mesh("Radio_Corpo", bm_bevel_box((-0.174, -0.022, 0.818), (0.040, 0.050, 0.086), (0, math.radians(-8), 0), 0.20), m_charcoal, bone="pelvis")
    pb.add_mesh("Radio_Tela", bm_bevel_box((-0.193, -0.025, 0.835), (0.008, 0.028, 0.025), (0, math.radians(-8), 0), 0.15), m_radio_screen, bone="pelvis")
    pb.add_mesh("Radio_Suporte", bm_bevel_box((-0.168, -0.022, 0.804), (0.050, 0.058, 0.024), (0, math.radians(-8), 0), 0.20), m_yellow, bone="pelvis")
    pb.add_mesh("Radio_Antena", bm_capsule((-0.178, -0.038, 0.860), (-0.184, -0.041, 0.942), 0.0052, 0.0038, 10, 3), m_charcoal, bone="pelvis")

    pb.add_mesh("Bolsa_Cinto_L", bm_bevel_box((0.172, -0.016, 0.815), (0.040, 0.064, 0.084), (0, math.radians(8), 0), 0.20), m_pants_seam, bone="pelvis")
    pb.add_mesh("Bolsa_Cinto_Detalhe_L", bm_bevel_box((0.190, -0.016, 0.822), (0.010, 0.040, 0.046), (0, math.radians(8), 0), 0.16), m_yellow, bone="pelvis")

    # Quadril arredondado orgânico (transição limpa com as coxas sem degrau nem bolsa)
    pelvis_rings = [
        ring_ellipse(0.0, 0.006, 0.680, 0.145, 0.110, 28),
        ring_ellipse(0.0, 0.006, 0.730, 0.172, 0.125, 28),
        ring_ellipse(0.0, 0.006, 0.785, 0.176, 0.128, 28),
        ring_ellipse(0.0, 0.004, 0.848, 0.168, 0.124, 28),
    ]
    pb.add_mesh("Calca_Quadril", bm_loft(pelvis_rings), m_pants, bone="pelvis")

    # Bolsos traseiros elegantes e rentes à calça
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Calca_Bolso_Tras_{side_n}", bm_bevel_box((s * 0.072, 0.121, 0.752), (0.086, 0.014, 0.092), (math.radians(-6), 0, s * math.radians(14)), 0.18), m_pants_seam, bone="pelvis")
        pb.add_mesh(f"Calca_Rebite_{side_n}", bm_sphere((s * 0.072, 0.129, 0.782), (0.0065, 0.0045, 0.0065), 10, 8), m_yellow, bone="pelvis")

    # Pernas separadas cargo baggy + tênis cano alto refinado
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        b_th = f"thigh.{side_n}"
        b_sh = f"shin.{side_n}"
        b_ft = f"foot.{side_n}"

        def leg_weight(co, _th=b_th, _sh=b_sh):
            w_sh = 1.0 - smoothstep(0.42, 0.56, co.z)
            w_pe = smoothstep(0.72, 0.84, co.z)
            return {"pelvis": w_pe, _th: (1.0 - w_pe) * (1.0 - w_sh), _sh: (1.0 - w_pe) * w_sh}

        leg_rings = [
            ring_ellipse(s * 0.122, 0.004, 0.185, 0.056, 0.060, 24),
            ring_ellipse(s * 0.122, 0.004, 0.255, 0.064, 0.066, 24),
            ring_ellipse(s * 0.122, 0.002, 0.295, 0.096, 0.098, 24),
            ring_ellipse(s * 0.122, 0.000, 0.340, 0.104, 0.106, 24),
            ring_ellipse(s * 0.120, -0.006, 0.440, 0.098, 0.102, 24),
            ring_ellipse(s * 0.114, -0.006, 0.560, 0.098, 0.102, 24),
            ring_ellipse(s * 0.100, 0.003, 0.695, 0.105, 0.110, 24),
            ring_ellipse(s * 0.082, 0.006, 0.808, 0.106, 0.112, 24),
        ]
        pb.add_mesh(f"Calca_Perna_{side_n}", bm_loft(leg_rings), m_pants, weight_fn=leg_weight)

        cuff_rings = [
            ring_ellipse(s * 0.122, 0.004, 0.165, 0.054, 0.058, 20),
            ring_ellipse(s * 0.122, 0.004, 0.258, 0.062, 0.064, 20),
        ]
        pb.add_mesh(f"Calca_Punho_{side_n}", bm_loft(cuff_rings), m_charcoal, bone=b_sh)

        # Bolso cargo lateral bem proporcionado
        pb.add_mesh(f"Calca_Bolso_Cargo_{side_n}", bm_bevel_box((s * 0.204, 0.000, 0.555), (0.028, 0.104, 0.128), (0, 0, 0), 0.18), m_pants_seam, bone=b_th)
        pb.add_mesh(f"Calca_Bolso_Aba_{side_n}", bm_bevel_box((s * 0.209, 0.000, 0.605), (0.030, 0.108, 0.032), (0, 0, 0), 0.18), m_pants, bone=b_th)

        # Tênis cano alto vermelho e branco (ground em z=0.0, faixas bem encaixadas)
        fx = s * 0.124
        sole_rings = [
            ring_ellipse(fx, -0.048, 0.000, 0.080, 0.142, 24),
            ring_ellipse(fx, -0.048, 0.022, 0.084, 0.146, 24),
            ring_ellipse(fx, -0.045, 0.044, 0.080, 0.140, 24),
        ]
        pb.add_mesh(f"Tenis_Sola_{side_n}", bm_loft(sole_rings), m_white, bone=b_ft)

        upper_rings = [
            ring_ellipse(fx, -0.044, 0.040, 0.077, 0.134, 24),
            ring_ellipse(fx, -0.038, 0.092, 0.075, 0.124, 24),
            ring_ellipse(fx, -0.012, 0.135, 0.068, 0.092, 24),
            ring_ellipse(fx, 0.002, 0.192, 0.064, 0.074, 24),
        ]
        pb.add_mesh(f"Tenis_Cabedal_{side_n}", bm_loft(upper_rings), m_red, bone=b_ft)

        pb.add_mesh(f"Tenis_Biqueira_{side_n}", bm_sphere((fx, -0.138, 0.056), (0.065, 0.050, 0.029), 18, 12), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Lingua_{side_n}", bm_bevel_box((fx, -0.054, 0.175), (0.072, 0.040, 0.086), (math.radians(24), 0, 0), 0.28), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Lingua_Topo_{side_n}", bm_bevel_box((fx, -0.063, 0.214), (0.068, 0.030, 0.026), (math.radians(24), 0, 0), 0.28), m_red, bone=b_ft)

        # Cadarços brancos cruzados (X) nítidos no peito do pé
        for li, (ly, lz) in enumerate(((-0.124, 0.088), (-0.106, 0.114), (-0.088, 0.140))):
            pb.add_mesh(f"Tenis_Cad_A_{side_n}_{li}", bm_capsule((fx - 0.034, ly - 0.008, lz - 0.006), (fx + 0.034, ly + 0.004, lz + 0.012), 0.0072, 0.0072, 10, 3), m_white, bone=b_ft)
            pb.add_mesh(f"Tenis_Cad_B_{side_n}_{li}", bm_capsule((fx + 0.034, ly - 0.008, lz - 0.006), (fx - 0.034, ly + 0.004, lz + 0.012), 0.0072, 0.0072, 10, 3), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Ilhos_{side_n}", bm_sphere((fx + s * 0.063, -0.028, 0.165), (0.0095, 0.0095, 0.0095), 10, 8), m_yellow, bone=b_ft)

        # Faixas brancas laterais em V bem rentes ao cabedal (sem sobrar atrás do calcanhar)
        pb.add_mesh(f"Tenis_Faixa_Lat_{side_n}", bm_bevel_box((fx + s * 0.072, -0.036, 0.082), (0.012, 0.024, 0.066), (math.radians(28), 0, 0), 0.15), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Faixa_Calcanhar_{side_n}", bm_bevel_box((fx + s * 0.070, 0.016, 0.080), (0.012, 0.022, 0.062), (math.radians(-20), 0, 0), 0.15), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Colarinho_{side_n}", bm_sphere((fx, 0.008, 0.188), (0.068, 0.076, 0.022), 18, 10), m_red_dark, bone=b_ft)

    return pb.objects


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


def animate_trainer(rig):
    """Cria Idle_A (loop suave de respiração e olhar) e Interact (aceno amigável livre)."""
    bpy.context.scene.render.fps = 30
    rig.animation_data_create()
    poses = rig.pose.bones

    idle = bpy.data.actions.new("Idle_A")
    rig.animation_data.action = idle
    for frame in range(0, 241, 6):
        seconds = frame / 30.0
        phase = math.tau * seconds / 8.0
        breath = (1.0 - math.cos(3.0 * phase)) * 0.5
        glance = max(0.0, math.sin(phase)) ** 5 - 0.65 * max(0.0, -math.sin(phase)) ** 5
        nod = max(0.0, math.cos(phase - 4.1)) ** 16
        angles = {
            "spine": (0.8 * breath, 0.0, 0.7 * math.sin(phase)),
            "chest": (-1.6 * breath, 1.8 * glance, -0.3 * math.sin(phase)),
            "neck": (0.0, 2.2 * glance, 0.0),
            "head": (4.5 * nod + 0.5 * breath, 10.5 * glance, -2.5 * glance),
            "upper_arm.L": (-2.0 * breath, 0.0, -2.0 + 0.5 * math.sin(phase)),
            "upper_arm.R": (-2.0 * breath, 0.0, 2.0 + 0.5 * math.sin(phase)),
            "forearm.L": (-6.0 - 1.5 * breath, 0.0, 0.0),
            "forearm.R": (-6.0 - 1.2 * breath, 0.0, 0.0),
            "hand.L": (0.8 * breath, 0.0, 0.0),
            "hand.R": (0.8 * breath, 0.0, 0.0),
        }
        for bname, rot in angles.items():
            joint = poses[bname]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(a) for a in rot)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Idle_A", "Treinador_Idle_A")

    interact = bpy.data.actions.new("Interact")
    rig.animation_data.action = interact
    end_f = 36
    for frame in range(0, end_f + 1, 3):
        t = frame / end_f
        bell = math.sin(math.pi * t) ** 1.3
        wave = math.sin(3.0 * math.pi * t) * bell
        angles = {
            "spine": (2.5 * bell, -1.5 * bell, 0.0),
            "chest": (3.5 * bell, -4.0 * bell, 0.0),
            "neck": (2.0 * bell, -2.5 * bell, 0.0),
            "head": (8.5 * bell, -5.0 * bell, 3.5 * wave),
            "upper_arm.L": (-3.0 * bell, 0.0, -2.0),
            "upper_arm.R": (-32.0 * bell, -8.0 * bell, 16.0 * bell + 5.0 * wave),
            "forearm.L": (-6.0 - 2.0 * bell, 0.0, 0.0),
            "forearm.R": (-6.0 - 52.0 * bell, 0.0, -10.0 * wave),
            "hand.L": (0.0, 0.0, 0.0),
            "hand.R": (8.0 * bell, 0.0, 12.0 * wave),
        }
        for bname, rot in angles.items():
            joint = poses[bname]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(a) for a in rot)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Interact", "Treinador_Interact")

    for track in rig.animation_data.nla_tracks:
        track.mute = False
    bpy.context.scene.frame_set(0)


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)

    rig = create_rig()
    parts = build_character(rig)
    animate_trainer(rig)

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
    print(f"Treinador 3D modular exportado: {len(parts)} peças, {total_polys} polígonos, {len(rig.data.bones)} ossos.")


if __name__ == "__main__":
    main()
