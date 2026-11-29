"""Refina a atendente da Turbo Pro (npc_garagem.glb) para maior fidelidade à referência.

Uso:
  blender -b --python assets/blender/refine_npc_garagem.py -- \
    --input <base.glb> --output assets/models/npcs/npc_garagem.glb
"""

import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree


def parse_args():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    return parser.parse_args(sys.argv[sys.argv.index("--") + 1:])


def select_only(items):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in items:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = items[0]


def smoothstep(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def set_bsdf(mat, base_color=None, roughness=None, metallic=None, alpha=None):
    if mat is None or not mat.use_nodes:
        return
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None:
        return
    if base_color is not None and not bsdf.inputs["Base Color"].is_linked:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    if roughness is not None:
        bsdf.inputs["Roughness"].default_value = roughness
    if metallic is not None and "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic
    if alpha is not None and "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha


def remove_stray_objects():
    for obj in list(bpy.data.objects):
        if obj.type == "MESH" and obj.parent is None and obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj, do_unlink=True)


def make_spiral_curl_mesh(name, start, end, amp_start, amp_end, turns, phase, radius_base, mat_index, n_rings=24, n_sides=8):
    """Cria um tubo espiral suave com UVMap idêntico aos cachos originais."""
    start = Vector(start)
    end = Vector(end)
    axis = end - start
    length = axis.length
    fwd = axis.normalized()
    ref = Vector((0.0, -1.0, 0.0)) if abs(fwd.y) < 0.85 else Vector((1.0, 0.0, 0.0))
    right = fwd.cross(ref).normalized()
    up = right.cross(fwd).normalized()

    centers = []
    radii = []
    for i in range(n_rings):
        t = i / (n_rings - 1)
        theta = phase + t * turns * math.tau
        amp = amp_start * (1.0 - t) + amp_end * t
        # Afinamento natural nas pontas
        tip = math.sin(min(1.0, t * 4.5) * math.pi * 0.5) * (1.0 - 0.58 * (t ** 2.4))
        c = start + axis * t + (right * math.cos(theta) + up * math.sin(theta)) * amp
        centers.append(c)
        radii.append(max(0.0032, radius_base * tip))

    verts = []
    for i, (c, r) in enumerate(zip(centers, radii)):
        if i == 0:
            tang = (centers[1] - centers[0]).normalized()
        elif i == len(centers) - 1:
            tang = (centers[-1] - centers[-2]).normalized()
        else:
            tang = (centers[i + 1] - centers[i - 1]).normalized()
        n1 = tang.cross(right)
        if n1.length < 1e-4:
            n1 = tang.cross(up)
        n1.normalize()
        n2 = tang.cross(n1).normalized()
        for s in range(n_sides):
            ang = s * math.tau / n_sides
            verts.append(c + (n1 * math.cos(ang) + n2 * math.sin(ang)) * r)

    faces = [tuple(reversed(range(n_sides)))]
    for i in range(n_rings - 1):
        b = i * n_sides
        for s in range(n_sides):
            ns = (s + 1) % n_sides
            faces.append((b + s, b + ns, b + ns + n_sides, b + s + n_sides))
    faces.append(tuple(range(len(verts) - n_sides, len(verts))))
    return verts, faces, mat_index


