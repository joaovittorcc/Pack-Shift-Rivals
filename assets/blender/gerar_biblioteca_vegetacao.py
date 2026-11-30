"""PACK SHIFT RIVALS | Biblioteca Própria de Vegetação Cozy (G2).

Uso (headless):
  blender -b --factory-startup --python assets/blender/gerar_biblioteca_vegetacao.py -- [pasta_renders]

Gera 14 modelos 100% originais, estilizados e aconchegantes (tons quentes e verdes
mais escuros, sem texturas sujas, malha única por arquivo pronta para MultiMesh):
  - 5 árvores: tree_oak_cozy, tree_maple_warm, tree_cherry_blossom, tree_cypress_slim, tree_linden_canopy
  - 2 arbustos: bush_round_dark, bush_flowering_cozy
  - 2 maciços de flores: flower_patch_warm, flower_patch_lavender
  - 2 tufos de grama: grass_tuft_a, grass_tuft_b
  - 3 vasos/floreiras: pot_terracotta_bush, pot_stone_flowers, pot_wood_planter

Convenção de materiais para o shader de vento (G3):
  - Estáticos: Veg_Trunk_*, Veg_Pot_*, Veg_Wood_*, Veg_Stone_*, Veg_Iron, Veg_Soil
  - Balançam ao vento (peso pela altura Y): Veg_Leaf_*, Veg_Blossom_*, Veg_Flower_*, Veg_Grass_*

Exporta cada peça com origem na base (0,0,0) em assets/models/vegetation/<nome>.glb
e renderiza uma prancha de catálogo se [pasta_renders] for informada.
"""
import bpy
import bmesh
import math
import random
import sys
from pathlib import Path
from mathutils import Vector, Matrix

PI = math.pi
SCRIPT_DIR = Path(__file__).resolve().parent
OUT_DIR = SCRIPT_DIR.parent / 'models' / 'vegetation'
OUT_BLEND = SCRIPT_DIR / 'PackShiftRivals_Biblioteca_Vegetacao.blend'
OUT_DIR.mkdir(parents=True, exist_ok=True)

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
if argv and not argv[0].startswith('--'):
    _rp = Path(argv[0])
    RENDER_DIR = _rp if _rp.is_absolute() else (SCRIPT_DIR.parent.parent / _rp).resolve()
else:
    RENDER_DIR = None

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


