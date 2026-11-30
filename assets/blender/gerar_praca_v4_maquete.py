"""PACK SHIFT RIVALS | Praça Central V4 — maquete (blockout) para revisão.

Uso (headless):
  blender -b PackShiftRivals_Cidade_V3.blend --python gerar_praca_v4_maquete.py -- <pasta_renders>

Abre a cidade V3, oculta a praça antiga (PSR_03_PRACA) e constrói a nova praça na
coleção PSR_03_PRACA_V4. Salva em PackShiftRivals_Praca_V4_maquete.blend (não altera
o .blend da cidade nem o GLB usado pela Godot) e renderiza vistas de revisão.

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
HERE = Path(bpy.data.filepath).parent if bpy.data.filepath else Path('.')
OUT_BLEND = HERE / 'PackShiftRivals_Praca_V4_maquete.blend'
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
RENDER_DIR = Path(argv[0]) if argv else None
G = 0.27  # piso do lote

scene = bpy.context.scene

# ---------------------------------------------------------------- coleções
old = bpy.data.collections.get('PSR_03_PRACA')
if old:
    old.hide_render = True
    old.hide_viewport = True
for c in list(bpy.data.collections):
    if c.name.startswith('PSR_03_PRACA_V4'):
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
        return m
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

# Paleta "cozy": tons quentes e terrosos, verdes mais profundos, brancos puxados para creme.
M = {
    'paver': mat('Piso pedra quente', (.60, .47, .35), .85),
    'paver_dark': mat('Piso pedra escura', (.44, .34, .26), .85),
    'paver_light': mat('Piso pedra clara', (.70, .58, .44), .85),
    'stone': mat('Pedra creme', (.80, .70, .56), .8),
    'grass': mat('Grama', (.11, .26, .06), .95),
    'hedge': mat('Arbusto', (.08, .22, .05), .9),
    'leaf': mat('Copa verde', (.14, .33, .07), .9),
    'leaf2': mat('Copa verde clara', (.26, .44, .10), .9),
    'cherry': mat('Copa cerejeira', (.90, .52, .60), .85),
    'trunk': mat('Tronco', (.32, .19, .10)),
    'soil': mat('Terra', (.20, .12, .06), .95),
    'brick': mat('Tijolo canteiro', (.50, .22, .12), .85),
    'wood': mat('Madeira', (.52, .31, .15)),
    'wood_dark': mat('Madeira escura', (.32, .18, .08)),
    'iron': mat('Ferro grade', (.08, .08, .08), .55, .5),
    'steel': mat('Aço treliça', (.42, .42, .44), .4, .7),
    'navy': mat('Azul Rivals', (.06, .07, .18)),
    'purple': mat('Roxo Rivals', (.30, .13, .50)),
    'gold': mat('Dourado', (1.0, .68, .18), .3, .9),
    'gold_glow': mat('Dourado brilho', (1.0, .74, .30), .3, 0., 2.5),
    'blue_glow': mat('Neon azul', (.25, .55, 1.0), .3, 0., 2.5),
    'screen': mat('Telão', (.05, .06, .12), .3, 0., .5),
    'track': mat('Asfalto pista miniatura', (.09, .09, .10), .8),
    'track_line': mat('Faixa pista', (.92, .88, .78)),
    'kerb_red': mat('Zebra vermelha', (.78, .16, .10)),
    'kerb_white': mat('Zebra branca', (.92, .88, .80)),
    'check_dark': mat('Xadrez escuro', (.07, .06, .06)),
    'check_light': mat('Xadrez claro', (.90, .86, .78)),
    'water': mat('Água', (.12, .45, .55), .08),
    'canvas': mat('Lona tenda', (.92, .84, .68)),
    'red': mat('Vermelho bandeira', (.74, .14, .10)),
    'blue': mat('Azul bandeira', (.12, .24, .55)),
    'lamp': mat('Lamp quente', (1.0, .78, .45), .3, 0., 4.0),
    'flower_a': mat('Flor coral', (.92, .36, .28), .8),
    'flower_b': mat('Flor amarela', (.98, .76, .25), .8),
    'flower_c': mat('Flor lilás', (.62, .42, .78), .8),
    'flower_d': mat('Flor branca', (.95, .92, .84), .8),
    'car_a': mat('Miniatura amarela', (.98, .78, .10), .3),
    'car_b': mat('Miniatura azul', (.15, .55, .95), .3),
    'car_c': mat('Miniatura vermelha', (.90, .15, .12), .3),
    'car_d': mat('Miniatura verde', (.20, .80, .35), .3),
    'person': mat('Figurante', (.55, .58, .66)),
}

# ---------------------------------------------------------------- primitivas
def link(o, col):
    col.objects.link(o)
    return o

def mesh_obj(name, verts, faces, m, col, loc=(0, 0, 0), rot=(0, 0, 0)):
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
    return link(o, col)

def box(name, loc, dims, m, col, rot=0., bevel=.03):
    dx, dy, dz = [d / 2 for d in dims]
    v = [(-dx, -dy, -dz), (dx, -dy, -dz), (dx, dy, -dz), (-dx, dy, -dz),
         (-dx, -dy, dz), (dx, -dy, dz), (dx, dy, dz), (-dx, dy, dz)]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    o = mesh_obj(name, v, f, m, col, loc, (0, 0, rot))
    w = min(bevel, dx * .45, dy * .45, dz * .45)
    if w > .006 and min(dx, dy, dz) >= .06:  # chanfro só em peças com corpo; grades e ripas finas ficam retas
        b = o.modifiers.new('Chanfro', 'BEVEL')
        b.width = w
        b.segments = 2 if min(dx, dy, dz) >= .4 else 1
        b.limit_method = 'ANGLE'
    return o

def cyl(name, loc, r, h, m, col, n=24, r_top=None, rot=(0, 0, 0)):
    r2 = r if r_top is None else r_top
    v = [(rr * math.cos(i * 2 * PI / n), rr * math.sin(i * 2 * PI / n), z)
         for rr, z in [(r, -h / 2), (r2, h / 2)] for i in range(n)]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + \
        [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_obj(name, v, f, m, col, loc, rot)

def ring(name, loc, r_in, r_out, h, m, col, a0=0., a1=2 * PI, n=64):
    """Anel (ou arco) sólido, base em loc.z."""
    full = abs(a1 - a0 - 2 * PI) < 1e-6
    steps = n if full else max(4, int(n * (a1 - a0) / (2 * PI)))
    cnt = steps if full else steps + 1
    v = []
    for i in range(cnt):
        a = a0 + (a1 - a0) * i / steps
        ca, sa = math.cos(a), math.sin(a)
        v += [(r_in * ca, r_in * sa, 0), (r_out * ca, r_out * sa, 0), (r_out * ca, r_out * sa, h), (r_in * ca, r_in * sa, h)]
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
    return mesh_obj(name, v, f, m, col, loc)

def disc(name, loc, r, h, m, col, n=48):
    return cyl(name, (loc[0], loc[1], loc[2] + h / 2), r, h, m, col, n)

def ico(name, loc, r, m, col, scale=(1, 1, 1), sub=1):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.scale = scale
    return link(o, col)

def beam(name, a, b, r, m, col, n=8):
    va, vb = Vector(a), Vector(b)
    d = vb - va
    o = cyl(name, tuple((va + vb) / 2), r, d.length, m, col, n)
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
        f += [(a, b, b + 2, a + 2), (a + 3, b + 3, b + 1, a + 1), (a + 1, b + 1, b, a), (a + 2, b + 2, b + 3, a + 3)]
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
    """Zebra vermelha e branca alternada ao longo da borda da pista."""
    side = offset_path(pts, dist)
    side = [(x, y, z + z_add) for x, y, z in side]
    n = len(side)
    for k, i in enumerate(range(0, n, seg_len)):
        chunk = [side[(i + j) % n] for j in range(seg_len + 1)]
        ribbon(f'{name} {k}', chunk, .14, M['kerb_red'] if k % 2 == 0 else M['kerb_white'], col, .05, closed=False)

def mini_car(name, pos, yaw, m, col, scale=1.):
    s = scale
    o = box(name, (pos[0], pos[1], pos[2] + .07 * s), (.42 * s, .2 * s, .09 * s), m, col, yaw, .02)
    box(name + ' cabine', (pos[0] - .03 * s * math.cos(yaw), pos[1] - .03 * s * math.sin(yaw), pos[2] + .14 * s),
        (.2 * s, .16 * s, .07 * s), M['screen'], col, yaw)
    return o

SHOW_FIGURANTES = False  # cilindros de escala; a Godot tem NPCs de verdade


def person(name, loc, col, m=None):
    if not SHOW_FIGURANTES:
        return
    m = m or M['person']
    cyl(name + ' corpo', (loc[0], loc[1], loc[2] + .55), .22, 1.1, m, col, 10, .18)
    ico(name + ' cabeça', (loc[0], loc[1], loc[2] + 1.32), .16, M['stone'], col)

def tree(x, y, z=G, s=1., cherry=False, col=None):
    col = col or COLS['10_VEGETACAO']
    h = 2.6 * s
    cyl('Árvore tronco', (x, y, z + h / 2), .2 * s, h, M['trunk'], col, 8, .13 * s)
    m1, m2 = (M['cherry'], M['cherry']) if cherry else (M['leaf'], M['leaf2'])
    # Copa em vários volumes arredondados (mais cheia e macia que uma esfera só)
    for dx, dy, dz, r, mm in [(0, 0, .9, 1.55, m1), (.85, .3, .45, 1.05, m2), (-.75, -.4, .5, 1.1, m1),
                              (.2, -.85, .35, .95, m2), (-.3, .7, .6, 1.0, m2), (.1, .1, 1.75, .95, m1)]:
        ico('Árvore copa', (x + dx * s, y + dy * s, z + h + dz * s), r * s, mm, col, (1, 1, .9), 2)


def bush_cluster(x, y, s=1., col=None, flowers=True, seed=0):
    """Moita arredondada com algumas flores por cima."""
    col = col or COLS['10_VEGETACAO']
    rnd = random.Random(seed)
    for k in range(3):
        a = k * 2.1 + seed
        ico('Moita', (x + .45 * s * math.cos(a), y + .45 * s * math.sin(a), G + .32 * s),
            (.5 + .15 * rnd.random()) * s, M['hedge'] if k % 2 else M['leaf'], col, (1, 1, .75), 2)
    if flowers:
        fm = [M['flower_a'], M['flower_b'], M['flower_c'], M['flower_d']]
        for k in range(6):
            a = rnd.random() * 2 * PI
            rr = rnd.random() * .7 * s
            ico('Flor', (x + rr * math.cos(a), y + rr * math.sin(a), G + .62 * s + rnd.random() * .12),
                .1 * s, fm[(k + seed) % 4], col, sub=1)


def flower_bed(x, y, w, d, col=None, seed=0):
    """Canteiro baixo com borda de pedra e flores em faixas."""
    col = col or COLS['10_VEGETACAO']
    box('Canteiro flores borda', (x, y, G + .12), (w, d, .24), M['stone'], col, bevel=.05)
    box('Canteiro flores terra', (x, y, G + .25), (w - .3, d - .3, .04), M['soil'], col)
    rnd = random.Random(seed)
    fm = [M['flower_a'], M['flower_b'], M['flower_c'], M['flower_d'], M['leaf2']]
    n = int(w * d * 2.2)
    for k in range(n):
        fx = x + (rnd.random() - .5) * (w - .5)
        fy = y + (rnd.random() - .5) * (d - .5)
        ico('Flor canteiro', (fx, fy, G + .34), .14 + rnd.random() * .06, fm[k % 5], col, (1, 1, .8), 1)

def planter_tree(x, y, s=1., cherry=False):
    c = COLS['10_VEGETACAO']
    box('Canteiro', (x, y, G + .2), (3.0, 3.0, .4), M['stone'], c, bevel=.06)
    box('Terra canteiro', (x, y, G + .41), (2.6, 2.6, .04), M['soil'], c)
    tree(x, y, G + .42, s, cherry)

def bench(x, y, yaw=0.):
    c = COLS['11_MOBILIARIO']
    ca, sa = math.cos(yaw), math.sin(yaw)
    def at(dx, dy):
        return (x + dx * ca - dy * sa, y + dx * sa + dy * ca)
    for dx in (-.75, .75):
        px, py = at(dx, 0)
        box('Banco pé', (px, py, G + .22), (.12, .45, .44), M['iron'], c, yaw)
    px, py = at(0, 0)
    box('Banco assento', (px, py, G + .48), (1.9, .48, .08), M['wood'], c, yaw, .02)
    px, py = at(0, .24)
    box('Banco encosto', (px, py, G + .8), (1.9, .07, .4), M['wood'], c, yaw, .02)

def lamp(x, y, h=3.6):
    c = COLS['11_MOBILIARIO']
    cyl('Poste base', (x, y, G + .2), .16, .4, M['iron'], c, 10)
    cyl('Poste haste', (x, y, G + h / 2), .06, h, M['iron'], c, 8)
    cyl('Poste lanterna', (x, y, G + h + .2), .2, .4, M['lamp'], c, 8, .14)
    cyl('Poste chapéu', (x, y, G + h + .45), .26, .1, M['iron'], c, 8, .05)
    # Ponto de luz para a Godot (cone quente apontando para o chão)
    LAMP_COUNT[0] += 1
    marker('LUZ_POSTE_%02d' % LAMP_COUNT[0], (x, y, G + h + .1))


LAMP_COUNT = [0]

def fence_line(name, a, b, col, h=1.0, gap=.18):
    a, b = Vector(a), Vector(b)
    d = b - a
    L = d.length
    yaw = math.atan2(d.y, d.x)
    mid = (a + b) / 2
    box(name + ' corrimão', (mid.x, mid.y, G + h), (L, .06, .06), M['iron'], col, yaw)
    box(name + ' travessa', (mid.x, mid.y, G + .15), (L, .05, .05), M['iron'], col, yaw)
    k = max(1, int(L / gap))
    for i in range(k + 1):
        p = a + d * (i / k)
        box(name + ' barra', (p.x, p.y, G + h / 2), (.03, .03, h), M['iron'], col)

def fence_arc(name, c, r, a0, a1, col, h=1.0):
    n = max(3, int(abs(a1 - a0) * r / 1.2))
    pts = [(c[0] + r * math.cos(a0 + (a1 - a0) * i / n), c[1] + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    for i in range(n):
        fence_line(f'{name} {i}', pts[i], pts[i + 1], col, h)

def flag(name, x, y, m, col, h=3.2):
    cyl(name + ' mastro', (x, y, G + h / 2), .04, h, M['iron'], col, 6)
    box(name + ' pano', (x + .4, y, G + h - .7), (.75, .04, 1.3), m, col)

def checker_disc(name, c, r, col, n_ring=6, n_seg=24):
    """Disco xadrez feito por setores alternados."""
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

box('Gramado base praça', (0, 1.75, G + .01), (62, 58.5, .02), M['grass'], c)
disc('Passeio circular', (ARENA[0], ARENA[1], G + .02), R_PROM, .04, M['paver'], c, 96)
ring('Faixa passeio externo', (ARENA[0], ARENA[1], G + .02), R_PROM - .5, R_PROM, .045, M['paver_dark'], c, n=96)
# Eixo principal sul (entrada pela avenida) até a arena
box('Eixo sul', (0, -21, G + .025), (8, 13, .05), M['paver'], c)
for x in (-4.2, 4.2):
    box('Eixo sul borda', (x, -21, G + .03), (.4, 13, .06), M['paver_dark'], c)
# Eixos leste e oeste até as calçadas
box('Eixo oeste', (-25.5, 4, G + .025), (12, 5, .05), M['paver'], c)
box('Eixo leste', (25.5, 4, G + .025), (12, 5, .05), M['paver'], c)
# Entradas norte, dos dois lados do palco
for x in (-14, 14):
    box('Passagem norte', (x, 25, G + .025), (5, 12.5, .05), M['paver'], c)
# Pátios dos cantos
box('Pátio terraço NO', (-22, 22, G + .025), (17, 17, .05), M['paver_light'], c)
box('Pátio pergolado NE', (22, 23, G + .025), (17, 15, .05), M['paver_light'], c)
box('Pátio pista oito SO', (-19, -16, G + .02), (22, 16, .04), M['paver_light'], c)
disc('Pátio fonte', (21, -3, G + .02), 6.5, .045, M['paver_light'], c, 64)

# =================================================================== ARENA CENTRAL
c = COLS['02_ARENA']
ax, ay = ARENA
disc('Arena piso', (ax, ay, G + .03), R_STEP0, .06, M['paver_dark'], c, 96)
# Arquibancada em ferradura, aberta para o sul (entrada principal)
OPEN = math.radians(42)  # meia-abertura
a0, a1 = -PI / 2 + OPEN, 3 * PI / 2 - OPEN
for k in range(4):
    r_in = R_STEP0 + k * .95
    ring(f'Arquibancada degrau {k + 1}', (ax, ay, G), r_in, R_STEP0 + 4 * .95, .42 * (k + 1), M['stone'], c, a0, a1, 96)
# Escadaria central de acesso (norte), recorte visual
for k in range(4):
    box(f'Escada arena {k + 1}', (ax, ay + R_STEP0 + k * .95 + .47, G + .21 * (k + 1)), (3.0, .95, .42 * (k + 1) - .2), M['paver'], c)
# Mesa-pista central (altura de cintura, carrinhos de exibição)
TABLE_H = .85
cyl('Mesa-pista base', (ax, ay, G + TABLE_H / 2), R_TRACK - .2, TABLE_H, M['wood_dark'], c, 64)
disc('Mesa-pista tampo', (ax, ay, G + TABLE_H), R_TRACK, .1, M['grass'], c, 96)
ring('Mesa-pista borda', (ax, ay, G + TABLE_H), R_TRACK - .15, R_TRACK + .05, .16, M['wood'], c, n=96)
fence_arc('Grade arena', (ax, ay), R_TRACK + .55, a0 - .2, a1 + .2, c, .95)

def arena_track_pts(n=200):
    """Circuito de três lobos (curva polar suave, sem auto-cruzamento), r entre ~3.9 e ~7.6."""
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
# Pórtico de largada sobre o traçado (perpendicular à pista no ponto t=0)
g0, g1 = Vector(trk[0]), Vector(trk[1])
gd = (g1 - g0)
gd.z = 0
gd.normalize()
gn = Vector((-gd.y, gd.x, 0))
gyaw = math.atan2(gd.y, gd.x)
for s in (-1, 1):
    q = g0 + gn * 1.1 * s
    box('Pórtico largada pilar', (q.x, q.y, G + TABLE_H + .75), (.12, .12, 1.5), M['steel'], c)
box('Pórtico largada faixa', (g0.x, g0.y, G + TABLE_H + 1.5), (.15, 2.4, .3), M['check_light'], c, gyaw)
# Boxes (pit) no centro da mesa
box('Pit garagens', (ax, ay, G + TABLE_H + .35), (2.4, 1.0, .5), M['stone'], c, .3, .04)
box('Pit telhado', (ax, ay, G + TABLE_H + .63), (2.6, 1.2, .06), M['red'], c, .3)
# Público sentado (figurantes simples)
for k, ang in enumerate([0.2, 0.8, 1.4, 2.0, 2.6, 3.4, 3.9, 4.2, -0.4, 1.1, 2.3, 3.0]):
    if not (a0 < ang < a1 or a0 < ang + 2 * PI < a1):
        continue
    tier = k % 3
    r = R_STEP0 + tier * .95 + .5
    person(f'Público {k}', (ax + r * math.cos(ang), ay + r * math.sin(ang), G + .42 * (tier + 1)), c)

# =================================================================== PALCO RIVALS CUP (norte)
c = COLS['03_PALCO']
SX, SY = 0., 25.5
box('Palco plataforma', (SX, SY, G + .6), (15, 6.5, 1.2), M['navy'], c, bevel=.08)
box('Palco frente LED', (SX, SY - 3.27, G + .6), (15, .06, .5), M['blue_glow'], c)
for k in range(5):
    box(f'Palco degrau {k + 1}', (SX, SY - 3.25 - .35 * (k + 1) + .175, G + 1.2 - .24 * (k + 1) + .12), (4.0, .35, .24), M['stone'], c)
# Treliça
for x in (-7.2, 7.2):
    for y in (SY - 3.0, SY + 2.6):
        box('Treliça torre', (SX + x, y, G + 4.6), (.45, .45, 9.2), M['steel'], c)
for y in (SY - 3.0, SY + 2.6):
    box('Treliça viga', (SX, y, G + 9.0), (14.9, .45, .45), M['steel'], c)
for x in (-7.2, 7.2):
    box('Treliça viga lateral', (SX + x, SY - .2, G + 9.0), (.45, 6.0, .45), M['steel'], c)
# Telão e placar
box('Telão moldura', (SX, SY + 2.3, G + 5.0), (9.5, .3, 5.0), M['check_dark'], c)
box('Telão', (SX, SY + 2.12, G + 5.0), (9.0, .1, 4.5), M['screen'], c)
for x in (-6.0, 6.0):
    box('Placar lateral', (SX + x, SY + 2.2, G + 5.0), (2.2, .2, 3.4), M['screen'], c)
box('Letreiro base', (SX, SY - 3.0, G + 8.1), (8.0, .35, 1.4), M['navy'], c)
text('Letreiro RIVALS CUP', 'RIVALS CUP', (SX, SY - 3.2, G + 8.1), 1.05, M['gold_glow'], c)
box('Letreiro filete', (SX, SY - 3.2, G + 7.32), (8.0, .1, .12), M['gold_glow'], c)
for x in (-5.4, 5.4):
    checker = box('Bandeira xadrez', (SX + x, SY - 3.2, G + 8.1), (1.6, .08, 1.2), M['check_light'], c)
# Troféu e pódio
for k, (x, h) in enumerate([(-1.6, .55), (0, .85), (1.6, .35)]):
    box(f'Pódio {k + 1}', (SX + x, SY + .4, G + 1.2 + h / 2), (1.5, 1.3, h), M['stone'], c, bevel=.04)
cyl('Troféu base', (SX, SY + .4, G + 2.05 + .15), .32, .3, M['check_dark'], c, 16)
cyl('Troféu haste', (SX, SY + .4, G + 2.35 + .25), .09, .5, M['gold'], c, 12)
cyl('Troféu taça', (SX, SY + .4, G + 2.85 + .35), .2, .7, M['gold'], c, 16, .45)
# Arquibancadas laterais do palco
for s in (-1, 1):
    for k in range(4):
        box(f'Arquibancada palco {k + 1}', (SX + s * 10.6, SY - 1.4 + k * .8, G + .25 * (k + 1)), (4.0, .8, .5 * (k + 1) / 1.0 if False else .25 * (k + 1) * 2), M['stone'], c)
# Caixas de som
for x in (-8.3, 8.3):
    box('Caixa de som', (SX + x, SY - 2.6, G + 1.0), (1.0, 1.0, 2.0), M['check_dark'], c, bevel=.05)
# Refletores na viga frontal da treliça (a Godot cria os cones de luz nestes pontos)
for k, x in enumerate((-6.0, -2.2, 2.2, 6.0)):
    box(f'Refletor {k + 1}', (SX + x, SY - 3.0, G + 8.55), (.45, .45, .5), M['check_dark'], c, bevel=.06)
    cyl(f'Refletor lente {k + 1}', (SX + x, SY - 3.0, G + 8.28), .18, .06, M['lamp'], c, 12)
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
        z = G + EH + .45 * math.sin(t)  # cruzamento em níveis diferentes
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
        continue  # deixa o cruzamento livre
    for s in (-.5, .5):
        box('Cavalete pista', (x, y + s * .0, (G + z - .1) / 2), (.14, .14, z - .1 - G), M['wood'], c)
    box('Cavalete travessa', (x, y, z - .18), (.18, 1.3, .12), M['wood_dark'], c)
# Ponte do cruzamento
box('Ponte cruzamento pilar A', (EX, EY - .9, (G + e8[45][2]) / 2), (.16, .16, e8[45][2] - G), M['wood'], c)
box('Ponte cruzamento pilar B', (EX, EY + .9, (G + e8[45][2]) / 2), (.16, .16, e8[45][2] - G), M['wood'], c)
for i, mm in enumerate([M['car_c'], M['car_a'], M['car_b'], M['car_d'], M['car_a']]):
    p0, p1 = e8[i * 36 + 5], e8[i * 36 + 6]
    yaw = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    mini_car(f'Miniatura oito {i + 1}', p0, yaw, mm, c, 1.6)
fence_line('Grade oito sul', (-30.5, -24.5), (-8.5, -24.5), c)
fence_line('Grade oito oeste', (-30.5, -24.5), (-30.5, -8.5), c)

# =================================================================== RIVAIS ROTATIVOS
c = COLS['05_RIVAIS']
RIVALS = [('RIVAL_PRACA_1', 'RIVAL 1', (17.5, -18.5)),
          ('RIVAL_PRACA_2', 'RIVAL 2', (23.0, 12.5)),
          ('RIVAL_PRACA_3', 'RIVAL 3', (-21.5, 9.0))]
for mk, label, (x, y) in RIVALS:
    checker_disc(f'{label} piso xadrez', (x, y), 3.6, c)
    cyl(f'{label} pedestal', (x, y, G + .35), 1.9, .7, M['navy'], c, 32)
    ring(f'{label} anel neon', (x, y, G + .66), 1.85, 1.95, .06, M['blue_glow'], c, n=48)
    cyl(f'{label} tampo', (x, y, G + .73), 1.7, .06, M['check_dark'], c, 32)
    # O carro do rival é colocado pela Godot, girando, neste marcador
    marker(mk.replace('RIVAL_', 'PEDESTAL_RIVAL_'), (x, y, G + .76))
    box(f'{label} placa poste', (x + 2.9, y + 2.9, G + 1.3), (.12, .12, 2.6), M['iron'], c)
    box(f'{label} placa', (x + 2.9, y + 2.9, G + 2.7), (2.4, .12, .7), M['navy'], c, PI / 4)
    text(f'{label} placa texto', label, (x + 2.83, y + 2.83, G + 2.7), .42, M['gold_glow'], c, (PI / 2, 0, PI / 4 + PI))
    # mesa de duelo do NPC desafiante
    box(f'{label} mesa duelo', (x - 2.6, y - 2.6, G + .45), (1.4, .8, .9), M['wood'], c, PI / 4, .04)
    marker(mk, (x - 3.4, y - 3.4, G + .02), PI / 4)
for k, (x, y, m) in enumerate([(14, -12, M['blue']), (12.5, -14.5, M['red']), (27, -14, M['blue']),
                               (27.5, 8, M['red']), (18, 16.5, M['blue']), (-26, 13, M['red']), (-16.5, 5.0, M['blue'])]):
    flag(f'Bandeira rivais {k}', x, y, m, c)

# =================================================================== FONTE (leste)
c = COLS['06_FONTE']
FX, FY = 21.0, -3.0
for rr, zz, hh, m in [(4.0, 0, .55, M['stone']), (3.6, .05, .45, M['water']), (1.3, 0, 1.0, M['stone']),
                      (1.8, 1.0, .18, M['stone']), (1.55, 1.05, .16, M['water']), (.35, 1.18, .7, M['stone'])]:
    cyl(f'Fonte {m.name}', (FX, FY, G + zz + hh / 2), rr, hh, m, c, 48 if rr > 2 else 24)
ring('Fonte borda', (FX, FY, G), 3.55, 4.0, .62, M['stone'], c, n=64)
cyl('Jato central', (FX, FY, G + 2.4), .12, 1.6, M['water'], c, 10, .04)
cyl('Jato central queda', (FX, FY, G + 1.55), .9, .25, M['water'], c, 16, .2)
for i in range(8):
    a = i * PI / 4
    cyl('Jato anel', (FX + 2.6 * math.cos(a), FY + 2.6 * math.sin(a), G + .85), .06, .7, M['water'], c, 6, .02)

# =================================================================== PERGOLADO (nordeste)
c = COLS['07_PERGOLADO']
PX, PY = 22.0, 24.0
box('Deck pergolado', (PX, PY, G + .2), (12, 8, .4), M['wood'], c, bevel=.04)
for x in (-5.6, 0, 5.6):
    for y in (-3.6, 3.6):
        box('Pilar pergolado', (PX + x, PY + y, G + 1.9), (.3, .3, 3.4), M['wood_dark'], c)
for y in (-3.6, 3.6):
    box('Viga pergolado', (PX, PY + y, G + 3.6), (12.4, .3, .35), M['wood_dark'], c)
for k in range(13):
    box('Ripa pergolado', (PX - 6 + k, PY, G + 3.85), (.18, 8.2, .18), M['wood'], c)
for x in (-3.5, 0, 3.5):
    cyl('Mesa pergolado', (PX + x, PY, G + .4 + .38), .6, .06, M['wood'], c, 16)
    cyl('Mesa pé', (PX + x, PY, G + .4 + .19), .08, .38, M['iron'], c, 8)
box('Quiosque', (PX + 7.5, PY + 1.5, G + 1.3), (2.6, 2.4, 2.6), M['wood'], c, bevel=.05)
box('Quiosque toldo', (PX + 7.5, PY + .1, G + 2.7), (2.9, 1.0, .12), M['red'], c)

# =================================================================== TERRAÇO DE MINIATURAS (noroeste)
c = COLS['08_TERRACO']
TX, TY = -22.0, 22.5
for k, (x, y) in enumerate([(-4, 2.5), (3, 2.5), (-4, -3.5)]):
    for dx in (-1.4, 1.4):
        for dy in (-1.4, 1.4):
            cyl('Tenda pé', (TX + x + dx, TY + y + dy, G + 1.2), .05, 2.4, M['iron'], c, 6)
    mesh_obj('Tenda lona', [(-1.6, -1.6, 0), (1.6, -1.6, 0), (1.6, 1.6, 0), (-1.6, 1.6, 0), (0, 0, .9)],
             [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], M['canvas'], c, (TX + x, TY + y, G + 2.4))
    box('Vitrine miniaturas', (TX + x, TY + y, G + .5), (2.2, .9, 1.0), M['wood'], c, bevel=.03)
    box('Vitrine vidro', (TX + x, TY + y, G + 1.1), (2.0, .7, .2), M['water'], c)
for x, y in [(4, -3.5), (0, -6.5)]:
    box('Mesa terraço', (TX + x, TY + y, G + .4), (1.8, .8, .8), M['wood'], c)
    for s in (-1, 1):
        box('Banco terraço', (TX + x, TY + y + s * .8, G + .23), (1.8, .3, .45), M['wood_dark'], c)

# =================================================================== ENTRADAS
c = COLS['09_ENTRADAS']

def gate(cx, cy, axis, width, name):
    """Portal aberto: dois pilares de pedra com esfera, floreiras e bandeirolas."""
    for s in (-1, 1):
        px = cx + (s * width / 2 if axis == 'x' else 0)
        py = cy + (s * width / 2 if axis == 'y' else 0)
        box(f'{name} pilar', (px, py, G + 1.3), (1.0, 1.0, 2.6), M['stone'], c, bevel=.06)
        box(f'{name} capitel', (px, py, G + 2.68), (1.2, 1.2, .16), M['stone'], c)
        ico(f'{name} esfera', (px, py, G + 3.1), .38, M['stone'], c, sub=2)
        ox = (s * (width / 2 + 2.3) if axis == 'x' else 0)
        oy = (s * (width / 2 + 2.3) if axis == 'y' else 0)
        dims = (3.6, 1.0, .7) if axis == 'x' else (1.0, 3.6, .7)
        box(f'{name} floreira', (cx + ox, cy + oy, G + .35), dims, M['brick'], c, bevel=.04)
        for k in (-1, 0, 1):
            hx = cx + ox + (k * 1.1 if axis == 'x' else 0)
            hy = cy + oy + (k * 1.1 if axis == 'y' else 0)
            ico(f'{name} arbusto', (hx, hy, G + .95), .55, M['hedge'], c)
    # bandeirolas (triângulos) entre os pilares
    n = 7
    for k in range(n):
        t = (k + .5) / n
        sag = .3 * math.sin(PI * t)
        px = cx + ((t - .5) * width if axis == 'x' else 0)
        py = cy + ((t - .5) * width if axis == 'y' else 0)
        tri = [(-.16, 0, 0), (.16, 0, 0), (0, 0, -.3)] if axis == 'x' else [(0, -.16, 0), (0, .16, 0), (0, 0, -.3)]
        mesh_obj(f'{name} bandeirola', tri, [(0, 1, 2)], M['red'] if k % 2 == 0 else M['check_light'], c,
                 (px, py, G + 3.35 - sag))

gate(0, -26.8, 'x', 8.0, 'Portal sul')
gate(-30.3, 4, 'y', 5.0, 'Portal oeste')
gate(30.3, 4, 'y', 5.0, 'Portal leste')
for x in (-14, 14):
    gate(x, 30.4, 'x', 5.0, 'Portal norte')
# Totem de boas-vindas na entrada sul (substitui o paredão azul)
box('Totem RIVALS CUP', (-7.8, -24.5, G + 1.6), (.5, 2.4, 3.2), M['navy'], c, bevel=.05)
text('Totem texto', 'RIVALS\nCUP', (-7.52, -24.5, G + 1.9), .5, M['gold_glow'], c, (PI / 2, 0, PI / 2))

# =================================================================== VEGETAÇÃO E MOBILIÁRIO
for x, y, s, ch in [(-6.5, -15.5, 1.0, True), (8.5, -9.5, 1.0, True), (-29, -2, 1.1, False), (29, -24, 1.1, False),
                    (8.5, -24.5, 1.0, False), (-29, 29, 1.1, False), (29, 30, 1.0, False), (-6, 30.2, .9, False),
                    (6, 30.2, .9, False), (12.5, 13.5, 1.0, True), (-12.5, 14, 1.0, False), (29.5, 17.5, .9, False)]:
    planter_tree(x, y, s, ch)
for x, y in [(-11, -9), (11, -9), (-18, 2.5), (18, 2.5), (-12, 17.5), (12, 17.5), (-4.5, -14), (4.5, -14),
             (-4.5, -25), (4.5, -25), (-27, 4), (27, 4)]:
    lamp(x, y)
for x, y, a in [(-5.3, -18, -PI / 2), (5.3, -18, PI / 2), (16, -7, PI / 2.5), (25.5, -7.5, -PI / 3),
                (-13, -4, -PI / 2.6), (13.5, 20, PI), (-24, 2, 0), (24, 6, PI)]:
    bench(x, y, a)
# Sebes baixas delimitando gramados
c = COLS['10_VEGETACAO']
for (x, y, w, d) in [(-8.5, -27.0, 4.0, .7), (8.5, -27.0, 4.0, .7), (-30.6, -6, .7, 10), (30.6, -15, .7, 18),
                     (30.6, 22, .7, 12), (-30.6, 22, .7, 12)]:
    box('Sebe', (x, y, G + .45), (w, d, .9), M['hedge'], c, bevel=.15)
# Volume nos gramados: canteiros de flores e moitas arredondadas
flower_bed(-7.3, -20.0, 2.2, 4.4, seed=1)
flower_bed(7.3, -20.0, 2.2, 4.4, seed=2)
flower_bed(21.0, -10.2, 5.0, 1.6, seed=3)
flower_bed(-24.0, 0.2, 5.0, 1.6, seed=4)
for k, (x, y, s) in enumerate([(27.0, -19.0, 1.1), (13.0, -25.0, 1.0), (28.5, 7.0, 1.0), (15.5, 17.5, .9),
                               (-24.0, -5.5, 1.1), (-28.5, 11.5, 1.0), (-17.5, 13.2, .9), (24.5, -24.5, .9),
                               (-3.5, 29.8, .8), (3.5, 29.8, .8), (-12.0, -25.5, .8), (27.5, -9.0, .8)]):
    bush_cluster(x, y, s, seed=k)
# Figurantes andando (escala e ocupação)
for k, (x, y) in enumerate([(1, -19), (-2, -12), (3, -7), (15, -1), (-15, 0), (19, 9), (-18, 18), (20, 21), (0, 19),
                            (-10, -18), (24, -20), (-24, 6)]):
    person(f'Pedestre {k}', (x, y, G), COLS['11_MOBILIARIO'])

# =================================================================== MARCADORES GODOT
marker('PONTO_CAMPEONATO_V4', (SX, SY - 5.5, G + .02), 0)
marker('NPC_PRACA_V4', (-3.0, -16.0, G + .02), 0)
marker('ARENA_CENTRO_V4', (ax, ay, G + .02), 0)

# =================================================================== ILUMINAÇÃO E CÂMERAS (revisão)
for o in list(bpy.data.objects):
    if o.name.startswith('PV4 Câmera') or o.name.startswith('PV4 Sol'):
        bpy.data.objects.remove(o, do_unlink=True)
cam_col = COLS['12_MARCADORES']
sun_data = bpy.data.lights.new('PV4 Sol', 'SUN')
sun_data.energy = 4.0
sun_data.color = (1.0, .80, .58)
sun_data.angle = math.radians(2.5)
sun = bpy.data.objects.new('PV4 Sol', sun_data)
sun.rotation_euler = (math.radians(52), 0, math.radians(-35))
link(sun, cam_col)
for o in bpy.data.objects:  # desliga sóis antigos para não estourar a luz
    if o.type == 'LIGHT' and o.data.type == 'SUN' and o is not sun:
        o.hide_render = True
# Poste da cidade que fica bem no eixo da entrada sul (o mesmo que tapava o letreiro antigo)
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
sun_data.energy = 5.0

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
# Junta cada coleção PV4_* numa única malha multimaterial (modificadores e textos aplicados),
# mais os marcadores como nós vazios, e grava assets/models/city/praca_v4.glb.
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
        for p in out_me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new('PV4_' + key, out_me)
        exp_col.objects.link(ob)
        exported.append(ob)
    for mk in list(COLS["12_MARCADORES"].objects):
        if mk.type == 'EMPTY':  # os próprios marcadores (nomes exatos, sem sufixo .001)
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