def append_geometry_to_mesh(obj, extra_parts, default_weight_bone=None, weight_fn=None):
    """Adiciona geometria modular a uma malha mantendo UVMap, materiais e vertex groups."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    start_vert_index = len(bm.verts)

    new_vert_groups = []
    for verts, faces, mat_idx, uv_mode in extra_parts:
        created = [bm.verts.new(v) for v in verts]
        new_vert_groups.extend(created)
        n_rings = max(1, len(verts) // 8)
        for f_verts in faces:
            try:
                f = bm.faces.new([created[i] for i in f_verts])
            except ValueError:
                continue
            f.material_index = mat_idx
            f.smooth = True
            for loop_idx, loop in enumerate(f.loops):
                vi_local = f_verts[loop_idx]
                if uv_mode == "curl":
                    row, col = divmod(vi_local, 8)
                    loop[uv_layer].uv = (col / 8.0, row / max(1, n_rings - 1))
                else:
                    loop[uv_layer].uv = (0.5, 0.5)

    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    end_vert_index = len(mesh.vertices)
    if default_weight_bone is not None:
        vg = obj.vertex_groups[default_weight_bone]
        vg.add(list(range(start_vert_index, end_vert_index)), 1.0, "REPLACE")
    elif weight_fn is not None:
        groups = {vg.name: vg for vg in obj.vertex_groups}
        for vi in range(start_vert_index, end_vert_index):
            for bname, w in weight_fn(mesh.vertices[vi].co).items():
                if w > 0.0001 and bname in groups:
                    groups[bname].add([vi], w, "REPLACE")


def refine_hair():
    cab = bpy.data.objects["Cabelo"]
    mats = list(cab.data.materials)
    mat_idx = {m.name: i for i, m in enumerate(mats)}

    # 1. Esconder a borda escura da raiz na testa e aquecer cor da raiz
    set_bsdf(mats[0], base_color=(0.145, 0.068, 0.028), roughness=0.58)

    # Aquecer paleta de cachos para dourado/caramelo próximo à referência
    warm_tints = {
        "Cachos · castanho quente": (1.12, 1.08, 1.02),
        "Cachos · caramelo": (1.15, 1.12, 1.04),
        "Cachos · âmbar discreto": (1.14, 1.10, 1.02),
        "Cachos · castanho profundo": (1.18, 1.10, 1.04),
        "Cachos · reflexo de mel": (1.16, 1.14, 1.05),
    }
    for m in mats:
        if m.name in warm_tints:
            set_bsdf(m, roughness=0.45)
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image is not None:
                    arr = np.empty(len(n.image.pixels), dtype=np.float32)
                    n.image.pixels.foreach_get(arr)
                    rgba = arr.reshape((-1, 4))
                    r_g, g_g, b_g = warm_tints[m.name]
                    rgba[:, 0] = np.clip(rgba[:, 0] * r_g, 0.0, 1.0)
                    rgba[:, 1] = np.clip(rgba[:, 1] * g_g, 0.0, 1.0)
                    rgba[:, 2] = np.clip(rgba[:, 2] * b_g, 0.0, 1.0)
                    n.image.pixels.foreach_set(arr)
                    n.image.pack()

    # 2. Encolher borda frontal da raiz e dar volume extra aos cachos existentes
    root_verts = {vi for p in cab.data.polygons if p.material_index == 0 for vi in p.vertices}
    curl_verts = {vi for p in cab.data.polygons if p.material_index > 0 for vi in p.vertices}

    for vi in root_verts:
        co = cab.data.vertices[vi].co
        if co.y < 0.02 and co.z > 1.44:
            k = smoothstep(0.02, -0.075, co.y) * smoothstep(1.44, 1.56, co.z)
            co.y += 0.034 * k
            co.x *= (1.0 - 0.12 * k)
            co.z -= 0.016 * k

    head_c = Vector((0.0, 0.035, 1.50))
    for vi in curl_verts:
        co = cab.data.vertices[vi].co
        d = co - head_c
        # Evita avançar sobre óculos/rosto frontal
        front_protect = smoothstep(-0.04, 0.05, co.y)
        side_push = smoothstep(0.11, 0.19, abs(co.x))
        top_push = smoothstep(1.56, 1.71, co.z)
        back_push = smoothstep(0.04, 0.20, co.y)
        k_xy = 0.13 * max(side_push, back_push) + 0.05 * front_protect
        k_z = 0.09 * top_push
        co.x += d.x * k_xy
        co.y += d.y * (0.09 * back_push + 0.04 * top_push)
        co.z += d.z * k_z

    # 3. Adicionar cachos volumosos na coroa, laterais e costas (fechando vãos)
    caramelo = mat_idx.get("Cachos · caramelo", 2)
    mel = mat_idx.get("Cachos · reflexo de mel", 5)
    quente = mat_idx.get("Cachos · castanho quente", 1)
    ambar = mat_idx.get("Cachos · âmbar discreto", 3)

    extra_curls = []
    # Topo / coroa e emolduramento lateral (8 mechas suaves combinando com as originais + 2 frontais leves)
    crown_specs = [
        ((-0.03, -0.025, 1.665), (-0.11, -0.04, 1.56), 0.008, 0.011, 1.8, 0.6, 0.013, mel),
        ((0.03, -0.025, 1.665), (0.11, -0.04, 1.56), 0.008, 0.011, 1.8, 2.2, 0.013, caramelo),
        ((-0.05, -0.02, 1.67), (-0.18, -0.03, 1.53), 0.010, 0.014, 2.0, 0.2, 0.0145, mel),
        ((0.05, -0.02, 1.67), (0.18, -0.03, 1.53), 0.010, 0.014, 2.0, 1.4, 0.0145, caramelo),
        ((-0.11, -0.02, 1.63), (-0.23, 0.01, 1.37), 0.012, 0.017, 2.6, 0.8, 0.016, caramelo),
        ((0.11, -0.02, 1.63), (0.23, 0.01, 1.37), 0.012, 0.017, 2.6, 2.1, 0.016, mel),
        ((-0.15, 0.01, 1.59), (-0.24, 0.05, 1.24), 0.014, 0.019, 3.0, 1.7, 0.017, quente),
        ((0.15, 0.01, 1.59), (0.24, 0.05, 1.24), 0.014, 0.019, 3.0, 0.5, 0.017, quente),
        ((-0.16, 0.06, 1.50), (-0.22, 0.11, 1.20), 0.014, 0.019, 2.9, 2.6, 0.017, ambar),
        ((0.16, 0.06, 1.50), (0.22, 0.11, 1.20), 0.014, 0.019, 2.9, 1.1, 0.017, ambar),
    ]
    # Costas e nuca (20 mechas fechando os espaços do pescoço e ombros)
    back_specs = [
        ((-0.14, 0.12, 1.66), (-0.18, 0.21, 1.21), 0.016, 0.022, 3.5, 0.4, 0.020, caramelo),
        ((0.14, 0.12, 1.66), (0.18, 0.21, 1.21), 0.016, 0.022, 3.5, 2.4, 0.020, mel),
        ((-0.09, 0.15, 1.69), (-0.12, 0.23, 1.18), 0.016, 0.022, 3.6, 1.2, 0.020, quente),
        ((0.09, 0.15, 1.69), (0.12, 0.23, 1.18), 0.016, 0.022, 3.6, 3.1, 0.020, caramelo),
        ((-0.03, 0.16, 1.70), (-0.05, 0.23, 1.17), 0.016, 0.022, 3.6, 0.9, 0.020, mel),
        ((0.03, 0.16, 1.70), (0.05, 0.23, 1.17), 0.016, 0.022, 3.6, 2.8, 0.020, quente),
        ((-0.11, 0.10, 1.50), (-0.13, 0.16, 1.18), 0.014, 0.019, 3.2, 1.9, 0.019, caramelo),
        ((0.11, 0.10, 1.50), (0.13, 0.16, 1.18), 0.014, 0.019, 3.2, 0.3, 0.019, ambar),
        ((-0.04, 0.11, 1.52), (-0.06, 0.16, 1.18), 0.014, 0.019, 3.2, 2.2, 0.019, quente),
        ((0.04, 0.11, 1.52), (0.06, 0.16, 1.18), 0.014, 0.019, 3.2, 1.0, 0.019, mel),
        ((0.00, 0.13, 1.62), (0.00, 0.21, 1.22), 0.015, 0.021, 3.4, 1.5, 0.020, caramelo),
        ((-0.07, 0.14, 1.64), (-0.09, 0.22, 1.23), 0.015, 0.020, 3.3, 2.7, 0.020, ambar),
        ((0.07, 0.14, 1.64), (0.09, 0.22, 1.23), 0.015, 0.020, 3.3, 0.7, 0.020, caramelo),
        ((-0.17, 0.09, 1.60), (-0.21, 0.16, 1.23), 0.015, 0.021, 3.1, 1.3, 0.019, mel),
        ((0.17, 0.09, 1.60), (0.21, 0.16, 1.23), 0.015, 0.021, 3.1, 2.9, 0.019, quente),
        ((0.00, 0.08, 1.72), (-0.01, 0.19, 1.34), 0.014, 0.019, 3.0, 0.1, 0.019, mel),
        ((-0.02, 0.09, 1.44), (-0.03, 0.12, 1.17), 0.013, 0.017, 2.8, 0.6, 0.018, quente),
        ((0.02, 0.09, 1.44), (0.03, 0.12, 1.17), 0.013, 0.017, 2.8, 2.0, 0.018, caramelo),
        ((-0.06, 0.09, 1.42), (-0.07, 0.13, 1.17), 0.013, 0.017, 2.7, 1.4, 0.018, mel),
        ((0.06, 0.09, 1.42), (0.07, 0.13, 1.17), 0.013, 0.017, 2.7, 2.9, 0.018, ambar),
    ]
    for spec in crown_specs + back_specs:
        verts, faces, mi = make_spiral_curl_mesh("extra", *spec)
        extra_curls.append((verts, faces, mi, "curl"))

    append_geometry_to_mesh(cab, extra_curls, default_weight_bone="head")


def paint_cheek_blush(rosto_obj):
    """Pinta blush coral rosado diretamente nos UVs reais das bochechas."""
    mat = rosto_obj.data.materials[0]
    tex_node = next((n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
    if tex_node is None:
        return
    img = tex_node.image
    w, h = img.size
    arr = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(arr)
    pixels = arr.reshape((h, w, 4))

    # Achar centros UV reais das bochechas esquerdo e direito pela posição 3D
    uv_layer = rosto_obj.data.uv_layers.active.data
    cheek_uvs = []
    for side_sign in (-1.0, 1.0):
        best_u, best_v, best_score = None, None, -1e9
        for poly in rosto_obj.data.polygons:
            for li in poly.loop_indices:
                v = rosto_obj.data.vertices[rosto_obj.data.loops[li].vertex_index].co
                if v.y < -0.05 and 1.38 < v.z < 1.46 and v.x * side_sign > 0.04:
                    score = -((v.x - side_sign * 0.072) ** 2 + (v.z - 1.415) ** 2)
                    if score > best_score:
                        best_score = score
                        uv = uv_layer[li].uv
                        best_u, best_v = uv.x * w, uv.y * h
        if best_u is not None:
            cheek_uvs.append((best_u, best_v))

    yy, xx = np.indices((h, w), dtype=np.float32)
    blush_color = np.array([0.86, 0.34, 0.25], dtype=np.float32)
    for cu, cv in cheek_uvs:
        dist2 = ((xx - cu) / 36.0) ** 2 + ((yy - cv) / 22.0) ** 2
        alpha = 0.34 * np.exp(-dist2)
        pixels[:, :, :3] = pixels[:, :, :3] * (1.0 - alpha[:, :, None]) + blush_color * alpha[:, :, None]

    img.pixels.foreach_set(arr)
    img.pack()


def refine_face_and_glasses():
    rosto = bpy.data.objects["Rosto"]
    uni = bpy.data.objects["Uniforme e corpo"]
    lentes = bpy.data.objects["Lentes"]

    # 1. Rosto mais suave, maçãs cheinhas, queixo delicado, nariz arrebitado sutil e sorriso
    for v in rosto.data.vertices:
        co = v.co
        # Suavizar queixo levemente para cima e dar maciez às maçãs do rosto
        if co.y < -0.01 and 1.28 < co.z < 1.49:
            cheek_k = math.exp(-((co.z - 1.41) / 0.048) ** 2) * smoothstep(0.03, 0.08, abs(co.x))
            co.x *= (1.0 + 0.055 * cheek_k)
            co.y -= 0.002 * cheek_k
            chin_k = smoothstep(1.36, 1.29, co.z) * smoothstep(-0.01, -0.09, co.y)
            co.z += 0.0045 * chin_k
            co.x *= (1.0 - 0.03 * chin_k)
        # Nariz arrebitado curto e delicado
        if abs(co.x) < 0.027 and 1.392 < co.z < 1.468 and co.y < -0.118:
            nose_k = (1.0 - abs(co.x) / 0.027) * smoothstep(-0.118, -0.148, co.y)
            co.y += 0.009 * nose_k
            co.z += 0.003 * nose_k
        # Cantos do sorriso no rosto (suave, sem vincar malha)
        if 0.022 < abs(co.x) < 0.058 and 1.330 < co.z < 1.372 and co.y < -0.078:
            sm_k = smoothstep(0.022, 0.045, abs(co.x)) * (1.0 - smoothstep(0.045, 0.060, abs(co.x)))
            co.z += 0.0018 * sm_k

    paint_cheek_blush(rosto)

    # 2. Refinar olhos, sobrancelhas, batom e armação dos óculos em Uniforme e corpo
    mats = [m.name for m in uni.data.materials]
    eye_shell_mats = {"Esclera", "Delineado", "Sombra rosada"}
    iris_mats = {"Íris marrom", "Íris • âmbar interno", "Pupila", "Brilho dos olhos"}
    lip_mats = {"Batom • lábio superior", "Batom • lábio inferior", "Linha dos lábios"}

    verts_by_mat = {m: set() for m in set(mats)}
    for p in uni.data.polygons:
        mname = mats[p.material_index]
        verts_by_mat[mname].update(p.vertices)

    # Olhos: aumentar principalmente íris/pupila (+13%) para olhar doce, mantendo esclera equilibrada
    for group_mats, scale_xz in ((eye_shell_mats, (1.03, 1.01)), (iris_mats, (1.12, 1.13))):
        g_verts = set()
        for em in group_mats:
            g_verts.update(verts_by_mat.get(em, set()))
        for sign in (-1.0, 1.0):
            side_ev = [vi for vi in g_verts if uni.data.vertices[vi].co.x * sign > 0.0]
            if side_ev:
                cx = sum(uni.data.vertices[vi].co.x for vi in side_ev) / len(side_ev)
                cy = sum(uni.data.vertices[vi].co.y for vi in side_ev) / len(side_ev)
                cz = sum(uni.data.vertices[vi].co.z for vi in side_ev) / len(side_ev)
                for vi in side_ev:
                    co = uni.data.vertices[vi].co
                    co.x = cx + (co.x - cx) * scale_xz[0]
                    co.y = cy + (co.y - cy) * 1.02
                    co.z = cz + (co.z - cz) * scale_xz[1]

    # Sobrancelha: relaxar ponto interno e aproximar sutilmente dos olhos
    for vi in verts_by_mat.get("Sobrancelha castanha", set()):
        co = uni.data.vertices[vi].co
        inner = 1.0 - smoothstep(0.025, 0.082, abs(co.x))
        co.z -= 0.0035 + 0.0030 * inner

    # Sorriso gentil nos lábios
    lip_verts = set()
    for lm in lip_mats:
        lip_verts.update(verts_by_mat.get(lm, set()))
    for vi in lip_verts:
        co = uni.data.vertices[vi].co
        sm_k = smoothstep(0.016, 0.048, abs(co.x))
        co.z += 0.0030 * sm_k

    # Óculos: aproximar ponte/aros do rosto (+2.4cm em Y, -4mm em Z) preservando hastes nas orelhas
    glass_verts = verts_by_mat.get("Metal rosé dos óculos", set())
    for vi in glass_verts:
        co = uni.data.vertices[vi].co
        # Transição suave entre aro/ponte (y < -0.10) e ponta da haste na orelha (y > -0.02)
        k = smoothstep(0.015, -0.105, co.y)
        co.y += 0.024 * k
        co.z -= 0.004 * k
    for v in lentes.data.vertices:
        v.co.y += 0.024
        v.co.z -= 0.004

    # Cores dos materiais do rosto e óculos
    set_bsdf(uni.data.materials[mats.index("Esclera")], base_color=(0.97, 0.95, 0.93), roughness=0.35)
    set_bsdf(uni.data.materials[mats.index("Íris marrom")], base_color=(0.145, 0.052, 0.022), roughness=0.28)
    set_bsdf(uni.data.materials[mats.index("Íris • âmbar interno")], base_color=(0.35, 0.135, 0.038), roughness=0.30)
    set_bsdf(uni.data.materials[mats.index("Sobrancelha castanha")], base_color=(0.115, 0.042, 0.022), roughness=0.58)
    set_bsdf(uni.data.materials[mats.index("Batom • lábio superior")], base_color=(0.56, 0.036, 0.052), roughness=0.28)
    set_bsdf(uni.data.materials[mats.index("Batom • lábio inferior")], base_color=(0.74, 0.072, 0.090), roughness=0.26)
    set_bsdf(uni.data.materials[mats.index("Metal rosé dos óculos")], base_color=(0.76, 0.45, 0.32), roughness=0.24, metallic=0.78)
    set_bsdf(uni.data.materials[mats.index("Ouro dos brincos")], base_color=(0.82, 0.50, 0.12), roughness=0.24, metallic=0.82)
    set_bsdf(lentes.data.materials[0], base_color=(0.96, 0.62, 0.48), roughness=0.08, alpha=0.10)


def make_bevel_box(cx, cy, cz, sx, sy, sz, mat_idx, rot_y=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.14, segments=2, affect="EDGES")
    bmesh.ops.scale(bm, vec=(sx, sy, sz), verts=bm.verts)
    if abs(rot_y) > 1e-5:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_y, 3, "Y"), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(cx, cy, cz), verts=bm.verts)
    verts = [v.co.copy() for v in bm.verts]
    faces = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    return verts, faces, mat_idx, "flat"


def make_surface_patch(surface_bvh, points_xz_or_xy, offset, mat_idx, thickness=0.0025, ray_dir="y"):
    """Projeta um polígono convexo suavemente sobre a superfície via BVHTree."""
    pts_front = []
    for a, b in points_xz_or_xy:
        if ray_dir == "y_front":
            hit, norm, _, _ = surface_bvh.ray_cast((a, -0.5, b), (0.0, 1.0, 0.0), 1.0)
        elif ray_dir == "y_back":
            hit, norm, _, _ = surface_bvh.ray_cast((a, 0.5, b), (0.0, -1.0, 0.0), 1.0)
        elif ray_dir == "z_down":
            hit, norm, _, _ = surface_bvh.ray_cast((a, b, 0.35), (0.0, 0.0, -1.0), 0.5)
        elif ray_dir == "x_left":
            hit, norm, _, _ = surface_bvh.ray_cast((0.45, a, b), (-1.0, 0.0, 0.0), 0.6)
        else:
            hit, norm, _, _ = surface_bvh.ray_cast((-0.45, a, b), (1.0, 0.0, 0.0), 0.6)
        if hit is None:
            return None
        pts_front.append(hit + norm.normalized() * offset)

    n = len(pts_front)
    if thickness <= 0.0:
        return pts_front, [list(range(n))], mat_idx, "flat"

    # Centro interno + aro extrudado para espessura limpa
    center_dir = Vector((0, 0, 0))
    pts_back = [p - (pts_front[0] - pts_front[0]) for p in pts_front]
    # Extrudar para dentro seguindo a direção inversa ao deslocamento
    inward = -offset
    pts_back = []
    for i, (a, b) in enumerate(points_xz_or_xy):
        if ray_dir == "y_front":
            hit, norm, _, _ = surface_bvh.ray_cast((a, -0.5, b), (0.0, 1.0, 0.0), 1.0)
        elif ray_dir == "y_back":
            hit, norm, _, _ = surface_bvh.ray_cast((a, 0.5, b), (0.0, -1.0, 0.0), 1.0)
        elif ray_dir == "z_down":
            hit, norm, _, _ = surface_bvh.ray_cast((a, b, 0.35), (0.0, 0.0, -1.0), 0.5)
        elif ray_dir == "x_left":
            hit, norm, _, _ = surface_bvh.ray_cast((0.45, a, b), (-1.0, 0.0, 0.0), 0.6)
        else:
            hit, norm, _, _ = surface_bvh.ray_cast((-0.45, a, b), (1.0, 0.0, 0.0), 0.6)
        pts_back.append(hit + norm.normalized() * (offset - thickness))

    verts = pts_front + pts_back
    faces = [list(range(n)), list(reversed(range(n, 2 * n)))]
    for i in range(n):
        ni = (i + 1) % n
        faces.append([i, ni, n + ni, n + i])
    return verts, faces, mat_idx, "flat"


def refine_uniform_and_pants():
    uni = bpy.data.objects["Uniforme e corpo"]
    mats = [m.name for m in uni.data.materials]
    mat_idx = {name: i for i, name in enumerate(mats)}

    # 1. Acomodar gola (Preto da gola z=1.12..1.24) baixando a aba e suavizando as pontas sem atravessar o peito
    collar_idx = mat_idx["Preto da gola"]
    collar_verts = {vi for p in uni.data.polygons if p.material_index == collar_idx for vi in p.vertices}
    for vi in collar_verts:
        co = uni.data.vertices[vi].co
        if 1.12 < co.z < 1.245 and co.y < 0.015:
            ridge_k = smoothstep(1.13, 1.225, co.z) * smoothstep(0.015, -0.085, co.y)
            co.z -= 0.012 * ridge_k
            outer_k = smoothstep(0.055, 0.115, abs(co.x))
            co.y += 0.011 * outer_k * ridge_k

    # 2. Suavizar ombros arredondados excessivos (z=1.02..1.19, 0.19 < |x| < 0.295)
    for v in uni.data.vertices:
        co = v.co
        if 1.02 < co.z < 1.20 and 0.185 < abs(co.x) < 0.30:
            k = smoothstep(0.185, 0.255, abs(co.x)) * math.exp(-((co.z - 1.12) / 0.055) ** 2)
            co.x *= (1.0 - 0.065 * k)
            if co.z > 1.13:
                co.z -= 0.006 * k

    # 3. Encostar passantes do cinto (Calça grafite z=0.715..0.770) bem rente ao cinto para não sobrarem de 3/4
    calca_idx = mat_idx["Calça grafite"]
    belt_loop_verts = {
        vi for p in uni.data.polygons if p.material_index == calca_idx
        for vi in p.vertices
        if 0.716 < uni.data.vertices[vi].co.z < 0.770 and abs(uni.data.vertices[vi].co.x) < 0.20
    }
    for vi in belt_loop_verts:
        co = uni.data.vertices[vi].co
        if co.y < -0.075 or abs(co.x) > 0.140:
            co.x *= 0.91
            co.y = 0.015 + (co.y - 0.015) * 0.90

    # 4. Solado dos tênis: deixar entressola grossa em creme (Tecido marfim) e manter só sola inferior escura
    sole_idx = mat_idx["Borracha do solado"]
    ivory_idx = mat_idx["Tecido marfim"]
    for p in uni.data.polygons:
        if p.material_index == sole_idx:
            cz = sum(uni.data.vertices[vi].co.z for vi in p.vertices) / len(p.vertices)
            if cz > 0.013:
                p.material_index = ivory_idx

    # Construir BVHTree da calça e dos tênis para detalhes colados sem z-fighting
    pants_idx = mat_idx["Calça grafite"]
    shoe_idx = mat_idx["Tecido grafite"]
    costura_idx = mat_idx["Costura da calça"]
    red_idx = mat_idx["Vermelho de competição"]
    metal_idx = mat_idx["Metal do crachá"]

    pants_polys = [p.vertices[:] for p in uni.data.polygons if p.material_index == pants_idx]
    pants_bvh = BVHTree.FromPolygons([v.co for v in uni.data.vertices], pants_polys, all_triangles=True)

    shoe_polys = [p.vertices[:] for p in uni.data.polygons if p.material_index in (shoe_idx, ivory_idx)]
    shoe_bvh = BVHTree.FromPolygons([v.co for v in uni.data.vertices], shoe_polys, all_triangles=True)

    extras = []
    # Bolsos cargo laterais (coxas esquerda e direita) + aba + botão
    for side in (-1.0, 1.0):
        rdir = "x_left" if side > 0 else "x_right"
        hit, norm, _, _ = pants_bvh.ray_cast((side * 0.45, 0.008, 0.475), (-side, 0.0, 0.0), 0.6)
        if hit is not None:
            cx = hit.x + norm.x * 0.009
            cy = hit.y
            cz = 0.475
            # Corpo do bolso cargo
            extras.append(make_bevel_box(cx, cy, cz, 0.024, 0.088, 0.108, pants_idx, rot_y=side * 0.05))
            # Aba superior do bolso cargo
            extras.append(make_bevel_box(cx + side * 0.003, cy, cz + 0.044, 0.027, 0.092, 0.030, pants_idx, rot_y=side * 0.05))
            # Linha de costura na aba
            extras.append(make_bevel_box(cx + side * 0.004, cy, cz + 0.032, 0.0275, 0.086, 0.005, costura_idx, rot_y=side * 0.05))
            # Botão metálico sutil
            extras.append(make_bevel_box(cx + side * 0.015, cy - 0.002, cz + 0.041, 0.005, 0.010, 0.010, metal_idx, rot_y=side * 0.05))

        # Bolso traseiro estilizado (pentágono chanfrado)
        bx0 = side * 0.045
        bx1 = side * 0.118
        bp = make_surface_patch(
            pants_bvh,
            [(bx0, 0.680), (bx1, 0.675), (bx1, 0.610), (side * 0.082, 0.585), (bx0, 0.610)],
            0.0045,
            pants_idx,
            thickness=0.004,
            ray_dir="y_back",
        )
        if bp:
            extras.append(bp)
        # Costura superior do bolso traseiro
        bs = make_surface_patch(
            pants_bvh,
            [(bx0, 0.673), (bx1, 0.668), (bx1, 0.662), (bx0, 0.667)],
            0.0055,
            costura_idx,
            thickness=0.002,
            ray_dir="y_back",
        )
        if bs:
            extras.append(bs)

        # Costura frontal contínua e limpa nas pernas da calça (z=0.68 até 0.16)
        sx = side * 0.088
        z_samples = [0.67 - i * 0.045 for i in range(12)]
        left_pts, right_pts = [], []
        for z_s in z_samples:
            hit_l, n_l, _, _ = pants_bvh.ray_cast((sx - 0.0028, -0.5, z_s), (0.0, 1.0, 0.0), 1.0)
            hit_r, n_r, _, _ = pants_bvh.ray_cast((sx + 0.0028, -0.5, z_s), (0.0, 1.0, 0.0), 1.0)
            if hit_l is not None and hit_r is not None:
                left_pts.append(hit_l + n_l.normalized() * 0.0024)
                right_pts.append(hit_r + n_r.normalized() * 0.0024)
        if len(left_pts) >= 2 and len(left_pts) == len(right_pts):
            seam_verts = left_pts + right_pts
            m_n = len(left_pts)
            seam_faces = [[i, i + 1, m_n + i + 1, m_n + i] for i in range(m_n - 1)]
            extras.append((seam_verts, seam_faces, costura_idx, "flat"))

        # Tênis: faixa esportiva creme + vermelha na lateral externa e 3 passadores vermelhos no peito do pé
        sdir = "x_left" if side > 0 else "x_right"
        stripe = make_surface_patch(
            shoe_bvh,
            [(0.025, 0.044), (-0.075, 0.036), (-0.075, 0.046), (0.025, 0.057)],
            0.0032,
            ivory_idx,
            thickness=0.0025,
            ray_dir=sdir,
        )
        if stripe:
            extras.append(stripe)

        # Ilhoses / detalhes vermelhos sobre o cadarço
        for z_l, y_l in ((0.080, -0.091), (0.089, -0.075), (0.098, -0.059)):
            for dx in (-0.024, 0.024):
                extras.append(make_bevel_box(side * 0.094 + dx, y_l - 0.003, z_l, 0.010, 0.008, 0.007, red_idx))

    # Pesos por proximidade vertical (quadril/cintura -> hips; costura inferior usa hips/spine conforme Z)
    def weight_by_z(co):
        if co.z > 0.18:
            return {"hips": 1.0}
        return {"hips": 1.0}

    append_geometry_to_mesh(uni, extras, default_weight_bone="hips")


def relax_arms_and_scale(rig):
    # 1. Relaxar pose dos braços em Idle_A e Interact (de A-pose ~35° para caimento natural ~17°)
    adjustments = {
        "upperarm.l": Quaternion((0.0, 1.0, 0.0), math.radians(18.0)) @ Quaternion((1.0, 0.0, 0.0), math.radians(-6.0)),
        "upperarm.r": Quaternion((0.0, 1.0, 0.0), math.radians(-18.0)) @ Quaternion((1.0, 0.0, 0.0), math.radians(-6.0)),
        "lowerarm.l": Quaternion((1.0, 0.0, 0.0), math.radians(-10.0)) @ Quaternion((0.0, 1.0, 0.0), math.radians(4.0)),
        "lowerarm.r": Quaternion((1.0, 0.0, 0.0), math.radians(-10.0)) @ Quaternion((0.0, 1.0, 0.0), math.radians(-4.0)),
    }
    local_offsets = {}
    for bname, world_q in adjustments.items():
        bone_rot = rig.pose.bones[bname].bone.matrix_local.to_quaternion()
        local_offsets[bname] = bone_rot.inverted() @ world_q @ bone_rot

    scene = bpy.context.scene
    rig.animation_data_create()
    for track in rig.animation_data.nla_tracks:
        strip = track.strips[0]
        src_action = strip.action
        src_slot = strip.action_slot
        start = int(src_action.frame_range[0])
        end = int(src_action.frame_range[1])

        rig.animation_data.action = src_action
        rig.animation_data.action_slot = src_slot
        sampled = {b: {} for b in rig.pose.bones.keys()}
        for f in range(start, end + 1):
            scene.frame_set(f)
            for bname, pb in rig.pose.bones.items():
                q = pb.rotation_quaternion.copy()
                if bname in local_offsets:
                    q = local_offsets[bname] @ q
                sampled[bname][f] = q

        # Criar ação atualizada limpa para substituir na NLA strip
        new_action = bpy.data.actions.new(f"{src_action.name}_refined")
        rig.animation_data.action = new_action
        for bname, pb in rig.pose.bones.items():
            prev = None
            for f in range(start, end + 1):
                q = sampled[bname][f].copy()
                if prev is not None:
                    q.make_compatible(prev)
                prev = q.copy()
                pb.rotation_quaternion = q
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)

        new_slot = rig.animation_data.action_slot
        rig.animation_data.action = None
        strip.action = new_action
        strip.action_slot = new_slot

    # 2. Ajuste sutil de estatura (1.74m -> ~1.79m) para ficar bem proporcionada atrás do balcão da Turbo Pro
    rig.scale = (1.03, 1.03, 1.03)
    scene.frame_set(0)


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.input.resolve()))

    remove_stray_objects()
    rig = bpy.data.objects["TurboProRig"]
    refine_hair()
    refine_face_and_glasses()
    refine_uniform_and_pants()
    relax_arms_and_scale(rig)

    for track in rig.animation_data.nla_tracks:
        track.mute = False

    targets = [rig] + [obj for obj in bpy.data.objects if obj.type == "MESH" and obj.parent == rig]
    select_only(targets)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(args.output.resolve()),
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_frame_range=False,
        export_all_influences=False,
        export_apply=False,
        export_optimize_animation_size=True,
    )
    print("Exportado:", args.output.resolve())


if __name__ == "__main__":
    main()