# ---------------------------------------------------------------- materiais
def make_mat(name, color, rough=0.84, metal=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    if bsdf:
        bsdf.inputs['Base Color'].default_value = (*color, 1.0)
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Metallic'].default_value = metal
    return m


# Paleta cozy: verdes profundos/ricos, troncos quentes, flores solares, vasos terrosos
M = {
    # Estáticos
    'trunk_oak': make_mat('Veg_Trunk_Oak', (0.27, 0.16, 0.085), 0.90),
    'trunk_dark': make_mat('Veg_Trunk_Dark', (0.20, 0.12, 0.075), 0.88),
    'trunk_warm': make_mat('Veg_Trunk_Warm', (0.34, 0.21, 0.115), 0.88),
    'soil': make_mat('Veg_Soil', (0.16, 0.10, 0.05), 0.96),
    'pot_terra': make_mat('Veg_Pot_Terracotta', (0.58, 0.26, 0.14), 0.78),
    'pot_terra_rim': make_mat('Veg_Pot_TerracottaRim', (0.64, 0.30, 0.16), 0.76),
    'pot_stone': make_mat('Veg_Stone_Cream', (0.80, 0.71, 0.58), 0.82),
    'pot_stone_dark': make_mat('Veg_Stone_Trim', (0.65, 0.56, 0.44), 0.84),
    'wood_warm': make_mat('Veg_Wood_Warm', (0.56, 0.34, 0.16), 0.66),
    'wood_dark': make_mat('Veg_Wood_Dark', (0.32, 0.18, 0.08), 0.70),
    'iron': make_mat('Veg_Iron', (0.11, 0.12, 0.14), 0.48, 0.48),

    # Folhagens (animadas pelo shader de vento)
    'leaf_deep': make_mat('Veg_Leaf_DeepGreen', (0.065, 0.185, 0.045), 0.86),
    'leaf_forest': make_mat('Veg_Leaf_Forest', (0.095, 0.255, 0.055), 0.85),
    'leaf_moss': make_mat('Veg_Leaf_Moss', (0.165, 0.335, 0.075), 0.84),
    'leaf_cypress_dark': make_mat('Veg_Leaf_CypressDark', (0.048, 0.155, 0.052), 0.88),
    'leaf_cypress_mid': make_mat('Veg_Leaf_CypressMid', (0.082, 0.225, 0.068), 0.86),
    'leaf_olive': make_mat('Veg_Leaf_Olive', (0.20, 0.30, 0.075), 0.84),
    'leaf_amber': make_mat('Veg_Leaf_Amber', (0.74, 0.42, 0.11), 0.82),
    'leaf_gold': make_mat('Veg_Leaf_Gold', (0.86, 0.58, 0.14), 0.80),

    # Flores & cerejeira (animadas pelo shader de vento)
    'cherry_mid': make_mat('Veg_Blossom_Cherry', (0.88, 0.48, 0.58), 0.82),
    'cherry_light': make_mat('Veg_Blossom_CherryLight', (0.96, 0.70, 0.76), 0.80),
    'blossom_cream': make_mat('Veg_Blossom_Cream', (0.96, 0.88, 0.66), 0.80),
    'flower_coral': make_mat('Veg_Flower_Coral', (0.90, 0.30, 0.20), 0.78),
    'flower_gold': make_mat('Veg_Flower_Gold', (0.96, 0.74, 0.18), 0.78),
    'flower_cream': make_mat('Veg_Flower_Cream', (0.95, 0.91, 0.82), 0.78),
    'flower_lavender': make_mat('Veg_Flower_Lavender', (0.56, 0.36, 0.76), 0.78),

    # Grama (animada pelo shader de vento)
    'grass_dark': make_mat('Veg_Grass_Dark', (0.085, 0.23, 0.05), 0.88),
    'grass_mid': make_mat('Veg_Grass_Mid', (0.14, 0.31, 0.065), 0.86),
}


# ---------------------------------------------------------------- helpers bmesh
class AssetBuilder:
    def __init__(self, name, seed=1):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []
        self.rnd = random.Random(seed)

    def mat_idx(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def add_organic_blob(self, center, radius, mat, scale=(1.0, 1.0, 0.88),
                         sub=2, rough_amp=0.14, smooth=True):
        """Esfera orgânica estilizada com leve ondulação natural (sem aspecto de bola lisa)."""
        mi = self.mat_idx(mat)
        ret = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        verts = ret['verts']
        cx, cy, cz = center
        sx, sy, sz = scale
        p1 = self.rnd.uniform(0, TAU := 2 * PI)
        p2 = self.rnd.uniform(0, TAU)
        p3 = self.rnd.uniform(0, TAU)
        for v in verts:
            n = v.co.normalized()
            # Onda harmônica suave (3 frequências) para dar volume de folhagem fofa
            w = (
                math.sin(n.x * 2.7 + p1) * math.cos(n.y * 2.5 + p2) * 0.55
                + math.sin(n.z * 3.1 + p3) * math.cos(n.x * 2.2 - p2) * 0.35
                + math.cos((n.x + n.y - n.z) * 3.4 + p1) * 0.25
            )
            r = radius * (1.0 + rough_amp * w)
            v.co = Vector((cx + n.x * r * sx, cy + n.y * r * sy, cz + n.z * r * sz))
        vert_set = set(verts)
        for f in self.bm.faces:
            if all(v in vert_set for v in f.verts):
                f.material_index = mi
                f.smooth = smooth

    def add_tapered_tube(self, pts, radii, mat, sides=8, cap_top=True, cap_bottom=True, smooth=True):
        """Tubo curvo orgânico com raio variável ao longo de uma lista de pontos 3D (troncos e galhos)."""
        mi = self.mat_idx(mat)
        rings = []
        for idx, (pt, rad) in enumerate(zip(pts, radii)):
            p = Vector(pt)
            if idx == 0:
                t = (Vector(pts[1]) - p).normalized()
            elif idx == len(pts) - 1:
                t = (p - Vector(pts[idx - 1])).normalized()
            else:
                t = (Vector(pts[idx + 1]) - Vector(pts[idx - 1])).normalized()
            ref = Vector((1, 0, 0)) if abs(t.z) > 0.9 else Vector((0, 0, 1))
            u = t.cross(ref).normalized()
            w = t.cross(u).normalized()
            ring_v = []
            for s in range(sides):
                a = 2 * PI * s / sides
                offset = (u * math.cos(a) + w * math.sin(a)) * rad
                ring_v.append(self.bm.verts.new(p + offset))
            rings.append(ring_v)

        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for s in range(sides):
                s2 = (s + 1) % sides
                f = self.bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
                f.material_index = mi
                f.smooth = smooth
        if cap_bottom and len(rings[0]) >= 3:
            f = self.bm.faces.new(list(reversed(rings[0])))
            f.material_index = mi
            f.smooth = False
        if cap_top and len(rings[-1]) >= 3:
            f = self.bm.faces.new(rings[-1])
            f.material_index = mi
            f.smooth = False

    def add_box(self, center, dims, mat, yaw=0.0, rot_x=0.0, bevel=0.0):
        """Caixa arquitetônica limpa (vasos, ripas, floreiras)."""
        mi = self.mat_idx(mat)
        m = Matrix.Translation(center) @ Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(rot_x, 4, 'X')
        m = m @ Matrix.Diagonal((dims[0], dims[1], dims[2], 1.0))
        ret = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)
        verts = set(ret['verts'])
        faces = [f for f in self.bm.faces if all(v in verts for v in f.verts)]
        for f in faces:
            f.material_index = mi
            f.smooth = False
        if bevel > 0.002:
            edges = list({e for f in faces for e in f.edges})
            res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1,
                                  affect='EDGES', clamp_overlap=True)
            for f in res.get('faces', []):
                f.material_index = mi
                f.smooth = False

    def add_lathe_pot(self, profile, mat_body, mat_rim=None, sides=16):
        """Vaso torneado a partir de perfil [(r, z), ...] da base ao topo."""
        mi_body = self.mat_idx(mat_body)
        mi_rim = self.mat_idx(mat_rim or mat_body)
        rings = []
        for r, z in profile:
            rv = []
            for s in range(sides):
                a = 2 * PI * s / sides
                rv.append(self.bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(rv)
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            is_rim = (i >= len(rings) - 4)
            for s in range(sides):
                s2 = (s + 1) % sides
                f = self.bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
                f.material_index = mi_rim if is_rim else mi_body
                f.smooth = True
        # Tampa base
        fb = self.bm.faces.new(list(reversed(rings[0])))
        fb.material_index = mi_body
        fb.smooth = False

    def add_blade(self, base_pos, yaw, height, width, bend, mat):
        """Lâmina arqueada de grama estilizada com volume 3D real (seção triangular fina)."""
        mi = self.mat_idx(mat)
        bx, by, bz = base_pos
        ca, sa = math.cos(yaw), math.sin(yaw)
        rings = []
        for tz, tw, tb in [
            (0.0, 1.0, 0.0),
            (0.35, 0.85, 0.18),
            (0.70, 0.50, 0.56),
        ]:
            z = bz + tz * height
            fwd = tb * bend
            hw = width * 0.5 * tw
            thick = width * 0.16 * tw
            cx = bx + fwd * ca
            cy = by + fwd * sa
            v_l = self.bm.verts.new((cx - hw * sa, cy + hw * ca, z))
            v_r = self.bm.verts.new((cx + hw * sa, cy - hw * ca, z))
            v_b = self.bm.verts.new((cx - thick * ca, cy - thick * sa, z))
            rings.append((v_l, v_r, v_b))
        tip = self.bm.verts.new((bx + bend * ca, by + bend * sa, bz + height))
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for s in range(3):
                s2 = (s + 1) % 3
                f = self.bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
                f.material_index = mi
                f.smooth = True
        top = rings[-1]
        for s in range(3):
            s2 = (s + 1) % 3
            f = self.bm.faces.new((top[s], top[s2], tip))
            f.material_index = mi
            f.smooth = True

    def add_flower_head(self, pos, radius, mat_petal, mat_center, tilt_yaw=0.0):
        """Flor estilizada com 5 pétalas suaves + miolo quente."""
        mi_p = self.mat_idx(mat_petal)
        mi_c = self.mat_idx(mat_center)
        px, py, pz = pos
        # Miolo
        self.add_organic_blob((px, py, pz + radius * 0.12), radius * 0.38, mat_center,
                              (1.0, 1.0, 0.72), sub=1, rough_amp=0.05, smooth=True)
        # 5 pétalas ao redor
        for k in range(5):
            a = tilt_yaw + k * (2 * PI / 5.0)
            ox = px + radius * 0.62 * math.cos(a)
            oy = py + radius * 0.62 * math.sin(a)
            self.add_organic_blob((ox, oy, pz), radius * 0.42, mat_petal,
                                  (1.1, 1.1, 0.55), sub=1, rough_amp=0.04, smooth=True)

    def build_object(self, col, loc=(0, 0, 0)):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        tri_count = len(self.bm.faces)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        ob.location = loc
        col.objects.link(ob)
        return ob, tri_count


# ---------------------------------------------------------------- 14 modelos da biblioteca
def build_tree_oak_cozy():
    b = AssetBuilder('tree_oak_cozy', seed=101)
    # Tronco robusto com raízes e leve curva orgânica
    b.add_tapered_tube(
        [(0, 0, 0.0), (0.04, -0.02, 0.55), (0.08, 0.04, 1.45), (0.04, 0.06, 2.35), (0.0, 0.02, 2.95)],
        [0.40, 0.27, 0.22, 0.18, 0.13], M['trunk_oak'], sides=10
    )
    # 4 raízes aparentes na base
    for k in range(4):
        a = k * (PI / 2) + 0.35
        b.add_tapered_tube(
            [(0.10 * math.cos(a), 0.10 * math.sin(a), 0.45),
             (0.32 * math.cos(a), 0.32 * math.sin(a), 0.16),
             (0.50 * math.cos(a), 0.50 * math.sin(a), 0.0)],
            [0.14, 0.10, 0.05], M['trunk_oak'], sides=6
        )
    # 4 galhos principais
    for k, (ang, dz, reach) in enumerate([(0.2, 2.25, 1.15), (1.75, 2.45, 1.10), (3.35, 2.20, 1.18), (4.85, 2.50, 1.05)]):
        b.add_tapered_tube(
            [(0.03, 0.03, dz),
             (reach * 0.55 * math.cos(ang), reach * 0.55 * math.sin(ang), dz + 0.55),
             (reach * math.cos(ang), reach * math.sin(ang), dz + 0.95)],
            [0.12, 0.085, 0.05], M['trunk_oak'], sides=6
        )
    # Copa fofa em 3 camadas (escuro embaixo, floresta no meio, musgo quente no topo)
    lobes = [
        ((0.0, 0.0, 3.65), 1.55, M['leaf_forest'], (1.06, 1.04, 0.88)),
        ((1.10, 0.35, 3.10), 1.12, M['leaf_deep'], (1.05, 1.05, 0.84)),
        ((-1.05, -0.45, 3.15), 1.15, M['leaf_deep'], (1.05, 1.05, 0.84)),
        ((0.30, -1.08, 3.05), 1.05, M['leaf_deep'], (1.06, 1.04, 0.82)),
        ((-0.40, 1.02, 3.28), 1.08, M['leaf_forest'], (1.04, 1.06, 0.85)),
        ((0.68, 0.52, 4.18), 0.98, M['leaf_moss'], (1.05, 1.05, 0.86)),
        ((-0.62, 0.22, 4.26), 1.02, M['leaf_moss'], (1.05, 1.05, 0.86)),
        ((0.05, -0.30, 4.65), 0.96, M['leaf_moss'], (1.08, 1.04, 0.82)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.14)
    return b


def build_tree_maple_warm():
    b = AssetBuilder('tree_maple_warm', seed=202)
    b.add_tapered_tube(
        [(0, 0, 0.0), (-0.03, 0.02, 0.60), (-0.06, -0.02, 1.55), (0.0, 0.03, 2.55), (0.04, 0.02, 3.05)],
        [0.34, 0.22, 0.18, 0.14, 0.09], M['trunk_warm'], sides=9
    )
    for k, (ang, dz) in enumerate([(0.5, 2.25), (2.4, 2.35), (4.4, 2.20)]):
        b.add_tapered_tube(
            [(0, 0, dz), (0.65 * math.cos(ang), 0.65 * math.sin(ang), dz + 0.60),
             (1.05 * math.cos(ang), 1.05 * math.sin(ang), dz + 1.05)],
            [0.10, 0.07, 0.04], M['trunk_warm'], sides=6
        )
    # Copa quente outonal-oliva (perfeita para fim de tarde aconchegante)
    lobes = [
        ((0.0, 0.0, 3.65), 1.42, M['leaf_amber'], (1.05, 1.05, 0.90)),
        ((0.95, 0.55, 3.15), 1.04, M['leaf_olive'], (1.04, 1.04, 0.84)),
        ((-0.98, 0.30, 3.22), 1.06, M['leaf_amber'], (1.06, 1.02, 0.85)),
        ((0.15, -0.98, 3.08), 0.98, M['leaf_olive'], (1.04, 1.06, 0.84)),
        ((-0.45, -0.68, 3.62), 0.94, M['leaf_amber'], (1.04, 1.04, 0.86)),
        ((0.42, 0.15, 4.38), 0.96, M['leaf_gold'], (1.08, 1.04, 0.84)),
        ((-0.36, 0.35, 4.22), 0.88, M['leaf_gold'], (1.05, 1.05, 0.86)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.15)
    return b


def build_tree_cherry_blossom():
    b = AssetBuilder('tree_cherry_blossom', seed=303)
    # Tronco escuro elegante com leve inclinação poética
    b.add_tapered_tube(
        [(0, 0, 0.0), (0.06, 0.02, 0.65), (0.16, 0.06, 1.45), (0.12, 0.04, 2.25), (0.04, 0.0, 2.80)],
        [0.34, 0.22, 0.18, 0.14, 0.10], M['trunk_dark'], sides=9
    )
    for ang, dz, r in [(0.15, 2.05, 1.25), (1.9, 2.15, 1.15), (3.5, 2.0, 1.20), (5.0, 2.20, 1.05)]:
        b.add_tapered_tube(
            [(0.12, 0.04, dz), (r * 0.55 * math.cos(ang), r * 0.55 * math.sin(ang), dz + 0.52),
             (r * math.cos(ang), r * math.sin(ang), dz + 0.82)],
            [0.10, 0.07, 0.04], M['trunk_dark'], sides=6
        )
    lobes = [
        ((0.05, 0.0, 3.45), 1.48, M['cherry_mid'], (1.12, 1.08, 0.82)),
        ((1.15, 0.22, 2.98), 1.08, M['cherry_mid'], (1.12, 1.04, 0.78)),
        ((-1.05, -0.35, 2.95), 1.10, M['cherry_mid'], (1.08, 1.10, 0.78)),
        ((0.22, -1.05, 2.92), 1.00, M['cherry_mid'], (1.08, 1.06, 0.76)),
        ((-0.38, 1.02, 3.12), 1.04, M['cherry_light'], (1.10, 1.06, 0.80)),
        ((0.55, 0.40, 3.98), 0.96, M['cherry_light'], (1.10, 1.06, 0.80)),
        ((-0.48, 0.10, 4.10), 0.94, M['cherry_light'], (1.08, 1.08, 0.80)),
        ((0.05, -0.15, 4.35), 0.84, M['cherry_light'], (1.06, 1.06, 0.76)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.14)
    return b


def build_tree_cypress_slim():
    b = AssetBuilder('tree_cypress_slim', seed=404)
    # Tronco reto esbelto (ideal para calçadas estreitas e cantos de prédios)
    b.add_tapered_tube(
        [(0, 0, 0.0), (0, 0, 0.55), (0, 0, 1.30)],
        [0.22, 0.16, 0.12], M['trunk_dark'], sides=8
    )
    # Camadas verticais afuniladas de verde-cipreste escuro e rico
    tiers = [
        (1.55, 0.82, M['leaf_cypress_dark'], (1.0, 1.0, 1.18)),
        (2.35, 0.78, M['leaf_cypress_dark'], (1.0, 1.0, 1.22)),
        (3.15, 0.68, M['leaf_cypress_mid'], (1.0, 1.0, 1.25)),
        (3.92, 0.54, M['leaf_cypress_mid'], (1.0, 1.0, 1.28)),
        (4.60, 0.38, M['leaf_forest'], (1.0, 1.0, 1.35)),
        (5.12, 0.22, M['leaf_forest'], (1.0, 1.0, 1.45)),
    ]
    for idx, (tz, rad, mm, sc) in enumerate(tiers):
        ox = 0.06 * math.cos(idx * 2.1)
        oy = 0.06 * math.sin(idx * 2.1)
        b.add_organic_blob((ox, oy, tz), rad, mm, sc, sub=2, rough_amp=0.16)
        if idx < 4:
            # Pequenos tufos laterais para quebrar simetria
            for k in range(3):
                a = idx * 1.1 + k * (2 * PI / 3)
                b.add_organic_blob((rad * 0.42 * math.cos(a), rad * 0.42 * math.sin(a), tz - 0.12),
                                   rad * 0.58, mm, (1.0, 1.0, 1.1), sub=1, rough_amp=0.14)
    return b


def build_tree_linden_canopy():
    b = AssetBuilder('tree_linden_canopy', seed=505)
    # Árvore de avenida com tronco alto (2.5m livres embaixo) e copa guarda-chuva acolhedora
    b.add_tapered_tube(
        [(0, 0, 0.0), (0.02, 0.0, 0.65), (0.04, -0.02, 1.65), (0.02, 0.0, 2.55), (0.0, 0.0, 3.10)],
        [0.36, 0.24, 0.20, 0.17, 0.12], M['trunk_oak'], sides=10
    )
    for k in range(5):
        a = k * (2 * PI / 5) + 0.2
        b.add_tapered_tube(
            [(0.02, 0.0, 2.55), (0.75 * math.cos(a), 0.75 * math.sin(a), 3.10),
             (1.32 * math.cos(a), 1.32 * math.sin(a), 3.45)],
            [0.10, 0.075, 0.045], M['trunk_oak'], sides=6
        )
    # Copa larga em guarda-chuva com pontinhos de floração creme no topo
    lobes = [
        ((0.0, 0.0, 4.15), 1.55, M['leaf_forest'], (1.18, 1.18, 0.72)),
        ((1.35, 0.20, 3.72), 1.15, M['leaf_deep'], (1.15, 1.10, 0.70)),
        ((-1.32, -0.25, 3.70), 1.18, M['leaf_deep'], (1.12, 1.12, 0.70)),
        ((0.25, 1.32, 3.78), 1.12, M['leaf_forest'], (1.12, 1.15, 0.72)),
        ((-0.28, -1.28, 3.68), 1.12, M['leaf_deep'], (1.14, 1.10, 0.70)),
        ((0.75, -0.78, 4.25), 0.98, M['leaf_moss'], (1.12, 1.12, 0.72)),
        ((-0.78, 0.72, 4.30), 1.00, M['leaf_moss'], (1.12, 1.12, 0.72)),
        ((0.0, 0.0, 4.72), 1.05, M['leaf_moss'], (1.15, 1.15, 0.68)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.13)
    # Delicados tufinhos de flores creme no topo ensolarado
    for k in range(10):
        a = k * (2 * PI / 10) + 0.3
        r = 0.7 + (k % 3) * 0.45
        b.add_organic_blob((r * math.cos(a), r * math.sin(a), 4.62 + (k % 2) * 0.22),
                           0.24, M['blossom_cream'], (1.2, 1.2, 0.65), sub=1, rough_amp=0.10)
    return b


def build_bush_round_dark():
    b = AssetBuilder('bush_round_dark', seed=601)
    lobes = [
        ((0.0, 0.0, 0.48), 0.56, M['leaf_deep'], (1.12, 1.08, 0.86)),
        ((0.44, 0.18, 0.36), 0.42, M['leaf_cypress_dark'], (1.1, 1.05, 0.80)),
        ((-0.42, 0.24, 0.38), 0.44, M['leaf_forest'], (1.08, 1.08, 0.82)),
        ((0.10, -0.42, 0.34), 0.40, M['leaf_deep'], (1.1, 1.05, 0.78)),
        ((-0.18, -0.26, 0.58), 0.36, M['leaf_forest'], (1.05, 1.05, 0.82)),
        ((0.20, 0.14, 0.68), 0.32, M['leaf_moss'], (1.05, 1.05, 0.78)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.15)
    return b


def build_bush_flowering_cozy():
    b = AssetBuilder('bush_flowering_cozy', seed=602)
    lobes = [
        ((0.0, 0.0, 0.46), 0.56, M['leaf_deep'], (1.14, 1.10, 0.84)),
        ((0.46, 0.20, 0.35), 0.43, M['leaf_forest'], (1.08, 1.08, 0.80)),
        ((-0.44, 0.22, 0.36), 0.44, M['leaf_deep'], (1.10, 1.06, 0.80)),
        ((0.06, -0.44, 0.34), 0.41, M['leaf_forest'], (1.08, 1.08, 0.78)),
        ((0.08, 0.08, 0.66), 0.36, M['leaf_moss'], (1.06, 1.06, 0.78)),
    ]
    for pos, rad, mm, sc in lobes:
        b.add_organic_blob(pos, rad, mm, sc, sub=2, rough_amp=0.14)
    # Flores quentes distribuídas visivelmente na superfície externa do arbusto
    fl_pts = [
        (0.42, -0.22, 0.72, M['flower_coral']), (-0.38, -0.26, 0.72, M['flower_gold']),
        (0.06, -0.58, 0.62, M['flower_coral']), (0.58, 0.08, 0.62, M['flower_cream']),
        (-0.56, 0.06, 0.64, M['flower_coral']), (0.04, -0.02, 1.00, M['flower_gold']),
        (-0.18, 0.44, 0.74, M['flower_cream']), (0.34, 0.34, 0.76, M['flower_gold']),
        (-0.34, -0.02, 0.86, M['flower_coral']), (0.28, -0.44, 0.64, M['flower_cream']),
        (-0.12, -0.42, 0.78, M['flower_gold']),
    ]
    for k, (fx, fy, fz, fm) in enumerate(fl_pts):
        b.add_flower_head((fx, fy, fz), 0.125, fm, M['flower_gold'] if fm != M['flower_gold'] else M['flower_cream'], k * 0.9)
    return b


def build_flower_patch_warm():
    b = AssetBuilder('flower_patch_warm', seed=701)
    # Base de folhas baixas + lâminas arqueadas
    for k in range(5):
        a = k * (2 * PI / 5) + 0.2
        r = 0.26 if k > 0 else 0.0
        b.add_organic_blob((r * math.cos(a), r * math.sin(a), 0.16), 0.28,
                           M['leaf_deep'] if k % 2 == 0 else M['leaf_forest'], (1.2, 1.15, 0.55), sub=1, rough_amp=0.12)
    for k in range(10):
        a = k * (2 * PI / 10) + 0.15
        r = 0.20 + (k % 2) * 0.18
        b.add_blade((r * math.cos(a), r * math.sin(a), 0.0), a, 0.34, 0.09, 0.18, M['grass_dark'])
    # Buquê denso de flores quentes (coral, ouro, creme)
    f_specs = [
        (0.0, 0.0, 0.42, 0.12, M['flower_coral']),
        (0.28, 0.14, 0.36, 0.11, M['flower_gold']),
        (-0.26, 0.18, 0.38, 0.11, M['flower_cream']),
        (0.16, -0.26, 0.34, 0.11, M['flower_coral']),
        (-0.24, -0.22, 0.35, 0.10, M['flower_gold']),
        (0.44, -0.06, 0.28, 0.10, M['flower_cream']),
        (-0.42, -0.02, 0.30, 0.10, M['flower_coral']),
        (0.02, 0.38, 0.31, 0.10, M['flower_gold']),
    ]
    for k, (fx, fy, fz, fr, fm) in enumerate(f_specs):
        b.add_flower_head((fx, fy, fz), fr, fm, M['flower_gold'] if fm != M['flower_gold'] else M['flower_cream'], k * 0.7)
    return b


def build_flower_patch_lavender():
    b = AssetBuilder('flower_patch_lavender', seed=702)
    for k in range(5):
        a = k * (2 * PI / 5) + 0.5
        r = 0.24 if k > 0 else 0.0
        b.add_organic_blob((r * math.cos(a), r * math.sin(a), 0.15), 0.26,
                           M['leaf_cypress_dark'] if k % 2 == 0 else M['leaf_forest'], (1.2, 1.15, 0.55), sub=1, rough_amp=0.12)
    for k in range(12):
        a = k * (2 * PI / 12) + 0.1
        r = 0.16 + (k % 3) * 0.12
        b.add_blade((r * math.cos(a), r * math.sin(a), 0.0), a, 0.36, 0.075, 0.16, M['grass_mid'])
    # Espigas de lavanda + flores creme e amarelas suaves
    for k in range(9):
        a = k * (2 * PI / 9) + 0.25
        r = 0.14 + (k % 3) * 0.14
        fx, fy = r * math.cos(a), r * math.sin(a)
        if k % 3 != 2:
            # Espiga vertical de lavanda (2 bolinhas sobrepostas)
            b.add_organic_blob((fx, fy, 0.34), 0.085, M['flower_lavender'], (0.85, 0.85, 1.45), sub=1, rough_amp=0.08)
            b.add_organic_blob((fx * 1.05, fy * 1.05, 0.47), 0.068, M['flower_lavender'], (0.85, 0.85, 1.35), sub=1, rough_amp=0.08)
        else:
            b.add_flower_head((fx, fy, 0.35), 0.10, M['flower_cream'], M['flower_gold'], k)
    return b


def build_grass_tuft_a():
    b = AssetBuilder('grass_tuft_a', seed=801)
    # 16 lâminas arqueadas em 2 anéis concêntricos
    for ring_i, (count, r0, h_min, h_max, w, bend, mm) in enumerate([
        (6, 0.06, 0.34, 0.44, 0.085, 0.16, M['grass_mid']),
        (10, 0.16, 0.24, 0.36, 0.080, 0.24, M['grass_dark']),
    ]):
        for k in range(count):
            a = k * (2 * PI / count) + ring_i * 0.35 + b.rnd.uniform(-0.18, 0.18)
            h = b.rnd.uniform(h_min, h_max)
            b.add_blade((r0 * math.cos(a), r0 * math.sin(a), 0.0), a, h, w, bend * b.rnd.uniform(0.85, 1.2), mm)
    return b


def build_grass_tuft_b():
    b = AssetBuilder('grass_tuft_b', seed=802)
    for ring_i, (count, r0, h_min, h_max, w, bend, mm) in enumerate([
        (5, 0.05, 0.26, 0.34, 0.080, 0.14, M['grass_mid']),
        (9, 0.14, 0.18, 0.28, 0.075, 0.20, M['grass_dark']),
    ]):
        for k in range(count):
            a = k * (2 * PI / count) + ring_i * 0.4 + b.rnd.uniform(-0.18, 0.18)
            h = b.rnd.uniform(h_min, h_max)
            b.add_blade((r0 * math.cos(a), r0 * math.sin(a), 0.0), a, h, w, bend, mm)
    # 3 florzinhas miúdas de campo no meio do tufo
    for k in range(3):
        a = k * (2 * PI / 3) + 0.5
        b.add_organic_blob((0.14 * math.cos(a), 0.14 * math.sin(a), 0.26), 0.048,
                           M['flower_cream'] if k != 1 else M['flower_gold'], (1.1, 1.1, 0.7), sub=1, rough_amp=0.05)
    return b


def build_pot_terracotta_bush():
    b = AssetBuilder('pot_terracotta_bush', seed=901)
    # Vaso de terracota com borda grossa
    profile = [
        (0.22, 0.0), (0.24, 0.05), (0.31, 0.42),
        (0.35, 0.44), (0.35, 0.54), (0.30, 0.54), (0.28, 0.46),
    ]
    b.add_lathe_pot(profile, M['pot_terra'], M['pot_terra_rim'], sides=16)
    b.add_organic_blob((0, 0, 0.47), 0.28, M['soil'], (1.0, 1.0, 0.18), sub=1, rough_amp=0.04, smooth=False)
    # Arbusto cheio e volumoso transbordando suavemente da borda do vaso
    b.add_tapered_tube([(0, 0, 0.46), (0, 0, 0.70)], [0.06, 0.045], M['trunk_oak'], sides=6)
    b.add_organic_blob((0, 0, 0.78), 0.36, M['leaf_deep'], (1.14, 1.14, 0.88), sub=2, rough_amp=0.14)
    b.add_organic_blob((0.22, -0.14, 0.72), 0.25, M['leaf_forest'], (1.05, 1.05, 0.85), sub=1, rough_amp=0.12)
    b.add_organic_blob((-0.22, -0.10, 0.74), 0.25, M['leaf_deep'], (1.05, 1.05, 0.85), sub=1, rough_amp=0.12)
    b.add_organic_blob((0.06, 0.18, 0.92), 0.26, M['leaf_forest'], (1.05, 1.05, 0.88), sub=1, rough_amp=0.12)
    b.add_organic_blob((-0.10, -0.08, 1.02), 0.24, M['leaf_moss'], (1.05, 1.05, 0.86), sub=1, rough_amp=0.12)
    for k, (fx, fy, fz) in enumerate([
        (0.28, -0.22, 0.86), (-0.28, -0.20, 0.86), (0.04, -0.34, 0.78),
        (0.18, 0.22, 1.02), (-0.16, 0.14, 1.08), (0.02, -0.06, 1.24),
    ]):
        b.add_flower_head((fx, fy, fz), 0.09, M['flower_coral'] if k % 2 == 0 else M['flower_cream'], M['flower_gold'], k)
    return b


def build_pot_stone_flowers():
    b = AssetBuilder('pot_stone_flowers', seed=902)
    # Vaso quadrado clássico de pedra creme (igual ao de 03_praca_rivals_cup.png!)
    b.add_box((0, 0, 0.06), (0.68, 0.68, 0.12), M['pot_stone_dark'], bevel=0.015)
    b.add_box((0, 0, 0.30), (0.62, 0.62, 0.38), M['pot_stone'], bevel=0.02)
    b.add_box((0, 0, 0.53), (0.76, 0.76, 0.10), M['pot_stone'], bevel=0.02)
    b.add_box((0, 0, 0.54), (0.56, 0.56, 0.08), M['soil'], bevel=0.0)
    # Folhagem cheia + buquê solar
    for k, (dx, dy, dz, rr, mm) in enumerate([
        (0.0, 0.0, 0.72, 0.30, M['leaf_deep']),
        (0.22, 0.16, 0.66, 0.22, M['leaf_forest']),
        (-0.22, 0.14, 0.66, 0.22, M['leaf_forest']),
        (0.18, -0.20, 0.66, 0.21, M['leaf_deep']),
        (-0.18, -0.18, 0.68, 0.21, M['leaf_moss']),
    ]):
        b.add_organic_blob((dx, dy, dz), rr, mm, (1.1, 1.1, 0.78), sub=2, rough_amp=0.12)
    for k, (fx, fy, fz, fm) in enumerate([
        (0.0, 0.0, 0.96, M['flower_coral']), (0.22, 0.14, 0.86, M['flower_gold']),
        (-0.22, 0.16, 0.86, M['flower_coral']), (0.18, -0.18, 0.84, M['flower_cream']),
        (-0.18, -0.16, 0.86, M['flower_gold']), (0.0, 0.26, 0.80, M['flower_coral']),
    ]):
        b.add_flower_head((fx, fy, fz), 0.095, fm, M['flower_gold'] if fm != M['flower_gold'] else M['flower_cream'], k)
    return b


def build_pot_wood_planter():
    b = AssetBuilder('pot_wood_planter', seed=903)
    # Floreira retangular de madeira ripada com cantoneiras de ferro (fachadas de lojas!)
    W, D, H = 1.62, 0.62, 0.54
    b.add_box((0, 0, 0.04), (W + 0.04, D + 0.04, 0.08), M['iron'], bevel=0.01)
    # Corpo principal + ripas horizontais
    b.add_box((0, 0, H * 0.52), (W - 0.06, D - 0.06, H - 0.08), M['wood_dark'], bevel=0.0)
    for r_i, rz in enumerate((0.15, 0.29, 0.43)):
        b.add_box((0, 0, rz), (W, D, 0.11), M['wood_warm'] if r_i != 1 else M['wood_dark'], bevel=0.01)
    # Cantoneiras de ferro + moldura superior
    for sx in (-W * 0.49, W * 0.49):
        for sy in (-D * 0.49, D * 0.49):
            b.add_box((sx, sy, H * 0.52), (0.065, 0.065, H), M['iron'], bevel=0.008)
    b.add_box((0, 0, H + 0.03), (W + 0.08, D + 0.08, 0.06), M['wood_warm'], bevel=0.012)
    b.add_box((0, 0, H + 0.03), (W - 0.14, D - 0.14, 0.07), M['soil'], bevel=0.0)
    # Arbustos densos e flores quentes ao longo da floreira
    for k, ox in enumerate((-0.52, -0.18, 0.18, 0.52)):
        b.add_organic_blob((ox, 0.0, H + 0.24 + (k % 2) * 0.05), 0.27,
                           M['leaf_deep'] if k % 2 == 0 else M['leaf_forest'], (1.08, 0.96, 0.85), sub=2, rough_amp=0.14)
        b.add_organic_blob((ox + 0.06, 0.04, H + 0.38), 0.18, M['leaf_moss'], (1.0, 0.95, 0.78), sub=1, rough_amp=0.12)
    for k, (fx, fy, fz, fm) in enumerate([
        (-0.56, 0.10, H + 0.44, M['flower_coral']), (-0.30, -0.10, H + 0.48, M['flower_gold']),
        (-0.04, 0.12, H + 0.46, M['flower_cream']), (0.24, -0.08, H + 0.50, M['flower_coral']),
        (0.54, 0.08, H + 0.44, M['flower_gold']), (0.10, -0.14, H + 0.38, M['flower_gold']),
        (-0.42, -0.12, H + 0.38, M['flower_cream']),
    ]):
        b.add_flower_head((fx, fy, fz), 0.085, fm, M['flower_gold'] if fm != M['flower_gold'] else M['flower_cream'], k)
    return b


BUILDERS = [
    # Árvores (linha de trás na prancha de catálogo)
    (build_tree_oak_cozy, (-10.0, 4.0, 0.0)),
    (build_tree_maple_warm, (-5.0, 4.0, 0.0)),
    (build_tree_cherry_blossom, (0.0, 4.0, 0.0)),
    (build_tree_cypress_slim, (4.5, 4.0, 0.0)),
    (build_tree_linden_canopy, (9.5, 4.0, 0.0)),
    # Arbustos, flores, gramas e vasos (linha da frente)
    (build_bush_round_dark, (-8.5, -2.5, 0.0)),
    (build_bush_flowering_cozy, (-6.2, -2.5, 0.0)),
    (build_flower_patch_warm, (-3.8, -2.5, 0.0)),
    (build_flower_patch_lavender, (-1.8, -2.5, 0.0)),
    (build_grass_tuft_a, (0.0, -2.5, 0.0)),
    (build_grass_tuft_b, (1.4, -2.5, 0.0)),
    (build_pot_terracotta_bush, (3.2, -2.5, 0.0)),
    (build_pot_stone_flowers, (5.2, -2.5, 0.0)),
    (build_pot_wood_planter, (7.8, -2.5, 0.0)),
]

col_cat = bpy.data.collections.new('PSR_VEGETACAO_CATALOGO')
scene.collection.children.link(col_cat)

summary = []
for fn, preview_loc in BUILDERS:
    builder = fn()
    ob, tris = builder.build_object(col_cat, loc=(0.0, 0.0, 0.0))
    # Exporta individualmente na origem (0,0,0)
    for o in scene.objects:
        o.select_set(False)
    ob.select_set(True)
    glb_path = OUT_DIR / f'{ob.name}.glb'
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format='GLB',
        use_selection=True,
        export_apply=False,
        export_lights=False,
        export_cameras=False,
        export_extras=False,
        export_yup=True,
    )
    summary.append((ob.name, tris, len(ob.data.materials), str(glb_path)))
    # Move para a posição da prancha de catálogo
    ob.location = preview_loc

print('=== BIBLIOTECA VEGETACAO G2 ===')
for name, tris, nmat, path in summary:
    print(f'  {name:24s} | {tris:5d} tris | {nmat:2d} mats | {path}')

# Piso de estúdio + luz quente de fim de tarde para render da prancha de catálogo
if RENDER_DIR:
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    # Chão gramado suave
    bm_g = bmesh.new()
    bmesh.ops.create_grid(bm_g, x_segments=1, y_segments=1, size=32.0)
    me_g = bpy.data.meshes.new('CatalogFloor')
    bm_g.to_mesh(me_g)
    bm_g.free()
    m_floor = make_mat('StudioFloor', (0.28, 0.34, 0.22), 0.95)
    me_g.materials.append(m_floor)
    ob_g = bpy.data.objects.new('CatalogFloor', me_g)
    col_cat.objects.link(ob_g)

    sun_d = bpy.data.lights.new('CatalogSun', 'SUN')
    sun_d.energy = 4.6
    sun_d.color = (1.0, 0.84, 0.62)
    sun_d.angle = math.radians(3.0)
    sun = bpy.data.objects.new('CatalogSun', sun_d)
    sun.rotation_euler = (math.radians(52), 0.0, math.radians(-32))
    col_cat.objects.link(sun)

    w = bpy.data.worlds.new('CatalogWorld')
    scene.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get('Background')
    if bg:
        bg.inputs['Color'].default_value = (0.76, 0.82, 0.92, 1.0)
        bg.inputs['Strength'].default_value = 0.65

    cam_d = bpy.data.cameras.new('CatalogCam')
    cam_d.lens = 35
    cam = bpy.data.objects.new('CatalogCam', cam_d)
    cam.location = (0.0, -23.0, 6.8)
    cam.rotation_euler = (Vector((0.0, 1.0, 1.75)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    col_cat.objects.link(cam)
    scene.camera = cam

    r = scene.render
    r.engine = 'BLENDER_EEVEE'
    r.resolution_x, r.resolution_y, r.resolution_percentage = 1600, 900, 100
    r.image_settings.file_format = 'PNG'
    try:
        scene.view_settings.view_transform = 'AgX'
        scene.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        pass
    out_img = RENDER_DIR / 'catalogo_vegetacao.png'
    r.filepath = str(out_img)
    bpy.ops.render.render(write_still=True)
    print('CATALOG_RENDER:', out_img)

bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=False)
print('VEG_BLEND_SAVED:', OUT_BLEND)
