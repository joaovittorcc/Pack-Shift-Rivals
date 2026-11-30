"""PACK SHIFT RIVALS | Praça Central V4 — acabamento cozy (G1).

Uso (headless):
  blender -b assets/blender/PackShiftRivals_Cidade_V3.blend --python assets/blender/gerar_praca_v4_maquete.py -- [pasta_renders] [--no-export]

Abre a cidade V3, oculta a praça antiga (PSR_03_PRACA) e constrói a Praça V4 acabada na
coleção PSR_03_PRACA_V4: bancos ripados, lixeiras, postes clássicos + balizadores baixos,
canteiros floridos com borda de pedra, bandeiras quadriculadas 3D, festões de luzes
penduradas, barracas de miniaturas + quiosque do pergolado, placas direcionais, treliça
contraventada do palco e arena central.

Coordenadas Blender: Z para cima, +Y = norte, avenida ao sul (Y=-40).
Godot: x = x, y = z, z = -y.  Piso do lote da praça em Z = 0.27.
Lote útil da praça: X -31..31, Y -27.5..31.
"""
import bpy
import bmesh
import math
import random
import sys
from pathlib import Path
from mathutils import Vector

PI = math.pi
SCRIPT_DIR = Path(__file__).resolve().parent
HERE = SCRIPT_DIR if (SCRIPT_DIR / 'PackShiftRivals_Cidade_V3.blend').exists() else (
    Path(bpy.data.filepath).parent if bpy.data.filepath else Path('.')
)
OUT_BLEND = HERE / 'PackShiftRivals_Praca_V4_maquete.blend'
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
RENDER_DIR = Path(argv[0]) if (argv and not argv[0].startswith('--')) else None
G = 0.27  # piso do lote

scene = bpy.context.scene

# ---------------------------------------------------------------- coleções
old = bpy.data.collections.get('PSR_03_PRACA')
if old:
    old.hide_render = True
    old.hide_viewport = True
for c in list(bpy.data.collections):
    if c.name.startswith('PSR_03_PRACA_V4') or c.name == 'PV4_EXPORT':
        for o in list(c.all_objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(c)
parent_col = bpy.data.collections.get('PSR_CIDADE_V3') or scene.collection
ROOT = bpy.data.collections.new('PSR_03_PRACA_V4')
parent_col.children.link(ROOT)
COLS = {}
for k in ['01_PISO', '02_ARENA', '03_PALCO', '04_PISTA_OITO', '05_RIVAIS', '06_FONTE', '07_PERGOLADO',
          '08_TERRACO', '09_ENTRADAS', '10_VEGETACAO', '11_MOBILIARIO', '12_MARCADORES']:
    c = bpy.data.collections.new('PV4_' + k)
    ROOT.children.link(c)
    COLS[k] = c


# ---------------------------------------------------------------- materiais
def mat(name, color, rough=.7, metal=0., emit=0.):
    full = 'PV4 | ' + name
    m = bpy.data.materials.get(full)
    if m:
        bpy.data.materials.remove(m)
    m = bpy.data.materials.new(full)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*color, 1)
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    if emit:
        p.inputs['Emission Color'].default_value = (*color, 1)
        p.inputs['Emission Strength'].default_value = emit
    return m


# Paleta "cozy": tons quentes e terrosos, verdes mais profundos e ricos, creme acolhedor.
M = {
    'paver': mat('Piso pedra quente', (.62, .49, .37), .86),
    'paver_dark': mat('Piso pedra escura', (.43, .33, .25), .86),
    'paver_light': mat('Piso pedra clara', (.72, .60, .46), .85),
    'stone': mat('Pedra creme', (.82, .72, .58), .80),
    'stone_dark': mat('Pedra borda', (.66, .56, .44), .82),
    'grass': mat('Grama', (.10, .24, .055), .95),
    'hedge': mat('Arbusto', (.07, .19, .045), .90),
    'leaf': mat('Copa verde', (.11, .28, .06), .88),
    'leaf2': mat('Copa verde clara', (.20, .38, .085), .88),
    'leaf_dark': mat('Copa verde escura', (.06, .17, .04), .90),
    'cherry': mat('Copa cerejeira', (.89, .50, .59), .85),
    'cherry_light': mat('Copa cerejeira clara', (.96, .70, .75), .85),
    'trunk': mat('Tronco', (.29, .17, .09), .88),
    'soil': mat('Terra', (.18, .11, .055), .95),
    'brick': mat('Tijolo canteiro', (.52, .23, .13), .85),
    'wood': mat('Madeira', (.56, .34, .16), .64),
    'wood_warm': mat('Madeira mel', (.64, .40, .19), .60),
    'wood_dark': mat('Madeira escura', (.30, .17, .08), .68),
    'iron': mat('Ferro grade', (.10, .11, .13), .48, .50),
    'steel': mat('Aço treliça', (.36, .38, .42), .42, .68),
    'navy': mat('Azul Rivals', (.07, .09, .22), .62),
    'purple': mat('Roxo Rivals', (.30, .13, .50), .58),
    'gold': mat('Dourado', (.96, .68, .18), .28, .86),
    'gold_glow': mat('Dourado brilho', (1.0, .75, .28), .30, 0., 2.4),
    'blue_glow': mat('Neon azul', (.25, .58, 1.0), .30, 0., 2.3),
    'screen': mat('Telão', (.06, .08, .16), .30, 0., .55),
    'chalkboard': mat('Lousa placa', (.11, .14, .13), .88),
    'track': mat('Asfalto pista miniatura', (.09, .09, .10), .82),
    'track_line': mat('Faixa pista', (.92, .88, .78), .75),
    'kerb_red': mat('Zebra vermelha', (.78, .16, .10), .70),
    'kerb_white': mat('Zebra branca', (.92, .88, .80), .70),
    'check_dark': mat('Xadrez escuro', (.07, .07, .08), .72),
    'check_light': mat('Xadrez claro', (.93, .89, .80), .72),
    'water': mat('Água', (.14, .49, .59), .08),
    'water_foam': mat('Água espuma', (.76, .91, .94), .25),
    'canvas': mat('Lona tenda', (.93, .85, .69), .84),
    'awning_red': mat('Toldo vermelho', (.76, .19, .14), .80),
    'awning_navy': mat('Toldo azul', (.12, .22, .46), .80),
    'awning_gold': mat('Toldo dourado', (.88, .64, .18), .78),
    'red': mat('Vermelho bandeira', (.76, .16, .12), .75),
    'blue': mat('Azul bandeira', (.13, .26, .56), .75),
    'lamp': mat('Lamp quente', (1.0, .80, .46), .28, 0., 3.8),
    'lamp_string': mat('Lamp festao', (1.0, .82, .48), .25, 0., 4.2),
    'lamp_bollard': mat('Lamp balizador', (1.0, .79, .44), .28, 0., 3.5),
    'lamp_red': mat('Lamp largada vermelha', (.95, .18, .14), .30, 0., 2.2),
    'lamp_green': mat('Lamp largada verde', (.20, .92, .34), .30, 0., 2.2),
    'flower_a': mat('Flor coral', (.90, .32, .22), .78),
    'flower_b': mat('Flor amarela', (.96, .74, .20), .78),
    'flower_c': mat('Flor lilás', (.60, .38, .74), .78),
    'flower_d': mat('Flor branca', (.95, .91, .82), .78),
    'car_a': mat('Miniatura amarela', (.96, .75, .10), .28, .15),
    'car_b': mat('Miniatura azul', (.15, .52, .92), .28, .15),
    'car_c': mat('Miniatura vermelha', (.88, .16, .12), .28, .15),
    'car_d': mat('Miniatura verde', (.18, .74, .32), .28, .15),
    'glass_case': mat('Vitrine vidro', (.76, .88, .92), .10, .05),
    'person': mat('Figurante', (.55, .58, .66), .80),
}


# ---------------------------------------------------------------- primitivas
def link(o, col):
    col.objects.link(o)
    return o


def set_smooth(o, smooth=True):
    if o.type == 'MESH' and o.data:
        for p in o.data.polygons:
            p.use_smooth = smooth
    return o


