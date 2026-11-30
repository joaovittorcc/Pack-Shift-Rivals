"""PRÉVIA (etapa 1 de 2): correção da cabeça da malha base da vendedora (Tripo).

Aproveita a malha base e troca só o que veio defeituoso: óculos fundidos, rosto sem olhos,
boca em bico e argolas de cabelo na testa. Cores aqui são um teste por vértice, não a textura final.

Uso:
  blender -b --factory-startup --python assets/blender/vendedora_tripo_head.py -- \
    --source exports/previews/vendedora_ref/vendedora_base.glb \
    --output exports/previews/vendedora_ref/cabeca_teste.glb
"""

import argparse
import importlib.util
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("ref_lib", HERE / "build_npc_garagem_ref.py")
lib = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(lib)

HEIGHT = 1.76

# ---------------------------------------------------------------- superfície-guia do rosto (m)
XS = np.array([0.000, 0.025, 0.040, 0.055, 0.070, 0.085])
ZS = np.array([1.437, 1.448, 1.460, 1.480, 1.500, 1.520, 1.550, 1.580, 1.610, 1.640, 1.670, 1.690])
YS = -np.array([
    [122, 108, 90, 75, 60, 50],
    [131, 125, 115, 100, 80, 60],
    [134, 129, 123, 114, 95, 72],
    [143, 137, 131, 125, 108, 78],
    [148, 142, 138, 134, 122, 90],
    [149, 145, 141.5, 138, 129, 108],
    [147, 145, 143, 140, 131, 116],
    [146, 143.5, 141, 137, 128, 112],
    [147, 145, 142, 137, 127, 110],
    [145, 143, 140, 134, 123, 106],
    [139, 137, 133, 126, 114, 98],
    [132, 130, 126, 118, 105, 90],
]) / 1000.0

W_Z = [1.437, 1.448, 1.460, 1.480, 1.500, 1.520, 1.550, 1.620, 1.650, 1.690]
W_V = [0.016, 0.042, 0.054, 0.069, 0.078, 0.083, 0.084, 0.084, 0.079, 0.060]


def half_width(z):
    return np.interp(z, W_Z, W_V)


def base_y(x, z):
    ax = np.clip(np.abs(x), XS[0], XS[-1])
    z = np.clip(z, ZS[0], ZS[-1])
    cols = np.stack([np.interp(z, ZS, YS[:, i]) for i in range(len(XS))], axis=-1)
    i = np.clip(np.searchsorted(XS, ax, side="right") - 1, 0, len(XS) - 2)
    f = (ax - XS[i]) / (XS[i + 1] - XS[i])
    a = np.take_along_axis(cols, i[..., None], -1)[..., 0]
    b = np.take_along_axis(cols, (i + 1)[..., None], -1)[..., 0]
    return a + (b - a) * f


def smooth_base_y(x, z):
    """Média gaussiana da guia: remove os vincos entre pontos medidos."""
    total, weight = 0.0, 0.0
    for i in range(-3, 4):
        for j in range(-3, 4):
            w = math.exp(-(i * i + j * j) / 4.5)
            total = total + w * base_y(x + i * 0.0050, z + j * 0.0062)
            weight += w
    return total / weight


def gauss(x, z, cx, cz, sx, sz):
    return np.exp(-(((x - cx) / sx) ** 2 + ((z - cz) / sz) ** 2))


EYE_X, EYE_Z = 0.0360, 1.5765
MOUTH_Z = 1.4930


def mouth_line(x):
    t = np.clip(np.abs(x) / 0.025, 0.0, 1.0)
    return MOUTH_Z + 0.0042 * t ** 2.2


