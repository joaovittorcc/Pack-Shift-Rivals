"""Constrói a atendente hero da Garagem Turbo Pro (npc_garagem.glb) em estilo Low-Poly Facetado Premium.

Direção de arte Low-Poly Facetada de personagem principal:
- Sombreamento estilizado assado em Vertex/Face Color (COLOR_0) com Ambient Occlusion real via BVHTree
  (20 raios hemisféricos por face), contraste quente/frio direcional, blush suave nas maçãs do rosto,
  sombra de queixo/pescoço e gradiente de profundidade nos cachos e roupas.
- Rosto feminino esculpido de 12 faces com queixo delicado, maçãs do rosto definidas, olhos amendoados
  com pálpebras, delineado gatinho, íris âmbar em dois tons e brilho duplo, sobrancelhas arqueadas e
  sorriso acolhedor confiante.
- Cabelo cacheado volumoso em 3 camadas de mechas largas facetadas em 5 tons (expresso, castanho,
  cobre-caramelo, mel dourado e luz champanhe) com risca natural emoldurando a testa sem falhas.
- Uniforme Turbo Pro com textura 1024x1024 (emblema xadrez no peito, costuras sutis, faixa creme,
  painéis vermelhos laterais), gola polo dobrada sem clipping, crachá detalhado, relógio esportivo no
  pulso esquerdo, braços contínuos, calça cargo com botões nos bolsos e tênis esportivo em camadas.
- Rig completo (TurboProRig) com animações Idle_A (respiração + olhar atento) e Interact (aceno simpático).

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
from mathutils.bvhtree import BVHTree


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


def _wire_vertex_color_multiply(nt, bsdf, base_socket_or_rgba):
    """Multiplica a cor base/textura pelo atributo de cor 'Col' (exportado como COLOR_0 no glTF)."""
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    if isinstance(base_socket_or_rgba, tuple):
        mix.inputs[6].default_value = base_socket_or_rgba
    else:
        nt.links.new(base_socket_or_rgba, mix.inputs[6])
    nt.links.new(vcol.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])


def make_mat(name, color_hex, roughness=0.88, metallic=0.0, specular=0.14, alpha=1.0, use_vcol=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    rgba = (*hex_lin(color_hex), 1.0)
    if use_vcol:
        _wire_vertex_color_multiply(nt, bsdf, rgba)
    else:
        bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def make_tex_mat(name, pixels_rgba_srgb, roughness=0.86, specular=0.14, use_vcol=True):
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
    if use_vcol:
        _wire_vertex_color_multiply(nt, bsdf, tex.outputs["Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def build_textures():
    """Gera texturas em alta definição do crachá Turbo Pro e da camisa polo com detalhes gráficos."""
    red = hex_srgb_arr("#DE2B24")
    red_hi = hex_srgb_arr("#F03E33")
    red_dk = hex_srgb_arr("#A91C19")
    dark = hex_srgb_arr("#222028")
    charcoal = hex_srgb_arr("#34313A")
    charcoal_dk = hex_srgb_arr("#26242C")
    cream = hex_srgb_arr("#F5EFE6")
    gold = hex_srgb_arr("#E6B44C")

    # 1. Crachá Turbo Pro (256x384) com cabeçalho vermelho, emblema chevron creme e grade quadriculada
    w, h = 256, 384
    buf = np.ones((h, w, 4), dtype=np.float32)
    buf[:, :, :3] = dark
    # Borda sutil clara interna
    buf[10:h - 10, 10:w - 10, :3] = charcoal
    buf[16:h - 16, 16:w - 16, :3] = dark
    # Painel superior vermelho com degradê estilizado
    yy, xx = np.indices((h, w), dtype=np.float32)
    top_mask = (xx >= 22) & (xx < w - 22) & (yy >= 24) & (yy < 194)
    grad_t = np.clip((yy - 24.0) / 170.0, 0.0, 1.0)
    for c in range(3):
        buf[:, :, c] = np.where(top_mask, red_hi[c] * (1.0 - grad_t) + red_dk[c] * grad_t, buf[:, :, c])
    # Chevron estilizado Turbo Pro no cabeçalho do crachá
    cx = w * 0.5
    cy_chev = 96.0
    dx = np.abs(xx - cx)
    chev1 = top_mask & (yy >= cy_chev - 22 + dx * 0.52) & (yy <= cy_chev - 4 + dx * 0.52) & (dx < 66)
    chev2 = top_mask & (yy >= cy_chev + 8 + dx * 0.52) & (yy <= cy_chev + 24 + dx * 0.52) & (dx < 54)
    buf[chev1, :3] = cream
    buf[chev2, :3] = gold
    # Linha divisória fina creme
    buf[198:204, 22:w - 22, :3] = cream
    # Grade quadriculada 4x3 nítida
    gx0, gx1 = 22, w - 22
    gy0, gy1 = 212, h - 24
    cw = (gx1 - gx0) / 4.0
    ch = (gy1 - gy0) / 3.0
    in_chk = (xx >= gx0) & (xx < gx1) & (yy >= gy0) & (yy < gy1)
    ix = np.floor((xx - gx0) / cw).astype(np.int32)
    iy = np.floor((yy - gy0) / ch).astype(np.int32)
    is_light = ((ix + iy) % 2) == 0
    buf[in_chk & is_light, :3] = cream
    buf[in_chk & (~is_light), :3] = dark
    mat_badge = make_tex_mat("Cracha_Frente_LP", buf, roughness=0.62, specular=0.28)

    # 2. Camisa Polo Turbo Pro 1024x1024 (costuras sutis, faixa inclinada creme, emblema no peito)
    uw, uh = 1024, 1024
    ubuf = np.ones((uh, uw, 4), dtype=np.float32)
    uy, ux = np.indices((uh, uw), dtype=np.float32)
    u = ux / uw  # 0 = costas, 0.5 = frente, 1 = costas
    v = uy / uh  # 0 = ombros (topo), 1 = cintura (base)
    front_d = np.abs(u - 0.5)

    # Degradê sutil de tecido no vermelho superior
    red_grad = np.clip(v / 0.48, 0.0, 1.0)
    for c in range(3):
        ubuf[:, :, c] = red_hi[c] * (1.0 - red_grad * 0.45) + red[c] * (red_grad * 0.45)

    # Faixa creme com curva elegante no busto
    stripe_y = 0.435 + 0.042 * np.cos(front_d * math.tau)
    on_stripe = (v >= stripe_y) & (v <= stripe_y + 0.056)
    stripe_shadow = (v > stripe_y + 0.056) & (v <= stripe_y + 0.072)
    below_stripe = v > (stripe_y + 0.056)

    # Painéis laterais vermelhos na cintura (corte esportivo fiel à referência)
    side_red_panel = (front_d > 0.145) & (front_d < 0.320) & (v > stripe_y + 0.185)
    # Costura escura sutil delimitando o painel lateral
    side_seam = (
        ((np.abs(front_d - 0.145) < 0.004) | (np.abs(front_d - 0.320) < 0.004))
        & (v > stripe_y + 0.185)
    ) | ((front_d > 0.145) & (front_d < 0.320) & (np.abs(v - (stripe_y + 0.185)) < 0.005))

    # Degradê sutil no grafite inferior (mais escuro perto da cintura)
    char_grad = np.clip((v - 0.48) / 0.52, 0.0, 1.0)
    for c in range(3):
        char_val = charcoal[c] * (1.0 - char_grad * 0.25) + charcoal_dk[c] * (char_grad * 0.25)
        ubuf[:, :, c] = np.where(below_stripe, char_val, ubuf[:, :, c])

    ubuf[stripe_shadow, :3] = charcoal_dk
    ubuf[side_red_panel, :3] = red
    ubuf[side_seam, :3] = red_dk
    ubuf[on_stripe, :3] = cream

    # Emblema esportivo discreto no peito esquerdo (u ~ 0.59, v ~ 0.29)
    eu = (u - 0.595) / 0.036
    ev = (v - 0.305) / 0.040
    in_shield = (np.abs(eu) <= 1.0) & (ev >= -0.9) & (ev <= 1.0 - 0.45 * np.abs(eu))
    in_shield_inner = (np.abs(eu) <= 0.78) & (ev >= -0.72) & (ev <= 0.78 - 0.42 * np.abs(eu))
    ubuf[in_shield, :3] = cream
    ubuf[in_shield_inner, :3] = charcoal_dk
    # Micro xadrez no emblema
    scx = np.floor((eu + 0.78) / 0.52).astype(np.int32)
    scy = np.floor((ev + 0.72) / 0.50).astype(np.int32)
    ubuf[in_shield_inner & (((scx + scy) % 2) == 0), :3] = gold

    # Costura central vertical sutil nas costas (u perto de 0 ou 1)
    back_seam = ((u < 0.004) | (u > 0.996)) & (v > 0.10)
    ubuf[back_seam, :3] *= 0.86

    mat_polo = make_tex_mat("Polo_TurboPro_LP", ubuf, roughness=0.86, specular=0.14)
    return mat_badge, mat_polo


def smoothstep(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def clamp01(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


class LowPolyBuilder:
    def __init__(self, rig):
        self.rig = rig
        self.objects = []
        self.meta = {}

    def add_mesh(self, name, bm, mat, bone=None, weight_fn=None, flat=True, shade_tag="default", cast_ao=True):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            f.smooth = not flat
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(mat)
        # Inicializa atributo de cor "Col" (branco neutro; preenchido no passe de sombreamento!)
        col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
        col_attr.data.foreach_set("color", [1.0, 1.0, 1.0, 1.0] * len(mesh.loops))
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
        self.meta[obj.name] = {"tag": shade_tag, "cast_ao": cast_ao}
        return obj


def _fibonacci_hemisphere_dirs(n=20):
    """Gera direções uniformes no hemisfério superior (+Z local) para AO limpo sem ruído."""
    dirs = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        z = (i + 0.5) / n
        r = math.sqrt(max(0.0, 1.0 - z * z))
        theta = golden * i
        dirs.append(Vector((math.cos(theta) * r, math.sin(theta) * r, z)))
    return dirs


def bake_stylized_shading(builder, hz=0.0):
    """Assa Ambient Occlusion real (BVHTree) + sombreamento estilizado quente/frio + blush no COLOR_0."""
    # 1. Monta BVH unificado de todas as malhas opacas que projetam AO
    verts = []
    polys = []
    v_off = 0
    for obj in builder.objects:
        if not builder.meta[obj.name]["cast_ao"]:
            continue
        me = obj.data
        verts.extend([v.co.copy() for v in me.vertices])
        for p in me.polygons:
            pv = list(p.vertices)
            if len(pv) == 3:
                polys.append((pv[0] + v_off, pv[1] + v_off, pv[2] + v_off))
            elif len(pv) >= 4:
                for k in range(1, len(pv) - 1):
                    polys.append((pv[0] + v_off, pv[k] + v_off, pv[k + 1] + v_off))
        v_off += len(me.vertices)

    bvh = BVHTree.FromPolygons(verts, polys)
    hemi_dirs = _fibonacci_hemisphere_dirs(20)
    # Luz-chave estilizada em 3/4 superior esquerda (cria volume escultural igual à arte de referência!)
    key_dir = Vector((-0.62, -0.58, 0.53)).normalized()
    rim_dir = Vector((0.72, 0.44, 0.52)).normalized()

    def sample_ao(center, normal, max_dist=0.19):
        up_ref = Vector((0.0, 0.0, 1.0)) if abs(normal.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        t1 = normal.cross(up_ref).normalized()
        t2 = normal.cross(t1).normalized()
        origin = center + normal * 0.0045
        occ = 0.0
        for d in hemi_dirs:
            wdir = (t1 * d.x + t2 * d.y + normal * d.z).normalized()
            hit_loc, _, _, hit_dist = bvh.ray_cast(origin, wdir, max_dist)
            if hit_loc is not None and hit_dist > 0.002:
                occ += (1.0 - hit_dist / max_dist) ** 1.25
        return clamp01(1.0 - (occ / len(hemi_dirs)) * 1.65)

    for obj in builder.objects:
        me = obj.data
        tag = builder.meta[obj.name]["tag"]
        col_attr = me.color_attributes["Col"]
        loop_colors = [1.0] * (len(me.loops) * 4)

        if tag == "unshaded":
            col_attr.data.foreach_set("color", loop_colors)
            me.update()
            continue

        for poly in me.polygons:
            c = poly.center
            n = poly.normal.normalized()
            ao = sample_ao(c, n, max_dist=0.17 if tag in ("face", "hair") else 0.22)

            ndotl = n.dot(key_dir)
            ndotrim = max(0.0, n.dot(rim_dir))
            up_fac = n.z

            if tag == "face":
                # Pele hero: contraste claro/sombra terracota nítido + blush quente + profundidade orbital
                ao_eff = 0.62 + 0.38 * ao
                lit = max(0.0, ndotl)
                shd = max(0.0, -ndotl)
                light_f = 0.88 + 0.17 * lit - 0.22 * shd + 0.06 * up_fac + 0.04 * ndotrim
                # Sombra tende ao sienna-terracota quente (nunca cinza lavado!)
                warm_sh = clamp01(shd + (1.0 - ao) * 0.55)
                r = light_f * ao_eff * (1.03 - 0.02 * warm_sh)
                g = light_f * ao_eff * (1.00 - 0.13 * warm_sh)
                b = light_f * ao_eff * (0.97 - 0.20 * warm_sh)

                # Contorno sombreado delicado sob queixo e mandíbula
                if c.z < 1.508 + hz and n.z < -0.10:
                    r *= 0.84
                    g *= 0.72
                    b *= 0.65

                # Blush pêssego-coral suave nas maçãs do rosto
                cheek_dx = abs(c.x) - 0.060
                cheek_dz = c.z - (1.552 + hz)
                if c.y < -0.050:
                    blush = math.exp(-((cheek_dx / 0.032) ** 2 + (cheek_dz / 0.024) ** 2))
                    r = r * (1.0 + 0.10 * blush)
                    g = g * (1.0 - 0.09 * blush)
                    b = b * (1.0 - 0.11 * blush)

                # Toque quente sutil na ponta do nariz
                if abs(c.x) < 0.018 and c.y < -0.105 and (1.554 + hz) < c.z < (1.576 + hz):
                    r *= 1.04
                    g *= 0.96
                    b *= 0.93

                # Profundidade sutil na órbita ocular e sob a linha da franja
                eye_dx = abs(c.x) - 0.040
                eye_dz = c.z - (1.590 + hz)
                if c.y < -0.078:
                    orb = math.exp(-((eye_dx / 0.024) ** 2 + (eye_dz / 0.016) ** 2))
                    r *= (1.0 - 0.06 * orb)
                    g *= (1.0 - 0.11 * orb)
                    b *= (1.0 - 0.13 * orb)

                # Sombra sutil sob o lábio inferior (dá volume real ao queixo!)
                if abs(c.x) < 0.032 and c.y < -0.082 and (1.496 + hz) < c.z < (1.518 + hz):
                    r *= 0.86
                    g *= 0.77
                    b *= 0.72

            elif tag == "neck":
                # Sombra projetada nítida do queixo sobre o terço superior do pescoço!
                chin_sh = smoothstep(1.388, 1.430, c.z)
                ao_eff = 0.56 + 0.44 * ao
                side_sh = 0.96 + 0.08 * max(0.0, ndotl) - 0.12 * max(0.0, -ndotl)
                r = side_sh * (1.00 - 0.18 * chin_sh) * ao_eff
                g = side_sh * (0.98 - 0.28 * chin_sh) * ao_eff
                b = side_sh * (0.95 - 0.34 * chin_sh) * ao_eff

            elif tag == "skin":
                ao_eff = 0.62 + 0.38 * ao
                shd = max(0.0, -ndotl)
                light_f = 0.89 + 0.16 * max(0.0, ndotl) - 0.18 * shd + 0.05 * up_fac
                r = light_f * ao_eff * 1.02
                g = light_f * ao_eff * (0.99 - 0.10 * shd)
                b = light_f * ao_eff * (0.96 - 0.16 * shd)

            elif tag == "hair":
                # Raiz/interior profundo em chocolate quente + cristas iluminadas na coroa
                ao_eff = 0.48 + 0.52 * ao
                crown_hi = smoothstep(1.42 + hz, 1.72 + hz, c.z)
                shd = max(0.0, -ndotl)
                light_f = 0.82 + 0.22 * max(0.0, ndotl) - 0.18 * shd + 0.10 * crown_hi + 0.07 * ndotrim
                r = light_f * ao_eff * 1.04
                g = light_f * ao_eff * (0.99 - 0.11 * shd)
                b = light_f * ao_eff * (0.93 - 0.18 * shd)

            elif tag == "cloth_red":
                ao_eff = 0.54 + 0.46 * ao
                shd = max(0.0, -ndotl)
                bust_hi = math.exp(-((c.z - 1.24) / 0.12) ** 2) * max(0.0, -n.y)
                light_f = 0.86 + 0.17 * max(0.0, ndotl) - 0.22 * shd + 0.06 * up_fac + 0.06 * bust_hi
                r = light_f * ao_eff * 1.03
                g = light_f * ao_eff * (0.98 - 0.14 * shd)
                b = light_f * ao_eff * (0.98 - 0.08 * shd)

            elif tag == "pants":
                # Facetas bem definidas de perna/joelho + profundidade forte sob bolsos, cinto e virilha
                ao_eff = 0.50 + 0.50 * ao
                shd = max(0.0, -ndotl)
                knee_hi = math.exp(-((c.z - 0.48) / 0.16) ** 2) * max(0.0, -n.y)
                cuff_sh = 1.0 - 0.12 * (1.0 - smoothstep(0.11, 0.26, c.z))
                light_f = (0.84 + 0.18 * max(0.0, ndotl) - 0.20 * shd + 0.07 * up_fac + 0.09 * knee_hi) * cuff_sh
                r = light_f * ao_eff * 1.00
                g = light_f * ao_eff * 0.98
                b = light_f * ao_eff * (1.00 + 0.05 * shd)

            elif tag == "lip":
                light_f = 0.90 + 0.16 * max(0.0, up_fac) - 0.12 * max(0.0, -up_fac)
                r, g, b = light_f * 1.02, light_f * 0.98, light_f * 0.98

            else:
                ao_eff = 0.58 + 0.42 * ao
                shd = max(0.0, -ndotl)
                light_f = 0.87 + 0.16 * max(0.0, ndotl) - 0.18 * shd + 0.05 * up_fac
                r, g, b = light_f * ao_eff, light_f * ao_eff, light_f * ao_eff

            rc = clamp01(r)
            gc = clamp01(g)
            bc = clamp01(b)
            for li in poly.loop_indices:
                base = li * 4
                loop_colors[base] = rc
                loop_colors[base + 1] = gc
                loop_colors[base + 2] = bc
                loop_colors[base + 3] = 1.0

        col_attr.data.foreach_set("color", loop_colors)
        me.update()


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


def ring_poly(cx, cy, cz, rx, ry, n=8, phase=0.0, front_push=0.0, back_push=0.0, cheek_push=0.0):
    pts = []
    for i in range(n):
        a = phase + i * math.tau / n
        sa, ca = math.sin(a), math.cos(a)
        lx = rx * sa
        ly = ry * ca
        if ca < 0:
            ly += front_push * ca
            if cheek_push != 0.0:
                lx *= 1.0 + cheek_push * (abs(sa) * (-ca))
        else:
            ly += back_push * ca
        pts.append((cx + lx, cy + ly, cz))
    return pts


def bm_faceted_tube_path(points_and_radii, n_sides=7, phase=0.0, cap_bottom=True, cap_top=True):
    """Cria tubo contínuo facetado ao longo de uma polilinha (sem falhas nas articulações)."""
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


def bm_sculpted_lock(control_pts, amp_x, amp_y, waves, phase, w_base, d_base, n_pts=12, tip_taper=0.72):
    """Cria mecha cacheada/ondulada larga e escultural em fita prismática facetada (estilo referência hero)."""
    ctrl = [Vector(p) for p in control_pts]

    def eval_curve(t):
        if len(ctrl) == 2:
            return ctrl[0].lerp(ctrl[1], t)
        # Bézier quadrática (3 pontos)
        u = 1.0 - t
        return ctrl[0] * (u * u) + ctrl[1] * (2.0 * u * t) + ctrl[2] * (t * t)

    base_pts = [eval_curve(i / (n_pts - 1)) for i in range(n_pts)]
    centers = []
    for i, bp in enumerate(base_pts):
        t = i / (n_pts - 1)
        if i == 0:
            tang = (base_pts[1] - base_pts[0]).normalized()
        elif i == n_pts - 1:
            tang = (base_pts[-1] - base_pts[-2]).normalized()
        else:
            tang = (base_pts[i + 1] - base_pts[i - 1]).normalized()
        ref = Vector((0.0, -1.0, 0.0)) if abs(tang.y) < 0.85 else Vector((1.0, 0.0, 0.0))
        right = tang.cross(ref).normalized()
        up = right.cross(tang).normalized()
        ang = phase + t * waves * math.tau
        # Onda S escultural com leve faceta geométrica
        wave_x = math.sin(ang) + 0.14 * math.sin(3.0 * ang)
        wave_y = math.cos(ang)
        env = (0.30 + 0.70 * math.sin(min(1.0, t * 1.15) * math.pi * 0.88)) * (1.0 - 0.18 * t)
        centers.append(bp + right * (amp_x * wave_x * env) + up * (amp_y * wave_y * env))

    rings = []
    prev_n1 = None
    for i, c in enumerate(centers):
        t = i / (n_pts - 1)
        taper = (0.82 + 0.24 * math.sin(min(1.0, t * 2.6) * math.pi * 0.5)) * (1.0 - tip_taper * (t ** 2.2))
        w = max(0.0055, w_base * taper)
        d = max(0.0040, d_base * taper)
        if i == 0:
            tang = (centers[1] - centers[0]).normalized()
        elif i == n_pts - 1:
            tang = (centers[-1] - centers[-2]).normalized()
        else:
            tang = (centers[i + 1] - centers[i - 1]).normalized()
        if prev_n1 is None:
            ref = Vector((0.0, -1.0, 0.0)) if abs(tang.y) < 0.85 else Vector((1.0, 0.0, 0.0))
            n1 = tang.cross(ref).normalized()
        else:
            n1 = (prev_n1 - tang * prev_n1.dot(tang))
            if n1.length < 1e-4:
                n1 = tang.cross(Vector((1.0, 0.0, 0.0)))
            n1.normalize()
        prev_n1 = n1
        n2 = tang.cross(n1).normalized()
        # Perfil hexagonal chanfrado largo em fita (pega luz e sombra de forma limpa!)
        profile = [(1.0, 0.0), (0.50, 0.95), (-0.50, 0.95), (-1.0, 0.0), (-0.50, -0.95), (0.50, -0.95)]
        rings.append([c + n1 * (px * w) + n2 * (py * d) for px, py in profile])
    return bm_loft(rings, cap_bottom=True, cap_top=True)


def bm_polygonal_ring(center, radius, tube_r, major_seg=12, minor_seg=5, rot_euler=(0, 0, 0)):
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
    """Armação cat-eye / hexagonal feminina elegante."""
    pts_2d = [
        (-rx * 0.94, rz * 0.56),
        (-rx * 0.36, rz * 0.94),
        (rx * 0.42, rz * 1.02),
        (rx * 1.04, rz * 0.84),
        (rx * 0.94, -rz * 0.36),
        (rx * 0.42, -rz * 0.94),
        (-rx * 0.38, -rz * 0.90),
        (-rx * 0.96, -rz * 0.30),
    ]
    if s_sign < 0:
        pts_2d = [(-px, pz) for px, pz in reversed(pts_2d)]

    n = len(pts_2d)
    bm_frame = bmesh.new()
    rings = []
    for i in range(n):
        px, pz = pts_2d[i]
        nx_p, nz_p = pts_2d[(i + 1) % n]
        pr_x, pr_z = pts_2d[(i - 1) % n]
        tx, tz = nx_p - pr_x, nz_p - pr_z
        tlen = math.hypot(tx, tz) or 1.0
        tx, tz = tx / tlen, tz / tlen
        out_x, out_z = -tz, tx
        if out_x * px + out_z * pz < 0:
            out_x, out_z = -out_x, -out_z
        # Curva sutil acompanhando o contorno do rosto
        curve_y = cy + 0.011 * ((px / rx) ** 2)
        c_pt = Vector((cx + px, curve_y, cz + pz))
        out_v = Vector((out_x, 0.0, out_z))
        fwd_v = Vector((0.0, -1.0, 0.0))
        ring = []
        for k in range(4):
            a = k * math.tau / 4 + math.pi / 4
            ring.append(bm_frame.verts.new(c_pt + (out_v * math.cos(a) + fwd_v * math.sin(a)) * tube_r))
        rings.append(ring)
    for i in range(n):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for k in range(4):
            nk = (k + 1) % 4
            bm_frame.faces.new((r0[k], r0[nk], r1[nk], r1[k]))

    bm_lens = bmesh.new()
    lv = [bm_lens.verts.new(Vector((cx + px * 0.93, cy + 0.002 + 0.010 * ((px / rx) ** 2), cz + pz * 0.93))) for px, pz in pts_2d]
    bm_lens.faces.new(lv)
    return bm_frame, bm_lens


def bm_uv_quad(corners):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    vs = [bm.verts.new(Vector(p)) for p in corners]
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, ((0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0))):
        loop[uv_layer].uv = uv
    return bm


def bm_curved_smile_lip(cx, cy, cz, half_w, thickness_z, depth_y, corner_lift, cupids_dip=0.0, is_upper=True):
    """Cria lábio facetado curvo com sorriso acolhedor natural (arco de cupido + cantos erguidos)."""
    xs = [-1.0, -0.58, -0.22, 0.0, 0.22, 0.58, 1.0]
    rings = []
    for t in xs:
        ax = abs(t)
        x = cx + t * half_w
        # Curvatura facial em Y (acompanha o queixo arredondado)
        y = cy + 0.011 * (ax ** 1.8)
        # Elevação suave dos cantos do sorriso
        z_lift = corner_lift * (ax ** 2.0)
        if is_upper:
            z_center = cz + z_lift + (0.0022 if 0.15 < ax < 0.45 else 0.0) - (cupids_dip if ax < 0.08 else 0.0)
            hz_r = thickness_z * (1.0 - 0.58 * (ax ** 1.7))
        else:
            z_center = cz + z_lift - 0.0012 * (1.0 - ax * ax)
            hz_r = thickness_z * (1.0 - 0.62 * (ax ** 1.6))
        hy_r = depth_y * (1.0 - 0.55 * (ax ** 1.8))
        # Perfil losangular 4 pontos por seção
        ring = [
            (x, y - hy_r, z_center),
            (x, y, z_center + hz_r),
            (x, y + hy_r * 0.75, z_center),
            (x, y, z_center - hz_r),
        ]
        rings.append(ring)
    return bm_loft(rings, cap_bottom=True, cap_top=True)


def bm_almond_patch(cx, cy, cz, rx, rz, thick_y, s_sign, rot_z_deg, lift_outer=0.0020):
    """Cria superfície amendoada 3D facetada fina (esclera / pálpebra) acompanhando o rosto."""
    pts_2d = [
        (-rx * 1.00, -rz * 0.14),
        (-rx * 0.36, rz * 0.92),
        (rx * 0.42, rz * 0.96 + lift_outer * 0.5),
        (rx * 1.04, lift_outer),
        (rx * 0.40, -rz * 0.84),
        (-rx * 0.38, -rz * 0.88),
    ]
    if s_sign < 0:
        pts_2d = [(-px, pz) for px, pz in reversed(pts_2d)]

    rot_m = Euler((0.0, 0.0, math.radians(rot_z_deg)), "XYZ").to_matrix()
    center = Vector((cx, cy, cz))
    bm = bmesh.new()
    fv = [bm.verts.new(center + rot_m @ Vector((px, -thick_y * 0.5, pz))) for px, pz in pts_2d]
    bv = [bm.verts.new(center + rot_m @ Vector((px, thick_y * 0.5, pz))) for px, pz in pts_2d]
    bm.faces.new(fv)
    bm.faces.new(list(reversed(bv)))
    n = len(pts_2d)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((fv[i], bv[i], bv[ni], fv[ni]))
    return bm


def bm_sculpted_ribbon_arc(pts_and_sizes):
    """Cria fita arqueada contínua facetada (sobrancelha expressiva / delineado contínuo sem fendas!)."""
    rings = []
    for x, y, z, hz_r, hy_r in pts_and_sizes:
        ring = [
            (x, y - hy_r, z),
            (x, y, z + hz_r),
            (x, y + hy_r, z),
            (x, y, z - hz_r),
        ]
        rings.append(ring)
    return bm_loft(rings, cap_bottom=True, cap_top=True)


def create_rig():
    arm_data = bpy.data.armatures.new("TurboProRigData")
    rig = bpy.data.objects.new("TurboProRig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def add_bone(name, head, tail, parent=None, roll=0.0):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = roll
        if parent is not None:
            b.parent = eb[parent]
        return b

    add_bone("hips", (0.0, 0.0, 0.88), (0.0, 0.0, 1.00))
    add_bone("spine", (0.0, 0.0, 1.00), (0.0, 0.0, 1.18), "hips")
    add_bone("chest", (0.0, 0.0, 1.18), (0.0, 0.0, 1.37), "spine")
    add_bone("neck", (0.0, 0.0, 1.37), (0.0, 0.0, 1.44), "chest")
    add_bone("head", (0.0, 0.0, 1.44), (0.0, 0.0, 1.71), "neck")

    for side_n, s in (("l", 1.0), ("r", -1.0)):
        add_bone(f"shoulder.{side_n}", (s * 0.04, 0.0, 1.33), (s * 0.15, 0.0, 1.31), "chest")
        add_bone(f"upperarm.{side_n}", (s * 0.15, 0.005, 1.305), (s * 0.236, 0.016, 1.118), f"shoulder.{side_n}")
        add_bone(f"lowerarm.{side_n}", (s * 0.236, 0.016, 1.118), (s * 0.214, -0.044, 0.928), f"upperarm.{side_n}")
        add_bone(f"hand.{side_n}", (s * 0.214, -0.044, 0.928), (s * 0.194, -0.080, 0.835), f"lowerarm.{side_n}")

        add_bone(f"thigh.{side_n}", (s * 0.100, 0.0, 0.85), (s * 0.106, -0.012, 0.48), "hips")
        add_bone(f"shin.{side_n}", (s * 0.106, -0.012, 0.48), (s * 0.108, 0.004, 0.10), f"thigh.{side_n}")
        add_bone(f"foot.{side_n}", (s * 0.108, 0.004, 0.10), (s * 0.108, -0.15, 0.02), f"shin.{side_n}")

    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def build_character(rig):
    lp = LowPolyBuilder(rig)

    # Paleta Hero Low-Poly Facetada (cores ricas + brilho controlado)
    m_skin = make_mat("Pele_LP", "#EAA672", roughness=0.84, specular=0.16)
    m_skin_ear = make_mat("Pele_Orelha_LP", "#DD9561", roughness=0.86, specular=0.14)
    m_lid = make_mat("Palpebra_LP", "#D68956", roughness=0.85, specular=0.14)
    m_lip_up = make_mat("Labio_Sup_LP", "#C75A4B", roughness=0.58, specular=0.28)
    m_lip_lo = make_mat("Labio_Inf_LP", "#DE7262", roughness=0.52, specular=0.32)
    m_lip_line = make_mat("Sorriso_Linha_LP", "#7A2D25", roughness=0.80, specular=0.10, use_vcol=False)

    # 5 tons quentes harmonizados (expresso profundo -> castanho -> caramelo cobre -> mel -> dourado quente)
    m_hair_espresso = make_mat("Cabelo_Expresso_LP", "#481F0B", roughness=0.86, specular=0.14)
    m_hair_chestnut = make_mat("Cabelo_Castanho_LP", "#7A3B15", roughness=0.84, specular=0.16)
    m_hair_caramel = make_mat("Cabelo_Caramelo_LP", "#B56021", roughness=0.82, specular=0.18)
    m_hair_honey = make_mat("Cabelo_Mel_LP", "#D4903A", roughness=0.80, specular=0.20)
    m_hair_sun = make_mat("Cabelo_Sol_LP", "#E5B055", roughness=0.78, specular=0.22)

    m_brow = make_mat("Sobrancelha_LP", "#68371C", roughness=0.84, specular=0.12)
    m_sclera = make_mat("Olho_Branco_LP", "#FAF6F0", roughness=0.38, specular=0.25, use_vcol=False)
    m_iris_ring = make_mat("Iris_Borda_LP", "#4E2B14", roughness=0.28, specular=0.34, use_vcol=False)
    m_iris_glow = make_mat("Iris_Ambar_LP", "#965B28", roughness=0.26, specular=0.36, use_vcol=False)
    m_pupil = make_mat("Pupila_LP", "#140E0D", roughness=0.18, specular=0.40, use_vcol=False)
    m_catch = make_mat("Brilho_Olho_LP", "#FFFFFF", roughness=0.10, specular=0.50, use_vcol=False)
    m_lash = make_mat("Delineado_LP", "#1C110F", roughness=0.70, specular=0.15, use_vcol=False)

    m_glass_frame = make_mat("Oculos_Armacao_LP", "#CCA07C", roughness=0.26, metallic=0.24, specular=0.44)
    m_glass_lens = make_mat("Oculos_Lente_LP", "#F8ECE2", roughness=0.08, specular=0.55, alpha=0.14, use_vcol=False)
    m_gold = make_mat("Brinco_Ouro_LP", "#E4AE38", roughness=0.26, metallic=0.78, specular=0.48)

    m_red = make_mat("Polo_Vermelho_LP", "#DE2B24", roughness=0.86, specular=0.14)
    m_charcoal = make_mat("Grafite_Escuro_LP", "#34313A", roughness=0.88, specular=0.14)
    m_strap = make_mat("Cordao_Preto_LP", "#201E26", roughness=0.86, specular=0.14)
    m_pants = make_mat("Calca_Cargo_LP", "#50474B", roughness=0.90, specular=0.12)
    m_pants_pocket = make_mat("Calca_Bolso_LP", "#433B3F", roughness=0.90, specular=0.12)
    m_belt = make_mat("Cinto_Couro_LP", "#29262D", roughness=0.74, specular=0.20)
    m_metal = make_mat("Metal_Fivela_LP", "#C8C3CA", roughness=0.28, metallic=0.80, specular=0.45)
    m_watch_face = make_mat("Relogio_Visor_LP", "#1F3340", roughness=0.18, metallic=0.20, specular=0.48, use_vcol=False)
    m_shoe_upper = make_mat("Tenis_Cabedal_LP", "#3E363A", roughness=0.84, specular=0.16)
    m_shoe_trim = make_mat("Tenis_Detalhe_LP", "#2D272B", roughness=0.86, specular=0.14)
    m_shoe_cream = make_mat("Tenis_Sola_Creme_LP", "#F2EAE0", roughness=0.86, specular=0.14)
    m_shoe_sole = make_mat("Tenis_Borracha_LP", "#241F23", roughness=0.92, specular=0.10)

    m_badge, m_polo = build_textures()

    def torso_weight(co):
        z = co.z
        w_sp = smoothstep(0.90, 1.04, z)
        w_ch = smoothstep(1.12, 1.26, z)
        return {"hips": 1.0 - w_sp, "spine": w_sp * (1.0 - w_ch), "chest": w_sp * w_ch}

    def neck_weight(co):
        w_h = smoothstep(1.40, 1.45, co.z)
        w_n = smoothstep(1.35, 1.40, co.z)
        return {"chest": 1.0 - w_n, "neck": w_n * (1.0 - w_h), "head": w_h}

    # =========================================================================
    # 1. PESCOÇO, CABEÇA FEMININA ESCULPIDA (12 FACES), ROSTO HERO E SORRISO
    # =========================================================================
    hz = -0.022
    neck_rings = [
        ring_poly(0.0, 0.005, 1.348, 0.056, 0.052, 10),
        ring_poly(0.0, 0.004, 1.376, 0.047, 0.046, 10),
        ring_poly(0.0, 0.003, 1.404, 0.042, 0.043, 10),
        ring_poly(0.0, 0.002, 1.430, 0.042, 0.043, 10),
        ring_poly(0.0, 0.002, 1.456, 0.043, 0.044, 10),
    ]
    lp.add_mesh("Pescoco", bm_loft(neck_rings), m_skin, weight_fn=neck_weight, shade_tag="neck")

    # Cabeça estilizada feminina de 12 segmentos: queixo delicado em V suave, maçãs esculpidas, testa proporcional
    head_rings = [
        ring_poly(0.0, -0.022, 1.470 + hz, 0.024, 0.034, 12, front_push=0.005),
        ring_poly(0.0, -0.012, 1.498 + hz, 0.058, 0.072, 12, front_push=0.010),
        ring_poly(0.0, -0.005, 1.536 + hz, 0.088, 0.098, 12, front_push=0.009, cheek_push=0.06),
        ring_poly(0.0, -0.001, 1.576 + hz, 0.100, 0.108, 12, front_push=0.006, cheek_push=0.07),
        ring_poly(0.0, 0.003, 1.622 + hz, 0.098, 0.112, 12, front_push=0.003),
        ring_poly(0.0, 0.008, 1.672 + hz, 0.090, 0.108, 12),
        ring_poly(0.0, 0.014, 1.712 + hz, 0.056, 0.068, 12),
    ]
    lp.add_mesh("Cabeca", bm_loft(head_rings), m_skin, bone="head", shade_tag="face")

    # Nariz esculpido multi-plano (ponte delicada + ponta suave + base sombreada)
    bm_nose = bmesh.new()
    n_bridge_t = bm_nose.verts.new(Vector((0.0, -0.108, 1.608 + hz)))
    n_bridge_m = bm_nose.verts.new(Vector((0.0, -0.117, 1.584 + hz)))
    n_tip = bm_nose.verts.new(Vector((0.0, -0.128, 1.564 + hz)))
    n_bot = bm_nose.verts.new(Vector((0.0, -0.112, 1.553 + hz)))
    n_ml = bm_nose.verts.new(Vector((0.008, -0.107, 1.586 + hz)))
    n_mr = bm_nose.verts.new(Vector((-0.008, -0.107, 1.586 + hz)))
    n_al = bm_nose.verts.new(Vector((0.0155, -0.109, 1.558 + hz)))
    n_ar = bm_nose.verts.new(Vector((-0.0155, -0.109, 1.558 + hz)))
    bm_nose.faces.new((n_bridge_t, n_ml, n_bridge_m))
    bm_nose.faces.new((n_bridge_t, n_bridge_m, n_mr))
    bm_nose.faces.new((n_bridge_m, n_ml, n_al, n_tip))
    bm_nose.faces.new((n_bridge_m, n_tip, n_ar, n_mr))
    bm_nose.faces.new((n_tip, n_al, n_bot))
    bm_nose.faces.new((n_tip, n_bot, n_ar))
    lp.add_mesh("Nariz", bm_nose, m_skin, bone="head", shade_tag="face", cast_ao=False)

    # Orelhas + argolas douradas limpas (sem colisão com hastes dos óculos)
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        lp.add_mesh(
            f"Orelha_{side_n}",
            bm_box((s * 0.098, 0.006, 1.566 + hz), (0.016, 0.024, 0.042), (0.0, s * 0.14, -s * 0.18), 0.24),
            m_skin_ear,
            bone="head",
            shade_tag="skin",
        )
        lp.add_mesh(
            f"Brinco_{side_n}",
            bm_polygonal_ring((s * 0.104, -0.004, 1.520 + hz), 0.025, 0.0042, major_seg=12, minor_seg=5, rot_euler=(0.0, 0.0, s * math.radians(72))),
            m_gold,
            bone="head",
            shade_tag="default",
            cast_ao=False,
        )

    # Olhos expressivos amendoados + pálpebra + delineado gatinho + íris 2 tons + brilho duplo + sobrancelhas arqueadas
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        ex, ey, ez = s * 0.039, -0.105, 1.588 + hz
        rot_z = -s * 16.0
        rot_eye = (0.0, 0.0, math.radians(rot_z))

        # Pálpebra superior sutil integrando o olho ao rosto
        lp.add_mesh(
            f"Palpebra_{side_n}",
            bm_box((ex + s * 0.001, ey - 0.0020, ez + 0.0115), (0.040, 0.009, 0.0065), (math.radians(8), s * math.radians(-5), math.radians(rot_z)), 0.22),
            m_lid,
            bone="head",
            shade_tag="face",
            cast_ao=False,
        )
        # Esclera amendoada
        lp.add_mesh(
            f"Olho_Esclera_{side_n}",
            bm_almond_patch(ex, ey - 0.0018, ez, 0.0195, 0.0108, 0.0045, s, rot_z),
            m_sclera,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        # Íris âmbar em dois tons (anel limbal escuro + centro âmbar quente)
        ix = ex * 0.96
        lp.add_mesh(
            f"Olho_Iris_Borda_{side_n}",
            bm_almond_patch(ix, ey - 0.0046, ez - 0.0004, 0.0104, 0.0098, 0.0026, s, rot_z, lift_outer=0.0),
            m_iris_ring,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        lp.add_mesh(
            f"Olho_Iris_Centro_{side_n}",
            bm_almond_patch(ix, ey - 0.0058, ez - 0.0008, 0.0080, 0.0076, 0.0022, s, rot_z, lift_outer=0.0),
            m_iris_glow,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        lp.add_mesh(
            f"Olho_Pupila_{side_n}",
            bm_box((ix, ey - 0.0070, ez - 0.0005), (0.0092, 0.0022, 0.0092), rot_eye, 0.28),
            m_pupil,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        # Brilho duplo vivo nos olhos!
        lp.add_mesh(
            f"Olho_Brilho_A_{side_n}",
            bm_box((ix + 0.0040, ey - 0.0084, ez + 0.0038), (0.0046, 0.0016, 0.0046), rot_eye, 0.18),
            m_catch,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        lp.add_mesh(
            f"Olho_Brilho_B_{side_n}",
            bm_box((ix - 0.0034, ey - 0.0084, ez - 0.0034), (0.0024, 0.0015, 0.0024), rot_eye, 0.15),
            m_catch,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        # Delineado superior contínuo arqueado com pontinha gatinho elegante (zero fendas!)
        lash_pts = [
            (s * 0.020, -0.1078, ez + 0.0015, 0.0014, 0.0028),
            (s * 0.031, -0.1112, ez + 0.0094, 0.0024, 0.0034),
            (s * 0.044, -0.1098, ez + 0.0108, 0.0026, 0.0035),
            (s * 0.056, -0.1046, ez + 0.0082, 0.0022, 0.0032),
            (s * 0.063, -0.0998, ez + 0.0105, 0.0012, 0.0024),
        ]
        if s < 0:
            lash_pts = list(reversed(lash_pts))
        lp.add_mesh(
            f"Olho_Delineado_{side_n}",
            bm_sculpted_ribbon_arc(lash_pts),
            m_lash,
            bone="head",
            shade_tag="unshaded",
            cast_ao=False,
        )
        # Sobrancelha arqueada contínua esculpida (expressiva, limpa e sem degraus!)
        brow_pts = [
            (s * 0.017, -0.1105, 1.615 + hz, 0.0038, 0.0038),
            (s * 0.032, -0.1120, 1.619 + hz, 0.0040, 0.0040),
            (s * 0.049, -0.1075, 1.623 + hz, 0.0034, 0.0038),
            (s * 0.063, -0.0995, 1.619 + hz, 0.0025, 0.0034),
            (s * 0.073, -0.0915, 1.612 + hz, 0.0014, 0.0026),
        ]
        if s < 0:
            brow_pts = list(reversed(brow_pts))
        lp.add_mesh(
            f"Sobrancelha_{side_n}",
            bm_sculpted_ribbon_arc(brow_pts),
            m_brow,
            bone="head",
            shade_tag="hair",
            cast_ao=False,
        )

    # Sorriso confiante e simpático esculpido (arco de cupido + cantos erguidos + linha de sorriso sutil)
    lp.add_mesh(
        "Labio_Sup",
        bm_curved_smile_lip(0.0, -0.1055, 1.5245 + hz, 0.0275, 0.0050, 0.0068, corner_lift=0.0048, cupids_dip=0.0014, is_upper=True),
        m_lip_up,
        bone="head",
        shade_tag="lip",
        cast_ao=False,
    )
    lp.add_mesh(
        "Labio_Inf",
        bm_curved_smile_lip(0.0, -0.1050, 1.5175 + hz, 0.0255, 0.0058, 0.0074, corner_lift=0.0054, is_upper=False),
        m_lip_lo,
        bone="head",
        shade_tag="lip",
        cast_ao=False,
    )
    lp.add_mesh(
        "Sorriso_Linha",
        bm_curved_smile_lip(0.0, -0.1072, 1.5210 + hz, 0.0285, 0.0016, 0.0042, corner_lift=0.0056, is_upper=False),
        m_lip_line,
        bone="head",
        shade_tag="unshaded",
        cast_ao=False,
    )

    # Óculos elegantes estilo cat-eye/hexagonal translúcido com hastes passando acima das orelhas (zero choque com brincos!)
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        bm_f, bm_l = bm_glasses_rim(s * 0.044, -0.124, 1.587 + hz, 0.0345, 0.0250, 0.0033, s)
        lp.add_mesh(f"Oculos_Aro_{side_n}", bm_f, m_glass_frame, bone="head", shade_tag="default", cast_ao=False)
        lp.add_mesh(f"Oculos_Lente_{side_n}", bm_l, m_glass_lens, bone="head", shade_tag="unshaded", cast_ao=False)
        lp.add_mesh(
            f"Oculos_Haste_{side_n}",
            bm_faceted_tube_path(
                [
                    ((s * 0.078, -0.114, 1.599 + hz), 0.0028),
                    ((s * 0.098, -0.042, 1.594 + hz), 0.0025),
                    ((s * 0.100, 0.012, 1.586 + hz), 0.0023),
                    ((s * 0.095, 0.034, 1.568 + hz), 0.0021),
                ],
                n_sides=4,
            ),
            m_glass_frame,
            bone="head",
            shade_tag="default",
            cast_ao=False,
        )
    lp.add_mesh(
        "Oculos_Ponte",
        bm_faceted_limb((-0.012, -0.125, 1.594 + hz), (0.012, -0.125, 1.594 + hz), 0.0028, 0.0028, n_sides=4, n_rings=1),
        m_glass_frame,
        bone="head",
        shade_tag="default",
        cast_ao=False,
    )

    # =========================================================================
    # 2. CABELO CACHEADO VOLUMOSO HERO (COROA ESCULPIDA + 3 CAMADAS DE MECHAS LARGAS)
    # =========================================================================
    # Miolo traseiro e topo da coroa (sem nunca cobrir o rosto nem deixar falhas no topo!)
    hair_crown_rings = [
        ring_poly(0.0, 0.076, 1.485 + hz, 0.092, 0.056, 10),
        ring_poly(0.0, 0.064, 1.575 + hz, 0.108, 0.082, 10),
        ring_poly(0.0, 0.036, 1.658 + hz, 0.108, 0.104, 10),
        ring_poly(0.0, 0.018, 1.704 + hz, 0.096, 0.102, 10),
        ring_poly(0.0, 0.022, 1.730 + hz, 0.064, 0.074, 10),
    ]
    lp.add_mesh("Cabelo_Coroa_Base", bm_loft(hair_crown_rings), m_hair_chestnut, bone="head", shade_tag="hair")

    # Cada mecha: (control_pts, amp_x, amp_y, waves, phase, w_base, d_base, material)
    lock_specs = [
        # --- FRANJA DIVIDIDA + ONDAS DA COROA EMOLDURANDO A TESTA (cobre 100% da linha frontal sem mancha marrom!) ---
        ([(0.008, -0.020, 1.744), (-0.032, -0.098, 1.706), (-0.112, -0.086, 1.608)], 0.014, 0.009, 1.6, 0.4, 0.042, 0.020, m_hair_honey),
        ([(-0.018, -0.018, 1.748), (0.042, -0.104, 1.704), (0.126, -0.076, 1.584)], 0.015, 0.010, 1.8, 1.8, 0.042, 0.020, m_hair_sun),
        ([(-0.004, -0.010, 1.752), (-0.084, -0.096, 1.686), (-0.140, -0.060, 1.564)], 0.016, 0.010, 2.0, 2.3, 0.038, 0.019, m_hair_sun),
        ([(0.016, -0.008, 1.750), (0.088, -0.092, 1.682), (0.148, -0.046, 1.532)], 0.016, 0.011, 2.1, 0.8, 0.039, 0.019, m_hair_caramel),
        ([(-0.032, 0.012, 1.754), (-0.126, -0.056, 1.672), (-0.172, -0.018, 1.472)], 0.018, 0.012, 2.4, 1.3, 0.038, 0.020, m_hair_caramel),
        ([(0.028, 0.012, 1.754), (0.126, -0.050, 1.668), (0.174, -0.012, 1.468)], 0.018, 0.012, 2.4, 2.7, 0.038, 0.020, m_hair_honey),
        # Cristas centrais no topo da cabeça para silhueta cheia e natural
        ([(-0.015, 0.016, 1.758), (-0.092, 0.024, 1.730), (-0.176, 0.030, 1.530)], 0.017, 0.011, 2.2, 0.5, 0.040, 0.020, m_hair_caramel),
        ([(0.015, 0.016, 1.758), (0.094, 0.024, 1.728), (0.178, 0.032, 1.526)], 0.017, 0.011, 2.2, 2.0, 0.040, 0.020, m_hair_honey),
        ([(0.000, 0.028, 1.762), (-0.042, 0.072, 1.732), (-0.118, 0.122, 1.525)], 0.017, 0.011, 2.1, 1.1, 0.040, 0.020, m_hair_sun),
        ([(0.008, 0.028, 1.762), (0.052, 0.074, 1.730), (0.124, 0.126, 1.520)], 0.017, 0.011, 2.1, 2.6, 0.040, 0.020, m_hair_caramel),

        # --- CAMADA INTERNA DE SOMBRA PROFUNDA (expresso + castanho atrás das orelhas/pescoço) ---
        ([(-0.104, 0.026, 1.620), (-0.132, 0.028, 1.500), (-0.138, 0.014, 1.384)], 0.015, 0.010, 2.3, 0.6, 0.034, 0.018, m_hair_espresso),
        ([(0.104, 0.026, 1.620), (0.132, 0.028, 1.500), (0.138, 0.014, 1.384)], 0.015, 0.010, 2.3, 2.1, 0.034, 0.018, m_hair_espresso),
        ([(-0.112, 0.064, 1.610), (-0.145, 0.088, 1.485), (-0.142, 0.082, 1.360)], 0.016, 0.011, 2.4, 1.4, 0.036, 0.019, m_hair_espresso),
        ([(0.112, 0.064, 1.610), (0.145, 0.088, 1.485), (0.142, 0.082, 1.360)], 0.016, 0.011, 2.4, 2.9, 0.036, 0.019, m_hair_espresso),
        ([(-0.068, 0.095, 1.585), (-0.088, 0.135, 1.470), (-0.084, 0.135, 1.352)], 0.015, 0.011, 2.2, 0.9, 0.036, 0.019, m_hair_espresso),
        ([(0.068, 0.095, 1.585), (0.088, 0.135, 1.470), (0.084, 0.135, 1.352)], 0.015, 0.011, 2.2, 2.3, 0.036, 0.019, m_hair_espresso),
        ([(0.000, 0.102, 1.585), (0.000, 0.146, 1.470), (0.000, 0.148, 1.346)], 0.015, 0.011, 2.2, 1.7, 0.038, 0.019, m_hair_espresso),

        # --- CAMADA MÉDIA VOLUMOSA (moldura lateral cheia com pontas orgânicas desencontradas) ---
        ([(-0.108, -0.025, 1.685), (-0.168, -0.026, 1.545), (-0.174, -0.020, 1.394)], 0.018, 0.012, 2.5, 0.4, 0.036, 0.019, m_hair_caramel),
        ([(0.108, -0.025, 1.685), (0.168, -0.026, 1.545), (0.174, -0.020, 1.404)], 0.018, 0.012, 2.5, 1.9, 0.036, 0.019, m_hair_caramel),
        ([(-0.120, 0.008, 1.678), (-0.194, 0.018, 1.525), (-0.198, 0.024, 1.364)], 0.020, 0.013, 2.7, 1.2, 0.038, 0.020, m_hair_honey),
        ([(0.120, 0.008, 1.678), (0.194, 0.018, 1.525), (0.198, 0.024, 1.376)], 0.020, 0.013, 2.7, 2.6, 0.038, 0.020, m_hair_chestnut),
        ([(-0.122, 0.048, 1.682), (-0.200, 0.068, 1.520), (-0.194, 0.072, 1.352)], 0.020, 0.013, 2.7, 2.2, 0.039, 0.020, m_hair_chestnut),
        ([(0.122, 0.048, 1.682), (0.200, 0.068, 1.520), (0.194, 0.072, 1.366)], 0.020, 0.013, 2.7, 0.7, 0.039, 0.020, m_hair_honey),
        ([(-0.106, 0.086, 1.695), (-0.178, 0.128, 1.525), (-0.170, 0.136, 1.344)], 0.019, 0.013, 2.7, 1.5, 0.040, 0.021, m_hair_caramel),
        ([(0.106, 0.086, 1.695), (0.178, 0.128, 1.525), (0.170, 0.136, 1.356)], 0.019, 0.013, 2.7, 0.1, 0.040, 0.021, m_hair_caramel),

        # --- COSTAS VOLUMOSAS EM CASCATA (cheio em 360 graus com pontas leves e naturais!) ---
        ([(-0.076, 0.108, 1.718), (-0.134, 0.174, 1.538), (-0.126, 0.180, 1.340)], 0.019, 0.013, 2.8, 0.8, 0.040, 0.021, m_hair_honey),
        ([(0.076, 0.108, 1.718), (0.134, 0.174, 1.538), (0.126, 0.180, 1.358)], 0.019, 0.013, 2.8, 2.3, 0.040, 0.021, m_hair_chestnut),
        ([(-0.038, 0.118, 1.732), (-0.072, 0.194, 1.545), (-0.068, 0.198, 1.362)], 0.019, 0.013, 2.8, 1.9, 0.041, 0.021, m_hair_caramel),
        ([(0.038, 0.118, 1.732), (0.072, 0.194, 1.545), (0.068, 0.198, 1.338)], 0.019, 0.013, 2.8, 0.4, 0.041, 0.021, m_hair_caramel),
        ([(0.000, 0.122, 1.736), (0.000, 0.204, 1.548), (0.000, 0.206, 1.348)], 0.018, 0.013, 2.8, 1.2, 0.042, 0.021, m_hair_chestnut),

        # --- CAMADA EXTERNA DE LUZ DOURADA (mechas-chave iluminadas que dão carisma de protagonista!) ---
        ([(-0.116, -0.012, 1.668), (-0.184, -0.004, 1.535), (-0.184, 0.000, 1.425)], 0.018, 0.012, 2.3, 2.8, 0.030, 0.015, m_hair_sun),
        ([(0.116, -0.012, 1.668), (0.184, -0.004, 1.535), (0.184, 0.000, 1.425)], 0.018, 0.012, 2.3, 1.1, 0.030, 0.015, m_hair_sun),
        ([(-0.088, 0.078, 1.724), (-0.158, 0.120, 1.572), (-0.160, 0.122, 1.430)], 0.018, 0.012, 2.3, 0.2, 0.031, 0.016, m_hair_sun),
        ([(0.088, 0.078, 1.724), (0.158, 0.120, 1.572), (0.160, 0.122, 1.430)], 0.018, 0.012, 2.3, 1.8, 0.031, 0.016, m_hair_honey),
        ([(0.000, 0.090, 1.748), (0.014, 0.175, 1.600), (0.018, 0.194, 1.445)], 0.017, 0.012, 2.2, 2.5, 0.032, 0.016, m_hair_sun),
    ]
    for idx, (ctrl_pts, ax, ay, wv, ph, wb, db, mat_c) in enumerate(lock_specs):
        adj = [(p[0], p[1], p[2] + hz) for p in ctrl_pts]
        lp.add_mesh(f"Cacho_{idx}", bm_sculpted_lock(adj, ax, ay, wv, ph, wb, db), mat_c, bone="head", shade_tag="hair")

    # =========================================================================
    # 3. TRONCO FEMININO FACETADO + GOLA POLO LIMPA + CRACHÁ TURBO PRO
    # =========================================================================
    polo_rings = [
        ring_poly(0.0, 0.006, 0.905, 0.148, 0.102, 12),
        ring_poly(0.0, 0.005, 0.995, 0.124, 0.094, 12),
        ring_poly(0.0, 0.003, 1.095, 0.142, 0.106, 12, front_push=0.015),
        ring_poly(0.0, 0.001, 1.195, 0.158, 0.114, 12, front_push=0.032),
        ring_poly(0.0, 0.003, 1.295, 0.160, 0.104, 12, front_push=0.014),
        ring_poly(0.0, 0.005, 1.362, 0.145, 0.086, 12),
        ring_poly(0.0, 0.006, 1.385, 0.066, 0.060, 12),
    ]
    lp.add_mesh("Polo_Torso", bm_loft(polo_rings, cyl_uv=True), m_polo, weight_fn=torso_weight, shade_tag="cloth_red")

    # Decote V em pele limpo (zero z-fighting)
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
    lp.add_mesh("Decote_Pele", bm_vneck, m_skin, bone="chest", shade_tag="skin")

    # Gola polo dobrada grafite (arco traseiro aberto na frente + lapelas esculpidas)
    bm_cback = bmesh.new()
    c_segs = 7
    cb_bot, cb_top, cb_in_b, cb_in_t = [], [], [], []
    for i in range(c_segs + 1):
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
    lp.add_mesh("Gola_Traseira", bm_cback, m_charcoal, bone="chest", shade_tag="default")

    for side_n, s in (("L", 1.0), ("R", -1.0)):
        bm_lap = bmesh.new()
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
        lp.add_mesh(f"Gola_Lapela_{side_n}", bm_lap, m_charcoal, bone="chest", shade_tag="default")

    # Cordão preto + clipe metálico + crachá Turbo Pro em alta definição
    for side_n, s in (("L", 1.0), ("R", -1.0)):
        p_t = (s * 0.042, -0.088, 1.356)
        p_m = (s * 0.024, -0.144, 1.215)
        p_b = (0.0, -0.133, 1.116)
        lp.add_mesh(f"Cracha_Cordao_A_{side_n}", bm_faceted_limb(p_t, p_m, 0.0046, 0.0046, n_sides=4, n_rings=2), m_strap, weight_fn=torso_weight)
        lp.add_mesh(f"Cracha_Cordao_B_{side_n}", bm_faceted_limb(p_m, p_b, 0.0046, 0.0046, n_sides=4, n_rings=2), m_strap, weight_fn=torso_weight)
    lp.add_mesh("Cracha_Clipe", bm_box((0.0, -0.131, 1.112), (0.022, 0.013, 0.020), bevel=0.12), m_metal, bone="spine")
    lp.add_mesh("Cracha_Corpo", bm_box((0.0, -0.129, 1.046), (0.068, 0.013, 0.106), bevel=0.06), m_charcoal, bone="spine")
    lp.add_mesh(
        "Cracha_Frente",
        bm_uv_quad(((-0.030, -0.1365, 1.095), (0.030, -0.1365, 1.095), (0.030, -0.1365, 0.997), (-0.030, -0.1365, 0.997))),
        m_badge,
        bone="spine",
        cast_ao=False,
    )

    # =========================================================================
    # 4. BRAÇOS CONTÍNUOS FACETADOS, MANGAS, RELÓGIO ESPORTIVO E MÃOS ESCULPIDAS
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

        lp.add_mesh(
            f"Manga_{side_n}",
            bm_faceted_tube_path([(p_sh_in, 0.044), (p_sh, 0.054), (p_sh.lerp(p_sl, 0.55), 0.051), (p_sl, 0.049)], n_sides=8),
            m_red,
            bone=b_up,
            shade_tag="cloth_red",
        )
        p_cuff_0 = p_sl.lerp(p_sh, 0.16)
        p_cuff_1 = p_sl + (p_sl - p_sh).normalized() * 0.022
        lp.add_mesh(f"Manga_Barra_{side_n}", bm_faceted_limb(p_cuff_0, p_cuff_1, 0.051, 0.050, n_sides=8, n_rings=1), m_charcoal, bone=b_up)

        arm_path = [
            (p_sh.lerp(p_sl, 0.72), 0.043),
            (p_sl, 0.042),
            (p_sl.lerp(p_el, 0.55), 0.040),
            (p_el, 0.038),
            (p_el.lerp(p_wr, 0.35), 0.036),
            (p_el.lerp(p_wr, 0.70), 0.033),
            (p_wr, 0.029),
        ]
        lp.add_mesh(f"Braco_Continuo_{side_n}", bm_faceted_tube_path(arm_path, n_sides=7, phase=0.2), m_skin, weight_fn=arm_weight, shade_tag="skin")

        # Pulseira esportiva + relógio cronômetro no pulso esquerdo (toque de técnica Turbo Pro!)
        p_wb0 = p_wr.lerp(p_el, 0.17)
        p_wb1 = p_wr.lerp(p_el, -0.04)
        lp.add_mesh(f"Pulseira_{side_n}", bm_faceted_limb(p_wb0, p_wb1, 0.034, 0.033, n_sides=8, n_rings=1), m_belt, bone=b_ha)
        if side_n == "l":
            p_wm = p_wb0.lerp(p_wb1, 0.5) + Vector((0.028, -0.008, 0.0))
            lp.add_mesh("Relogio_Caixa", bm_box(p_wm, (0.012, 0.030, 0.034), (0.0, math.radians(-8), math.radians(16)), 0.18), m_metal, bone=b_ha)
            lp.add_mesh("Relogio_Visor", bm_box(p_wm + Vector((0.0045, -0.001, 0.0)), (0.006, 0.022, 0.026), (0.0, math.radians(-8), math.radians(16)), 0.12), m_watch_face, bone=b_ha, shade_tag="unshaded", cast_ao=False)

        # Mão estilizada com palma, bloco de dedos esculpido + indicador destacado + polegar
        p_palm = p_wr + Vector((-s * 0.010, -0.018, -0.043))
        p_fing = p_palm + Vector((-s * 0.013, -0.011, -0.045))
        lp.add_mesh(f"Mao_Palma_{side_n}", bm_box(p_palm, (0.027, 0.052, 0.058), (math.radians(-15), s * math.radians(-10), 0), 0.14), m_skin, bone=b_ha, shade_tag="skin")
        lp.add_mesh(f"Mao_Dedos_{side_n}", bm_box(p_fing, (0.020, 0.042, 0.048), (math.radians(-6), s * math.radians(-20), 0), 0.16), m_skin, bone=b_ha, shade_tag="skin")
        p_th0 = p_palm + Vector((-s * 0.009, -0.025, 0.008))
        p_th1 = p_palm + Vector((-s * 0.021, -0.044, -0.028))
        lp.add_mesh(f"Mao_Polegar_{side_n}", bm_faceted_limb(p_th0, p_th1, 0.0102, 0.0072, n_sides=5, n_rings=2), m_skin, bone=b_ha, shade_tag="skin")

    # =========================================================================
    # 5. CINTO, CALÇA CARGO FACETADA COM DETALHES E TÊNIS ESPORTIVO EM CAMADAS
    # =========================================================================
    belt_rings = [
        ring_poly(0.0, 0.006, 0.870, 0.156, 0.109, 12),
        ring_poly(0.0, 0.006, 0.916, 0.155, 0.108, 12),
    ]
    lp.add_mesh("Cinto", bm_loft(belt_rings), m_belt, bone="hips")
    lp.add_mesh("Cinto_Fivela", bm_box((0.0, -0.112, 0.893), (0.056, 0.016, 0.046), bevel=0.10), m_metal, bone="hips")
    lp.add_mesh("Cinto_Fivela_Miolo", bm_box((0.0, -0.116, 0.893), (0.034, 0.012, 0.028)), m_belt, bone="hips")
    lp.add_mesh("Cinto_Fivela_Pino", bm_box((-0.006, -0.120, 0.893), (0.022, 0.006, 0.007)), m_metal, bone="hips", cast_ao=False)
    for ang_deg in (-135, -52, 52, 135):
        ar = math.radians(ang_deg)
        lx = 0.154 * math.sin(ar)
        ly = 0.006 - 0.108 * math.cos(ar)
        lp.add_mesh(f"Passante_{ang_deg}", bm_box((lx, ly, 0.893), (0.018, 0.016, 0.054), (0, 0, -ar)), m_pants_pocket, bone="hips", shade_tag="pants")

    hip_rings = [
        ring_poly(0.0, 0.008, 0.740, 0.146, 0.104, 12),
        ring_poly(0.0, 0.008, 0.805, 0.168, 0.115, 12),
        ring_poly(0.0, 0.006, 0.875, 0.154, 0.108, 12),
    ]
    lp.add_mesh("Calca_Quadril", bm_loft(hip_rings), m_pants, bone="hips", shade_tag="pants")

    for side_n, s in (("l", 1.0), ("r", -1.0)):
        lp.add_mesh(
            f"Calca_Bolso_Tras_{side_n}",
            bm_box((s * 0.068, 0.113, 0.802), (0.080, 0.010, 0.084), (math.radians(-6), 0, s * math.radians(14))),
            m_pants_pocket,
            bone="hips",
            shade_tag="pants",
        )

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
        lp.add_mesh(f"Calca_Perna_{side_n}", bm_loft(leg_rings), m_pants, weight_fn=leg_weight, shade_tag="pants")

        # Bolso cargo com aba inclinada + botão metálico sutil
        lp.add_mesh(f"Bolso_Cargo_{side_n}", bm_box((s * 0.184, 0.000, 0.575), (0.032, 0.098, 0.132)), m_pants_pocket, bone=b_th, shade_tag="pants")
        lp.add_mesh(f"Bolso_Cargo_Aba_{side_n}", bm_box((s * 0.189, 0.000, 0.626), (0.035, 0.104, 0.034), (0, s * math.radians(-6), 0)), m_pants, bone=b_th, shade_tag="pants")
        lp.add_mesh(f"Bolso_Cargo_Botao_{side_n}", bm_box((s * 0.207, 0.000, 0.618), (0.005, 0.012, 0.012)), m_metal, bone=b_th, cast_ao=False)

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

        # Detalhes esportivos do tênis (lingueta/cadarço + calcanhar + faixa vermelha)
        lp.add_mesh(f"Tenis_Cadarco_{side_n}", bm_box((fx, -0.088, 0.082), (0.048, 0.044, 0.018), (math.radians(32), 0, 0)), m_shoe_trim, bone=b_ft)
        lp.add_mesh(f"Tenis_Faixa_Red_{side_n}", bm_box((fx + s * 0.058, -0.044, 0.055), (0.012, 0.094, 0.017), (math.radians(-9), 0, 0)), m_red, bone=b_ft, shade_tag="cloth_red")

    # =========================================================================
    # 6. PASSE DE SOMBREAMENTO HERO (AO BVH REAL + LUZ ESTILIZADA + BLUSH)
    # =========================================================================
    bake_stylized_shading(lp, hz=hz)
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

    # Idle_A: respiração natural + olhar simpático atento ao balcão + micro-transferência de peso
    idle = bpy.data.actions.new("Idle_A")
    rig.animation_data.action = idle
    for frame in range(0, 181, 6):
        sec = frame / 30.0
        phase = math.tau * sec / 6.0
        breath = (1.0 - math.cos(2.0 * phase)) * 0.5
        glance = math.sin(phase) * (abs(math.sin(phase)) ** 1.6)
        sway = math.sin(phase)
        angles = {
            "spine": (1.0 * breath, 1.2 * sway, 0.8 * sway),
            "chest": (-1.6 * breath, 2.0 * glance, -0.5 * sway),
            "neck": (0.4 * breath, 2.2 * glance, 0.0),
            "head": (1.8 * breath, 8.5 * glance, -3.2 * glance),
            "upperarm.l": (-1.8 * breath, 0.0, 1.2 * sway),
            "upperarm.r": (-1.8 * breath, 0.0, -1.2 * sway),
            "lowerarm.l": (-2.4 * breath, 0.0, 0.0),
            "lowerarm.r": (-2.4 * breath, 0.0, 0.0),
        }
        for bname, rot in angles.items():
            joint = poses[bname]
            joint.rotation_mode = "XYZ"
            joint.rotation_euler = tuple(math.radians(a) for a in rot)
            joint.keyframe_insert(data_path="rotation_euler", frame=frame)
    _push_nla_action(rig, "Idle_A", "TurboPro_Idle_A")

    # Interact: inclinação acolhedora + aceno amigável com a mão direita
    interact = bpy.data.actions.new("Interact")
    rig.animation_data.action = interact
    end_f = 36
    for frame in range(0, end_f + 1, 3):
        t = frame / end_f
        bell = math.sin(math.pi * t) ** 1.25
        wave = math.sin(3.0 * math.pi * t) * bell
        angles = {
            "spine": (2.5 * bell, -1.8 * bell, 0.0),
            "chest": (3.2 * bell, -3.8 * bell, 0.0),
            "neck": (2.0 * bell, -2.0 * bell, 0.0),
            "head": (7.5 * bell, -4.5 * bell, 3.8 * wave),
            "upperarm.l": (-2.2 * bell, 0.0, 1.5 * bell),
            "upperarm.r": (-40.0 * bell, -8.0 * bell, 18.0 * bell + 5.0 * wave),
            "lowerarm.r": (-48.0 * bell, 0.0, -14.0 * wave),
            "hand.r": (6.0 * bell, 0.0, 16.0 * wave),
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
    print(f"Turbo Pro Hero Low-Poly exportada: {len(parts)} peças, {total_polys} polígonos, {len(rig.data.bones)} ossos.")


if __name__ == "__main__":
    main()
