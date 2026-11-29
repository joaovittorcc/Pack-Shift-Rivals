"""Constrói o Treinador Rivals (Loja 3 Boutique) em 3D modular estilizado no Blender.

Substitui a reconstrução volumétrica por uma malha 3D limpa em 360°, fiel à
prancha de referência (boné vermelho/branco com bandeiras, cabelo castanho,
curativo na bochecha, cavanhaque, moletom creme de manga curta com xadrez,
colete utilitário vermelho com travas amarelas e carrinho nas costas, crachá,
luvas sem dedos, calça cargo grafite/marinho com rádio/bolsos e tênis cano alto).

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
from mathutils import Euler, Matrix, Quaternion, Vector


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


def make_tex_mat(name, pixels_rgba_srgb, roughness=0.68, metallic=0.0):
    """Cria material com textura RGBA empacotada (pixels em sRGB 0..1, shape HxWx4)."""
    h, w, _ = pixels_rgba_srgb.shape
    img = bpy.data.images.new(name, width=w, height=h, alpha=True)
    # Blender images têm origem no canto inferior esquerdo
    flipped = np.ascontiguousarray(pixels_rgba_srgb[::-1, :, :], dtype=np.float32)
    img.pixels.foreach_set(flipped.ravel())
    img.pack()

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def hex_srgb_arr(hex_str):
    h = hex_str.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.float32) / 255.0


def build_textures():
    """Gera texturas vetoriais nítidas para emblemas do boné, mangas, costas e crachá."""
    cream = hex_srgb_arr("#EFE3D5")
    red = hex_srgb_arr("#C62A32")
    charcoal = hex_srgb_arr("#272731")
    dark_flag = hex_srgb_arr("#24242E")
    white = np.array([0.97, 0.95, 0.92], dtype=np.float32)

    # 1. Bandeiras xadrez cruzadas no boné (256x256 sobre painel creme)
    w, h = 256, 256
    buf = np.ones((h, w, 4), dtype=np.float32)
    buf[:, :, :3] = cream
    yy, xx = np.indices((h, w), dtype=np.float32)
    nx = (xx - w * 0.5) / (w * 0.5)
    ny = (yy - h * 0.52) / (h * 0.5)
    for sign in (-1.0, 1.0):
        ang = math.radians(sign * 26.0)
        ca, sa = math.cos(ang), math.sin(ang)
        rx = nx * ca - ny * sa
        ry = nx * sa + ny * ca
        # Haste
        pole = (np.abs(rx - sign * 0.08) < 0.032) & (ry > -0.35) & (ry < 0.55)
        buf[pole, :3] = dark_flag
        # Pano quadriculado com leve onda
        wave = 0.04 * np.sin((rx - sign * 0.08) * 10.0)
        in_x = (rx > 0.09) & (rx < 0.72) if sign > 0 else (rx < -0.09) & (rx > -0.72)
        in_y = (ry + wave > -0.38) & (ry + wave < 0.14)
        flag = in_x & in_y
        gx = np.floor((rx * sign - 0.09) / 0.14).astype(np.int32)
        gy = np.floor((ry + wave + 0.38) / 0.14).astype(np.int32)
        is_dark = ((gx + gy) % 2) == 0
        # Borda fina
        border = flag & (
            (np.abs(ry + wave + 0.38) < 0.03)
            | (np.abs(ry + wave - 0.14) < 0.03)
            | (np.abs(np.abs(rx) - 0.72) < 0.03)
        )
        buf[flag & is_dark, :3] = dark_flag
        buf[flag & (~is_dark), :3] = white
        buf[border, :3] = dark_flag
    mat_cap_front = make_tex_mat("Bone_Frente_Bandeiras", buf, roughness=0.68)

    # 2. Patch xadrez de corrida na manga (256x256 sobre creme do moletom)
    buf2 = np.ones((h, w, 4), dtype=np.float32)
    buf2[:, :, :3] = cream
    # Retângulo ondulado central 5x3 quadriculado
    u = (xx - w * 0.5) / (w * 0.36)
    v = (yy - h * 0.5) / (h * 0.24)
    wv = 0.16 * np.sin(u * 2.8)
    in_patch = (np.abs(u) <= 1.0) & (np.abs(v - wv) <= 1.0)
    cx = np.floor((u + 1.0) * 2.5).astype(np.int32)
    cy = np.floor((v - wv + 1.0) * 1.5).astype(np.int32)
    chk = ((cx + cy) % 2) == 0
    buf2[in_patch & chk, :3] = charcoal
    buf2[in_patch & (~chk), :3] = white
    mat_sleeve_patch = make_tex_mat("Manga_Xadrez", buf2, roughness=0.74)

    # 3. Silhueta de carro branco nas costas do colete vermelho (256x256)
    def paint_car_icon(bg_col, car_col, win_col, size=(256, 256)):
        ch, cw = size
        im = np.ones((ch, cw, 4), dtype=np.float32)
        im[:, :, :3] = bg_col
        cyy, cxx = np.indices((ch, cw), dtype=np.float32)
        x = (cxx - cw * 0.5) / (cw * 0.38)
        y = (cyy - ch * 0.52) / (ch * 0.38)
        # Carroceria inferior arredondada
        body = (np.abs(x) < 0.88) & (y > -0.05) & (y < 0.36)
        # Cabine superior trapezoidal
        roof = (y >= -0.44) & (y <= -0.03) & (np.abs(x) < (0.52 + (y + 0.44) * 0.55))
        # Vidro interno
        glass = (y >= -0.34) & (y <= -0.07) & (np.abs(x) < (0.40 + (y + 0.34) * 0.48))
        # Rodas
        wheel_l = ((x + 0.50) ** 2 + (y - 0.36) ** 2) < 0.19 ** 2
        wheel_r = ((x - 0.50) ** 2 + (y - 0.36) ** 2) < 0.19 ** 2
        hub_l = ((x + 0.50) ** 2 + (y - 0.36) ** 2) < 0.08 ** 2
        hub_r = ((x - 0.50) ** 2 + (y - 0.36) ** 2) < 0.08 ** 2
        im[body | roof | wheel_l | wheel_r, :3] = car_col
        im[glass | hub_l | hub_r, :3] = win_col
        return im

    mat_vest_back = make_tex_mat("Colete_Costas_Carro", paint_car_icon(red, cream, red), roughness=0.72)
    mat_badge_card = make_tex_mat("Cracha_Cartao_Carro", paint_car_icon(cream, charcoal, cream, (256, 256)), roughness=0.52)

    return mat_cap_front, mat_sleeve_patch, mat_vest_back, mat_badge_card


class PartBuilder:
    """Acumula objetos limpos para um personagem modular com skinning por osso/altura."""

    def __init__(self, rig):
        self.rig = rig
        self.objects = []

    def add_mesh(self, name, bm, mat, bone=None, weight_fn=None, subsurf=0):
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
        if subsurf > 0:
            mod = obj.modifiers.new("Subsurf", "SUBSURF")
            mod.levels = subsurf
            mod.render_levels = subsurf
            bpy.context.view_layer.objects.active = obj
            obj.select_set(True)
            bpy.ops.object.modifier_apply(modifier=mod.name)
            obj.select_set(False)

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
    """Cria malha tubular suave a partir de uma lista de anéis de pontos 3D."""
    bm = bmesh.new()
    v_rings = []
    for ring in rings:
        v_rings.append([bm.verts.new(Vector(p)) for p in ring])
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


def ring_ellipse(cx, cy, cz, rx, ry, n=24, front_bulge=0.0, back_bulge=0.0, tilt_x=0.0):
    pts = []
    ct, st = math.cos(tilt_x), math.sin(tilt_x)
    for i in range(n):
        a = i * math.tau / n
        ca, sa = math.cos(a), math.sin(a)
        lx = rx * ca
        ly = ry * sa
        if sa < 0:
            ly += front_bulge * sa
        else:
            ly += back_bulge * sa
        # Rotação leve em torno de X para inclinar corte
        ry_t = ly * ct
        rz_t = ly * st
        pts.append((cx + lx, cy + ry_t, cz + rz_t))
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
    axis = p1 - p0
    length = axis.length
    fwd = axis.normalized()
    ref = Vector((0, -1, 0)) if abs(fwd.y) < 0.85 else Vector((1, 0, 0))
    right = fwd.cross(ref).normalized()
    up = right.cross(fwd).normalized()

    ring_list = []
    # Calota inferior
    for k in range(3):
        ang = -math.pi * 0.5 + (k + 0.35) * (math.pi * 0.5) / 3.0
        r = r0 * math.cos(ang)
        z_off = r0 * math.sin(ang)
        c = p0 + fwd * z_off
        ring_list.append([c + (right * math.cos(s * math.tau / seg) + up * math.sin(s * math.tau / seg)) * r for s in range(seg)])
    # Corpo intermediário
    for i in range(rings + 1):
        t = i / rings
        c = p0.lerp(p1, t)
        r = r0 * (1.0 - t) + r1 * t
        ring_list.append([c + (right * math.cos(s * math.tau / seg) + up * math.sin(s * math.tau / seg)) * r for s in range(seg)])
    # Calota superior
    for k in range(1, 4):
        ang = k * (math.pi * 0.5) / 3.3
        r = r1 * math.cos(ang)
        z_off = r1 * math.sin(ang)
        c = p1 + fwd * z_off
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
    """Cria malha curvada com UVs [0..1]x[0..1] para aplicar emblemas nítidos."""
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
        shoulder = (s * 0.205, 0.005, 1.335)
        elbow = (s * 0.290, 0.012, 1.095)
        wrist = (s * 0.305, -0.022, 0.895)
        hand_tip = (s * 0.305, -0.036, 0.775)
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

    # Paleta oficial da prancha referencia.png
    m_skin = make_mat("Pele_Treinador", "#EFA173", roughness=0.52, specular=0.30)
    m_skin_blush = make_mat("Pele_Sombra", "#DF835C", roughness=0.58)
    m_hair = make_mat("Cabelo_Castanho", "#4F2916", roughness=0.62)
    m_brow = make_mat("Sobrancelha_Cavanhaque", "#351B0E", roughness=0.65)
    m_red = make_mat("Colete_Vermelho", "#C62A32", roughness=0.66)
    m_red_dark = make_mat("Vermelho_Escuro", "#981D24", roughness=0.70)
    m_cream = make_mat("Moletom_Creme", "#EFE3D5", roughness=0.74)
    m_charcoal = make_mat("Grafite_Escuro", "#2A2B36", roughness=0.64)
    m_pants = make_mat("Calca_Cargo", "#3D3F50", roughness=0.78)
    m_pants_seam = make_mat("Calca_Detalhe", "#2F3140", roughness=0.76)
    m_yellow = make_mat("Amarelo_Detalhe", "#F4B41E", roughness=0.45, metallic=0.12)
    m_metal = make_mat("Metal_Prata", "#C0C4CF", roughness=0.28, metallic=0.82)
    m_white = make_mat("Branco_Tenis", "#F6F3EE", roughness=0.56)
    m_sclera = make_mat("Esclera", "#F9F6F2", roughness=0.28)
    m_iris = make_mat("Iris_Castanha", "#4B2614", roughness=0.24)
    m_pupil = make_mat("Pupila", "#120D0C", roughness=0.18)
    m_catch = make_mat("Brilho_Olho", "#FFFFFF", roughness=0.12)
    m_lip = make_mat("Boca_Sorriso", "#9A4A36", roughness=0.50)
    m_teeth = make_mat("Dentes_Sorriso", "#FAF6F0", roughness=0.30)
    m_band = make_mat("Curativo_Base", "#D8A682", roughness=0.82)
    m_band_pad = make_mat("Curativo_Centro", "#EBC4A6", roughness=0.86)
    m_radio_screen = make_mat("Radio_Tela", "#3E92D6", roughness=0.25)

    m_cap_front, m_sleeve_patch, m_vest_back, m_badge_card = build_textures()

    # Funções de peso suave para tronco e membros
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
    # 1. CABEÇA, ROSTO, OLHOS, SOBRANCELHAS, CAVANHAQUE, CURATIVO, CABELO, BONÉ
    # =========================================================================
    # Pescoço robusto e natural
    neck_rings = [
        ring_ellipse(0.0, 0.008, 1.355, 0.068, 0.066, 20),
        ring_ellipse(0.0, 0.005, 1.405, 0.058, 0.056, 20),
        ring_ellipse(0.0, 0.002, 1.465, 0.056, 0.056, 20),
        ring_ellipse(0.0, 0.000, 1.505, 0.062, 0.060, 20),
    ]
    pb.add_mesh("Pescoco", bm_loft(neck_rings), m_skin, weight_fn=neck_weight)

    # Cabeça estilizada Pixar-like (esfera esculpida com bochechas e mandíbula amigável)
    bm_head = bmesh.new()
    bmesh.ops.create_uvsphere(bm_head, u_segments=32, v_segments=24, radius=1.0)
    for v in bm_head.verts:
        x, y, z = v.co.x, v.co.y, v.co.z
        # Proporções: largura 0.118, profundidade 0.122, altura 0.132
        sx = x * 0.118
        sy = y * 0.124
        sz = z * 0.132
        # Mandíbula mais estreita e suave embaixo, bochechas levemente cheinhas na frente
        if z < 0.0:
            taper = 1.0 - 0.16 * ((-z) ** 1.35)
            sx *= taper
            # Queixo amigável projetando suavemente à frente
            if y < -0.15 and z < -0.35:
                sy -= 0.010 * (-z) * (-y)
        # Bochechas calorosas
        cheek = math.exp(-((z + 0.16) / 0.26) ** 2) * max(0.0, -y) * smoothstep(0.25, 0.72, abs(x))
        sx *= 1.0 + 0.07 * cheek
        sy -= 0.006 * cheek
        # Leve cavidade ocular para os olhos encaixarem organicamente
        for side in (-1.0, 1.0):
            d_eye = ((x - side * 0.34) / 0.24) ** 2 + ((z - 0.06) / 0.18) ** 2
            if y < -0.55 and d_eye < 1.2:
                sy += 0.009 * math.exp(-d_eye * 1.5)
        v.co = Vector((sx, sy + 0.002, sz + 1.588))
    pb.add_mesh("Cabeca", bm_head, m_skin, bone="head")

    # Nariz amigável estilizado (arredondado, natural em perfil!)
    bm_nose = bm_sphere((0.0, -0.129, 1.576), (0.017, 0.020, 0.015), 18, 12)
    pb.add_mesh("Nariz_Ponta", bm_nose, m_skin, bone="head")
    pb.add_mesh("Nariz_Ponte", bm_capsule((0.0, -0.117, 1.602), (0.0, -0.127, 1.578), 0.010, 0.013, 14, 4), m_skin, bone="head")

    # Orelhas estilizadas
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(
            f"Orelha_{side_n}",
            bm_sphere((s * 0.118, 0.006, 1.578), (0.018, 0.024, 0.032), 16, 12, (0.0, s * 0.15, -s * 0.22)),
            m_skin,
            bone="head",
        )
        pb.add_mesh(
            f"Orelha_Concha_{side_n}",
            bm_sphere((s * 0.122, -0.003, 1.576), (0.010, 0.013, 0.019), 12, 10, (0.0, s * 0.15, -s * 0.22)),
            m_skin_blush,
            bone="head",
        )

    # Olhos expressivos, íris castanha, pupila, brilho e sobrancelhas grossas marcantes
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        ex, ey, ez = s * 0.041, -0.106, 1.598
        pb.add_mesh(f"Olho_Esclera_{side_n}", bm_sphere((ex, ey, ez), (0.0185, 0.013, 0.0205), 18, 12, (0, 0, -s * 0.14)), m_sclera, bone="head")
        pb.add_mesh(f"Olho_Iris_{side_n}", bm_sphere((ex * 0.98, ey - 0.0095, ez - 0.001), (0.0115, 0.006, 0.0135), 18, 12, (0, 0, -s * 0.14)), m_iris, bone="head")
        pb.add_mesh(f"Olho_Pupila_{side_n}", bm_sphere((ex * 0.97, ey - 0.0132, ez - 0.001), (0.0068, 0.0035, 0.0080), 16, 10, (0, 0, -s * 0.14)), m_pupil, bone="head")
        pb.add_mesh(f"Olho_Brilho_{side_n}", bm_sphere((ex + 0.0045, ey - 0.0156, ez + 0.0055), (0.0034, 0.0022, 0.0034), 10, 8), m_catch, bone="head")
        # Sobrancelha grossa estilizada (marca registrada do treinador)
        b_p0 = (s * 0.015, -0.119, 1.627)
        b_p1 = (s * 0.048, -0.114, 1.634)
        b_p2 = (s * 0.072, -0.097, 1.622)
        pb.add_mesh(f"Sobrancelha_In_{side_n}", bm_capsule(b_p0, b_p1, 0.0085, 0.0080, 12, 4), m_brow, bone="head")
        pb.add_mesh(f"Sobrancelha_Out_{side_n}", bm_capsule(b_p1, b_p2, 0.0080, 0.0055, 12, 4), m_brow, bone="head")

    # Sorriso confiante (linha e leve sorriso branco acolhedor)
    smile_pts = [
        (-0.033, -0.107, 1.540),
        (-0.017, -0.117, 1.535),
        (0.000, -0.120, 1.534),
        (0.017, -0.117, 1.535),
        (0.033, -0.107, 1.540),
    ]
    for i in range(len(smile_pts) - 1):
        pb.add_mesh(f"Sorriso_{i}", bm_capsule(smile_pts[i], smile_pts[i + 1], 0.0036, 0.0036, 10, 3), m_lip, bone="head")
    pb.add_mesh("Sorriso_Dentes", bm_sphere((0.0, -0.116, 1.535), (0.023, 0.005, 0.0048), 16, 8), m_teeth, bone="head")

    # Cavanhaque estilizado abraçando o queixo
    pb.add_mesh("Cavanhaque_Centro", bm_sphere((0.0, -0.098, 1.495), (0.034, 0.025, 0.021), 18, 12, (0.28, 0, 0)), m_brow, bone="head")
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Cavanhaque_Lado_{side_n}", bm_capsule((s * 0.024, -0.099, 1.500), (s * 0.039, -0.088, 1.516), 0.011, 0.006, 10, 3), m_brow, bone="head")

    # Curativo na bochecha direita (-X) curvado sobre a pele
    def band_fn(u, v, rad_off):
        ang = math.radians(38.0)
        du = (u - 0.5) * 0.040
        dv = (v - 0.5) * 0.018
        lx = -0.068 + du * math.cos(ang) - dv * math.sin(ang)
        lz = 1.564 + du * math.sin(ang) + dv * math.cos(ang)
        # Projeta na superfície da bochecha
        dx = lx / 0.118
        dz = (lz - 1.588) / 0.132
        ly = -math.sqrt(max(0.05, 1.0 - dx * dx - dz * dz)) * (0.125 + rad_off) + 0.002
        return (lx, ly, lz)

    pb.add_mesh("Curativo", bm_curved_decal([i / 6 for i in range(7)], [j / 3 for j in range(4)], lambda u, v: band_fn(u, v, 0.004)), m_band, bone="head")
    pb.add_mesh(
        "Curativo_Centro",
        bm_curved_decal([0.32 + i * 0.36 / 3 for i in range(4)], [0.15 + j * 0.70 / 2 for j in range(3)], lambda u, v: band_fn(u, v, 0.0052)),
        m_band_pad,
        bone="head",
    )

    # Cabelo castanho volumoso saindo por baixo do boné (franja, costeletas e nuca)
    pb.add_mesh("Cabelo_Nuca_Base", bm_sphere((0.0, 0.035, 1.585), (0.122, 0.108, 0.105), 24, 16), m_hair, bone="head")
    hair_tufts = [
        # Franja frontal saindo abaixo da aba
        ((-0.055, -0.100, 1.655), (-0.010, -0.126, 1.636), 0.025, 0.010),
        ((0.010, -0.108, 1.658), (0.068, -0.115, 1.630), 0.024, 0.009),
        ((-0.088, -0.075, 1.648), (-0.065, -0.115, 1.622), 0.022, 0.009),
        ((0.068, -0.085, 1.648), (0.102, -0.082, 1.615), 0.022, 0.009),
        # Costeletas e mechas laterais estilizadas (perfil super bonito!)
        ((-0.105, -0.030, 1.632), (-0.132, -0.025, 1.588), 0.026, 0.011),
        ((0.105, -0.030, 1.632), (0.132, -0.025, 1.588), 0.026, 0.011),
        ((-0.112, 0.022, 1.610), (-0.145, 0.048, 1.552), 0.028, 0.011),
        ((0.112, 0.022, 1.610), (0.145, 0.048, 1.552), 0.028, 0.011),
        ((-0.095, 0.065, 1.585), (-0.122, 0.105, 1.528), 0.028, 0.012),
        ((0.095, 0.065, 1.585), (0.122, 0.105, 1.528), 0.028, 0.012),
        # Nuca (costas)
        ((-0.055, 0.088, 1.580), (-0.068, 0.128, 1.512), 0.030, 0.013),
        ((0.055, 0.088, 1.580), (0.068, 0.128, 1.512), 0.030, 0.013),
        ((0.000, 0.095, 1.578), (0.000, 0.136, 1.508), 0.032, 0.014),
    ]
    for idx, (p0, p1, r0, r1) in enumerate(hair_tufts):
        pb.add_mesh(f"Cabelo_Mecha_{idx}", bm_capsule(p0, p1, r0, r1, 14, 5), m_hair, bone="head")

    # Boné vermelho e branco de corrida com bandeiras cruzadas e fecho traseiro
    # Cúpula vermelha inclinada levemente para trás
    bm_cap = bmesh.new()
    bmesh.ops.create_uvsphere(bm_cap, u_segments=32, v_segments=20, radius=1.0)
    for v in bm_cap.verts:
        if v.co.z < -0.08:
            v.co.z = -0.08
        v.co = Vector((v.co.x * 0.131, v.co.y * 0.140, v.co.z * 0.118))
    bmesh.ops.rotate(bm_cap, cent=(0, 0, 0), matrix=Euler((math.radians(-10.0), 0, 0), "XYZ").to_matrix(), verts=bm_cap.verts)
    bmesh.ops.translate(bm_cap, vec=(0.0, 0.012, 1.662), verts=bm_cap.verts)
    pb.add_mesh("Bone_Copa", bm_cap, m_red, bone="head")

    # Botão no topo do boné
    pb.add_mesh("Bone_Botao", bm_sphere((0.0, 0.028, 1.778), (0.012, 0.012, 0.007), 12, 8), m_red_dark, bone="head")

    # Painel branco frontal curvado com bandeiras xadrez cruzadas
    def cap_panel_fn(u, v):
        ang = (u - 0.5) * math.radians(102.0)
        elev = math.radians(4.0 + (1.0 - v) * 62.0)
        r = 0.1365
        lx = r * math.cos(elev) * math.sin(ang)
        ly = -r * math.cos(elev) * math.cos(ang) * 1.05
        lz = r * math.sin(elev) * 0.88
        pt = Euler((math.radians(-10.0), 0, 0), "XYZ").to_matrix() @ Vector((lx, ly, lz))
        return pt + Vector((0.0, 0.012, 1.662))

    pb.add_mesh(
        "Bone_Painel_Frente",
        bm_curved_decal([i / 14 for i in range(15)], [j / 10 for j in range(11)], cap_panel_fn),
        m_cap_front,
        bone="head",
    )

    # Aba curva vermelha do boné (projetada à frente com curvatura natural)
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
            # Curvatura suave estilo boné esportivo
            arc = -0.018 * ((tu - 0.5) * 2.0) ** 2 + 0.014 * tv
            lz = 1.644 + arc
            thick = 0.009 * (1.0 - 0.35 * tv)
            t_row.append(bm_brim.verts.new(Vector((lx, ly, lz + thick * 0.5))))
            b_row.append(bm_brim.verts.new(Vector((lx, ly, lz - thick * 0.5))))
        top_grid.append(t_row)
        bot_grid.append(b_row)
    for j in range(nv - 1):
        for i in range(nu - 1):
            bm_brim.faces.new((top_grid[j][i], top_grid[j][i + 1], top_grid[j + 1][i + 1], top_grid[j + 1][i]))
            bm_brim.faces.new((bot_grid[j][i], bot_grid[j + 1][i], bot_grid[j + 1][i + 1], bot_grid[j][i + 1]))
    # Bordas da aba
    for i in range(nu - 1):
        bm_brim.faces.new((top_grid[-1][i], bot_grid[-1][i], bot_grid[-1][i + 1], top_grid[-1][i + 1]))
        bm_brim.faces.new((top_grid[0][i + 1], bot_grid[0][i + 1], bot_grid[0][i], top_grid[0][i]))
    for j in range(nv - 1):
        bm_brim.faces.new((top_grid[j][0], top_grid[j + 1][0], bot_grid[j + 1][0], bot_grid[j][0]))
        bm_brim.faces.new((top_grid[j + 1][-1], top_grid[j][-1], bot_grid[j][-1], bot_grid[j + 1][-1]))
    pb.add_mesh("Bone_Aba", bm_brim, m_red, bone="head")

    # Fecho traseiro do boné (recorte + tira)
    pb.add_mesh("Bone_Fecho_Fundo", bm_bevel_box((0.0, 0.146, 1.662), (0.068, 0.018, 0.032), (math.radians(-10), 0, 0), 0.18), m_hair, bone="head")
    pb.add_mesh("Bone_Fecho_Tira", bm_bevel_box((0.0, 0.151, 1.652), (0.074, 0.014, 0.013), (math.radians(-10), 0, 0), 0.18), m_red_dark, bone="head")

    # =========================================================================
    # 2. TRONCO: MOLETOM CREME, CAPUZ, COLETE VERMELHO, TRAVAS, CRACHÁ
    # =========================================================================
    # Tronco interno (camiseta/moletom creme sob o colete)
    torso_rings = [
        ring_ellipse(0.0, 0.004, 0.855, 0.162, 0.118, 28),
        ring_ellipse(0.0, 0.002, 0.945, 0.158, 0.118, 28),
        ring_ellipse(0.0, 0.000, 1.075, 0.168, 0.126, 28, front_bulge=0.012),
        ring_ellipse(0.0, 0.000, 1.225, 0.185, 0.132, 28, front_bulge=0.016),
        ring_ellipse(0.0, 0.004, 1.345, 0.175, 0.116, 28),
        ring_ellipse(0.0, 0.006, 1.395, 0.092, 0.084, 28),
    ]
    pb.add_mesh("Tronco_Camiseta", bm_loft(torso_rings), m_charcoal, weight_fn=torso_weight)

    # Barra inferior creme do moletom aparecendo acima do cinto
    hem_rings = [
        ring_ellipse(0.0, 0.004, 0.875, 0.167, 0.124, 28),
        ring_ellipse(0.0, 0.003, 0.925, 0.167, 0.124, 28),
        ring_ellipse(0.0, 0.002, 0.955, 0.164, 0.122, 28),
    ]
    pb.add_mesh("Moletom_Barra", bm_loft(hem_rings), m_cream, weight_fn=torso_weight)

    # Capuz creme fofinho ao redor do pescoço e descansando nas costas (icônico no perfil!)
    pb.add_mesh("Capuz_Gola", bm_sphere((0.0, 0.032, 1.402), (0.138, 0.126, 0.056), 24, 14, (math.radians(18), 0, 0)), m_cream, bone="chest")
    pb.add_mesh("Capuz_Costas", bm_sphere((0.0, 0.115, 1.375), (0.128, 0.088, 0.072), 24, 14, (math.radians(-28), 0, 0)), m_cream, bone="chest")
    # Cordões brancos do capuz caindo na frente do peito
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Capuz_Cordao_{side_n}", bm_capsule((s * 0.042, -0.105, 1.372), (s * 0.032, -0.139, 1.215), 0.0065, 0.0065, 10, 5), m_cream, weight_fn=torso_weight)

    # Colete utilitário vermelho aberto na frente (duas metades frontais + costas inteiras)
    # Costas e laterais do colete (forma de U aberto na frente para mostrar o cinza/crachá)
    vest_rings = []
    n_v = 30
    for cz, rx, ry, open_gap in (
        (0.925, 0.175, 0.132, 0.068),
        (1.035, 0.178, 0.138, 0.066),
        (1.165, 0.192, 0.146, 0.064),
        (1.295, 0.198, 0.142, 0.072),
        (1.375, 0.176, 0.122, 0.088),
    ):
        ring = []
        # Vai da borda direita frontal (+open_gap), contorna pelas costas até -open_gap
        start_a = -math.pi * 0.5 + math.asin(min(0.9, open_gap / rx))
        end_a = 1.5 * math.pi - math.asin(min(0.9, open_gap / rx))
        for i in range(n_v):
            t = i / (n_v - 1)
            a = start_a + t * (end_a - start_a)
            lx = rx * math.cos(a)
            ly = ry * math.sin(a)
            if ly < 0:
                ly -= 0.010 * (-ly / ry)
            ring.append((lx, ly, cz))
        vest_rings.append(ring)

    # Espessura limpa para o colete aberto
    bm_vest = bmesh.new()
    outer_v, inner_v = [], []
    for ring in vest_rings:
        o_row, i_row = [], []
        for p in ring:
            pv = Vector(p)
            n2 = Vector((pv.x, pv.y, 0.0)).normalized()
            o_row.append(bm_vest.verts.new(pv + n2 * 0.008))
            i_row.append(bm_vest.verts.new(pv - n2 * 0.010))
        outer_v.append(o_row)
        inner_v.append(i_row)
    nr = len(vest_rings)
    for r in range(nr - 1):
        for c in range(n_v - 1):
            bm_vest.faces.new((outer_v[r][c], outer_v[r][c + 1], outer_v[r + 1][c + 1], outer_v[r + 1][c]))
            bm_vest.faces.new((inner_v[r][c], inner_v[r + 1][c], inner_v[r + 1][c + 1], inner_v[r][c + 1]))
        # Bordas frontais esquerda e direita
        bm_vest.faces.new((outer_v[r][0], outer_v[r + 1][0], inner_v[r + 1][0], inner_v[r][0]))
        bm_vest.faces.new((outer_v[r][-1], inner_v[r][-1], inner_v[r + 1][-1], outer_v[r + 1][-1]))
    for c in range(n_v - 1):
        bm_vest.faces.new((outer_v[0][c], inner_v[0][c], inner_v[0][c + 1], outer_v[0][c + 1]))
        bm_vest.faces.new((outer_v[-1][c], outer_v[-1][c + 1], inner_v[-1][c + 1], inner_v[-1][c]))
    pb.add_mesh("Colete_Vermelho", bm_vest, m_red, weight_fn=torso_weight)

    # Emblema do carrinho branco nas costas do colete (curvado rente às costas)
    def back_car_fn(u, v):
        lx = (0.5 - u) * 0.165
        lz = 1.275 - v * 0.160
        # Superfície traseira do colete (+Y)
        rx = 0.198
        ry = 0.155
        ly = math.sqrt(max(0.1, 1.0 - (lx / rx) ** 2)) * ry + 0.003
        return (lx, ly, lz)

    pb.add_mesh(
        "Colete_Emblema_Costas",
        bm_curved_decal([i / 10 for i in range(11)], [j / 10 for j in range(11)], back_car_fn),
        m_vest_back,
        weight_fn=torso_weight,
    )

    # Alças pretas de arnês no colete + travas amarelas + bolsos frontais com zíper amarelo
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        # Alça frontal do arnês
        pb.add_mesh(f"Colete_Alca_{side_n}", bm_bevel_box((s * 0.118, -0.128, 1.245), (0.036, 0.022, 0.205), (math.radians(-8), s * math.radians(6), -s * math.radians(18)), 0.15), m_charcoal, weight_fn=torso_weight)
        # Trava amarela icônica no peito
        pb.add_mesh(f"Colete_Trava_{side_n}", bm_bevel_box((s * 0.118, -0.141, 1.258), (0.042, 0.016, 0.032), (math.radians(-8), s * math.radians(6), -s * math.radians(18)), 0.18), m_yellow, bone="chest")
        pb.add_mesh(f"Colete_Trava_Fenda_{side_n}", bm_bevel_box((s * 0.118, -0.149, 1.258), (0.028, 0.006, 0.009), (math.radians(-8), s * math.radians(6), -s * math.radians(18)), 0.15), m_charcoal, bone="chest")
        # Bolso frontal vermelho no colete + puxador amarelo
        pb.add_mesh(f"Colete_Bolso_{side_n}", bm_bevel_box((s * 0.122, -0.130, 1.032), (0.068, 0.028, 0.102), (0, 0, -s * math.radians(24)), 0.18), m_red_dark, weight_fn=torso_weight)
        pb.add_mesh(f"Colete_Ziper_{side_n}", bm_bevel_box((s * 0.112, -0.143, 1.032), (0.012, 0.012, 0.072), (0, 0, -s * math.radians(24)), 0.18), m_yellow, weight_fn=torso_weight)
        # Tira lateral preta prendendo o colete
        pb.add_mesh(f"Colete_Tira_Lat_{side_n}", bm_bevel_box((s * 0.182, 0.005, 1.028), (0.020, 0.088, 0.026), (0, 0, 0), 0.16), m_charcoal, weight_fn=torso_weight)

    # Cordão do crachá + crachá vermelho com cartão creme e carrinho
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Cracha_Cordao_{side_n}", bm_capsule((s * 0.056, -0.096, 1.375), (0.0, -0.141, 1.158), 0.0055, 0.0055, 10, 5), m_charcoal, weight_fn=torso_weight)
    pb.add_mesh("Cracha_Presilha", bm_bevel_box((0.0, -0.143, 1.156), (0.024, 0.014, 0.022), (0, 0, 0), 0.18), m_metal, bone="spine")
    pb.add_mesh("Cracha_Moldura", bm_bevel_box((0.0, -0.142, 1.088), (0.098, 0.012, 0.122), (0, 0, 0), 0.18), m_red, bone="spine")
    pb.add_mesh(
        "Cracha_Cartao",
        bm_curved_decal([0.0, 1.0], [0.0, 1.0], lambda u, v: ((u - 0.5) * 0.082, -0.1495, 1.132 - v * 0.096)),
        m_badge_card,
        bone="spine",
    )

    # =========================================================================
    # 3. BRAÇOS SEPARADOS, MANGAS CREME COM XADREZ, LUVAS SEM DEDOS E MÃOS
    # =========================================================================
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        b_up = f"upper_arm.{side_n}"
        b_lo = f"forearm.{side_n}"
        b_ha = f"hand.{side_n}"

        def arm_weight(co, _b_up=b_up, _b_lo=b_lo, _b_ha=b_ha):
            w_lo = 1.0 - smoothstep(1.04, 1.14, co.z)
            w_ha = 1.0 - smoothstep(0.86, 0.93, co.z)
            return {
                _b_up: 1.0 - w_lo,
                _b_lo: w_lo * (1.0 - w_ha),
                _b_ha: w_lo * w_ha,
            }

        # Manga creme fofinha do moletom cobrindo o ombro e bíceps superior + punho dobrado
        shoulder_p = Vector((s * 0.205, 0.005, 1.325))
        sleeve_end = Vector((s * 0.275, 0.012, 1.148))
        pb.add_mesh(f"Manga_Moletom_{side_n}", bm_capsule(shoulder_p, sleeve_end, 0.076, 0.070, 20, 6), m_cream, bone=b_up)
        pb.add_mesh(f"Manga_Dobra_{side_n}", bm_capsule(sleeve_end + Vector((0, 0, 0.022)), sleeve_end - Vector((0, 0, 0.012)), 0.076, 0.074, 20, 3), m_cream, bone=b_up)

        # Patch xadrez de corrida na lateral externa de cada manga (nítido em perfil e 3/4!)
        def sleeve_patch_fn(u, v, _s=s):
            # Centro da manga na face externa (±X)
            center = shoulder_p.lerp(sleeve_end, 0.42)
            ang = (u - 0.5) * math.radians(64.0)
            rad = 0.077
            lx = center.x + _s * rad * math.cos(ang)
            ly = center.y + _s * rad * math.sin(ang)
            lz = center.z + (0.5 - v) * 0.072
            return (lx, ly, lz)

        pb.add_mesh(
            f"Manga_Xadrez_{side_n}",
            bm_curved_decal([i / 8 for i in range(9)], [j / 6 for j in range(7)], sleeve_patch_fn),
            m_sleeve_patch,
            bone=b_up,
        )

        # Braço (bíceps + antebraço atlético limpo e separado do quadril!)
        elbow_p = Vector((s * 0.288, 0.012, 1.095))
        wrist_p = Vector((s * 0.304, -0.022, 0.905))
        pb.add_mesh(f"Braco_{side_n}", bm_capsule(shoulder_p.lerp(elbow_p, 0.45), elbow_p, 0.056, 0.051, 18, 6), m_skin, weight_fn=arm_weight)
        pb.add_mesh(f"Antebraco_{side_n}", bm_capsule(elbow_p, wrist_p, 0.051, 0.040, 18, 6), m_skin, weight_fn=arm_weight)

        # Luva sem dedos cinza-escura + faixa de pulso com pino amarelo + palma e dedos
        pb.add_mesh(f"Luva_Pulso_{side_n}", bm_capsule(wrist_p + Vector((0, 0, 0.028)), wrist_p - Vector((0, 0, 0.014)), 0.045, 0.044, 18, 3), m_charcoal, bone=b_ha)
        pb.add_mesh(f"Luva_Pino_{side_n}", bm_sphere((wrist_p.x + s * 0.042, wrist_p.y - 0.008, wrist_p.z + 0.010), (0.008, 0.008, 0.008), 10, 8), m_yellow, bone=b_ha)
        palm_c = Vector((s * 0.308, -0.028, 0.855))
        pb.add_mesh(f"Luva_Palma_{side_n}", bm_bevel_box(palm_c, (0.048, 0.072, 0.072), (0, s * math.radians(-6), 0), 0.25), m_charcoal, bone=b_ha)

        # 4 dedos curvados naturalmente + polegar em pele saindo da luva sem dedos
        for fi, fy in enumerate((-0.024, -0.008, 0.008, 0.023)):
            f_len = 0.042 if fi in (1, 2) else 0.036
            f0 = Vector((s * 0.305, palm_c.y + fy, 0.822))
            f1 = Vector((s * 0.292, palm_c.y + fy - 0.004, 0.822 - f_len))
            pb.add_mesh(f"Dedo_{side_n}_{fi}", bm_capsule(f0, f1, 0.0095, 0.0082, 10, 3), m_skin, bone=b_ha)
        th0 = Vector((s * 0.285, palm_c.y - 0.032, 0.858))
        th1 = Vector((s * 0.272, palm_c.y - 0.044, 0.822))
        pb.add_mesh(f"Polegar_{side_n}", bm_capsule(th0, th1, 0.011, 0.009, 10, 3), m_skin, bone=b_ha)

    # =========================================================================
    # 4. CINTO, RÁDIO/FERRAMENTAS, CALÇA CARGO BAGGY E TÊNIS CANO ALTO
    # =========================================================================
    # Cinto preto com fivela prateada e passantes amarelos nas costas
    belt_rings = [
        ring_ellipse(0.0, 0.004, 0.838, 0.174, 0.130, 28),
        ring_ellipse(0.0, 0.004, 0.884, 0.174, 0.130, 28),
    ]
    pb.add_mesh("Cinto", bm_loft(belt_rings), m_charcoal, bone="pelvis")
    pb.add_mesh("Cinto_Fivela", bm_bevel_box((0.0, -0.134, 0.861), (0.056, 0.018, 0.052), (0, 0, 0), 0.18), m_metal, bone="pelvis")
    pb.add_mesh("Cinto_Fivela_Centro", bm_bevel_box((0.0, -0.138, 0.861), (0.032, 0.014, 0.030), (0, 0, 0), 0.15), m_charcoal, bone="pelvis")
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        # Passantes amarelos traseiros (como na vista Costas da referência)
        pb.add_mesh(f"Cinto_Passante_{side_n}", bm_bevel_box((s * 0.068, 0.122, 0.861), (0.020, 0.018, 0.054), (0, 0, 0), 0.16), m_yellow, bone="pelvis")

    # Rádio/walkie-talkie com antena e porta-ferramentas nos quadris (detalhe icônico da referência!)
    pb.add_mesh("Radio_Corpo", bm_bevel_box((-0.174, -0.025, 0.818), (0.042, 0.052, 0.088), (0, math.radians(-8), 0), 0.20), m_charcoal, bone="pelvis")
    pb.add_mesh("Radio_Tela", bm_bevel_box((-0.194, -0.028, 0.835), (0.008, 0.030, 0.026), (0, math.radians(-8), 0), 0.15), m_radio_screen, bone="pelvis")
    pb.add_mesh("Radio_Suporte", bm_bevel_box((-0.168, -0.025, 0.805), (0.052, 0.060, 0.026), (0, math.radians(-8), 0), 0.20), m_yellow, bone="pelvis")
    pb.add_mesh("Radio_Antena", bm_capsule((-0.178, -0.042, 0.860), (-0.184, -0.045, 0.945), 0.0055, 0.0040, 10, 3), m_charcoal, bone="pelvis")

    pb.add_mesh("Bolsa_Cinto_L", bm_bevel_box((0.172, -0.018, 0.815), (0.042, 0.066, 0.086), (0, math.radians(8), 0), 0.20), m_pants_seam, bone="pelvis")
    pb.add_mesh("Bolsa_Cinto_Detalhe_L", bm_bevel_box((0.192, -0.018, 0.822), (0.010, 0.042, 0.048), (0, math.radians(8), 0), 0.16), m_yellow, bone="pelvis")

    # Quadril da calça cargo
    pelvis_rings = [
        ring_ellipse(0.0, 0.006, 0.675, 0.172, 0.126, 28),
        ring_ellipse(0.0, 0.006, 0.755, 0.176, 0.130, 28),
        ring_ellipse(0.0, 0.004, 0.848, 0.169, 0.125, 28),
    ]
    pb.add_mesh("Calca_Quadril", bm_loft(pelvis_rings), m_pants, bone="pelvis")

    # Bolsos traseiros da calça com botões amarelos (Costas!)
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        pb.add_mesh(f"Calca_Bolso_Tras_{side_n}", bm_bevel_box((s * 0.072, 0.124, 0.748), (0.082, 0.024, 0.095), (math.radians(-6), 0, s * math.radians(10)), 0.18), m_pants_seam, bone="pelvis")
        pb.add_mesh(f"Calca_Rebite_{side_n}", bm_sphere((s * 0.072, 0.136, 0.778), (0.007, 0.005, 0.007), 10, 8), m_yellow, bone="pelvis")

    # Pernas separadas da calça cargo estilizada (fofa/baggy acima da canela + punho justo) + Tênis cano alto
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        b_th = f"thigh.{side_n}"
        b_sh = f"shin.{side_n}"
        b_ft = f"foot.{side_n}"

        def leg_weight(co, _th=b_th, _sh=b_sh):
            w_sh = 1.0 - smoothstep(0.42, 0.56, co.z)
            w_pe = smoothstep(0.72, 0.84, co.z)
            return {"pelvis": w_pe, _th: (1.0 - w_pe) * (1.0 - w_sh), _sh: (1.0 - w_pe) * w_sh}

        # Perna cargo com volume estilizado nos joelhos/panturrilha (exatamente como a referência!)
        leg_rings = [
            ring_ellipse(s * 0.122, 0.004, 0.185, 0.056, 0.060, 22),
            ring_ellipse(s * 0.122, 0.004, 0.255, 0.062, 0.064, 22),
            ring_ellipse(s * 0.122, 0.002, 0.305, 0.104, 0.106, 22),  # dobra baggy acima do elástico!
            ring_ellipse(s * 0.120, -0.006, 0.425, 0.098, 0.102, 22),
            ring_ellipse(s * 0.116, -0.008, 0.535, 0.096, 0.100, 22),
            ring_ellipse(s * 0.108, 0.002, 0.685, 0.102, 0.106, 22),
            ring_ellipse(s * 0.096, 0.006, 0.805, 0.100, 0.106, 22),
        ]
        pb.add_mesh(f"Calca_Perna_{side_n}", bm_loft(leg_rings), m_pants, weight_fn=leg_weight)

        # Punho elástico grafite no tornozelo
        cuff_rings = [
            ring_ellipse(s * 0.122, 0.004, 0.165, 0.054, 0.058, 20),
            ring_ellipse(s * 0.122, 0.004, 0.258, 0.062, 0.064, 20),
        ]
        pb.add_mesh(f"Calca_Punho_{side_n}", bm_loft(cuff_rings), m_charcoal, bone=b_sh)

        # Bolso cargo 3D na lateral externa da coxa + aba
        pb.add_mesh(f"Calca_Bolso_Cargo_{side_n}", bm_bevel_box((s * 0.202, 0.000, 0.555), (0.036, 0.092, 0.122), (0, 0, 0), 0.18), m_pants_seam, bone=b_th)
        pb.add_mesh(f"Calca_Bolso_Aba_{side_n}", bm_bevel_box((s * 0.207, 0.000, 0.602), (0.038, 0.096, 0.034), (0, 0, 0), 0.18), m_pants, bone=b_th)

        # Tênis cano alto vermelho e branco (ground exato em z=0.0!)
        fx = s * 0.124
        # Solado branco robusto (z=0.000..0.044)
        sole_rings = [
            ring_ellipse(fx, -0.048, 0.000, 0.080, 0.142, 24),
            ring_ellipse(fx, -0.048, 0.022, 0.084, 0.146, 24),
            ring_ellipse(fx, -0.045, 0.044, 0.080, 0.140, 24),
        ]
        pb.add_mesh(f"Tenis_Sola_{side_n}", bm_loft(sole_rings), m_white, bone=b_ft)

        # Cabedal vermelho cano alto (z=0.040..0.195)
        upper_rings = [
            ring_ellipse(fx, -0.044, 0.040, 0.077, 0.134, 24),
            ring_ellipse(fx, -0.038, 0.092, 0.075, 0.124, 24),
            ring_ellipse(fx, -0.012, 0.135, 0.068, 0.092, 24),
            ring_ellipse(fx, 0.002, 0.192, 0.064, 0.074, 24),
        ]
        pb.add_mesh(f"Tenis_Cabedal_{side_n}", bm_loft(upper_rings), m_red, bone=b_ft)

        # Biqueira branca arredondada + língua acolchoada branca/vermelha
        pb.add_mesh(f"Tenis_Biqueira_{side_n}", bm_sphere((fx, -0.140, 0.056), (0.066, 0.052, 0.030), 18, 12), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Lingua_{side_n}", bm_bevel_box((fx, -0.055, 0.175), (0.074, 0.042, 0.088), (math.radians(24), 0, 0), 0.28), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Lingua_Topo_{side_n}", bm_bevel_box((fx, -0.064, 0.214), (0.070, 0.032, 0.028), (math.radians(24), 0, 0), 0.28), m_red, bone=b_ft)

        # Cadarços brancos cruzados no peito do pé + ilhós amarelo superior
        for li, (ly, lz) in enumerate(((-0.118, 0.092), (-0.100, 0.118), (-0.082, 0.145))):
            pb.add_mesh(f"Tenis_Cadarco_{side_n}_{li}", bm_capsule((fx - 0.038, ly, lz), (fx + 0.038, ly, lz + 0.008), 0.0085, 0.0085, 10, 3), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Ilhos_{side_n}", bm_sphere((fx + s * 0.064, -0.030, 0.165), (0.010, 0.010, 0.010), 10, 8), m_yellow, bone=b_ft)

        # Faixas brancas esportivas nas laterais externas e calcanhar do tênis
        pb.add_mesh(f"Tenis_Faixa_Lat_{side_n}", bm_bevel_box((fx + s * 0.073, -0.028, 0.086), (0.014, 0.028, 0.078), (math.radians(32), 0, 0), 0.15), m_white, bone=b_ft)
        pb.add_mesh(f"Tenis_Faixa_Calcanhar_{side_n}", bm_bevel_box((fx + s * 0.072, 0.035, 0.082), (0.014, 0.024, 0.068), (math.radians(-22), 0, 0), 0.15), m_white, bone=b_ft)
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

    # Idle_A: 8 segundos em loop suave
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

    # Interact: cumprimento simpático com aceno de mão direita (braços livres, sem esticar quadril!)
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