def face_y(x, z):
    """Guia + relevo: órbitas, arcada, nariz, lábios e queixo. Negativo = para a frente."""
    y = smooth_base_y(x, z)
    ax = np.abs(x)
    y = y + 0.0042 * gauss(ax, z, EYE_X, EYE_Z + 0.001, 0.019, 0.012)
    y = y - 0.0022 * gauss(ax, z, EYE_X, EYE_Z, 0.012, 0.0065)
    y = y - 0.0028 * gauss(ax, z, 0.034, 1.601, 0.026, 0.0075)
    # nariz: dorso crescente até a ponta, base curta
    t = np.clip((1.590 - z) / (1.590 - 1.524), 0.0, 1.0)
    under = np.where(z < 1.524, np.exp(-((1.524 - z) / 0.0065) ** 2), 1.0)
    over = np.where(z > 1.590, np.exp(-((z - 1.590) / 0.010) ** 2), 1.0)
    width = 0.0062 + 0.0042 * t ** 2
    y = y - (0.0030 + 0.0165 * t ** 1.6) * np.exp(-(ax / width) ** 2) * under * over
    y = y - 0.0060 * gauss(ax, z, 0.0105, 1.5245, 0.0060, 0.0055)
    # lábios
    ml = mouth_line(x)
    env = np.clip(1.0 - (ax / 0.029) ** 2, 0.0, 1.0)
    y = y - 0.0042 * env * np.exp(-((z - (ml + 0.0048)) / 0.0042) ** 2)
    y = y - 0.0050 * env * np.exp(-((z - (ml - 0.0058)) / 0.0050) ** 2)
    y = y + 0.0022 * env * np.exp(-((z - ml) / 0.0016) ** 2)
    y = y - 0.0040 * gauss(x, z, 0.0, 1.454, 0.017, 0.010)
    return y


# ---------------------------------------------------------------- pintura do rosto
def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


def cover(dist, soft=0.00055):
    """dist < 0 dentro da forma; devolve cobertura suave 0..1."""
    return np.clip(0.5 - dist / (2 * soft), 0.0, 1.0)


def blend(col, color, alpha):
    return col + (color - col) * alpha[..., None]