def mesh_obj(name, verts, faces, m, col, loc=(0, 0, 0), rot=(0, 0, 0), smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    if isinstance(m, list):
        for mm in m:
            me.materials.append(mm)
    else:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.rotation_euler = rot
    if smooth:
        set_smooth(o, True)
    return link(o, col)


def box(name, loc, dims, m, col, rot=0., bevel=.03, rot_xyz=None):
    dx, dy, dz = [d / 2 for d in dims]
    v = [(-dx, -dy, -dz), (dx, -dy, -dz), (dx, dy, -dz), (-dx, dy, -dz),
         (-dx, -dy, dz), (dx, -dy, dz), (dx, dy, dz), (-dx, dy, dz)]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    r_euler = rot_xyz if rot_xyz is not None else (0, 0, rot)
    o = mesh_obj(name, v, f, m, col, loc, r_euler, smooth=False)
    w = min(bevel, dx * .45, dy * .45, dz * .45)
    if w > .006 and min(dx, dy, dz) >= .055:
        b = o.modifiers.new('Chanfro', 'BEVEL')
        b.width = w
        b.segments = 2 if min(dx, dy, dz) >= .4 else 1
        b.limit_method = 'ANGLE'
    return o


def cyl(name, loc, r, h, m, col, n=16, r_top=None, rot=(0, 0, 0), smooth=True):
    r2 = r if r_top is None else r_top
    v = [(rr * math.cos(i * 2 * PI / n), rr * math.sin(i * 2 * PI / n), z)
         for rr, z in [(r, -h / 2), (r2, h / 2)] for i in range(n)]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + \
        [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    o = mesh_obj(name, v, f, m, col, loc, rot, smooth=False)
    if smooth:
        # Deixa laterais suaves e tampas planas para evitar artefatos de normal
        for idx, poly in enumerate(o.data.polygons):
            poly.use_smooth = (idx >= 2)
    return o


def ring(name, loc, r_in, r_out, h, m, col, a0=0., a1=2 * PI, n=64):
    """Anel (ou arco) sólido, base em loc.z."""
    full = abs(a1 - a0 - 2 * PI) < 1e-6
    steps = n if full else max(4, int(n * (a1 - a0) / (2 * PI)))
    cnt = steps if full else steps + 1
    v = []
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / steps
        ca, sa = math.cos(a), math.sin(a)
        v += [(r_in * ca, r_in * sa, 0), (r_out * ca, r_out * sa, 0),
              (r_out * ca, r_out * sa, h), (r_in * ca, r_in * sa, h)]
    f = []
    for i in range(steps):
        a, b = 4 * i, 4 * ((i + 1) % cnt)
        for k in range(4):
            k2 = (k + 1) % 4
            f.append((a + k, b + k, b + k2, a + k2))
    if not full:
        f.append((0, 1, 2, 3)[::-1])
        e = 4 * (cnt - 1)
        f.append((e, e + 1, e + 2, e + 3))
    return mesh_obj(name, v, f, m, col, loc, smooth=False)


def disc(name, loc, r, h, m, col, n=48):
    return cyl(name, (loc[0], loc[1], loc[2] + h / 2), r, h, m, col, n, smooth=False)


def ico(name, loc, r, m, col, scale=(1, 1, 1), sub=2, smooth=True):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.scale = scale
    set_smooth(o, smooth)
    return link(o, col)


def beam(name, a, b, r, m, col, n=6, smooth=False):
    va, vb = Vector(a), Vector(b)
    d = vb - va
    if d.length < 1e-4:
        return None
    o = cyl(name, tuple((va + vb) / 2), r, d.length, m, col, n, smooth=smooth)
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
    return o


def text(name, body, loc, size, m, col, rot=(PI / 2, 0, 0), extrude=.03):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = body
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.size = size
    cu.extrude = extrude
    cu.materials.append(m)
    o = bpy.data.objects.new(name, cu)
    o.location = loc
    o.rotation_euler = rot
    return link(o, col)


def marker(name, loc, yaw=0.):
    o = bpy.data.objects.new(name, None)
    o.location = loc
    o.rotation_euler = (0, 0, yaw)
    o.empty_display_type = 'SPHERE'
    o.empty_display_size = .5
    return link(o, COLS['12_MARCADORES'])


def ribbon(name, pts, width, m, col, thick=.08, closed=True):
    """Faixa com espessura ao longo de uma polilinha 3D (pista)."""
    n = len(pts)
    v = []
    for i in range(n):
        p0 = Vector(pts[i - 1] if (closed or i > 0) else pts[i])
        p1 = Vector(pts[(i + 1) % n] if (closed or i < n - 1) else pts[i])
        t = (p1 - p0)
        t.z = 0
        t.normalize()
        nrm = Vector((-t.y, t.x, 0)) * (width / 2)
        p = Vector(pts[i])
        for s in (-1, 1):
            q = p + nrm * s
            v.append((q.x, q.y, q.z))
            v.append((q.x, q.y, q.z - thick))
    f = []
    segs = n if closed else n - 1
    for i in range(segs):
        a, b = 4 * i, 4 * ((i + 1) % n)
        f += [(a, b, b + 2, a + 2), (a + 3, b + 3, b + 1, a + 1),
              (a + 1, b + 1, b, a), (a + 2, b + 2, b + 3, a + 3)]
    if not closed:
        e = 4 * (n - 1)
        f += [(0, 2, 3, 1), (e + 1, e + 3, e + 2, e)]
    return mesh_obj(name, v, f, m, col)


def offset_path(pts, dist):
    out = []
    n = len(pts)
    for i in range(n):
        p0, p1 = Vector(pts[i - 1]), Vector(pts[(i + 1) % n])
        t = p1 - p0
        t.z = 0
        t.normalize()
        q = Vector(pts[i]) + Vector((-t.y, t.x, 0)) * dist
        out.append((q.x, q.y, q.z))
    return out


def kerbs(name, pts, dist, col, z_add=.02, seg_len=4):
    side = offset_path(pts, dist)
    side = [(x, y, z + z_add) for x, y, z in side]
    n = len(side)
    for k, i in enumerate(range(0, n, seg_len)):
        chunk = [side[(i + j) % n] for j in range(seg_len + 1)]
        ribbon(f'{name} {k}', chunk, .14, M['kerb_red'] if k % 2 == 0 else M['kerb_white'], col, .05, closed=False)


def mini_car(name, pos, yaw, m, col, scale=1.):
    s = scale
    ca, sa = math.cos(yaw), math.sin(yaw)
    o = box(name, (pos[0], pos[1], pos[2] + .07 * s), (.42 * s, .20 * s, .09 * s), m, col, yaw, .02)
    box(name + ' cabine', (pos[0] - .03 * s * ca, pos[1] - .03 * s * sa, pos[2] + .14 * s),
        (.20 * s, .16 * s, .07 * s), M['screen'], col, yaw, .01)
    # Aerofólio traseiro + rodas para leitura imediata de carrinho de corrida
    box(name + ' asa', (pos[0] - .18 * s * ca, pos[1] - .18 * s * sa, pos[2] + .15 * s),
        (.05 * s, .20 * s, .03 * s), M['check_dark'], col, yaw, .0)
    for wx in (-.12 * s, .12 * s):
        for wy in (-.10 * s, .10 * s):
            rx = pos[0] + wx * ca - wy * sa
            ry = pos[1] + wx * sa + wy * ca
            cyl(name + ' roda', (rx, ry, pos[2] + .045 * s), .045 * s, .04 * s,
                M['check_dark'], col, 8, rot=(PI / 2, 0, yaw), smooth=False)
    return o


def checker_panel(name, loc, width, height, cols, rows, col, rot=(0, 0, 0), wave=0.0, thick=0.03):
    """Painel ou bandeira quadriculada 3D dupla-face (preto e creme) com leve ondulação opcional."""
    v, f, mi = [], [], []
    dx = width / cols
    dz = height / rows
    for r in range(rows):
        for k in range(cols):
            x0, x1 = -width / 2 + k * dx, -width / 2 + (k + 1) * dx
            z0, z1 = -height / 2 + r * dz, -height / 2 + (r + 1) * dz
            w0 = wave * math.sin(PI * (k / cols) * 1.8)
            w1 = wave * math.sin(PI * ((k + 1) / cols) * 1.8)
            base = len(v)
            # Frente (+Y) e verso (-Y) com espessura real
            v += [
                (x0, w0 - thick / 2, z0), (x1, w1 - thick / 2, z0),
                (x1, w1 - thick / 2, z1), (x0, w0 - thick / 2, z1),
                (x0, w0 + thick / 2, z0), (x1, w1 + thick / 2, z0),
                (x1, w1 + thick / 2, z1), (x0, w0 + thick / 2, z1),
            ]
            # Faces frente e verso
            f.append((base + 0, base + 1, base + 2, base + 3))
            mi.append((k + r) % 2)
            f.append((base + 5, base + 4, base + 7, base + 6))
            mi.append((k + r) % 2)
    o = mesh_obj(name, v, f, [M['check_dark'], M['check_light']], col, loc, rot, smooth=False)
    for poly, idx in zip(o.data.polygons, mi):
        poly.material_index = idx
    return o


def checkered_flag_pole(name, x, y, yaw, col, h=3.4, style='checker', accent_mat=None):
    """Mastro elegante com esfera dourada, barra transversal e bandeira quadriculada ou de festival."""
    cyl(name + ' base', (x, y, G + .10), .12, .20, M['iron'], col, 8, .08, smooth=False)
    cyl(name + ' mastro', (x, y, G + h / 2), .042, h, M['iron'], col, 8, .034)
    ico(name + ' esfera', (x, y, G + h + .07), .075, M['gold'], col, sub=1, smooth=True)
    ca, sa = math.cos(yaw), math.sin(yaw)
    if style == 'checker':
        # Barra superior horizontal saindo do mastro
        bx = x + .50 * ca
        by = y + .50 * sa
        beam(name + ' barra', (x, y, G + h - .14), (x + .98 * ca, y + .98 * sa, G + h - .14), .022, M['iron'], col, 6)
        checker_panel(name + ' pano', (bx, by, G + h - .62), .94, .92, 5, 4, col,
                      rot=(0, 0, yaw), wave=.06, thick=.025)
    else:
        # Bandeira vertical estilo banner (com barra superior + faixa xadrez na base)
        m_main = accent_mat or M['navy']
        bx = x + .42 * ca
        by = y + .42 * sa
        beam(name + ' barra', (x, y, G + h - .12), (x + .82 * ca, y + .82 * sa, G + h - .12), .022, M['iron'], col, 6)
        box(name + ' pano', (bx, by, G + h - .82), (.76, .03, 1.32), m_main, col, yaw, 0.)
        checker_panel(name + ' faixa xadrez', (bx, by, G + h - 1.36), .76, .26, 4, 2, col,
                      rot=(0, 0, yaw), wave=.015, thick=.036)


def string_lights(name, p_start, p_end, sag, n_bulbs, col, bulb_r=0.075):
    """Festão catenário com cabo escuro e lâmpadas quentes Edison (acendem à noite na Godot)."""
    va, vb = Vector(p_start), Vector(p_end)
    segs = max(8, n_bulbs + 2)
    pts = []
    for i in range(segs + 1):
        t = i / segs
        p = va.lerp(vb, t)
        p.z -= sag * math.sin(PI * t)
        pts.append(p)
    for i in range(segs):
        beam(f'{name} cabo {i}', pts[i], pts[i + 1], .014, M['iron'], col, 5)
    for k in range(n_bulbs):
        t = (k + 0.5) / n_bulbs
        p = va.lerp(vb, t)
        p.z -= sag * math.sin(PI * t)
        # Soquete + bulbo quente pendente
        cyl(f'{name} soq {k}', (p.x, p.y, p.z - .04), .022, .07, M['iron'], col, 6, smooth=False)
        ico(f'{name} bulbo {k}', (p.x, p.y, p.z - .11), bulb_r, M['lamp_string'], col, (1, 1, 1.2), sub=1, smooth=True)


def tree(x, y, z=G, s=1., cherry=False, col=None, seed=0):
    """Árvore estilizada aconchegante com raízes, galhos e copa macia em camadas."""
    col = col or COLS['10_VEGETACAO']
    rnd = random.Random(seed + int(x * 13 + y * 7))
    h = 2.75 * s
    # Raízes na base
    cyl('Árvore base', (x, y, z + .25 * s), .32 * s, .5 * s, M['trunk'], col, 8, .21 * s)
    cyl('Árvore tronco', (x, y, z + h / 2), .22 * s, h, M['trunk'], col, 10, .12 * s)
    # 3 galhos principais saindo do topo do tronco
    for k in range(3):
        a = k * (2 * PI / 3) + rnd.uniform(-.3, .3)
        b_start = (x, y, z + h * .72)
        b_end = (x + .72 * s * math.cos(a), y + .72 * s * math.sin(a), z + h * 1.08)
        beam('Árvore galho', b_start, b_end, .085 * s, M['trunk'], col, 6, smooth=True)

    if cherry:
        mats = [M['cherry'], M['cherry_light'], M['cherry']]
    else:
        mats = [M['leaf_dark'], M['leaf'], M['leaf2']]

    # Copa em camadas orgânicas suaves (sombra embaixo, luz no topo)
    lobes = [
        (0.0, 0.0, .95, 1.55, mats[1]),
        (.90, .32, .45, 1.12, mats[0]),
        (-.82, -.42, .50, 1.15, mats[0]),
        (.24, -.90, .38, 1.02, mats[1]),
        (-.34, .78, .62, 1.06, mats[1]),
        (.18, .12, 1.82, 1.05, mats[2]),
        (-.45, -.15, 1.48, .92, mats[2]),
    ]
    for dx, dy, dz, r, mm in lobes:
        jx = rnd.uniform(-.08, .08) * s
        jy = rnd.uniform(-.08, .08) * s
        ico('Árvore copa', (x + dx * s + jx, y + dy * s + jy, z + h + dz * s),
            r * s, mm, col, (1.04, 1.04, .88), sub=2, smooth=True)


def bush_cluster(x, y, s=1., col=None, flowers=True, seed=0):
    """Moita arredondada verde-escura com tufos floridos delicados."""
    col = col or COLS['10_VEGETACAO']
    rnd = random.Random(seed)
    # Folhagem densa em 4 lóbulos suaves
    for k, (dx, dy, dz, rr, mm) in enumerate([
        (0.0, 0.0, .38, .58, M['hedge']),
        (.46, .22, .30, .44, M['leaf']),
        (-.42, .30, .32, .46, M['leaf_dark']),
        (.08, -.44, .28, .42, M['hedge']),
    ]):
        a = seed * 0.7
        ca, sa = math.cos(a), math.sin(a)
        rx = x + (dx * ca - dy * sa) * s
        ry = y + (dx * sa + dy * ca) * s
        ico('Moita', (rx, ry, G + dz * s), (rr + rnd.uniform(-.03, .05)) * s, mm, col, (1.05, 1.05, .78), 2, True)
    if flowers:
        fm = [M['flower_a'], M['flower_b'], M['flower_c'], M['flower_d']]
        for k in range(8):
            a = rnd.random() * 2 * PI
            rr = rnd.uniform(.15, .68) * s
            fx = x + rr * math.cos(a)
            fy = y + rr * math.sin(a)
            fz = G + (.52 + (1.0 - rr / (.8 * s)) * .16) * s
            ico('Flor', (fx, fy, fz), .085 * s, fm[(k + seed) % 4], col, (1.1, 1.1, .75), sub=1, smooth=True)


def flower_bed(x, y, w, d, col=None, seed=0):
    """Canteiro baixo com base de tijolo, borda chanfrada de pedra creme, folhagem e flores quentes."""
    col = col or COLS['10_VEGETACAO']
    box('Canteiro base', (x, y, G + .14), (w, d, .28), M['brick'], col, bevel=.03)
    box('Canteiro borda', (x, y, G + .30), (w + .14, d + .14, .08), M['stone'], col, bevel=.025)
    box('Canteiro terra', (x, y, G + .32), (w - .26, d - .26, .06), M['soil'], col, bevel=.0)
    rnd = random.Random(seed)
    fm = [M['flower_a'], M['flower_b'], M['flower_d'], M['flower_c']]
    # Almofadas verdes de base
    nx = max(2, int(w / .95))
    ny = max(2, int(d / .95))
    for ix in range(nx):
        for iy in range(ny):
            fx = x - (w - .7) / 2 + (ix + .5) * (w - .7) / nx + rnd.uniform(-.12, .12)
            fy = y - (d - .7) / 2 + (iy + .5) * (d - .7) / ny + rnd.uniform(-.12, .12)
            ico('Canteiro folha', (fx, fy, G + .42), .28 + rnd.uniform(0, .08),
                M['hedge'] if (ix + iy) % 2 == 0 else M['leaf'], col, (1.1, 1.1, .65), 1, True)
            # Pequeno buquê de 3 flores no topo da almofada
            fmat = fm[(ix + iy + seed) % len(fm)]
            for b in range(3):
                ba = b * 2.1 + rnd.random()
                ico('Canteiro flor', (fx + .12 * math.cos(ba), fy + .12 * math.sin(ba), G + .56 + rnd.uniform(0, .06)),
                    .075 + rnd.uniform(0, .02), fmat, col, (1.1, 1.1, .75), 1, True)


def planter_tree(x, y, s=1., cherry=False, seed=0):
    """Canteiro quadrado de pedra com borda dupla, arbustinhos baixos na base e árvore."""
    c = COLS['10_VEGETACAO']
    box('Canteiro árvore base', (x, y, G + .18), (2.9, 2.9, .36), M['stone_dark'], c, bevel=.04)
    box('Canteiro árvore borda', (x, y, G + .39), (3.1, 3.1, .09), M['stone'], c, bevel=.03)
    box('Terra canteiro', (x, y, G + .41), (2.55, 2.55, .06), M['soil'], c, bevel=.0)
    # Pequenos tufos de verde e flor nos 4 cantos do canteiro
    for sx in (-.88, .88):
        for sy in (-.88, .88):
            ico('Canteiro tufo', (x + sx, y + sy, G + .52), .26, M['hedge'], c, (1.1, 1.1, .7), 1, True)
            ico('Canteiro flor', (x + sx * .92, y + sy * .92, G + .66), .08,
                M['flower_b'] if (sx * sy > 0) else M['flower_a'], c, (1.1, 1.1, .7), 1, True)
    tree(x, y, G + .43, s, cherry, seed=seed)


def bench(x, y, yaw=0.):
    """Banco de praça aconchegante ripado em madeira quente com pés e braços de ferro (fiel à referência)."""
    c = COLS['11_MOBILIARIO']
    ca, sa = math.cos(yaw), math.sin(yaw)

    def at(dx, dy):
        return (x + dx * ca - dy * sa, y + dx * sa + dy * ca)

    # 3 ripas do assento
    for i, dy in enumerate((-.16, -.02, .12)):
        px, py = at(0, dy)
        box(f'Banco assento {i}', (px, py, G + .45), (1.88, .115, .048),
            M['wood_warm'] if i != 1 else M['wood'], c, yaw, .012)
    # 3 ripas do encosto levemente reclinadas
    for i, (dy, dz) in enumerate(((.21, .64), (.24, .77), (.27, .90))):
        px, py = at(0, dy)
        box(f'Banco encosto {i}', (px, py, G + dz), (1.88, .048, .105),
            M['wood_warm'] if i != 1 else M['wood'], c, rot_xyz=(-0.18, 0.0, yaw), bevel=.012)
    # Estruturas laterais de ferro (pernas, apoios de braço e travessa inferior)
    for sx in (-.82, .82):
        px, py = at(sx, -.20)
        box('Banco perna F', (px, py, G + .31), (.065, .065, .62), M['iron'], c, yaw, .008)
        px, py = at(sx, .18)
        box('Banco perna T', (px, py, G + .22), (.065, .065, .44), M['iron'], c, yaw, .008)
        px, py = at(sx, .24)
        box('Banco haste', (px, py, G + .70), (.055, .055, .54), M['iron'], c, rot_xyz=(-0.18, 0.0, yaw), bevel=.008)
        px, py = at(sx, -.01)
        box('Banco travessa lat', (px, py, G + .41), (.055, .42, .05), M['iron'], c, yaw, .006)
        px, py = at(sx, -.01)
        box('Banco braço', (px, py, G + .62), (.08, .48, .048), M['iron'], c, yaw, .01)
    # Suporte central + barra inferior
    px, py = at(0, -.01)
    box('Banco suporte', (px, py, G + .41), (.05, .38, .045), M['iron'], c, yaw, .0)
    px, py = at(0, .0)
    box('Banco barra inf', (px, py, G + .21), (1.60, .04, .04), M['iron'], c, yaw, .0)


def trash_bin(x, y, yaw=0.):
    """Lixeira de praça ripada em madeira e ferro (idêntica à colagem de referência)."""
    c = COLS['11_MOBILIARIO']
    # Base e aro superior de ferro
    box('Lixeira base', (x, y, G + .04), (.54, .54, .08), M['iron'], c, yaw, .01)
    box('Lixeira corpo', (x, y, G + .44), (.46, .46, .74), M['wood_dark'], c, yaw, .01)
    # Ripas verticais de madeira quente nos 4 lados
    ca, sa = math.cos(yaw), math.sin(yaw)
    for side in range(4):
        sa_s = yaw + side * PI / 2
        cs, ss = math.cos(sa_s), math.sin(sa_s)
        for off in (-.15, 0.0, .15):
            rx = x + .24 * cs - off * ss
            ry = y + .24 * ss + off * cs
            box('Lixeira ripa', (rx, ry, G + .44), (.035, .10, .68), M['wood_warm'], c, sa_s, .006)
    # Cantoneiras + tampa aberta de ferro
    box('Lixeira aro', (x, y, G + .82), (.56, .56, .08), M['iron'], c, yaw, .015)
    box('Lixeira abertura', (x, y, G + .85), (.38, .38, .04), M['check_dark'], c, yaw, .0)


LAMP_COUNT = [0]


def lamp(x, y, h=3.75):
    """Poste clássico ornamentado da praça (pedestal escalonado, lanterna de 4 lados, vidro quente e chapéu)."""
    c = COLS['11_MOBILIARIO']
    # Pedestal escalonado
    cyl('Poste plinto', (x, y, G + .14), .22, .28, M['iron'], c, 8, .18, smooth=False)
    cyl('Poste base', (x, y, G + .55), .15, .56, M['iron'], c, 8, .09, smooth=True)
    cyl('Poste anel base', (x, y, G + .84), .12, .08, M['iron'], c, 10, .12, smooth=False)
    # Haste principal afunilada + colarinho decorativo
    cyl('Poste haste', (x, y, G + .84 + (h - .84) / 2), .075, h - .84, M['iron'], c, 10, .052, smooth=True)
    cyl('Poste colar', (x, y, G + h - .14), .13, .10, M['iron'], c, 10, .08, smooth=False)
    # Lanterna (base, vidro quente, 4 hastes de ferro, chapéu piramidal e pináculo)
    cyl('Poste lanterna base', (x, y, G + h + .03), .14, .07, M['iron'], c, 6, .20, smooth=False)
    cyl('Poste lanterna vidro', (x, y, G + h + .28), .16, .44, M['lamp'], c, 6, .22, smooth=False)
    for k in range(4):
        a = k * PI / 2 + PI / 4
        beam('Poste lanterna haste',
             (x + .17 * math.cos(a), y + .17 * math.sin(a), G + h + .05),
             (x + .23 * math.cos(a), y + .23 * math.sin(a), G + h + .50),
             .016, M['iron'], c, 5)
    cyl('Poste chapéu', (x, y, G + h + .56), .30, .14, M['iron'], c, 6, .06, smooth=False)
    ico('Poste pináculo', (x, y, G + h + .68), .055, M['gold'], c, sub=1, smooth=True)
    LAMP_COUNT[0] += 1
    marker('LUZ_POSTE_%02d' % LAMP_COUNT[0], (x, y, G + h + .18))


def bollard_lamp(x, y):
    """Balizador baixo quente de caminho (igual ao de 03_praca_rivals_cup.png)."""
    c = COLS['11_MOBILIARIO']
    box('Balizador base', (x, y, G + .04), (.26, .26, .08), M['iron'], c, bevel=.01)
    box('Balizador corpo', (x, y, G + .34), (.18, .18, .54), M['iron'], c, bevel=.01)
    box('Balizador vidro', (x, y, G + .68), (.15, .15, .18), M['lamp_bollard'], c, bevel=.0)
    box('Balizador topo', (x, y, G + .80), (.22, .22, .06), M['iron'], c, bevel=.01)


def signpost(x, y, yaw, blades):
    """Placa direcional aconchegante de madeira/azul Rivals com múltiplas setas."""
    c = COLS['11_MOBILIARIO']
    cyl('Placa poste base', (x, y, G + .10), .12, .20, M['stone_dark'], c, 8, .10, smooth=False)
    cyl('Placa poste', (x, y, G + 1.35), .055, 2.55, M['wood_dark'], c, 8, .05)
    ico('Placa topo', (x, y, G + 2.66), .07, M['gold'], c, sub=1, smooth=True)
    for k, (label, dyaw, dz) in enumerate(blades):
        a = yaw + dyaw
        ca, sa = math.cos(a), math.sin(a)
        px, py = x + .42 * ca, y + .42 * sa
        box(f'Placa seta {k}', (px, py, G + dz), (.92, .055, .24), M['navy'], c, a, .01)
        box(f'Placa borda {k}', (px, py, G + dz + .11), (.92, .062, .025), M['gold'], c, a, .0)
        # Texto frente e verso
        text(f'Placa txt F {k}', label, (px - .038 * sa, py + .038 * ca, G + dz), .12,
             M['check_light'], c, (PI / 2, 0, a + PI), .008)
        text(f'Placa txt B {k}', label, (px + .038 * sa, py - .038 * ca, G + dz), .12,
             M['check_light'], c, (PI / 2, 0, a), .008)


def aframe_board(x, y, yaw, title_txt):
    """Cavalete A-frame de madeira com lousa e faixa xadrez no topo."""
    c = COLS['11_MOBILIARIO']
    ca, sa = math.cos(yaw), math.sin(yaw)
    for side in (-1, 1):
        tilt = side * 0.22
        ox = x - side * .18 * sa
        oy = y + side * .18 * ca
        box('Cavalete moldura', (ox, oy, G + .54), (.76, .045, 1.02), M['wood'], c,
            rot_xyz=(tilt, 0.0, yaw), bevel=.01)
        ox2 = x - side * .205 * sa
        oy2 = y + side * .205 * ca
        box('Cavalete lousa', (ox2, oy2, G + .52), (.64, .02, .76), M['chalkboard'], c,
            rot_xyz=(tilt, 0.0, yaw), bevel=.0)
        # Faixa xadrez no topo do cavalete
        ox3 = x - side * .155 * sa
        oy3 = y + side * .155 * ca
        checker_panel('Cavalete xadrez', (ox3, oy3, G + .94), .66, .12, 6, 1, c,
                      rot=(tilt, 0.0, yaw), wave=0.0, thick=.032)
    # Texto legível no lado frontal (-Y local -> voltado para frente)
    text('Cavalete txt', title_txt, (x - .225 * sa, y + .225 * ca, G + .54), .13,
         M['gold_glow'], c, (PI / 2 - .22, 0, yaw + PI), .006)


def fence_line(name, a, b, col, h=1.0, gap=.22):
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    yaw = math.atan2(d.y, d.x)
    mid = (a + b) / 2
    box(name + ' corrimão', (mid.x, mid.y, G + h), (L, .06, .06), M['iron'], col, yaw, .0)
    box(name + ' travessa', (mid.x, mid.y, G + .15), (L, .05, .05), M['iron'], col, yaw, .0)
    k = max(1, int(L / gap))
    for i in range(k + 1):
        p = a + d * (i / k)
        box(name + ' barra', (p.x, p.y, G + h / 2), (.03, .03, h), M['iron'], col, bevel=.0)


def fence_arc(name, c, r, a0, a1, col, h=1.0):
    n = max(3, int(abs(a1 - a0) * r / 1.35))
    pts = [(c[0] + r * math.cos(a0 + (a1 - a0) * i / n), c[1] + r * math.sin(a0 + (a1 - a0) * i / n))
           for i in range(n + 1)]
    for i in range(n):
        fence_line(f'{name} {i}', pts[i], pts[i + 1], col, h)


def checker_disc(name, c, r, col, n_ring=6, n_seg=24):
    v, f, mi = [], [], []
    for j in range(n_ring):
        r0, r1 = r * j / n_ring, r * (j + 1) / n_ring
        for i in range(n_seg):
            a0, a1 = 2 * PI * i / n_seg, 2 * PI * (i + 1) / n_seg
            base = len(v)
            for rr, aa in [(r0, a0), (r1, a0), (r1, a1), (r0, a1)]:
                v.append((rr * math.cos(aa), rr * math.sin(aa), 0))
            f.append((base, base + 1, base + 2, base + 3))
            mi.append((i + j) % 2)
    o = mesh_obj(name, v, f, [M['check_dark'], M['check_light']], col, (c[0], c[1], G + .03))
    for poly, k in zip(o.data.polygons, mi):
        poly.material_index = k
    return o


# =================================================================== PISO
c = COLS['01_PISO']
ARENA = (0., 4.)        # centro da arena
R_TRACK = 9.0           # raio útil da mesa-pista central
R_STEP0 = 10.4          # primeiro degrau da arquibancada
R_PROM = 18.5           # passeio circular externo

box('Gramado base praça', (0, 1.75, G + .01), (62, 58.5, .02), M['grass'], c, bevel=.0)
disc('Passeio circular', (ARENA[0], ARENA[1], G + .02), R_PROM, .04, M['paver'], c, 96)
ring('Faixa passeio externo', (ARENA[0], ARENA[1], G + .02), R_PROM - .55, R_PROM, .046, M['paver_dark'], c, n=96)
ring('Faixa passeio interno', (ARENA[0], ARENA[1], G + .02), R_STEP0 + 3.85, R_STEP0 + 4.30, .046, M['paver_light'], c, n=96)
# Eixo principal sul (entrada pela avenida) até a arena
box('Eixo sul', (0, -21, G + .025), (8, 13, .05), M['paver'], c, bevel=.0)
for x in (-4.2, 4.2):
    box('Eixo sul borda', (x, -21, G + .03), (.42, 13, .06), M['paver_dark'], c, bevel=.01)
# Tapete de pedras claras no centro do eixo sul
box('Eixo sul centro', (0, -20.5, G + .032), (3.4, 11.5, .045), M['paver_light'], c, bevel=.0)
# Eixos leste e oeste até as calçadas
box('Eixo oeste', (-25.5, 4, G + .025), (12, 5, .05), M['paver'], c, bevel=.0)
box('Eixo leste', (25.5, 4, G + .025), (12, 5, .05), M['paver'], c, bevel=.0)
for y_b in (1.35, 6.65):
    box('Eixo O borda', (-25.5, y_b, G + .03), (12, .32, .055), M['paver_dark'], c, bevel=.0)
    box('Eixo L borda', (25.5, y_b, G + .03), (12, .32, .055), M['paver_dark'], c, bevel=.0)
# Entradas norte, dos dois lados do palco
for x in (-14, 14):
    box('Passagem norte', (x, 25, G + .025), (5, 12.5, .05), M['paver'], c, bevel=.0)
# Pátios dos cantos com molduras
box('Pátio terraço NO', (-22, 22, G + .025), (17, 17, .05), M['paver_light'], c, bevel=.0)
box('Pátio pergolado NE', (22, 23, G + .025), (17, 15, .05), M['paver_light'], c, bevel=.0)
box('Pátio pista oito SO', (-19, -16, G + .02), (22, 16, .04), M['paver_light'], c, bevel=.0)
disc('Pátio fonte', (21, -3, G + .02), 6.8, .045, M['paver_light'], c, 64)
ring('Pátio fonte borda', (21, -3, G + .02), 6.4, 6.85, .052, M['paver_dark'], c, n=64)

# =================================================================== ARENA CENTRAL
c = COLS['02_ARENA']
ax, ay = ARENA
disc('Arena piso', (ax, ay, G + .03), R_STEP0, .06, M['paver_dark'], c, 96)
OPEN = math.radians(42)
a0, a1 = -PI / 2 + OPEN, 3 * PI / 2 - OPEN
for k in range(4):
    r_in = R_STEP0 + k * .95
    ring(f'Arquibancada degrau {k + 1}', (ax, ay, G), r_in, R_STEP0 + 4 * .95, .42 * (k + 1), M['stone'], c, a0, a1, 96)
    # Faixa de assento de madeira quente sobre os degraus da arquibancada
    ring(f'Arquibancada madeira {k + 1}', (ax, ay, G + .42 * (k + 1)), r_in + .08, r_in + .72, .05, M['wood_warm'], c, a0 + .03, a1 - .03, 72)
# Escadaria central de acesso (norte)
for k in range(4):
    box(f'Escada arena {k + 1}', (ax, ay + R_STEP0 + k * .95 + .47, G + .21 * (k + 1)),
        (3.0, .95, .42 * (k + 1) - .2), M['paver'], c, bevel=.02)
# Mesa-pista central
TABLE_H = .85
cyl('Mesa-pista base', (ax, ay, G + TABLE_H / 2), R_TRACK - .2, TABLE_H, M['wood_dark'], c, 64, smooth=True)
ring('Mesa-pista rodapé', (ax, ay, G), R_TRACK - .15, R_TRACK + .05, .14, M['stone_dark'], c, n=64)
disc('Mesa-pista tampo', (ax, ay, G + TABLE_H), R_TRACK, .1, M['grass'], c, 96)
ring('Mesa-pista borda', (ax, ay, G + TABLE_H), R_TRACK - .18, R_TRACK + .08, .17, M['wood_warm'], c, n=96)
fence_arc('Grade arena', (ax, ay), R_TRACK + .55, a0 - .2, a1 + .2, c, .95)


def arena_track_pts(n=200):
    pts = []
    for i in range(n):
        t = 2 * PI * i / n
        r = 5.8 + .7 * math.cos(2 * t) + 1.1 * math.cos(3 * t + .4)
        pts.append((ax + r * math.cos(t), ay + r * math.sin(t), G + TABLE_H + .15))
    return pts


trk = arena_track_pts()
ribbon('Pista arena', trk, 1.4, M['track'], c, .06)
ribbon('Pista arena faixa', [(x, y, z + .005) for x, y, z in trk], .05, M['track_line'], c, .01)
kerbs('Zebra arena ext', trk, .78, c)
kerbs('Zebra arena int', trk, -.78, c)
for i, mm in enumerate([M['car_a'], M['car_b'], M['car_c'], M['car_d'], M['car_a'], M['car_b'], M['car_c'], M['car_d']]):
    p0, p1 = trk[i * 25], trk[i * 25 + 1]
    yaw = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    off = .32 if i % 2 else -.32
    mini_car(f'Miniatura arena {i + 1}', (p0[0] - off * math.sin(yaw), p0[1] + off * math.cos(yaw), p0[2]), yaw, mm, c, 1.6)

# Pórtico de largada com banner quadriculado e semáforo de largada
g0, g1 = Vector(trk[0]), Vector(trk[1])
gd = (g1 - g0)
gd.z = 0
gd.normalize()
gn = Vector((-gd.y, gd.x, 0))
gyaw = math.atan2(gd.y, gd.x)
for s in (-1, 1):
    q = g0 + gn * 1.15 * s
    box('Pórtico largada pilar', (q.x, q.y, G + TABLE_H + .80), (.14, .14, 1.60), M['steel'], c, bevel=.01)
box('Pórtico largada topo', (g0.x, g0.y, G + TABLE_H + 1.62), (.22, 2.55, .14), M['navy'], c, gyaw, .01)
checker_panel('Pórtico xadrez', (g0.x, g0.y, G + TABLE_H + 1.44), 2.30, .28, 10, 2, c,
              rot=(0, 0, gyaw + PI / 2), wave=0.0, thick=.05)
# Semáforo de largada (luzes vermelha/verde)
for k, off_l in enumerate((-0.45, 0.0, 0.45)):
    lp = g0 + gn * off_l
    box(f'Largada pod {k}', (lp.x, lp.y, G + TABLE_H + 1.24), (.16, .18, .12), M['check_dark'], c, gyaw, .0)
    ico(f'Largada luz {k}', (lp.x, lp.y, G + TABLE_H + 1.18), .045,
        M['lamp_green'] if k == 1 else M['lamp_red'], c, sub=1, smooth=True)

# Boxes (pit) no centro da mesa com telhado listrado e faixa quadriculada
box('Pit garagens', (ax, ay, G + TABLE_H + .36), (2.6, 1.1, .52), M['stone'], c, .3, .03)
box('Pit portas', (ax + .08, ay - .53, G + TABLE_H + .28), (2.1, .06, .34), M['navy'], c, .3, .0)
box('Pit telhado', (ax, ay, G + TABLE_H + .66), (2.85, 1.35, .09), M['awning_red'], c, .3, .01)
checker_panel('Pit faixa', (ax, ay, G + TABLE_H + .74), 2.5, .16, 12, 1, c, rot=(0, 0, .3), thick=.04)

# =================================================================== PALCO RIVALS CUP (norte)
c = COLS['03_PALCO']
SX, SY = 0., 25.5
box('Palco plataforma', (SX, SY, G + .6), (15.4, 6.6, 1.2), M['navy'], c, bevel=.06)
box('Palco piso madeira', (SX, SY, G + 1.22), (14.8, 6.0, .06), M['wood_dark'], c, bevel=.0)
box('Palco frente LED', (SX, SY - 3.31, G + .62), (15.0, .08, .34), M['blue_glow'], c, bevel=.0)
box('Palco frente ouro', (SX, SY - 3.31, G + 1.05), (15.2, .08, .12), M['gold'], c, bevel=.0)
for k in range(5):
    box(f'Palco degrau {k + 1}', (SX, SY - 3.30 - .35 * (k + 1) + .175, G + 1.2 - .24 * (k + 1) + .12),
        (4.2, .35, .24), M['stone'], c, bevel=.015)

# Treliça com contraventamento diagonal em X (visual real de estrutura de evento!)
for x in (-7.2, 7.2):
    for y in (SY - 3.0, SY + 2.6):
        # 4 tubos finos por torre + diagonais
        for tx in (-.20, .20):
            for ty in (-.20, .20):
                cyl('Treliça tubo', (SX + x + tx, y + ty, G + 4.7), .04, 9.0, M['steel'], c, 6, smooth=False)
        for seg in range(7):
            z0 = G + .5 + seg * 1.2
            z1 = z0 + 1.2
            beam('Treliça diag F', (SX + x - .20, y - .20, z0), (SX + x + .20, y - .20, z1), .022, M['steel'], c, 5)
            beam('Treliça diag B', (SX + x + .20, y + .20, z0), (SX + x - .20, y + .20, z1), .022, M['steel'], c, 5)
for y in (SY - 3.0, SY + 2.6):
    box('Treliça viga', (SX, y, G + 9.05), (15.0, .46, .48), M['steel'], c, bevel=.02)
for x in (-7.2, 7.2):
    box('Treliça viga lateral', (SX + x, SY - .2, G + 9.05), (.46, 6.0, .48), M['steel'], c, bevel=.02)
# Cobertura leve de lona sobre o palco
box('Palco cobertura', (SX, SY - .2, G + 9.36), (15.2, 6.2, .12), M['navy'], c, bevel=.03)

# Telão, placares laterais e coroa dourada
box('Telão moldura', (SX, SY + 2.3, G + 5.0), (9.6, .32, 5.1), M['check_dark'], c, bevel=.04)
box('Telão', (SX, SY + 2.12, G + 5.0), (9.0, .1, 4.5), M['screen'], c, bevel=.0)
# Arco dourado estilizado no topo do telão
box('Telão detalhe ouro', (SX, SY + 2.10, G + 7.45), (4.6, .14, .18), M['gold_glow'], c, bevel=.02)
for x in (-6.0, 6.0):
    box('Placar lateral', (SX + x, SY + 2.2, G + 5.0), (2.2, .22, 3.4), M['screen'], c, bevel=.03)
    box('Placar borda', (SX + x, SY + 2.08, G + 6.72), (2.25, .08, .10), M['purple'], c, bevel=.0)

# Letreiro RIVALS CUP + bandeiras quadriculadas reais nos flancos do palco
box('Letreiro base', (SX, SY - 3.0, G + 8.15), (8.8, .38, 1.5), M['navy'], c, bevel=.04)
text('Letreiro RIVALS CUP', 'RIVALS CUP', (SX, SY - 3.22, G + 8.18), 1.05, M['gold_glow'], c)
box('Letreiro filete', (SX, SY - 3.22, G + 7.36), (8.8, .12, .12), M['gold_glow'], c, bevel=.0)
for s in (-1, 1):
    # Placas quadriculadas ladeando o letreiro
    checker_panel(f'Letreiro xadrez {s}', (SX + s * 5.6, SY - 3.16, G + 8.15), 2.1, 1.25, 6, 4, c, wave=.0, thick=.06)
    # Banners quadriculados verticais grandes pendurados nas torres frontais (igual à referência!)
    checker_panel(f'Palco banner xadrez {s}', (SX + s * 7.2, SY - 3.32, G + 4.9), 1.35, 4.2, 4, 10, c, wave=.04, thick=.04)
    # Banners roxos Rivals nos cantos externos
    box(f'Palco banner roxo {s}', (SX + s * 8.6, SY - 2.9, G + 4.4), (1.05, .05, 3.2), M['purple'], c, bevel=.0)
    checker_panel(f'Palco banner barra {s}', (SX + s * 8.6, SY - 2.92, G + 2.95), 1.05, .36, 4, 2, c, wave=.0, thick=.06)
    cyl(f'Palco banner mastro {s}', (SX + s * 8.6, SY - 2.9, G + 3.2), .05, 6.4, M['iron'], c, 8)
    beam(f'Palco banner braco {s}', (SX + s * 8.0, SY - 2.9, G + 6.05), (SX + s * 9.2, SY - 2.9, G + 6.05), .03, M['iron'], c, 6)

# Troféu e pódio 1-2-3
for k, (x, h, lbl) in enumerate([(-1.65, .56, '2'), (0.0, .88, '1'), (1.65, .38, '3')]):
    box(f'Pódio {k + 1}', (SX + x, SY + .3, G + 1.25 + h / 2), (1.55, 1.35, h), M['stone'], c, bevel=.04)
    box(f'Pódio topo {k + 1}', (SX + x, SY + .3, G + 1.25 + h + .03), (1.62, 1.42, .06), M['gold'], c, bevel=.01)
    text(f'Pódio num {k + 1}', lbl, (SX + x, SY - .40, G + 1.25 + h * .55), .38, M['navy'], c)
cyl('Troféu base', (SX, SY + .3, G + 2.18 + .16), .34, .32, M['check_dark'], c, 16, smooth=False)
cyl('Troféu anel', (SX, SY + .3, G + 2.52), .22, .08, M['gold'], c, 16, smooth=True)
cyl('Troféu haste', (SX, SY + .3, G + 2.78), .095, .48, M['gold'], c, 12, smooth=True)
cyl('Troféu taça', (SX, SY + .3, G + 3.35), .20, .72, M['gold'], c, 18, .48, smooth=True)
for s in (-1, 1):
    beam(f'Troféu alça {s}a', (SX + s * .36, SY + .3, G + 3.55), (SX + s * .56, SY + .3, G + 3.35), .035, M['gold'], c, 6, True)
    beam(f'Troféu alça {s}b', (SX + s * .56, SY + .3, G + 3.35), (SX + s * .28, SY + .3, G + 3.05), .035, M['gold'], c, 6, True)

# Arquibancadas laterais do palco com assentos de madeira
for s in (-1, 1):
    for k in range(4):
        hh = .25 * (k + 1) * 2
        box(f'Arquibancada palco {k + 1}', (SX + s * 10.6, SY - 1.4 + k * .8, G + hh / 2), (4.0, .8, hh), M['stone'], c, bevel=.02)
        box(f'Arquibancada palco mad {k + 1}', (SX + s * 10.6, SY - 1.4 + k * .8, G + hh + .025), (3.9, .62, .05), M['wood_warm'], c, bevel=.01)
# Caixas de som
for x in (-8.3, 8.3):
    box('Caixa de som', (SX + x, SY - 2.6, G + 1.05), (1.05, 1.0, 2.1), M['check_dark'], c, bevel=.05)
    cyl('Caixa cone A', (SX + x, SY - 3.12, G + 1.50), .30, .06, M['steel'], c, 14, rot=(PI / 2, 0, 0), smooth=False)
    cyl('Caixa cone B', (SX + x, SY - 3.12, G + .78), .34, .06, M['steel'], c, 14, rot=(PI / 2, 0, 0), smooth=False)
# Refletores na viga frontal da treliça
for k, x in enumerate((-6.0, -2.2, 2.2, 6.0)):
    box(f'Refletor {k + 1}', (SX + x, SY - 3.0, G + 8.55), (.45, .45, .5), M['check_dark'], c, bevel=.06)
    cyl(f'Refletor lente {k + 1}', (SX + x, SY - 3.0, G + 8.28), .18, .06, M['lamp'], c, 12, smooth=False)
    marker('LUZ_PALCO_%d' % (k + 1), (SX + x, SY - 3.0, G + 8.2))
marker('ALVO_LUZ_PALCO', (SX, SY - .5, G + 1.3))

# =================================================================== PISTA EM OITO ELEVADA (sudoeste)
c = COLS['04_PISTA_OITO']
EX, EY, EA = -19.0, -16.0, 8.6
EH = 1.15


def eight_pts(n=180):
    pts = []
    for i in range(n):
        t = 2 * PI * i / n
        d = 1 + math.sin(t) ** 2
        x = EA * math.cos(t) / d
        y = EA * math.sin(t) * math.cos(t) / d * 1.35
        z = G + EH + .45 * math.sin(t)
        pts.append((EX + x, EY + y, z))
    return pts


e8 = eight_pts()
ribbon('Pista oito', e8, 1.3, M['track'], c, .1)
ribbon('Pista oito faixa', [(x, y, z + .005) for x, y, z in e8], .05, M['track_line'], c, .01)
kerbs('Zebra oito ext', e8, .72, c)
kerbs('Zebra oito int', e8, -.72, c)
for i in range(0, len(e8), 12):
    x, y, z = e8[i]
    if abs(x - EX) < 1.0:
        continue
    box('Cavalete pista', (x, y, (G + z - .1) / 2), (.15, .15, z - .1 - G), M['wood'], c, bevel=.01)
    box('Cavalete travessa', (x, y, z - .18), (.18, 1.3, .12), M['wood_dark'], c, bevel=.01)
box('Ponte cruzamento pilar A', (EX, EY - .9, (G + e8[45][2]) / 2), (.18, .18, e8[45][2] - G), M['wood'], c, bevel=.01)
box('Ponte cruzamento pilar B', (EX, EY + .9, (G + e8[45][2]) / 2), (.18, .18, e8[45][2] - G), M['wood'], c, bevel=.01)
for i, mm in enumerate([M['car_c'], M['car_a'], M['car_b'], M['car_d'], M['car_a']]):
    p0, p1 = e8[i * 36 + 5], e8[i * 36 + 6]
    yaw = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    mini_car(f'Miniatura oito {i + 1}', p0, yaw, mm, c, 1.6)
# Pórtico quadriculado pequeno na pista em oito
box('Pista oito arco A', (EX - 6.8, EY - .8, G + EH + .5), (.10, .10, 1.15), M['steel'], c, bevel=.0)
box('Pista oito arco B', (EX - 6.8, EY + .8, G + EH + .5), (.10, .10, 1.15), M['steel'], c, bevel=.0)
checker_panel('Pista oito banner', (EX - 6.8, EY, G + EH + 1.05), 1.8, .26, 8, 2, c, rot=(0, 0, PI / 2), thick=.04)
fence_line('Grade oito sul', (-30.5, -24.5), (-8.5, -24.5), c)
fence_line('Grade oito oeste', (-30.5, -24.5), (-30.5, -8.5), c)

# =================================================================== RIVAIS ROTATIVOS
c = COLS['05_RIVAIS']
RIVALS = [('RIVAL_PRACA_1', 'RIVAL 1', (17.5, -18.5)),
          ('RIVAL_PRACA_2', 'RIVAL 2', (23.0, 12.5)),
          ('RIVAL_PRACA_3', 'RIVAL 3', (-21.5, 9.0))]
for mk, label, (x, y) in RIVALS:
    checker_disc(f'{label} piso xadrez', (x, y), 3.6, c)
    ring(f'{label} borda pedra', (x, y, G + .02), 3.55, 3.82, .07, M['stone_dark'], c, n=48)
    cyl(f'{label} pedestal', (x, y, G + .35), 1.9, .7, M['navy'], c, 32, smooth=True)
    ring(f'{label} anel ouro', (x, y, G + .08), 1.88, 1.98, .08, M['gold'], c, n=48)
    ring(f'{label} anel neon', (x, y, G + .66), 1.85, 1.96, .07, M['blue_glow'], c, n=48)
    cyl(f'{label} tampo', (x, y, G + .73), 1.7, .06, M['check_dark'], c, 32, smooth=False)
    marker(mk.replace('RIVAL_', 'PEDESTAL_RIVAL_'), (x, y, G + .76))
    # Placa do rival com faixa quadriculada e topo dourado
    box(f'{label} placa poste', (x + 2.9, y + 2.9, G + 1.35), (.13, .13, 2.7), M['iron'], c, bevel=.01)
    box(f'{label} placa', (x + 2.9, y + 2.9, G + 2.72), (2.45, .14, .76), M['navy'], c, PI / 4, .02)
    box(f'{label} placa ouro', (x + 2.9, y + 2.9, G + 3.12), (2.48, .16, .08), M['gold'], c, PI / 4, .01)
    text(f'{label} placa texto', label, (x + 2.82, y + 2.82, G + 2.72), .42, M['gold_glow'], c, (PI / 2, 0, PI / 4 + PI))
    # Mesa de duelo refinada do NPC desafiante
    box(f'{label} mesa duelo base', (x - 2.6, y - 2.6, G + .42), (1.35, .74, .82), M['wood_dark'], c, PI / 4, .02)
    box(f'{label} mesa duelo tampo', (x - 2.6, y - 2.6, G + .87), (1.52, .88, .08), M['wood_warm'], c, PI / 4, .02)
    marker(mk, (x - 3.4, y - 3.4, G + .02), PI / 4)

# Bandeiras quadriculadas reais + banners de corrida cercando as bases de rivais e a arena
for k, (x, y, yaw, style, accent) in enumerate([
    (13.6, -13.2, .6, 'checker', None),
    (12.2, -16.8, .2, 'banner', M['red']),
    (25.2, -15.5, 2.5, 'checker', None),
    (27.2, 8.6, 2.2, 'checker', None),
    (18.2, 16.0, -.7, 'banner', M['blue']),
    (-26.0, 13.0, -.4, 'checker', None),
    (-16.5, 5.2, 1.1, 'banner', M['red']),
    (-10.2, -11.5, .4, 'checker', None),
    (10.2, -11.5, 2.7, 'checker', None),
]):
    checkered_flag_pole(f'Bandeira corrida {k}', x, y, yaw, c, h=3.45, style=style, accent_mat=accent)

# =================================================================== FONTE (leste)
c = COLS['06_FONTE']
FX, FY = 21.0, -3.0
for rr, zz, hh, m in [
    (4.0, 0, .55, M['stone']), (3.6, .05, .46, M['water']), (1.25, 0, 1.05, M['stone']),
    (1.85, 1.02, .20, M['stone']), (1.60, 1.08, .16, M['water']), (.36, 1.22, .72, M['stone']),
    (.52, 1.92, .12, M['stone']),
]:
    cyl(f'Fonte {m.name}', (FX, FY, G + zz + hh / 2), rr, hh, m, c, 48 if rr > 2 else 24, smooth=True)
ring('Fonte borda', (FX, FY, G), 3.55, 4.05, .64, M['stone'], c, n=64)
ring('Fonte borda topo', (FX, FY, G + .63), 3.48, 4.14, .09, M['stone_dark'], c, n=64)
cyl('Jato central', (FX, FY, G + 2.5), .11, 1.65, M['water_foam'], c, 12, .04, smooth=True)
cyl('Jato central queda', (FX, FY, G + 1.62), .95, .28, M['water_foam'], c, 18, .22, smooth=True)
for i in range(8):
    a = i * PI / 4
    cyl('Jato anel', (FX + 2.55 * math.cos(a), FY + 2.55 * math.sin(a), G + .90), .055, .75, M['water_foam'], c, 8, .02, smooth=True)
# Anel de flores abraçando a base da fonte (detalhe marcante da referência!)
ring('Fonte canteiro borda', (FX, FY, G), 4.06, 4.82, .26, M['stone_dark'], c, n=48)
ring('Fonte canteiro terra', (FX, FY, G + .24), 4.10, 4.74, .05, M['soil'], c, n=48)
fm_f = [M['flower_a'], M['flower_b'], M['flower_d'], M['flower_c']]
for i in range(20):
    a = i * (2 * PI / 20.0)
    rx, ry = FX + 4.42 * math.cos(a), FY + 4.42 * math.sin(a)
    ico(f'Fonte folha {i}', (rx, ry, G + .36), .28, M['hedge'] if i % 2 == 0 else M['leaf'], c, (1.1, 1.1, .68), 1, True)
    ico(f'Fonte flor {i}', (rx, ry, G + .54), .095, fm_f[i % 4], c, (1.1, 1.1, .75), 1, True)

# =================================================================== PERGOLADO & QUIOSQUE (nordeste)
c = COLS['07_PERGOLADO']
PX, PY = 22.0, 24.0
box('Deck pergolado', (PX, PY, G + .20), (12.2, 8.2, .40), M['wood'], c, bevel=.04)
box('Deck moldura', (PX, PY, G + .38), (12.4, 8.4, .07), M['wood_dark'], c, bevel=.02)
for x in (-5.6, 0, 5.6):
    for y in (-3.6, 3.6):
        box('Pilar pergolado base', (PX + x, PY + y, G + .55), (.48, .48, .35), M['stone'], c, bevel=.03)
        box('Pilar pergolado', (PX + x, PY + y, G + 2.0), (.30, .30, 3.3), M['wood_dark'], c, bevel=.02)
        # Mãos-francesas decorativas nos pilares
        for s_br in (-1, 1):
            if abs(x + s_br) < 6.0:
                beam('Mao francesa', (PX + x, PY + y, G + 2.95), (PX + x + s_br * .65, PY + y, G + 3.55), .06, M['wood_dark'], c, 4)
for y in (-3.6, 3.6):
    box('Viga pergolado', (PX, PY + y, G + 3.62), (12.6, .32, .36), M['wood_dark'], c, bevel=.02)
for k in range(13):
    box('Ripa pergolado', (PX - 6 + k, PY, G + 3.88), (.18, 8.4, .18), M['wood_warm'], c, bevel=.01)
# Trepadeira verde suave nas vigas do pergolado
for k, (vx, vy) in enumerate([(-4.8, -3.6), (-1.8, -3.6), (2.2, -3.6), (4.8, -3.6),
                               (-4.2, 3.6), (0.5, 3.6), (4.5, 3.6)]):
    ico(f'Trepadeira {k}', (PX + vx, PY + vy, G + 3.92), .48, M['leaf'] if k % 2 == 0 else M['hedge'], c, (1.4, .9, .6), 1, True)
    ico(f'Trepadeira flor {k}', (PX + vx + .2, PY + vy - .15, G + 3.78), .10, M['flower_a'] if k % 2 == 0 else M['flower_d'], c, sub=1, smooth=True)
# Festões de luzes cruzando sob o pergolado!
string_lights('Festao pergolado A', (PX - 5.6, PY - 3.6, G + 3.55), (PX + 5.6, PY + 3.6, G + 3.55), .55, 11, c)
string_lights('Festao pergolado B', (PX - 5.6, PY + 3.6, G + 3.55), (PX + 5.6, PY - 3.6, G + 3.55), .55, 11, c)
string_lights('Festao pergolado frente', (PX - 5.6, PY - 3.6, G + 3.52), (PX + 5.6, PY - 3.6, G + 3.52), .40, 9, c)

# Mesas de café com cadeiras e lanternas de mesa
for x in (-3.6, 0.0, 3.6):
    cyl('Mesa pergolado', (PX + x, PY, G + .40 + .72), .64, .065, M['wood_warm'], c, 18, smooth=True)
    cyl('Mesa pé', (PX + x, PY, G + .40 + .36), .075, .72, M['iron'], c, 10)
    cyl('Mesa base', (PX + x, PY, G + .40 + .03), .32, .05, M['iron'], c, 12, smooth=False)
    # Lanterninha quente no centro da mesa
    cyl('Mesa lanterna', (PX + x, PY, G + .40 + .84), .075, .15, M['lamp_string'], c, 8, smooth=False)
    cyl('Mesa lanterna topo', (PX + x, PY, G + .40 + .93), .095, .04, M['iron'], c, 8, smooth=False)
    # 3 cadeiras em volta da mesa
    for ch_i in range(3):
        ca_c = ch_i * (2 * PI / 3) + .4
        cx, cy = PX + x + 1.02 * math.cos(ca_c), PY + 1.02 * math.sin(ca_c)
        box('Cadeira assento', (cx, cy, G + .40 + .44), (.42, .42, .05), M['wood'], c, ca_c, .01)
        box('Cadeira encosto', (cx + .18 * math.cos(ca_c), cy + .18 * math.sin(ca_c), G + .40 + .68),
            (.05, .42, .44), M['wood_warm'], c, ca_c, .01)
        cyl('Cadeira pé', (cx, cy, G + .40 + .22), .045, .44, M['iron'], c, 6)

# Quiosque aconchegante com toldo listrado vermelho e creme, balcão e letreiro
QX, QY = PX + 7.5, PY + 1.4
box('Quiosque corpo', (QX, QY, G + 1.32), (2.75, 2.5, 2.64), M['wood'], c, bevel=.04)
box('Quiosque base', (QX, QY, G + .18), (2.88, 2.62, .36), M['brick'], c, bevel=.02)
box('Quiosque janela', (QX, QY - 1.24, G + 1.56), (1.95, .12, 1.05), M['chalkboard'], c, bevel=.0)
box('Quiosque balcao', (QX, QY - 1.42, G + 1.02), (2.25, .46, .09), M['wood_warm'], c, bevel=.02)
box('Quiosque telhado', (QX, QY, G + 2.74), (3.1, 2.9, .24), M['wood_dark'], c, bevel=.03)
# Toldo listrado sobre a frente do quiosque
for st in range(7):
    sx = QX - 1.26 + st * .42
    box(f'Quiosque toldo {st}', (sx, QY - 1.72, G + 2.38), (.41, 1.05, .09),
        M['awning_red'] if st % 2 == 0 else M['canvas'], c, rot_xyz=(-0.32, 0.0, 0.0), bevel=.0)
box('Quiosque placa', (QX, QY - 1.32, G + 3.04), (2.3, .12, .48), M['navy'], c, bevel=.02)
text('Quiosque txt', 'CAFÉ PIT', (QX, QY - 1.40, G + 3.04), .26, M['gold_glow'], c)
# Lanterninha pendente do quiosque
ico('Quiosque lamp', (QX, QY - 1.55, G + 2.10), .11, M['lamp_string'], c, sub=1, smooth=True)

# =================================================================== TERRAÇO DE MINIATURAS / BARRACAS (noroeste)
c = COLS['08_TERRACO']
TX, TY = -22.0, 22.5
BOOTH_STYLES = [
    (-4.2, 2.8, M['awning_red'], 'MINI BOX', [M['car_a'], M['car_c'], M['car_b']]),
    (3.2, 2.8, M['awning_navy'], 'PISTAS', [M['car_b'], M['car_d'], M['car_a']]),
    (-4.2, -3.6, M['awning_gold'], 'CARDS', [M['car_c'], M['car_b'], M['car_d']]),
]
for k, (bx, by, stripe_mat, b_label, cars_m) in enumerate(BOOTH_STYLES):
    cx, cy = TX + bx, TY + by
    # 4 postes de ferro com sapatas
    for dx in (-1.5, 1.5):
        for dy in (-1.5, 1.5):
            cyl('Tenda sapata', (cx + dx, cy + dy, G + .04), .10, .08, M['iron'], c, 8, smooth=False)
            cyl('Tenda pé', (cx + dx, cy + dy, G + 1.25), .05, 2.5, M['iron'], c, 8)
    # Cobertura piramidal bicolor (listrada por face) + saia frontal
    verts_roof = [
        (-1.72, -1.72, 0), (0, -1.72, 0), (1.72, -1.72, 0),
        (1.72, 0, 0), (1.72, 1.72, 0), (0, 1.72, 0),
        (-1.72, 1.72, 0), (-1.72, 0, 0), (0, 0, .95)
    ]
    faces_roof = [(i, (i + 1) % 8, 8) for i in range(8)]
    ro = mesh_obj(f'Barraca lona {k}', verts_roof, faces_roof, [M['canvas'], stripe_mat], c, (cx, cy, G + 2.48))
    for idx_f, poly in enumerate(ro.data.polygons):
        poly.material_index = idx_f % 2
    # Saia/bando listrado frontal e laterais
    for st in range(6):
        box(f'Barraca saia F {k}_{st}', (cx - 1.38 + st * .55, cy - 1.66, G + 2.34), (.54, .05, .28),
            stripe_mat if st % 2 == 0 else M['canvas'], c, bevel=.0)
    # Plaquinha de madeira no topo frontal da barraca
    box(f'Barraca placa {k}', (cx, cy - 1.68, G + 2.58), (1.75, .08, .34), M['navy'], c, bevel=.01)
    text(f'Barraca txt {k}', b_label, (cx, cy - 1.74, G + 2.58), .19, M['gold_glow'], c)
    # Balcão de madeira ripado + vitrine de vidro com 3 miniaturas coloridas dentro!
    box(f'Barraca balcao {k}', (cx, cy - .15, G + .48), (2.45, .96, .96), M['wood'], c, bevel=.03)
    box(f'Barraca tampo {k}', (cx, cy - .15, G + .98), (2.60, 1.08, .07), M['wood_warm'], c, bevel=.02)
    box(f'Barraca vitrine {k}', (cx, cy - .15, G + 1.18), (2.25, .82, .34), M['glass_case'], c, bevel=.01)
    for ci, cm in enumerate(cars_m):
        mini_car(f'Barraca car {k}_{ci}', (cx - .68 + ci * .68, cy - .15, G + 1.02), .35 * (ci - 1), cm, c, 1.05)
    # Lanterninha quente pendurada sob o centro da tenda
    cyl(f'Barraca fio {k}', (cx, cy, G + 2.75), .012, .50, M['iron'], c, 5)
    ico(f'Barraca lamp {k}', (cx, cy, G + 2.45), .12, M['lamp_string'], c, sub=1, smooth=True)

# Festões ligando as 3 barracas do Terraço de Miniaturas!
string_lights('Festao terraco A', (TX - 2.7, TY + 1.3, G + 2.48), (TX + 1.7, TY + 1.3, G + 2.48), .32, 7, c)
string_lights('Festao terraco B', (TX - 4.2, TY + 1.3, G + 2.48), (TX - 4.2, TY - 2.1, G + 2.48), .30, 6, c)
string_lights('Festao terraco C', (TX - 2.7, TY - 2.1, G + 2.48), (TX + 1.7, TY + 1.3, G + 2.48), .45, 9, c)

# Mesas de piquenique do terraço com bancos
for mx, my in [(4.0, -3.5), (0.0, -6.5)]:
    box('Mesa terraço tampo', (TX + mx, TY + my, G + .76), (1.95, .86, .08), M['wood_warm'], c, bevel=.02)
    for sx in (-.75, .75):
        box('Mesa terraço pé', (TX + mx + sx, TY + my, G + .38), (.10, .74, .74), M['wood_dark'], c, bevel=.01)
    for s in (-1, 1):
        box('Banco terraço', (TX + mx, TY + my + s * .80, G + .44), (1.95, .32, .06), M['wood'], c, bevel=.01)
        for sx in (-.75, .75):
            box('Banco terraço pé', (TX + mx + sx, TY + my + s * .80, G + .22), (.08, .26, .42), M['wood_dark'], c, bevel=.0)

# =================================================================== ENTRADAS & FESTÕES
c = COLS['09_ENTRADAS']


def gate(cx, cy, axis, width, name, add_lights=False):
    """Portal aberto: pilares de pedra com capitel, esfera suave, floreiras de tijolo com borda e bandeirolas em cabo."""
    p_ends = []
    for s in (-1, 1):
        px = cx + (s * width / 2 if axis == 'x' else 0)
        py = cy + (s * width / 2 if axis == 'y' else 0)
        p_ends.append((px, py, G + 3.18))
        box(f'{name} zoco', (px, py, G + .18), (1.16, 1.16, .36), M['stone_dark'], c, bevel=.04)
        box(f'{name} pilar', (px, py, G + 1.44), (1.00, 1.00, 2.25), M['stone'], c, bevel=.05)
        box(f'{name} capitel', (px, py, G + 2.66), (1.24, 1.24, .18), M['stone'], c, bevel=.03)
        cyl(f'{name} pescoco', (px, py, G + 2.82), .22, .16, M['stone_dark'], c, 12, .16, smooth=True)
        ico(f'{name} esfera', (px, py, G + 3.16), .36, M['stone'], c, sub=2, smooth=True)
        # Floreira de tijolo com borda creme e arbustos floridos
        ox = (s * (width / 2 + 2.35) if axis == 'x' else 0)
        oy = (s * (width / 2 + 2.35) if axis == 'y' else 0)
        dims = (3.6, 1.05, .64) if axis == 'x' else (1.05, 3.6, .64)
        dims_top = (3.76, 1.20, .09) if axis == 'x' else (1.20, 3.76, .09)
        box(f'{name} floreira', (cx + ox, cy + oy, G + .32), dims, M['brick'], c, bevel=.03)
        box(f'{name} floreira borda', (cx + ox, cy + oy, G + .66), dims_top, M['stone'], c, bevel=.02)
        for k in (-1, 0, 1):
            hx = cx + ox + (k * 1.1 if axis == 'x' else 0)
            hy = cy + oy + (k * 1.1 if axis == 'y' else 0)
            ico(f'{name} arbusto', (hx, hy, G + .98), .52, M['hedge'] if k == 0 else M['leaf'], c, (1.05, 1.05, .82), 2, True)
            ico(f'{name} flor', (hx, hy, G + 1.36), .11, M['flower_a'] if k % 2 == 0 else M['flower_b'], c, sub=1, smooth=True)

    # Cabo real catenário + bandeirolas triangulares (vermelho, creme, xadrez) entre os pilares
    va, vb = Vector(p_ends[0]), Vector(p_ends[1])
    sag = .42 if width >= 7.0 else .28
    n_seg = 12
    c_pts = [va.lerp(vb, i / n_seg) - Vector((0, 0, sag * math.sin(PI * i / n_seg))) for i in range(n_seg + 1)]
    for i in range(n_seg):
        beam(f'{name} cabo {i}', c_pts[i], c_pts[i + 1], .016, M['iron'], c, 5)
    n_flags = 11 if width >= 7.0 else 7
    flag_mats = [M['red'], M['check_light'], M['navy'], M['check_dark'], M['gold']]
    for k in range(n_flags):
        t = (k + .5) / n_flags
        p = va.lerp(vb, t)
        p.z -= sag * math.sin(PI * t)
        if axis == 'x':
            tri = [(-.18, -.01, 0), (.18, -.01, 0), (0, -.01, -.34),
                   (-.18, .01, 0), (.18, .01, 0), (0, .01, -.34)]
        else:
            tri = [(-.01, -.18, 0), (-.01, .18, 0), (-.01, 0, -.34),
                   (.01, -.18, 0), (.01, .18, 0), (.01, 0, -.34)]
        mesh_obj(f'{name} bandeirola {k}', tri, [(0, 1, 2), (4, 3, 5)],
                 flag_mats[k % len(flag_mats)], c, (p.x, p.y, p.z))

    if add_lights:
        string_lights(f'{name} festao', (va.x, va.y, va.z + .24), (vb.x, vb.y, vb.z + .24), sag * .85, 11, c, .085)


gate(0, -26.8, 'x', 8.0, 'Portal sul', add_lights=True)
gate(-30.3, 4, 'y', 5.0, 'Portal oeste', add_lights=True)
gate(30.3, 4, 'y', 5.0, 'Portal leste', add_lights=True)
for x in (-14, 14):
    gate(x, 30.4, 'x', 5.0, 'Portal norte', add_lights=False)

# Totem de boas-vindas aprimorado na entrada sul (pedestal de pedra, faixa xadrez e letreiro dourado)
box('Totem base', (-7.8, -24.5, G + .22), (.78, 2.75, .44), M['stone'], c, bevel=.04)
box('Totem RIVALS CUP', (-7.8, -24.5, G + 1.82), (.54, 2.45, 2.85), M['navy'], c, bevel=.05)
box('Totem ouro', (-7.8, -24.5, G + 3.28), (.64, 2.60, .14), M['gold'], c, bevel=.02)
checker_panel('Totem xadrez', (-7.50, -24.5, G + 2.95), 2.15, .28, 10, 2, c, rot=(0, 0, PI / 2), thick=.04)
text('Totem texto', 'RIVALS\nCUP', (-7.48, -24.5, G + 1.85), .52, M['gold_glow'], c, (PI / 2, 0, PI / 2))

# =================================================================== VEGETAÇÃO E MOBILIÁRIO
for idx, (x, y, s, ch) in enumerate([
    (-6.5, -15.5, 1.0, True), (8.5, -9.5, 1.0, True), (-29, -2, 1.1, False), (29, -24, 1.1, False),
    (8.5, -24.5, 1.0, False), (-29, 29, 1.1, False), (29, 30, 1.0, False), (-6, 30.2, .9, False),
    (6, 30.2, .9, False), (12.5, 13.5, 1.0, True), (-12.5, 14, 1.0, False), (29.5, 17.5, .9, False),
]):
    planter_tree(x, y, s, ch, seed=idx + 1)

# 14 Postes clássicos da praça (LUZ_POSTE_01 .. LUZ_POSTE_14)
LAMP_POSITIONS = [
    (-11, -9), (11, -9), (-18, 2.5), (18, 2.5), (-12, 17.5), (12, 17.5),
    (-4.5, -14), (4.5, -14), (-4.5, -24.8), (4.5, -24.8), (-27, 4), (27, 4),
    (15.5, -10.5), (-15.5, 17.5),
]
for lx, ly in LAMP_POSITIONS:
    lamp(lx, ly)

# Festões de luzes quentes pendurados ao longo da alameda sul e ligando postes da entrada!
string_lights('Festao alameda O', (-4.5, -24.8, G + 3.55), (-4.5, -14.0, G + 3.55), .65, 10, COLS['11_MOBILIARIO'])
string_lights('Festao alameda L', (4.5, -24.8, G + 3.55), (4.5, -14.0, G + 3.55), .65, 10, COLS['11_MOBILIARIO'])
string_lights('Festao alameda X1', (-4.5, -24.8, G + 3.55), (4.5, -14.0, G + 3.55), .85, 12, COLS['11_MOBILIARIO'])
string_lights('Festao alameda X2', (4.5, -24.8, G + 3.55), (-4.5, -14.0, G + 3.55), .85, 12, COLS['11_MOBILIARIO'])
string_lights('Festao arena sul O', (-4.5, -14.0, G + 3.55), (-11.0, -9.0, G + 3.55), .55, 8, COLS['11_MOBILIARIO'])
string_lights('Festao arena sul L', (4.5, -14.0, G + 3.55), (11.0, -9.0, G + 3.55), .55, 8, COLS['11_MOBILIARIO'])

# Balizadores baixos de caminho (alameda sul + entorno da fonte) — sem bloquear passagem!
for bx, by in [
    (-4.35, -22.2), (4.35, -22.2), (-4.35, -17.5), (4.35, -17.5),
    (15.8, -5.6), (16.4, 0.2), (25.8, 0.8), (26.2, -5.8),
    (-8.8, -11.8), (8.8, -11.8),
]:
    bollard_lamp(bx, by)

# 12 Bancos ripados aconchegantes (orientados para caminhos, fonte e arena)
for x, y, a in [
    (-5.3, -18.5, -PI / 2), (5.3, -18.5, PI / 2),
    (16.0, -7.2, PI / 2.5), (25.6, -7.4, -PI / 3), (25.8, 1.4, -2 * PI / 3),
    (-13.2, -4.0, -PI / 2.6), (13.5, 20.0, PI), (-13.5, 19.8, PI),
    (-24.0, 1.6, 0), (24.0, 6.4, PI),
    (-15.5, 11.2, -PI / 5), (15.8, 9.8, PI + PI / 5),
]:
    bench(x, y, a)

# 10 Lixeiras de praça ripadas ao lado de bancos, portais, quiosque e terraço
for x, y, a in [
    (-5.2, -23.6, 0), (5.2, -23.6, 0),
    (-5.3, -20.15, -PI / 2), (5.3, -20.15, PI / 2),
    (14.6, -6.4, .4), (26.6, -6.2, -.4),
    (-24.8, 6.4, 0), (24.8, 1.6, PI),
    (14.8, 20.8, PI), (-15.0, 20.4, PI),
]:
    trash_bin(x, y, a)

# Placas direcionais e cavaletes A-frame de evento
signpost(5.6, -13.2, 0.0, [
    ('PALCO', 0.0, 2.32),
    ('FONTE', -PI / 2, 2.02),
    ('RIVAIS', -PI / 4, 1.72),
])
signpost(-13.8, 16.5, 0.0, [
    ('TERRACO', PI, 2.28),
    ('PALCO', 0.0, 1.98),
    ('ARENA', -PI / 2, 1.68),
])
aframe_board(5.4, -25.4, -0.35, 'RIVALS\nCUP')
aframe_board(-15.8, 19.2, 0.45, 'MINI\nFEIRA')

# Sebes baixas delimitando gramados
c = COLS['10_VEGETACAO']
for (x, y, w, d) in [(-8.5, -27.0, 4.0, .75), (8.5, -27.0, 4.0, .75), (-30.6, -6, .75, 10), (30.6, -15, .75, 18),
                     (30.6, 22, .75, 12), (-30.6, 22, .75, 12)]:
    box('Sebe', (x, y, G + .45), (w, d, .90), M['hedge'], c, bevel=.18)

# Canteiros floridos com borda de pedra e moitas exuberantes
flower_bed(-7.3, -20.0, 2.3, 4.6, seed=1)
flower_bed(7.3, -20.0, 2.3, 4.6, seed=2)
flower_bed(21.0, -10.5, 5.2, 1.7, seed=3)
flower_bed(-24.0, -0.2, 5.0, 1.7, seed=4)
flower_bed(11.8, -1.5, 1.8, 3.8, seed=5)
flower_bed(-15.5, 14.5, 3.8, 1.6, seed=6)

for k, (x, y, s) in enumerate([
    (27.0, -19.0, 1.1), (13.0, -25.0, 1.0), (28.5, 7.0, 1.0), (15.5, 17.5, .9),
    (-24.0, -5.5, 1.1), (-28.5, 11.5, 1.0), (-17.5, 13.2, .9), (24.5, -24.5, .9),
    (-3.5, 29.8, .85), (3.5, 29.8, .85), (-12.0, -25.5, .85), (27.5, -9.0, .85),
    (14.5, 4.2, .90), (-27.8, 18.0, .95),
]):
    bush_cluster(x, y, s, seed=k)

# =================================================================== MARCADORES GODOT
marker('PONTO_CAMPEONATO_V4', (SX, SY - 5.5, G + .02), 0)
marker('NPC_PRACA_V4', (-3.0, -16.0, G + .02), 0)
marker('ARENA_CENTRO_V4', (ax, ay, G + .02), 0)

# =================================================================== ILUMINAÇÃO E CÂMERAS (revisão Blender)
for o in list(bpy.data.objects):
    if o.name.startswith('PV4 Câmera') or o.name.startswith('PV4 Sol'):
        bpy.data.objects.remove(o, do_unlink=True)
cam_col = COLS['12_MARCADORES']
sun_data = bpy.data.lights.new('PV4 Sol', 'SUN')
sun_data.energy = 5.0
sun_data.color = (1.0, .80, .58)
sun_data.angle = math.radians(2.5)
sun = bpy.data.objects.new('PV4 Sol', sun_data)
sun.rotation_euler = (math.radians(52), 0, math.radians(-35))
link(sun, cam_col)
for o in bpy.data.objects:
    if o.type == 'LIGHT' and o.data.type == 'SUN' and o is not sun:
        o.hide_render = True
for o in bpy.data.objects:
    if o.name.startswith('Poste | raiz') and abs(o.location.x) < 1 and -31.5 < o.location.y < -29:
        for ch in [o] + list(o.children_recursive):
            ch.hide_render = True
            ch.hide_viewport = True


def camera(name, loc, target, lens=28, ortho=None):
    d = bpy.data.cameras.new(name)
    d.lens = lens
    d.clip_end = 2000
    if ortho:
        d.type = 'ORTHO'
        d.ortho_scale = ortho
    o = bpy.data.objects.new(name, d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return link(o, cam_col)


CAMS = [
    camera('PV4 Câmera 01 aérea sul', (0, -62, 34), (0, 2, 0), 30),
    camera('PV4 Câmera 02 topo', (0, 2, 120), (0, 2.001, 0), ortho=112),
    camera('PV4 Câmera 03 entrada sul 1a pessoa', (0, -31.5, G + 1.7), (0, 0, G + 2.2), 22),
    camera('PV4 Câmera 04 arquibancada', (-9.5, 11.5, G + 2.6), (2, -2, G + .8), 22),
    camera('PV4 Câmera 05 rivais e fonte', (8, -22, G + 1.7), (22, -2, G + 1.5), 22),
    camera('PV4 Câmera 06 aérea noroeste', (-48, 46, 30), (0, 0, 0), 30),
]

w = scene.world
if w and w.use_nodes:
    bg = w.node_tree.nodes.get('Background')
    if bg:
        bg.inputs['Color'].default_value = (.62, .74, .92, 1)
        bg.inputs['Strength'].default_value = .45

bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=False)
print('PV4 SALVO', OUT_BLEND)

if RENDER_DIR:
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    r = scene.render
    r.engine = 'BLENDER_EEVEE'
    r.resolution_x, r.resolution_y, r.resolution_percentage = 1600, 900, 100
    r.image_settings.file_format = 'PNG'
    try:
        scene.view_settings.view_transform = 'AgX'
        scene.view_settings.look = 'AgX - Medium High Contrast'
    except Exception:
        pass
    for cam in CAMS:
        scene.camera = cam
        r.filepath = str(RENDER_DIR / (cam.name.replace('PV4 Câmera ', '').replace(' ', '_') + '.png'))
        bpy.ops.render.render(write_still=True)
        print('PV4 RENDER', r.filepath)

# =================================================================== EXPORTAÇÃO GODOT
OUT_GLB = HERE.parent / 'models' / 'city' / 'praca_v4.glb'
EXPORT = '--no-export' not in argv
if EXPORT:
    deps = bpy.context.evaluated_depsgraph_get()
    exp_col = bpy.data.collections.new('PV4_EXPORT')
    scene.collection.children.link(exp_col)
    exported = []
    total_tris = 0
    for key, col in COLS.items():
        if key == '12_MARCADORES':
            continue
        bm = bmesh.new()
        mats = []
        for o in list(col.all_objects):
            if o.type not in {'MESH', 'FONT', 'CURVE'} or o.hide_render:
                continue
            ev = o.evaluated_get(deps)
            me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=False, depsgraph=deps)
            me.transform(o.matrix_world)
            remap = []
            for slot_mat in me.materials:
                if slot_mat not in mats:
                    mats.append(slot_mat)
                remap.append(mats.index(slot_mat))
            for p in me.polygons:
                p.material_index = remap[p.material_index] if remap else 0
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        if not bm.verts:
            bm.free()
            continue
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        total_tris += len(bm.faces)
        out_me = bpy.data.meshes.new('PV4_' + key)
        bm.to_mesh(out_me)
        bm.free()
        for mm in mats:
            out_me.materials.append(mm)
        ob = bpy.data.objects.new('PV4_' + key, out_me)
        exp_col.objects.link(ob)
        exported.append(ob)
    for mk in list(COLS["12_MARCADORES"].objects):
        if mk.type == 'EMPTY':
            exported.append(mk)
    for o in scene.objects:
        o.select_set(False)
    for o in exported:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT_GLB), export_format='GLB', use_selection=True,
                              export_apply=False, export_lights=False, export_cameras=False,
                              export_extras=False, export_yup=True)
    bpy.data.collections.remove(exp_col)
    print('PV4 GLB', OUT_GLB, 'MALHAS', len([o for o in exported if o.type == 'MESH']), 'TRIANGULOS', total_tris)