def paint_face(x, z):
    col = np.zeros(x.shape + (3,)) + rgb("#EDB48C")
    ax = np.abs(x)
    s = np.where(x >= 0, 1.0, -1.0)
    col = blend(col, rgb("#E5907A"), 0.38 * gauss(ax, z, 0.050, 1.535, 0.019, 0.014))
    col = blend(col, rgb("#F7C9A4"), 0.45 * gauss(x, z, 0.0, 1.640, 0.032, 0.022))
    col = blend(col, rgb("#F7C9A4"), 0.40 * gauss(x, z, 0.0, 1.552, 0.0050, 0.024))
    col = blend(col, rgb("#C98765"), 0.35 * gauss(ax, z, 0.0125, 1.548, 0.0045, 0.022))
    col = blend(col, rgb("#C27F60"), 0.55 * gauss(x, z, 0.0, 1.5160, 0.0125, 0.0032))
    col = blend(col, rgb("#8E4A36"), 0.85 * gauss(ax, z, 0.0082, 1.5192, 0.0036, 0.0019))

    # olhos
    ex = (ax - EYE_X)                      # positivo = canto externo
    w = 0.0186
    q = np.clip(ex / w, -1.0, 1.0)
    tilt = 0.17 * ex
    up = EYE_Z + tilt + 0.0098 * np.clip(1 - q ** 2, 0, 1) ** 0.62
    lo = EYE_Z + tilt - 0.0064 * np.clip(1 - q ** 2, 0, 1) ** 0.75
    in_x = cover(np.abs(ex) - w)
    shadow = gauss(ax, z, EYE_X + 0.002, EYE_Z + 0.0105, 0.019, 0.0075)
    col = blend(col, rgb("#C4805E"), 0.45 * shadow)
    sclera = cover(z - up) * cover(lo - z) * in_x
    col = blend(col, rgb("#F3EEEA"), sclera)
    col = blend(col, rgb("#CDBFBA"), sclera * np.clip(1 - (up - z) / 0.0042, 0, 1) * 0.75)
    # íris olhando para a frente (levemente para o nariz)
    ix = x - s * (EYE_X - 0.0012)
    r = np.sqrt(ix ** 2 + (z - (EYE_Z + 0.0006)) ** 2)
    col = blend(col, rgb("#27404F"), cover(r - 0.0082) * sclera)
    iris = rgb("#5C84A0") + (rgb("#9CC0D2") - rgb("#5C84A0")) * np.clip((EYE_Z - z) / 0.006, 0, 1)[..., None]
    col = col + (iris - col) * (cover(r - 0.0066) * sclera)[..., None]
    col = blend(col, rgb("#15181D"), cover(r - 0.0034) * sclera)
    spark = np.sqrt((ix - 0.0026) ** 2 + (z - (EYE_Z + 0.0034)) ** 2)
    col = blend(col, rgb("#FFFFFF"), cover(spark - 0.0018, 0.0004) * sclera)
    # delineado superior com pontinha, pálpebra inferior e vinco
    lash_w = 0.00135 + 0.0011 * np.clip((q + 1) / 2, 0, 1)
    col = blend(col, rgb("#2B1811"), cover(np.abs(z - up - 0.0006) - lash_w) * in_x)
    wing_t = np.clip((ex - w + 0.002) / 0.0085, 0, 1)
    wing_z = EYE_Z + tilt + 0.0016 + 0.0050 * wing_t
    col = blend(col, rgb("#2B1811"), cover(np.abs(z - wing_z) - 0.0017 * (1 - wing_t)) * cover(np.abs(ex - w - 0.0018) - 0.0046))
    col = blend(col, rgb("#8A5440"), 0.65 * cover(np.abs(z - lo + 0.0004) - 0.00065) * in_x * np.clip(q + 0.75, 0, 1))
    crease = EYE_Z + tilt + 0.0142 * np.clip(1 - (q * 0.92) ** 2, 0, 1) ** 0.5
    col = blend(col, rgb("#B4715A"), 0.65 * cover(np.abs(z - crease) - 0.0007) * cover(np.abs(ex) - w * 0.9, 0.002))

    # sobrancelhas
    bt = np.clip((ax - 0.0130) / (0.0640 - 0.0130), 0, 1)
    bz = 1.6000 + 0.0125 * bt - 0.0100 * bt ** 2.6 + 0.0014 * np.sin(math.pi * bt)
    thick = 0.0043 * (1 - 0.72 * bt ** 1.7) * np.clip(bt * 7 + 0.55, 0, 1)
    brow = cover(np.abs(z - bz) - thick, 0.0007) * cover(0.0130 - ax, 0.0012) * cover(ax - 0.0640, 0.0016)
    col = blend(col, rgb("#6B4222"), brow * 0.96)

    # lábios
    t = np.clip(ax / 0.0250, 0, 1)
    ml = mouth_line(x)
    top = ml + 0.0086 * np.clip(1 - t ** 2, 0, 1) ** 0.85 - 0.0024 * np.exp(-(ax / 0.0042) ** 2)
    bottom = ml - 0.0118 * np.clip(1 - t ** 2.1, 0, 1) ** 0.72
    inx = cover(ax - 0.0250, 0.0008)
    upper = cover(z - top) * cover(ml - z) * inx
    lower = cover(z - ml) * cover(bottom - z) * inx
    col = blend(col, rgb("#C4675A"), upper)
    col = blend(col, rgb("#DB8070"), lower)
    col = blend(col, rgb("#F2A795"), 0.65 * lower * gauss(x, z, 0.0, MOUTH_Z - 0.0056, 0.011, 0.0030))
    col = blend(col, rgb("#7C352B"), cover(np.abs(z - ml) - 0.00085 * (1 - 0.4 * t), 0.0005) * cover(ax - 0.0272, 0.0010))
    col = blend(col, rgb("#BE7B5E"), 0.45 * gauss(x, z, 0.0, MOUTH_Z - 0.0165, 0.013, 0.0030))

    # raiz do cabelo no alto da testa (risca no centro)
    hairline = 1.6690 - 1.9 * np.maximum(ax - 0.006, 0) ** 2 - 0.9 * np.maximum(ax - 0.05, 0) + 0.004 * np.exp(-(ax / 0.006) ** 2)
    col = blend(col, rgb("#8A5726"), cover(hairline - z, 0.0022))
    # sombra suave nas bordas e sob o queixo
    edge = np.clip((ax / half_width(z) - 0.72) / 0.28, 0, 1)
    col = blend(col, rgb("#B97456"), 0.38 * edge * cover(z - 1.655, 0.01))
    col = blend(col, rgb("#B97456"), 0.35 * np.clip((1.452 - z) / 0.014, 0, 1))
    return col


# ---------------------------------------------------------------- construção
def srgb_lin(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def vcol_material(name, rough=0.82, spec=0.12):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Specular IOR Level"].default_value = spec
    return mat


def set_point_colors(mesh, srgb):
    attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="POINT")
    data = np.ones((len(mesh.vertices), 4), dtype=np.float32)
    data[:, :3] = srgb_lin(srgb)
    attr.data.foreach_set("color", data.ravel())


def load_base(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("Icosphere"))
    mesh = obj.data
    mesh.transform(obj.matrix_world)
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    co = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
    mesh.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3).astype(np.float64)
    lo, hi = co.min(0), co.max(0)
    co -= np.array([(lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]])
    co *= HEIGHT / (hi[2] - lo[2])
    for o in list(bpy.context.scene.objects):
        if o is not obj:
            bpy.data.objects.remove(o)
    obj.name = mesh.name = "Base_Tripo"
    return obj, co


def tuck_defects(co):
    """Empurra para trás do rosto novo os óculos fundidos e as argolas de cabelo da testa."""
    x, y, z = co[:, 0].copy(), co[:, 1].copy(), co[:, 2]
    ax = np.abs(x)
    target = face_y(x, z)

    inside = (z > 1.440) & (z < 1.690) & (ax < half_width(z) - 0.001) & (y < target + 0.006) & (y > -0.215)
    side_lock = (ax > 0.064) & (y < target - 0.020) & ~((z > 1.545) & (z < 1.612))
    hit = inside & ~side_lock
    y[hit] = target[hit] + 0.007

    rim = (z > 1.545) & (z < 1.612) & (ax >= half_width(z) - 0.001) & (ax < 0.101) & (y < -0.124) & (y > -0.175)
    y[rim] = -0.108

    dome = np.interp(z, [1.690, 1.700, 1.712, 1.724, 1.736], [-0.136, -0.132, -0.120, -0.100, -0.078])
    loops = (z >= 1.690) & (z < 1.740) & (ax < 0.072) & (y < dome)
    y[loops] = dome[loops]
    co[:, 1] = y
    return co


def cavity_ao(mesh, mask, rays=14, reach=0.032):
    """Oclusão por vértice: escurece frestas entre mechas e dobras."""
    mesh.update()
    bvh = BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [list(p.vertices) for p in mesh.polygons])
    normals = [v.normal.copy() for v in mesh.vertices]
    golden = math.pi * (3.0 - math.sqrt(5.0))
    dirs = []
    for i in range(rays):
        zz = (i + 0.5) / rays
        r = math.sqrt(1.0 - zz * zz)
        dirs.append((math.cos(golden * i) * r, math.sin(golden * i) * r, zz))
    ao = np.ones(len(mesh.vertices))
    for idx in np.flatnonzero(mask):
        n = normals[idx]
        ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
        t1 = n.cross(ref).normalized()
        t2 = n.cross(t1)
        origin = mesh.vertices[idx].co + n * 0.0012
        occ = 0.0
        for dx, dy, dz in dirs:
            hit, _, _, dist = bvh.ray_cast(origin, t1 * dx + t2 * dy + n * dz, reach)
            if hit is not None:
                occ += 1.0 - dist / reach
        ao[idx] = max(0.0, 1.0 - 1.7 * occ / rays)
    return ao


def thin_vertices(mesh, limit=0.036):
    """Vértices de volumes finos (mechas): um raio para dentro sai do outro lado logo."""
    mesh.update()
    bvh = BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices], [list(p.vertices) for p in mesh.polygons])
    thin = np.zeros(len(mesh.vertices), dtype=bool)
    for v in mesh.vertices:
        if 1.285 < v.co.z < 1.43:
            n = v.normal.copy()
            hit = bvh.ray_cast(v.co - n * 0.0015, -n, limit)[0]
            thin[v.index] = hit is not None
    return thin


def hair_mask(co, thin):
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    ax = np.abs(x)
    torso_top = np.interp(ax, [0.0, 0.085, 0.100, 0.130, 0.160, 0.185, 0.210], [1.412, 1.412, 1.418, 1.418, 1.412, 1.400, 1.400])
    collar = (z <= 1.404) & (ax < 0.092) & (y < 0.045)
    return ((z > torso_top) | (thin & (z > 1.290))) & ~collar


def color_base(co, ao, hair):
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    ax = np.abs(x)
    wave = np.sin(x * 91.0) * np.sin(z * 67.0 + y * 53.0)
    col = np.zeros((len(co), 3)) + rgb("#E2E0DC")
    height = np.clip((z - 1.40) / 0.32, 0, 1)
    tone = rgb("#9A6229") + (rgb("#CF9A52") - rgb("#9A6229")) * np.clip(0.30 + 0.55 * height + 0.22 * wave, 0, 1)[:, None]
    shade = rgb("#4E2A10")
    tone = shade + (tone - shade) * np.clip(0.06 + 0.98 * ao ** 1.9, 0, 1)[:, None]
    print('AO_HAIR', np.round(np.percentile(ao[hair], [10, 50, 90]), 2))
    col[hair] = tone[hair]
    jaw = (z > 1.404) & (z < 1.668) & (ax < half_width(z) + 0.009) & (y < -0.058) & ((y > base_y(x, z) - 0.008) | (z < 1.456))
    col[jaw] = rgb("#CF9270")
    neck = (z > 1.355) & (z <= 1.455) & (ax < 0.049) & (y > -0.122) & (y < 0.022)
    col[neck] = (rgb("#C9906E") + (rgb("#E3A881") - rgb("#C9906E")) * np.clip((1.455 - z) / 0.07, 0, 1)[:, None])[neck]
    shirt = ~hair & ~neck & ~jaw & (z <= 1.42)
    col[shirt] = rgb("#D4332A")
    col[shirt & (z < 1.215)] = rgb("#2E2C33")
    col[(z > 1.205) & (z < 1.238) & shirt] = rgb("#EFE9DF")
    col[z < 0.975] = rgb("#2A272E")
    col[z < 0.925] = rgb("#554D4B")
    col[z < 0.145] = rgb("#39333A")
    col[z < 0.050] = rgb("#EDE6DA")
    return col


def build_face(mat):
    n_u, n_z = 241, 341
    z = np.linspace(1.4372, 1.6900, n_z)[:, None] * np.ones((1, n_u))
    u = np.linspace(-1.0, 1.0, n_u)[None, :] * np.ones((n_z, 1))
    x = u * half_width(z)
    y = face_y(x, z)
    # bordas mergulham para dentro da cabeça, escondendo a emenda
    y = y + 0.016 * np.clip((np.abs(u) - 0.88) / 0.12, 0, 1) ** 2
    y = y + 0.007 * np.clip((1.4415 - z) / 0.0043, 0, 1) ** 2
    y = y + 0.012 * np.clip((z - 1.678) / 0.012, 0, 1) ** 2
    verts = np.stack([x, y, z], -1).reshape(-1, 3)
    faces = []
    for r in range(n_z - 1):
        base = r * n_u
        for c in range(n_u - 1):
            faces.append((base + c, base + c + 1, base + n_u + c + 1, base + n_u + c))
    mesh = bpy.data.meshes.new("Rosto_Novo")
    mesh.from_pydata(verts.tolist(), [], faces)
    for p in mesh.polygons:
        p.use_smooth = True
    set_point_colors(mesh, paint_face(x, z).reshape(-1, 3))
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("Rosto_Novo", mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def add_piece(name, bm, mat, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def build_accessories():
    def flat(name, hex_color, rough=0.7, metal=0.0, spec=0.15, alpha=1.0):
        return lib.make_mat(name, hex_color, roughness=rough, metallic=metal, specular=spec, alpha=alpha, use_vcol=False)

    frame = flat("Oculos_Armacao", "#9AA3A8", rough=0.65, spec=0.10)
    lens = flat("Oculos_Lente", "#EAF2F4", rough=0.6, spec=0.04, alpha=0.07)
    gold = flat("Brinco_Ouro", "#E0A93A", rough=0.38, metal=0.7, spec=0.4)
    outline = [(-0.96, 0.34), (-0.72, 0.80), (-0.10, 0.96), (0.58, 1.00), (1.14, 0.92), (1.02, 0.30),
               (0.84, -0.46), (0.38, -0.90), (-0.28, -0.94), (-0.76, -0.68), (-1.00, -0.18)]
    for tag, s in (("L", 1.0), ("R", -1.0)):
        cx, cy, cz, rx, rz = s * 0.0420, -0.1655, 1.5748, 0.0345, 0.0256
        pts = [Vector((s * px * rx, 0.0, pz * rz)) for px, pz in outline]
        n = len(pts)
        curve = []
        for i in range(n):
            p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
            for k in range(5):
                f = k / 5
                p = 0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (-p0 + 3 * p1 - 3 * p2 + p3) * f ** 3)
                curve.append(Vector((cx + p.x, cy + 0.011 * (p.x / rx) ** 2, cz + p.z)))
        bm_f = bmesh.new()
        rings = []
        for i, c in enumerate(curve):
            tang = (curve[(i + 1) % len(curve)] - curve[i - 1]).normalized()
            side = tang.cross(Vector((0.0, -1.0, 0.0))).normalized()
            fwd = side.cross(tang).normalized()
            rings.append([bm_f.verts.new(c + (side * math.cos(a) + fwd * math.sin(a)) * 0.0030) for a in (k * math.tau / 8 for k in range(8))])
        for i in range(len(rings)):
            r0, r1 = rings[i], rings[(i + 1) % len(rings)]
            for k in range(8):
                bm_f.faces.new((r0[k], r0[(k + 1) % 8], r1[(k + 1) % 8], r1[k]))
        bm_l = bmesh.new()
        bm_l.faces.new([bm_l.verts.new(c + Vector((0, 0.002, 0))) for c in curve])
        add_piece(f"Oculos_Aro_{tag}", bm_f, frame, smooth=True)
        add_piece(f"Oculos_Lente_{tag}", bm_l, lens)
        temple = [((s * 0.0765, -0.1540, 1.5900), 0.0030), ((s * 0.0920, -0.1230, 1.5880), 0.0027),
                  ((s * 0.0950, -0.0850, 1.5820), 0.0024), ((s * 0.0920, -0.0600, 1.5660), 0.0022)]
        add_piece(f"Oculos_Haste_{tag}", lib.bm_faceted_tube_path(temple, n_sides=6), frame)
        add_piece(f"Argola_{tag}", lib.bm_polygonal_ring((s * 0.0915, -0.1260, 1.4985), 0.0245, 0.0036, major_seg=24,
                                                           minor_seg=8, rot_euler=(0.0, 0.0, s * math.radians(58))), gold, smooth=True)
    bridge = [((-0.0100, -0.1685, 1.5830), 0.0028), ((0.0, -0.1710, 1.5865), 0.0028), ((0.0100, -0.1685, 1.5830), 0.0028)]
    add_piece("Oculos_Ponte", lib.bm_faceted_tube_path(bridge, n_sides=6), frame)


def build_front_hair():
    """Mechas que saem da risca e substituem as argolas da testa."""
    tones = {n: lib.make_mat(f"Mecha_{n}", c, roughness=0.84, specular=0.12, use_vcol=False)
             for n, c in (("mel", "#B47C3A"), ("sol", "#C58F48"), ("caramelo", "#9F6A2C"))}
    specs = [
        ([(0.003, -0.132, 1.710), (0.030, -0.160, 1.692), (0.058, -0.164, 1.658), (0.078, -0.158, 1.612),
          (0.096, -0.146, 1.555), (0.100, -0.142, 1.495), (0.092, -0.146, 1.445)], "sol", 0.0150, 0.0),
        ([(0.004, -0.108, 1.724), (0.046, -0.146, 1.710), (0.082, -0.148, 1.670), (0.104, -0.136, 1.615),
          (0.116, -0.126, 1.550), (0.122, -0.122, 1.485), (0.114, -0.124, 1.425)], "mel", 0.0170, 1.3),
        ([(0.006, -0.078, 1.735), (0.058, -0.118, 1.724), (0.102, -0.120, 1.682), (0.126, -0.106, 1.622),
          (0.138, -0.096, 1.556), (0.142, -0.092, 1.490)], "caramelo", 0.0180, 2.4),
        ([(0.002, -0.040, 1.742), (0.064, -0.076, 1.734), (0.108, -0.086, 1.700), (0.134, -0.074, 1.646)], "mel", 0.0190, 0.8),
        ([(0.003, -0.010, 1.748), (0.050, -0.040, 1.746), (0.096, -0.044, 1.724), (0.132, -0.030, 1.676)], "caramelo", 0.0200, 2.0),
        ([(0.003, -0.092, 1.730), (0.034, -0.128, 1.718), (0.072, -0.140, 1.694), (0.098, -0.134, 1.652)], "sol", 0.0160, 3.3),
    ]
    for s in (1.0, -1.0):
        for i, (pts, tone, width, phase) in enumerate(specs):
            path = [(s * px, py, pz) for px, py, pz in pts]
            bm = lib.bm_wave_ribbon(path, width * 0.86, 0.0135, 0.0105, 0.064, phase + (0.9 if s < 0 else 0.0),
                                    ripple=0.0040, center_y=-0.040)
            piece = add_piece(f"Mecha_Frente_{i}_{'L' if s > 0 else 'R'}", bm, tones[tone], smooth=True)
            sub = piece.modifiers.new("Suavizar", "SUBSURF")
            sub.levels = sub.render_levels = 2


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])

    obj, co = load_base(args.source.resolve())
    co = tuck_defects(co)
    obj.data.vertices.foreach_set("co", co.astype(np.float32).ravel())
    obj.data.update()
    vmat = vcol_material("Base_Cores")
    obj.data.materials.clear()
    obj.data.materials.append(vmat)
    hair = hair_mask(co, thin_vertices(obj.data))
    set_point_colors(obj.data, color_base(co, cavity_ao(obj.data, hair), hair))
    build_face(vcol_material("Rosto_Cores", rough=0.80, spec=0.10))
    build_accessories()
    build_front_hair()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(args.output.resolve()), export_format="GLB", export_apply=True)
    print("HEAD_OK")


if __name__ == "__main__":
    main()
