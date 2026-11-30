"""PACK SHIFT RIVALS | Bar Rota 88 V2 — fachada de tijolo com toldos e neon + interior 24 x 22 m.

Uso (headless):
  blender -b PackShiftRivals_Cidade_V3.blend --python gerar_bar_rota88_v2.py -- [pasta_renders]

Referências: exports/previews/bar_rota88/referencias/ (pranchas do criador, 29-30/11/2026).
Interior 26 x 22 m, como na prancha. Para caber entre a rua X=40 e o Hotel Rota (x 74,2), o prédio
vai de x 47,5 a 74,1 (avança 1,2 m sobre a calçada oeste, que fica com 2 m) e a frente avança 4 m
em direção à avenida em relação ao bar antigo.

Constrói em coordenadas locais (x para a direita de quem entra, +y para dentro, z para cima,
porta em y = 0) e depois leva tudo ao mundo: giro de 180° e frente em (60.8, -53.2, 0.27).
No mundo Godot: fachada em z = 53.2 olhando para a avenida; lado +x local = oeste (rua X=40).
Oculta PSR_08_BAR_ROTA_88, salva PackShiftRivals_Bar_Rota88_V2.blend e exporta
assets/models/city/bar_rota88_v2.glb (uma malha por área + marcadores).
"""
import bpy
import bmesh
import math
import random
import sys
from pathlib import Path
from mathutils import Matrix, Vector

PI = math.pi
HERE = Path(bpy.data.filepath).parent if bpy.data.filepath else Path('.')
OUT_BLEND = HERE / 'PackShiftRivals_Bar_Rota88_V2.blend'
OUT_GLB = HERE.parent / 'models' / 'city' / 'bar_rota88_v2.glb'
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
RENDER_DIR = Path(argv[0]) if argv and not argv[0].startswith('--') else None
rng = random.Random(88)

W, D = 26.6, 22.6          # externo (x, y)
IW, ID = 26.0, 22.0        # interno
T = .3                     # parede
FL = .15                   # piso elevado (um degrau)
H = 5.2                    # pé-direito
TOP = 6.3                  # topo da platibanda
WORLD = Matrix.Translation((60.8, -53.2, .27)) @ Matrix.Rotation(PI, 4, 'Z')

scene = bpy.context.scene
old = bpy.data.collections.get('PSR_08_BAR_ROTA_88')
if old:
    old.hide_render = True
    old.hide_viewport = True
# Árvore da calçada que ficava bem na frente da porta nova
for o in bpy.data.objects:
    p = o.matrix_world.translation
    if (o.name.startswith('Árvore') or o.name.startswith('Canteiro rua')) and abs(p.x - 61.5) < 1.5 and abs(p.y + 50.1) < 1.2:
        o.hide_render = True
        o.hide_viewport = True

for c in list(bpy.data.collections):
    if c.name.startswith('PSR_08_BAR_V2'):
        for o in list(c.all_objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(c)
parent_col = bpy.data.collections.get('PSR_CIDADE_V3') or scene.collection
ROOT = bpy.data.collections.new('PSR_08_BAR_V2')
parent_col.children.link(ROOT)
COLS = {}
for k in ['01_ESTRUTURA', '02_FACHADA', '03_EXTERNO', '04_INTERIOR', '05_BALCAO', '06_PISTA', '07_DECOR', '08_LUZES', '09_MARCADORES']:
    c = bpy.data.collections.new('BAR2_' + k)
    ROOT.children.link(c)
    COLS[k] = c

# ---------------------------------------------------------------- materiais (paleta cozy)
def mat(name, color, rough=.75, metal=0., emit=0., alpha=1.):
    full = 'BAR2 | ' + name
    m = bpy.data.materials.get(full)
    if m:
        return m
    m = bpy.data.materials.new(full)
    m.diffuse_color = (*color, alpha)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*color, 1)
    p.inputs['Roughness'].default_value = rough
    p.inputs['Metallic'].default_value = metal
    if emit:
        p.inputs['Emission Color'].default_value = (*color, 1)
        p.inputs['Emission Strength'].default_value = emit
    if alpha < 1:
        p.inputs['Alpha'].default_value = alpha
        if hasattr(m, 'surface_render_method'):
            m.surface_render_method = 'DITHERED'
    return m

M = {
    'brick': mat('Tijolo', (.50, .22, .13), .9),
    'brick_dark': mat('Tijolo escuro', (.36, .15, .09), .9),
    'mortar': mat('Rejunte', (.62, .52, .42), .95),
    'stone': mat('Pedra cornija', (.66, .60, .52), .85),
    'wood': mat('Madeira', (.45, .24, .11)),
    'wood_dark': mat('Madeira escura', (.26, .13, .06)),
    'wood_floor': mat('Piso tábua', (.52, .29, .14), .7),
    'wood_floor2': mat('Piso tábua junta', (.36, .19, .09), .8),
    'leather': mat('Couro vermelho', (.55, .07, .05), .45),
    'red': mat('Vermelho', (.62, .10, .07)),
    'cream': mat('Creme toldo', (.92, .84, .70)),
    'awning': mat('Vinho toldo', (.50, .08, .08)),
    'glass': mat('Vidro', (.55, .45, .30), .1, 0., .25, .45),
    'window_warm': mat('Janela acesa', (1.0, .80, .52), .5, 0., 1.4),
    'iron': mat('Ferro', (.08, .08, .08), .5, .5),
    'steel': mat('Inox', (.65, .65, .66), .3, .9),
    'gold': mat('Dourado troféu', (1.0, .70, .22), .3, .9),
    'silver': mat('Prata troféu', (.80, .80, .82), .3, .9),
    'bronze': mat('Bronze troféu', (.62, .35, .16), .35, .8),
    'green': mat('Feltro verde', (.20, .45, .16), .95),
    'track': mat('Pista slot', (.10, .10, .11), .8),
    'line': mat('Faixa', (.92, .88, .78)),
    'kerb': mat('Zebra', (.78, .16, .10)),
    'leaf': mat('Folhagem', (.14, .33, .08), .9),
    'leaf2': mat('Folhagem clara', (.28, .46, .12), .9),
    'flower_a': mat('Flor coral', (.92, .36, .28)),
    'flower_b': mat('Flor amarela', (.98, .76, .25)),
    'flower_c': mat('Flor lilás', (.62, .42, .78)),
    'pot': mat('Vaso', (.80, .74, .66)),
    'roof': mat('Telhado', (.30, .29, .28), .95),
    'concrete': mat('Concreto', (.58, .55, .50), .95),
    'chalk': mat('Lousa', (.08, .12, .10), .9),
    'chalk_text': mat('Giz', (.92, .90, .84), .9),
    'bulb': mat('Lâmpada quente', (1.0, .78, .45), .3, 0., 5.0),
    'lamp_red': mat('Pendente vermelho', (.70, .10, .08), .5),
    'neon_red': mat('Neon vermelho', (1.0, .25, .18), .3, 0., 6.0),
    'neon_blue': mat('Neon azul', (.25, .60, 1.0), .3, 0., 6.0),
    'neon_gold': mat('Neon dourado', (1.0, .72, .30), .3, 0., 5.0),
    'sign_board': mat('Placa escura', (.10, .07, .06), .7),
    'check_dark': mat('Xadrez escuro', (.07, .06, .06)),
    'check_light': mat('Xadrez claro', (.90, .86, .78)),
    'rubber': mat('Pneu', (.05, .05, .05), .9),
    'rug': mat('Tapete vermelho', (.55, .10, .08), .95),
    'bottle_g': mat('Garrafa verde', (.12, .35, .16), .2),
    'bottle_b': mat('Garrafa âmbar', (.55, .28, .08), .2),
    'bottle_c': mat('Garrafa clara', (.75, .78, .70), .2),
    'screen': mat('Monitor', (.05, .07, .10), .3, 0., .4),
    'dumpster': mat('Caçamba', (.15, .35, .18), .7),
    'car_a': mat('Mini amarela', (.98, .78, .12), .3),
    'car_b': mat('Mini azul', (.18, .55, .95), .3),
    'car_c': mat('Mini vermelha', (.90, .16, .12), .3),
    'car_d': mat('Mini verde', (.22, .78, .35), .3),
    'poster': mat('Pôster', (.82, .66, .44), .9),
    'poster2': mat('Pôster vermelho', (.68, .20, .12), .9),
}

# ---------------------------------------------------------------- primitivas (coordenadas locais)
def link(o, col):
    col.objects.link(o)
    return o

def mesh_obj(name, verts, faces, m, col, loc=(0, 0, 0), rot=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    for mm in (m if isinstance(m, list) else [m]):
        me.materials.append(mm)
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.rotation_euler = rot
    return link(o, col)

def box(name, loc, dims, m, col, rot=0., bevel=.025):
    dx, dy, dz = [d / 2 for d in dims]
    v = [(-dx, -dy, -dz), (dx, -dy, -dz), (dx, dy, -dz), (-dx, dy, -dz),
         (-dx, -dy, dz), (dx, -dy, dz), (dx, dy, dz), (-dx, dy, dz)]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    o = mesh_obj(name, v, f, m, col, loc, (0, 0, rot))
    w = min(bevel, dx * .45, dy * .45, dz * .45)
    if w > .006 and min(dx, dy, dz) >= .05:
        b = o.modifiers.new('Chanfro', 'BEVEL')
        b.width = w
        b.segments = 2 if min(dx, dy, dz) >= .35 else 1
        b.limit_method = 'ANGLE'
    return o

def cyl(name, loc, r, h, m, col, n=16, r_top=None, rot=(0, 0, 0)):
    r2 = r if r_top is None else r_top
    v = [(rr * math.cos(i * 2 * PI / n), rr * math.sin(i * 2 * PI / n), z)
         for rr, z in [(r, -h / 2), (r2, h / 2)] for i in range(n)]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_obj(name, v, f, m, col, loc, rot)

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

def text(name, body, loc, size, m, col, rot=(PI / 2, 0, 0), extrude=.03, font_bold=True):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = body
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    cu.size = size
    cu.extrude = extrude
    if font_bold:
        for fp in ('C:/Windows/Fonts/arialbd.ttf', 'C:/Windows/Fonts/segoeuib.ttf'):
            if Path(fp).exists():
                cu.font = bpy.data.fonts.load(fp, check_existing=True)
                break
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
    o.empty_display_size = .4
    return link(o, COLS['09_MARCADORES'])

def ribbon(name, pts, width, m, col, thick=.05, closed=True, z_up=True):
    n = len(pts)
    v = []
    for i in range(n):
        p0 = Vector(pts[i - 1] if (closed or i > 0) else pts[i])
        p1 = Vector(pts[(i + 1) % n] if (closed or i < n - 1) else pts[i])
        t = p1 - p0
        t.z = 0
        if t.length < 1e-6:
            t = Vector((1, 0, 0))
        t.normalize()
        nrm = Vector((-t.y, t.x, 0)) * (width / 2)
        p = Vector(pts[i])
        for s in (-1, 1):
            q = p + nrm * s
            v += [(q.x, q.y, q.z), (q.x, q.y, q.z - thick)]
    f = []
    segs = n if closed else n - 1
    for i in range(segs):
        a, b = 4 * i, 4 * ((i + 1) % n)
        f += [(a, b, b + 2, a + 2), (a + 3, b + 3, b + 1, a + 1), (a + 1, b + 1, b, a), (a + 2, b + 2, b + 3, a + 3)]
    if not closed:
        e = 4 * (n - 1)
        f += [(0, 2, 3, 1), (e + 1, e + 3, e + 2, e)]
    return mesh_obj(name, v, f, m, col)

def string_lights(name, a, b, sag, col, spacing=.55, wire=True):
    a, b = Vector(a), Vector(b)
    n = max(2, int((b - a).length / spacing))
    pts = []
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t)
        p.z -= sag * math.sin(PI * t)
        pts.append(p)
        if 0 < i < n:
            ico(name + ' lâmpada', (p.x, p.y, p.z - .07), .055, M['bulb'], col, sub=1)
    if wire:
        for i in range(n):
            pa, pb = pts[i], pts[i + 1]
            d = pb - pa
            o = cyl(name + ' fio', tuple((pa + pb) / 2), .008, d.length, M['iron'], col, 4)
            o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()

def mini_car(name, pos, yaw, m, col, s=1.):
    box(name, (pos[0], pos[1], pos[2] + .035 * s), (.2 * s, .09 * s, .05 * s), m, col, yaw, .01)
    box(name + ' cabine', (pos[0], pos[1], pos[2] + .07 * s), (.09 * s, .075 * s, .035 * s), M['screen'], col, yaw, .005)

def plant_pot(x, y, z, s, col):
    cyl('Vaso', (x, y, z + .25 * s), .26 * s, .5 * s, M['pot'], col, 12, .2 * s)
    for k in range(5):
        a = k * 1.26
        ico('Folha', (x + .2 * s * math.cos(a), y + .2 * s * math.sin(a), z + (.7 + .12 * (k % 2)) * s),
            .28 * s, M['leaf'] if k % 2 else M['leaf2'], col, (1, 1, 1.3), 1)

def flowers_box(x, y, z, w, col, along='x'):
    d = (w, .45, .4) if along == 'x' else (.45, w, .4)
    box('Floreira', (x, y, z), d, M['wood_dark'], col)
    fm = [M['flower_a'], M['flower_b'], M['flower_c'], M['leaf2']]
    n = int(w / .22)
    for k in range(n):
        t = (k + .5) / n - .5
        fx = x + (t * w if along == 'x' else rng.uniform(-.12, .12))
        fy = y + (t * w if along == 'y' else rng.uniform(-.12, .12))
        ico('Flor', (fx, fy, z + .27 + rng.uniform(0, .08)), .12, fm[k % 4], col, (1, 1, .8), 1)

# =================================================================== ESTRUTURA
c = COLS['01_ESTRUTURA']
hw, d0, d1 = W / 2, 0., D
box('Piso base', (0, D / 2, FL / 2), (W, D, FL), M['concrete'], c, bevel=.03)
# Tábuas largas em três tons (sem juntas finas: linhas de 2 cm geravam moiré na Godot)
PLANK = .36
floor_tones = [M['wood_floor'], mat('Piso tábua clara', (.57, .33, .16), .7), mat('Piso tábua média', (.48, .26, .12), .7)]
for k in range(int(IW / PLANK)):
    x = -IW / 2 + (k + .5) * PLANK
    box('Tábua', (x, D / 2, FL + .005), (PLANK, ID, .01), floor_tones[(k * 2 + k // 3) % 3], c, bevel=0)
box('Forro', (0, D / 2, FL + H + .05), (IW, ID, .1), M['wood_dark'], c, bevel=0)
box('Laje telhado', (0, D / 2, FL + H + .3), (W, D, .4), M['roof'], c)
# Paredes (frente com vãos de porta e vitrines; lateral oeste com janelas)
WALL_TOP = TOP
def wall_x(name, y, x0, x1, z0, z1, m=M['brick']):
    box(name, ((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, T, z1 - z0), m, c, bevel=.02)
def wall_y(name, x, y0, y1, z0, z1, m=M['brick']):
    box(name, (x, (y0 + y1) / 2, (z0 + z1) / 2), (T, y1 - y0, z1 - z0), m, c, bevel=.02)

# Frente (y = T/2): porta 2,6 m no centro; vitrines de 7 m dos dois lados
FY = T / 2
DOOR_W, DOOR_H = 2.6, 3.0
WIN_X0, WIN_X1, WIN_Z0, WIN_Z1 = 2.4, 11.2, 1.0, 3.6
wall_x('Frente pilar central E', FY, -WIN_X0, -DOOR_W / 2, FL, WALL_TOP)
wall_x('Frente pilar central D', FY, DOOR_W / 2, WIN_X0, FL, WALL_TOP)
wall_x('Frente sobre porta', FY, -DOOR_W / 2, DOOR_W / 2, FL + DOOR_H, WALL_TOP)
for s in (-1, 1):
    a, b = sorted((s * WIN_X0, s * WIN_X1))
    wall_x('Frente peitoril', FY, a, b, FL, WIN_Z0)
    wall_x('Frente sobre vitrine', FY, a, b, WIN_Z1, WALL_TOP)
    e0, e1 = sorted((s * WIN_X1, s * hw))
    wall_x('Frente canto', FY, e0, e1, FL, WALL_TOP)
# Fundos
BACK_Y = D - T / 2
wall_x('Fundos A', BACK_Y, -hw, -10.6, FL, WALL_TOP)
wall_x('Fundos sobre porta', BACK_Y, -10.6, -9.2, FL + 2.4, WALL_TOP)
wall_x('Fundos B', BACK_Y, -9.2, hw, FL, WALL_TOP)
# Lateral -x (lado do hotel): cheia
wall_y('Lateral leste', -hw + T / 2, 0, D, FL, WALL_TOP)
# Lateral +x (oeste, rua): 4 janelas altas
SX_ = hw - T / 2
win_y = [(3.2, 5.6), (7.4, 9.8), (11.6, 14.0), (15.8, 18.2)]
prev = 0.
for (y0, y1) in win_y:
    wall_y('Lateral oeste trecho', SX_, prev, y0, FL, WALL_TOP)
    wall_y('Lateral oeste peitoril', SX_, y0, y1, FL, 1.1)
    wall_y('Lateral oeste verga', SX_, y0, y1, 3.6, WALL_TOP)
    prev = y1
wall_y('Lateral oeste fim', SX_, prev, D, FL, WALL_TOP)

# =================================================================== FACHADA
c = COLS['02_FACHADA']
fy = -.02  # face externa da frente
# Base escura, cornija e platibanda em pedra
box('Rodapé fachada', (0, fy - .05, FL + .45), (W + .1, .14, .9), M['brick_dark'], c)
box('Cornija', (0, fy - .12, WALL_TOP - .25), (W + .5, .45, .3), M['stone'], c)
box('Cornija topo', (0, D / 2, WALL_TOP + .06), (W + .3, D + .3, .14), M['stone'], c)
for s in (-1, 1):
    box('Pilastra canto', (s * (hw - .25), fy - .08, (FL + WALL_TOP) / 2), (.7, .2, WALL_TOP - FL), M['brick_dark'], c)
    box('Capitel pilastra', (s * (hw - .25), fy - .12, WALL_TOP - .55), (.85, .3, .2), M['stone'], c)
# Faixa de madeira acima das vitrines (onde ficam varal de luz e floreiras)
box('Testeira madeira', (0, fy - .12, 4.35), (W - .6, .24, .55), M['wood'], c)
# Vitrines: caixilho de madeira, vidro e luz quente atrás
for s in (-1, 1):
    cx = s * (WIN_X0 + WIN_X1) / 2
    ww = WIN_X1 - WIN_X0
    box('Vidro vitrine', (cx, FY, (WIN_Z0 + WIN_Z1) / 2), (ww, .04, WIN_Z1 - WIN_Z0), M['glass'], c, bevel=0)
    for k in range(5):
        x = cx - ww / 2 + k * ww / 4
        box('Montante vitrine', (x, FY - .04, (WIN_Z0 + WIN_Z1) / 2), (.12, .14, WIN_Z1 - WIN_Z0), M['wood_dark'], c)
    for z in (WIN_Z0, 2.5, WIN_Z1):
        box('Travessa vitrine', (cx, FY - .04, z), (ww, .14, .12), M['wood_dark'], c)
    box('Peitoril pedra', (cx, fy - .16, WIN_Z0 - .06), (ww + .3, .34, .1), M['stone'], c)
# Porta dupla (folhas abertas para dentro, encostadas na parede) e bandeira de vidro
box('Batente porta', (0, FY - .02, FL + DOOR_H + .08), (DOOR_W + .3, .3, .16), M['wood_dark'], c)
for s in (-1, 1):
    box('Batente lateral', (s * (DOOR_W / 2 + .07), FY - .02, FL + DOOR_H / 2), (.14, .3, DOOR_H), M['wood_dark'], c)
    leaf = box('Folha porta', (s * (DOOR_W / 2 - .05), .3 + .6, FL + DOOR_H / 2 - .05), (.07, 1.2, DOOR_H - .15), M['wood'], c)
    box('Vidro folha', (s * (DOOR_W / 2 - .09), .3 + .6, FL + 1.9), (.02, .8, 1.3), M['glass'], c, bevel=0)
    box('Puxador', (s * (DOOR_W / 2 - .12), .3 + 1.0, FL + 1.1), (.03, .04, .5), M['gold'], c)
box('Bandeira porta', (0, FY, FL + DOOR_H + .55), (DOOR_W, .04, .7), M['glass'], c, bevel=0)
# Letreiro neon "BAR ROTA 88" com bandeiras quadriculadas
SGN_Z = 5.25
box('Letreiro placa', (0, fy - .3, SGN_Z), (6.4, .18, 1.7), M['sign_board'], c, bevel=.05)
box('Letreiro borda', (0, fy - .4, SGN_Z), (6.6, .04, 1.9), M['neon_red'], c, bevel=0)
box('Letreiro miolo', (0, fy - .41, SGN_Z), (6.3, .05, 1.6), M['sign_board'], c, bevel=0)
text('Letreiro BAR', 'BAR', (0, fy - .45, SGN_Z + .48), .48, M['neon_gold'], c, extrude=.04)
text('Letreiro ROTA 88', 'ROTA 88', (0, fy - .45, SGN_Z - .2), .95, M['neon_gold'], c, extrude=.05)
for s in (-1, 1):
    for k in range(3):
        box('Asa neon', (s * (3.75 + k * .1), fy - .4, SGN_Z - .25 - k * .22), (.9 - k * .2, .04, .07), M['neon_blue'], c, bevel=0)
    # mini carro neon dos lados
    box('Carro neon', (s * 2.3, fy - .44, SGN_Z + .5), (.8, .03, .22), M['neon_red'] if s < 0 else M['neon_blue'], c, bevel=0)
for s in (-1, 1):
    pole = cyl('Mastro bandeira', (s * .7, fy - .45, SGN_Z + 1.25), .025, 1.4, M['iron'], c, 6)
    pole.rotation_euler = (0, s * .5, 0)
    for i in range(4):
        for j in range(3):
            box('Bandeira xadrez', (s * (.95 + i * .14) + s * .2, fy - .45, SGN_Z + 1.55 + j * .14 - i * .07),
                (.14, .02, .14), M['check_dark'] if (i + j) % 2 else M['check_light'], c, bevel=0)
# Toldos listrados (vinho e creme) sobre as vitrines
def awning(cx, cy, width, depth, yaw, z, col):
    """Toldo inclinado em faixas alternadas, com gomos na borda. Frente para -y local do toldo."""
    tilt = math.radians(28)
    n = max(2, int(width / .5))
    ca, sa = math.cos(yaw), math.sin(yaw)
    drop = depth / 2 * math.sin(tilt)
    reach = depth * math.cos(tilt)
    for k in range(n):
        lx = -width / 2 + (k + .5) * width / n
        m = M['awning'] if k % 2 == 0 else M['cream']
        ly = -reach / 2
        o = box('Toldo faixa', (cx + lx * ca - ly * sa, cy + lx * sa + ly * ca, z - drop), (width / n + .005, depth, .05), m, col, 0, 0)
        o.rotation_euler = (tilt, 0, yaw)
        ey = -reach - .02
        cyl('Toldo gomo', (cx + lx * ca - ey * sa, cy + lx * sa + ey * ca, z - 2 * drop), width / n / 2, .05, m, col, 10,
            rot=(0, PI / 2, yaw))
    box('Toldo suporte', (cx, cy, z + .04), (width if abs(sa) < .5 else .1, .1 if abs(sa) < .5 else width, .08), M['iron'], col, 0, 0)


for s in (-1, 1):
    awning(s * (WIN_X0 + WIN_X1) / 2, fy - .1, WIN_X1 - WIN_X0 + .4, 1.5, 0, 4.05, c)
# Toldinhos das janelas laterais (oeste)
for (y0, y1) in win_y:
    awning(hw + .1, (y0 + y1) / 2, y1 - y0 + .3, 1.0, PI / 2, 4.15, c)
    box('Vidro janela lateral', (SX_, (y0 + y1) / 2, 2.35), (.04, y1 - y0, 2.5), M['glass'], c, bevel=0)
    box('Caixilho lateral', (SX_ + .04, (y0 + y1) / 2, 2.35), (.1, .1, 2.5), M['wood_dark'], c)
    box('Caixilho lateral h', (SX_ + .04, (y0 + y1) / 2, 2.35), (.1, y1 - y0, .1), M['wood_dark'], c)
    flowers_box(hw + .3, (y0 + y1) / 2, 1.05, y1 - y0, c, along='y')
# Lanternas de parede
for x in (-hw + 1.0, -WIN_X0 + .5, WIN_X0 - .5, hw - 1.0):
    box('Lanterna suporte', (x, fy - .2, 3.35), (.06, .4, .06), M['iron'], c)
    cyl('Lanterna corpo', (x, fy - .4, 3.1), .17, .5, M['bulb'], c, 6)
    cyl('Lanterna chapéu', (x, fy - .4, 3.42), .24, .14, M['iron'], c, 6, .05)
    marker('LUZ_BAR_LANTERNA', (x, fy - .45, 3.1))
# Floreiras sob as vitrines e no topo da testeira, com hera caindo
for s in (-1, 1):
    flowers_box(s * (WIN_X0 + WIN_X1) / 2, fy - .35, .8, WIN_X1 - WIN_X0, c)
    for k in range(3):
        x = s * (WIN_X0 + .8 + k * 3.2)
        box('Jardineira testeira', (x, fy - .35, 4.75), (1.6, .45, .35), M['wood_dark'], c)
        for j in range(4):
            ico('Hera', (x - .6 + j * .4, fy - .45, 4.95 - (j % 2) * .1), .22, M['leaf2'] if j % 2 else M['leaf'], c, (1, 1, 1.3), 1)
        for j in range(3):
            ico('Hera pendente', (x - .5 + j * .5, fy - .5, 4.35 - j * .3), .16, M['leaf'], c, (1, 1, 2.0), 1)
# Varal de luz na fachada (em festão entre as pilastras)
for (a, b) in [(-hw + .3, -DOOR_W / 2 - .3), (DOOR_W / 2 + .3, hw - .3)]:
    string_lights('Varal fachada', (a, fy - .3, 4.05), (b, fy - .3, 4.05), .35, c)
string_lights('Varal lateral', (hw + .15, .5, 4.6), (hw + .15, D - .5, 4.6), .5, c)
# Mural lateral oeste (entre a última janela e os fundos)
box('Mural fundo', (hw + .02, 20.3, 2.8), (.04, 3.6, 3.2), M['cream'], c, bevel=0)
box('Mural carro', (hw + .05, 20.6, 2.3), (.03, 2.2, .7), M['red'], c, bevel=0)
box('Mural escudo', (hw + .05, 19.0, 3.4), (.03, 1.0, 1.1), M['neon_blue'], c, bevel=0)
text('Mural 88', '88', (hw + .08, 19.0, 3.35), .6, M['cream'], c, (PI / 2, 0, PI / 2), .02)
for i in range(4):
    for j in range(3):
        box('Mural xadrez', (hw + .05, 21.2 + i * .25, 3.6 + j * .25), (.02, .25, .25),
            M['check_dark'] if (i + j) % 2 else M['check_light'], c, bevel=0)
# Calhas
for x in (-hw + .1, hw - .1):
    cyl('Calha', (x, fy - .1, (FL + WALL_TOP) / 2), .06, WALL_TOP - FL, M['iron'], c, 8)
# Fundos: porta de serviço e ar-condicionado
box('Porta serviço', (-9.9, D + .02, FL + 1.15), (1.3, .08, 2.3), M['concrete'], c)
box('Condensadora', (-4.0, D + .4, .7), (1.0, .6, .9), M['concrete'], c)
cyl('Ventoinha', (-4.0, D + .72, .72), .3, .04, M['iron'], c, 16, rot=(PI / 2, 0, 0))
for x in (2.0, 3.8):
    box('Ar telhado', (x, D / 2 + 2, WALL_TOP + .45), (1.4, 1.2, .8), M['concrete'], c)

# =================================================================== EXTERNO (calçada)
c = COLS['03_EXTERNO']
box('Capacho xadrez base', (0, -.6, .02), (2.6, 1.2, .03), M['check_dark'], c, bevel=0)
for i in range(8):
    for j in range(4):
        if (i + j) % 2:
            box('Capacho xadrez', (-1.3 + .1625 + i * .325, -1.2 + .15 + j * .3, .04), (.325, .3, .01), M['check_light'], c, bevel=0)
def bench(x, y, yaw, col):
    ca, sa = math.cos(yaw), math.sin(yaw)
    def at(dx, dy):
        return (x + dx * ca - dy * sa, y + dx * sa + dy * ca)
    for dx in (-.75, .75):
        px, py = at(dx, 0)
        box('Banco pé', (px, py, .22), (.1, .45, .44), M['iron'], col, yaw)
    px, py = at(0, 0)
    box('Banco assento', (px, py, .47), (1.8, .45, .07), M['wood'], col, yaw)
    px, py = at(0, .22)
    box('Banco encosto', (px, py, .8), (1.8, .06, .4), M['wood'], col, yaw)
def bistro(x, y, col):
    cyl('Mesa bistrô tampo', (x, y, .74), .38, .05, M['wood'], col, 16)
    cyl('Mesa bistrô pé', (x, y, .37), .04, .72, M['iron'], col, 8)
    cyl('Mesa bistrô base', (x, y, .02), .22, .04, M['iron'], col, 12)
    for a in (0, PI):
        sx, sy = x + .6 * math.cos(a), y + .6 * math.sin(a)
        cyl('Banqueta bistrô', (sx, sy, .62), .18, .07, M['red'], col, 12)
        for k in range(3):
            aa = k * 2.09
            beam_o = cyl('Banqueta perna', (sx + .1 * math.cos(aa), sy + .1 * math.sin(aa), .3), .018, .6, M['wood_dark'], col, 5)
bench(-7.6, -1.4, PI, c)
bench(7.6, -1.4, PI, c)
bistro(-4.4, -1.6, c)
bistro(4.6, -1.7, c)
# Cavalete "DESAFIOS HOJE"
for s in (-1, 1):
    b = box('Cavalete folha', (2.6, -1.0 + s * .12, .62), (.75, .04, 1.2), M['wood'], c, 0, .01)
    b.rotation_euler = (s * .18, 0, 0)
box('Cavalete lousa', (2.6, -1.16, .66), (.62, .02, 1.0), M['chalk'], c, bevel=0).rotation_euler = (-.18, 0, 0)
text('Cavalete texto', 'DESAFIOS\nHOJE\nCLASSE\nC, B & A', (2.6, -1.19, .66), .1, M['chalk_text'], c, (PI / 2 - .18, 0, PI), .004, False)
# Pneus empilhados e vasos
for (x, y) in [(-hw + .5, -.8), (hw - .5, -.9)]:
    for k in range(2):
        cyl('Pneu', (x, y, .14 + k * .26), .36, .24, M['rubber'], c, 16)
        cyl('Aro', (x, y, .14 + k * .26), .2, .25, M['steel'], c, 12)
plant_pot(hw - .6, -2.6, 0, 1.0, c)
plant_pot(-hw + .6, -2.6, 0, 1.0, c)
# Fundos: caçamba e lixeiras
box('Caçamba', (-6.5, D + 1.0, .65), (2.0, 1.2, 1.3), M['dumpster'], c)
for k in range(3):
    cyl('Lixeira', (-3.4 + k * .65, D + .6, .45), .26, .9, M['iron'], c, 12)

# =================================================================== INTERIOR (salão)
c = COLS['04_INTERIOR']
Z = FL + .01
# Lambri de madeira nas paredes internas
box('Lambri leste', (-IW / 2 + .04, D / 2, Z + .55), (.06, ID, 1.1), M['wood'], c, bevel=0)
box('Lambri oeste', (IW / 2 - .04, D / 2, Z + .55), (.06, ID, 1.1), M['wood'], c, bevel=0)
box('Lambri fundos', (0, D - T - .04, Z + .55), (IW, .06, 1.1), M['wood'], c, bevel=0)
for side in (-1, 1):
    box('Moldura lambri', (side * (IW / 2 - .06), D / 2, Z + 1.12), (.1, ID, .06), M['wood_dark'], c, bevel=0)
# Vigas do teto
for x in (-6, 0, 6):
    box('Viga teto', (x, D / 2, FL + H - .25), (.35, ID, .4), M['wood_dark'], c)
for y in (5.5, 11, 16.5):
    box('Viga transversal', (0, y, FL + H - .3), (IW, .3, .3), M['wood_dark'], c)
# Tapete xadrez na entrada
box('Tapete entrada', (0, 2.6, Z + .01), (3.6, 2.2, .02), M['rug'], c, bevel=0)
for i in range(6):
    for j in range(2):
        if (i + j) % 2 == 0:
            box('Tapete xadrez', (-1.1 + i * .44, 2.4 + j * .44, Z + .025), (.44, .44, .01), M['check_light'], c, bevel=0)

def booth(cx, cy, col, track=False, seed=0, length=2.0):
    """Mesa de bancos estofados: bancos em y-1.05 e y+1.05, mesa encostada na parede oeste."""
    for s in (-1, 1):
        by = cy + s * 1.05
        box('Banco estofado base', (cx, by, Z + .25), (length, .6, .5), M['wood_dark'], col)
        box('Assento couro', (cx, by, Z + .53), (length - .1, .56, .12), M['leather'], col, bevel=.04)
        box('Encosto madeira', (cx, by + s * .32, Z + .7), (length, .14, 1.4), M['wood_dark'], col)
        box('Encosto couro', (cx, by + s * .22, Z + .95), (length - .1, .12, .8), M['leather'], col, bevel=.04)
        for k in range(4):
            box('Capitonê', (cx - length / 2 + .3 + k * (length - .6) / 3, by + s * .155, Z + .95), (.03, .02, .7), M['red'], col, bevel=0)
    box('Mesa booth tampo', (cx, cy, Z + .76), (length - .1, .95, .06), M['wood'], col)
    cyl('Mesa booth pé', (cx, cy, Z + .38), .06, .74, M['iron'], col, 8)
    cyl('Mesa booth base', (cx, cy, Z + .02), .3, .04, M['iron'], col, 12)
    if track:
        pts = [(cx + .55 * math.cos(2 * PI * i / 40), cy + .25 * math.sin(2 * PI * i / 40), Z + .81) for i in range(40)]
        ribbon('Pista de mesa', pts, .14, M['track'], col, .02)
        for i, mm in enumerate([M['car_a'], M['car_b']]):
            p = pts[i * 20]
            mini_car('Miniatura mesa', (p[0], p[1], p[2]), (i * PI) + PI / 2, mm, col, .9)
    rnd = random.Random(seed)
    box('Porta-guardanapo', (cx - .6 + rnd.random() * .2, cy + .3, Z + .85), (.12, .08, .14), M['steel'], col)

# Mesas da Classe C & B ao longo da parede oeste (com pistinhas)
BOOTH_X = IW / 2 - 1.1
for k, y in enumerate([4.4, 8.6, 12.8, 17.0]):
    booth(BOOTH_X, y, c, track=True, seed=k)
# Mesa da Classe A (Lenda): canto da frente, lado leste, com vitrine de carros
booth(-IW / 2 + 1.9, 3.6, c, track=False, seed=9, length=2.4)
box('Vitrine base', (-IW / 2 + 1.9, 6.0, Z + .5), (1.6, .7, 1.0), M['wood_dark'], c)
box('Vitrine vidro', (-IW / 2 + 1.9, 6.0, Z + 1.3), (1.5, .6, .6), M['glass'], c, bevel=0)
mini_car('Lenda vermelha', (-IW / 2 + 1.55, 6.0, Z + 1.02), 0, M['car_c'], c, 2.2)
mini_car('Lenda azul', (-IW / 2 + 2.25, 6.0, Z + 1.02), 0, M['car_b'], c, 2.2)
box('Placa LENDA', (-IW / 2 + 1.9, 5.64, Z + 1.75), (1.0, .04, .22), M['sign_board'], c, bevel=0)
text('LENDA texto', 'CLASSE A · LENDA', (-IW / 2 + 1.9, 5.61, Z + 1.75), .1, M['neon_gold'], c, (PI / 2, 0, 0), .005)
# Plantas nos cantos
plant_pot(IW / 2 - .6, 1.0, Z, 1.2, c)
plant_pot(-IW / 2 + .6, 1.0, Z, 1.0, c)
plant_pot(IW / 2 - .6, ID - 1.0, Z, 1.1, c)

# =================================================================== BALCÃO
c = COLS['05_BALCAO']
# Balcão em L: lado leste (x = -8.6, y 7.6..17.2) + fundos (y = 18.8, x -8.6..2.4)
BX, BY0, BY1 = -9.4, 7.6, 18.8
def counter_segment(cx, cy, lx, ly):
    box('Balcão corpo', (cx, cy, Z + .55), (lx, ly, 1.1), M['wood_dark'], c)
    box('Balcão tampo', (cx, cy, Z + 1.13), (lx + .2, ly + .2, .07), M['wood'], c, bevel=.03)
    box('Balcão rodapé', (cx, cy, Z + .08), (lx + .02, ly + .02, .16), M['iron'], c, bevel=0)
counter_segment(BX, (BY0 + BY1) / 2, .75, BY1 - BY0)
counter_segment((BX + 2.8) / 2, BY1, 2.8 - BX, .75)
# Painéis decorativos na frente do balcão
for k in range(7):
    box('Painel balcão', (BX + .39, BY0 + .8 + k * 1.5, Z + .55), (.03, 1.2, .75), M['wood'], c, bevel=0)
for k in range(7):
    box('Painel balcão fundo', (BX + 1.0 + k * 1.75, BY1 - .39, Z + .55), (1.4, .03, .75), M['wood'], c, bevel=0)
# Banquetas
def stool(x, y, col, h=.78):
    cyl('Banqueta assento', (x, y, Z + h), .22, .09, M['red'], col, 14)
    cyl('Banqueta anel', (x, y, Z + h - .02), .23, .03, M['wood_dark'], col, 14)
    for k in range(4):
        a = k * PI / 2 + PI / 4
        cyl('Banqueta perna', (x + .13 * math.cos(a), y + .13 * math.sin(a), Z + h / 2), .025, h, M['wood_dark'], col, 6)
    for k in range(2):
        box('Banqueta travessa', (x, y, Z + .28), (.3 if k == 0 else .03, .03 if k == 0 else .3, .03), M['wood_dark'], col, bevel=0)
for y in [8.4, 9.8, 11.2, 12.6, 14.0, 15.4, 16.8]:
    stool(BX + 1.0, y, c, .82)
for x in [-7.6, -6.0, -4.4, -2.8, -1.2, .4, 2.0]:
    stool(x, BY1 - 1.0, c, .82)
# Torneiras de chope, caixa e monitor
for k in range(4):
    x = BX + .05
    y = 11.0 + k * .4
    box('Torneira base', (x, y, Z + 1.3), (.08, .08, .3), M['steel'], c, bevel=0)
    cyl('Torneira alavanca', (x, y, Z + 1.55), .025, .22, [M['red'], M['gold'], M['wood'], M['neon_blue']][k], c, 6)
box('Caixa registradora', (BX, 15.6, Z + 1.28), (.45, .4, .25), M['iron'], c)
box('Monitor caixa', (BX, 14.8, Z + 1.45), (.08, .5, .35), M['screen'], c, bevel=0)
# Estantes de garrafas (atrás do balcão leste e dos fundos)
def bottle_shelf(cx, cy, w, along, col):
    nshelf = 4
    for k in range(nshelf):
        z = Z + 1.4 + k * .5
        d = (w, .32, .04) if along == 'x' else (.32, w, .04)
        box('Prateleira', (cx, cy, z), d, M['wood'], col, bevel=0)
        n = int(w / .16)
        for i in range(n):
            t = (i + .5) / n - .5
            bx = cx + (t * w if along == 'x' else 0)
            by = cy + (t * w if along == 'y' else 0)
            m = [M['bottle_g'], M['bottle_b'], M['bottle_c']][(i + k) % 3]
            hgt = .26 + .06 * ((i * 7 + k) % 3)
            cyl('Garrafa', (bx, by, z + .02 + hgt / 2), .04, hgt, m, col, 6, .025)
    sd = (.08, .36, 2.2) if along == 'x' else (.36, .08, 2.2)
    for s in (-1, 1):
        ox = s * w / 2 if along == 'x' else 0
        oy = s * w / 2 if along == 'y' else 0
        box('Estante lateral', (cx + ox, cy + oy, Z + 2.3), sd, M['wood_dark'], col, bevel=0)
bottle_shelf(-IW / 2 + .25, 9.6, 3.0, 'y', c)
bottle_shelf(-IW / 2 + .25, 15.8, 3.0, 'y', c)
bottle_shelf(-6.8, D - T - .25, 2.6, 'x', c)
bottle_shelf(1.0, D - T - .25, 2.6, 'x', c)
# Lousa de cardápio / ranking entre as estantes do fundo
box('Lousa ranking moldura', (-2.9, D - T - .06, Z + 2.6), (3.0, .06, 1.8), M['wood_dark'], c)
box('Lousa ranking', (-2.9, D - T - .1, Z + 2.6), (2.8, .02, 1.6), M['chalk'], c, bevel=0)
text('Lousa título', 'RANKING ROTA 88', (-2.9, D - T - .12, Z + 3.2), .17, M['chalk_text'], c, (PI / 2, 0, PI), .004, False)
for i in range(5):
    box('Lousa linha', (-2.9, D - T - .12, Z + 2.85 - i * .22), (2.2, .005, .02), M['chalk_text'], c, bevel=0)

# =================================================================== PISTA CENTRAL (mesa de slot com looping)
c = COLS['06_PISTA']
PX, PY, PZ = 1.6, 11.4, Z + .95
pw, pd = 7.2, 4.4
def octagon(cx, cy, w, d, cut):
    hw_, hd_ = w / 2, d / 2
    return [(cx - hw_ + cut, cy - hd_), (cx + hw_ - cut, cy - hd_), (cx + hw_, cy - hd_ + cut), (cx + hw_, cy + hd_ - cut),
            (cx + hw_ - cut, cy + hd_), (cx - hw_ + cut, cy + hd_), (cx - hw_, cy + hd_ - cut), (cx - hw_, cy - hd_ + cut)]
def prism(name, poly, z0, z1, m, col):
    n = len(poly)
    v = [(x, y, z0) for x, y in poly] + [(x, y, z1) for x, y in poly]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_obj(name, v, f, m, col)
prism('Mesa pista moldura', octagon(PX, PY, pw + .3, pd + .3, 1.0), PZ - .2, PZ + .06, M['wood'], c)
prism('Mesa pista feltro', octagon(PX, PY, pw, pd, .9), PZ - .1, PZ + .08, M['green'], c)
prism('Mesa pista saia', octagon(PX, PY, pw - .4, pd - .4, .8), Z + .3, PZ - .2, M['wood_dark'], c)
for sx in (-1, 1):
    for sy in (-1, 1):
        box('Mesa pista pé', (PX + sx * (pw / 2 - .8), PY + sy * (pd / 2 - .6), (Z + PZ - .2) / 2), (.35, .35, PZ - .2 - Z), M['wood_dark'], c)
def slot_pts(n=180):
    pts = []
    for i in range(n):
        t = 2 * PI * i / n
        r = 1.0 + .18 * math.cos(2 * t) - .22 * math.cos(3 * t + .6)
        x = PX + 3.0 * math.cos(t) * r
        y = PY + 1.55 * math.sin(t) * r
        pts.append((x, y, PZ + .11))
    return pts
spts = slot_pts()
ribbon('Pista slot', spts, .42, M['track'], c, .03)
ribbon('Pista slot faixa', [(x, y, z + .004) for x, y, z in spts], .02, M['line'], c, .004)
for off in (.24, -.24):
    pts = []
    for i in range(0, len(spts), 1):
        p0 = Vector(spts[i - 1]); p1 = Vector(spts[(i + 1) % len(spts)])
        tt = (p1 - p0); tt.z = 0; tt.normalize()
        q = Vector(spts[i]) + Vector((-tt.y, tt.x, 0)) * off
        pts.append((q.x, q.y, q.z + .01))
    for k in range(0, len(pts), 6):
        seg = [pts[(k + j) % len(pts)] for j in range(7)]
        ribbon('Zebra slot', seg, .05, M['kerb'] if (k // 6) % 2 else M['line'], c, .02, closed=False)
# Looping vertical (anel de pista em pé)
LX, LY = PX - .4, PY - .2
loop = []
for i in range(48):
    a = 2 * PI * i / 48
    loop.append((LX + .0 * math.cos(a), LY + .62 * math.sin(a), PZ + .74 - .62 * math.cos(a)))
lo_v = []
lo_f = []
for i, (x, y, z) in enumerate(loop):
    for s in (-.21, .21):
        lo_v.append((x + s, y, z))
for i in range(48):
    a, b = 2 * i, 2 * ((i + 1) % 48)
    lo_f.append((a, b, b + 1, a + 1))
mesh_obj('Looping', lo_v, lo_f, M['track'], c)
for s in (-.23, .23):
    ring_pts = [(x + s, y, z) for x, y, z in loop]
    for i in range(48):
        pa, pb = Vector(ring_pts[i]), Vector(ring_pts[(i + 1) % 48])
        dd = pb - pa
        o = cyl('Looping borda', tuple((pa + pb) / 2), .015, dd.length, M['kerb'] if i % 4 < 2 else M['line'], c, 4)
        o.rotation_euler = dd.to_track_quat('Z', 'Y').to_euler()
# Pórtico de largada e carrinhos
for s in (-1, 1):
    box('Pórtico pista pilar', (PX + 2.6, PY - 1.3 + s * .3, PZ + .35), (.04, .04, .45), M['iron'], c, bevel=0)
box('Pórtico pista faixa', (PX + 2.6, PY - 1.3, PZ + .57), (.06, .7, .1), M['check_light'], c, bevel=0)
for i, mm in enumerate([M['car_a'], M['car_b'], M['car_c'], M['car_d'], M['car_a'], M['car_c']]):
    p0, p1 = spts[i * 30], spts[i * 30 + 1]
    yaw = math.atan2(p1[1] - p0[1], p1[0] - p0[0])
    off = .1 if i % 2 else -.1
    mini_car('Miniatura slot', (p0[0] - off * math.sin(yaw), p0[1] + off * math.cos(yaw), p0[2]), yaw, mm, c, 1.3)
for (x, y) in [(PX - 3.2, PY + 1.6), (PX + 3.2, PY + 1.6), (PX - 3.2, PY - 1.6), (PX + 3.2, PY - 1.6), (PX, PY + .2)]:
    ico('Arbusto maquete', (x, y, PZ + .14), .1, M['leaf2'], c, sub=1)
# Banquetas em volta da mesa da pista
for k in range(10):
    a = 2 * PI * k / 10
    stool(PX + (pw / 2 + .55) * math.cos(a), PY + (pd / 2 + .55) * math.sin(a), c, .72)

# =================================================================== DECORAÇÃO
c = COLS['07_DECOR']
# Prateleira de troféus (parede dos fundos, lado oeste)
for k, zz in enumerate([3.0, 3.8]):
    box('Prateleira troféus', (6.6, D - T - .18, Z + zz), (3.4, .3, .05), M['wood'], c, bevel=0)
    for i in range(4):
        x = 5.3 + i * .85
        m = [M['gold'], M['silver'], M['bronze'], M['gold']][(i + k) % 4]
        hh = .3 + .08 * ((i + k) % 2)
        cyl('Troféu base', (x, D - T - .18, Z + zz + .06), .07, .08, M['wood_dark'], c, 8)
        cyl('Troféu taça', (x, D - T - .18, Z + zz + .1 + hh / 2), .06, hh, m, c, 10, .13)
# Placas ROTA 88, pôsteres, volante e placas de carro
def shield(name, x, y, z, s, yaw, neon=False, col=c):
    m = M['neon_blue'] if neon else M['cream']
    o = box(name, (x, y, z), (.7 * s, .04, .8 * s), m, col, yaw, 0)
    inner = M['sign_board'] if neon else M['red']
    ca, sa = math.cos(yaw), math.sin(yaw)
    nx, ny = -sa * .03, ca * .03
    box(name + ' miolo', (x + nx, y + ny, z), (.6 * s, .02, .7 * s), inner, col, yaw, 0)
    text(name + ' texto', 'ROTA\n88', (x + nx * 2, y + ny * 2, z), .2 * s, M['neon_red'] if neon else M['cream'], col,
         (PI / 2, 0, yaw + PI), .01)
shield('Neon ROTA 88 interno', -IW / 2 + .1, 18.2, Z + 3.4, 1.6, PI / 2, neon=True)
shield('Placa ROTA 88', 9.8, D - T - .05, Z + 3.4, .9, 0)
for k, (x, y, yaw) in enumerate([(IW / 2 - .05, 2.2, -PI / 2), (IW / 2 - .05, 6.5, -PI / 2), (IW / 2 - .05, 10.7, -PI / 2),
                                 (IW / 2 - .05, 14.9, -PI / 2), (IW / 2 - .05, 19.2, -PI / 2), (-IW / 2 + .05, 12.4, PI / 2)]):
    box('Pôster moldura', (x, y, Z + 2.6), (.75, .04, 1.0), M['wood_dark'], c, yaw, 0)
    ca, sa = math.cos(yaw), math.sin(yaw)
    box('Pôster', (x - sa * .03, y + ca * .03, Z + 2.6), (.62, .02, .86), M['poster'] if k % 2 else M['poster2'], c, yaw, 0)
for k in range(4):
    box('Placa carro', (-IW / 2 + .06, 7.2 + k * .5, Z + 3.6 + (k % 2) * .3), (.02, .42, .2), M['cream'], c, bevel=0)
cyl('Volante', (-IW / 2 + .08, 13.6, Z + 3.7), .32, .05, M['iron'], c, 20, rot=(0, PI / 2, 0))
plant_pot(-IW / 2 + .5, 13.6, Z + 2.4, .6, c)
# Varal de luzes pelo salão
for (a, b, sag) in [((-IW / 2 + .2, .6, FL + H - .45), (-IW / 2 + .2, D - .6, FL + H - .45), .35),
                    ((IW / 2 - .2, .6, FL + H - .45), (IW / 2 - .2, D - .6, FL + H - .45), .35),
                    ((-IW / 2 + .3, D - T - .3, FL + H - .45), (IW / 2 - .3, D - T - .3, FL + H - .45), .4),
                    ((-6, 2.0, FL + H - .5), (6, 2.0, FL + H - .5), .45)]:
    string_lights('Varal salão', a, b, sag, c, .6)

# =================================================================== LUZES (cúpulas e marcadores)
c = COLS['08_LUZES']
for k, y in enumerate([4.4, 8.6, 12.8, 17.0]):
    x = BOOTH_X - .1
    cyl('Pendente fio', (x, y, FL + H - .9), .01, 1.7, M['iron'], c, 4)
    cyl('Pendente cúpula', (x, y, FL + H - 1.9), .45, .35, M['lamp_red'], c, 16, .12)
    ico('Pendente lâmpada', (x, y, FL + H - 2.1), .1, M['bulb'], c, sub=1)
    marker('LUZ_BAR_PENDENTE', (x, y, FL + H - 2.15))
x = -IW / 2 + 1.9
cyl('Pendente fio', (x, 3.6, FL + H - .9), .01, 1.7, M['iron'], c, 4)
cyl('Pendente cúpula', (x, 3.6, FL + H - 1.9), .45, .35, M['lamp_red'], c, 16, .12)
ico('Pendente lâmpada', (x, 3.6, FL + H - 2.1), .1, M['bulb'], c, sub=1)
marker('LUZ_BAR_PENDENTE', (x, 3.6, FL + H - 2.15))
for (x, y) in [(PX - 2, PY), (PX + 2, PY)]:
    cyl('Lâmpada pista fio', (x, y, FL + H - .7), .01, 1.3, M['iron'], c, 4)
    ico('Lâmpada pista', (x, y, FL + H - 1.4), .12, M['bulb'], c, sub=1)
    marker('LUZ_BAR_PISTA', (x, y, FL + H - 1.5))
for (x, y) in [(-6, 13), (-2, 18), (6, 6), (6, 17), (-2, 5)]:
    marker('LUZ_BAR_SALAO', (x, y, FL + H - .9))
marker('LUZ_BAR_NEON', (-IW / 2 + .8, 18.2, Z + 3.4))

# =================================================================== MARCADORES DE JOGO
# Desafiantes: C e B nas mesas da parede oeste (com pistinhas), A na mesa da Lenda
marker('RIVAL_BAR_V2_1', (BOOTH_X - 1.7, 4.4, Z), -PI / 2)    # Classe C — olha para o corredor
marker('RIVAL_BAR_V2_2', (BOOTH_X - 1.7, 12.8, Z), -PI / 2)   # Classe B
marker('RIVAL_BAR_V2_3', (-IW / 2 + 3.9, 3.6, Z), PI / 2)     # Classe A (Lenda)
marker('INTERACT_BAR_V2', (BX + 1.6, 12.0, Z), 0)             # frente do balcão
marker('PORTA_BAR_V2', (0, -1.8, 0), 0)                       # calçada, em frente à porta

# =================================================================== PARA O MUNDO
# matrix_basis (local) já vale para objetos novos; matrix_world só é atualizada depois do depsgraph.
for o in list(ROOT.all_objects):
    if o.parent is None:
        o.matrix_basis = WORLD @ o.matrix_basis
bpy.context.view_layer.update()

# =================================================================== RENDER DE REVISÃO
for o in list(bpy.data.objects):
    if o.name.startswith('BAR2 Câmera') or o.name.startswith('BAR2 Sol') or o.name.startswith('BAR2 Luz'):
        bpy.data.objects.remove(o, do_unlink=True)
cam_col = COLS['09_MARCADORES']
sun_data = bpy.data.lights.new('BAR2 Sol', 'SUN')
sun_data.energy = 4.0
sun_data.color = (1.0, .80, .58)
sun = bpy.data.objects.new('BAR2 Sol', sun_data)
sun.rotation_euler = (math.radians(55), 0, math.radians(150))
link(sun, cam_col)
for o in bpy.data.objects:
    if o.type == 'LIGHT' and o.data.type == 'SUN' and o is not sun:
        o.hide_render = True
for mk in list(COLS['09_MARCADORES'].objects):
    if mk.name.startswith(('LUZ_BAR_PENDENTE', 'LUZ_BAR_SALAO', 'LUZ_BAR_PISTA')):
        ld = bpy.data.lights.new('BAR2 Luz', 'POINT')
        ld.energy = 140
        ld.color = (1.0, .74, .45)
        ld.shadow_soft_size = .4
        lo = bpy.data.objects.new('BAR2 Luz', ld)
        lo.location = mk.matrix_world.translation
        link(lo, cam_col)

def camera(name, loc, target, lens=26):
    d = bpy.data.cameras.new(name)
    d.lens = lens
    d.clip_end = 2000
    d.clip_start = .05
    o = bpy.data.objects.new(name, d)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    return link(o, cam_col)

def wv(x, y, z):  # local -> mundo
    return tuple(WORLD @ Vector((x, y, z)))

CAMS = [
    camera('BAR2 Câmera 01 fachada', wv(-3, -16, 2.2), wv(0, 4, 3.0), 24),
    camera('BAR2 Câmera 02 aérea', wv(-20, -24, 22), wv(0, 10, 0), 30),
    camera('BAR2 Câmera 03 entrada interior', wv(0, .9, 1.75), wv(0, 14, 1.2), 20),
    camera('BAR2 Câmera 04 salão balcão', wv(10, 2.5, 2.6), wv(-6, 15, 1.0), 20),
    camera('BAR2 Câmera 05 fundo para frente', wv(-1, 20.5, 2.4), wv(3, 2, 1.2), 20),
    camera('BAR2 Câmera 06 lateral oeste', wv(28, 4, 3.0), wv(10, 12, 2.5), 26),
]
w = scene.world
if w and w.use_nodes:
    bg = w.node_tree.nodes.get('Background')
    if bg:
        bg.inputs['Color'].default_value = (.62, .74, .92, 1)
        bg.inputs['Strength'].default_value = .45

bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=False)
print('BAR2 SALVO', OUT_BLEND)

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
        r.filepath = str(RENDER_DIR / ('blender_' + cam.name.replace('BAR2 Câmera ', '').replace(' ', '_') + '.png'))
        bpy.ops.render.render(write_still=True)
        print('BAR2 RENDER', r.filepath)

# =================================================================== EXPORTAÇÃO GODOT
if '--no-export' not in argv:
    deps = bpy.context.evaluated_depsgraph_get()
    exp_col = bpy.data.collections.new('BAR2_EXPORT')
    scene.collection.children.link(exp_col)
    exported = []
    total = 0
    for key, col in COLS.items():
        if key == '09_MARCADORES':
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
            for sm in me.materials:
                if sm not in mats:
                    mats.append(sm)
                remap.append(mats.index(sm))
            for p in me.polygons:
                p.material_index = remap[p.material_index] if remap else 0
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        if not bm.verts:
            bm.free()
            continue
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        total += len(bm.faces)
        ome = bpy.data.meshes.new('BAR2_' + key)
        bm.to_mesh(ome)
        bm.free()
        for mm in mats:
            ome.materials.append(mm)
        ob = bpy.data.objects.new('BAR2_' + key, ome)
        exp_col.objects.link(ob)
        exported.append(ob)
    for mk in list(COLS['09_MARCADORES'].objects):
        if mk.type == 'EMPTY':
            exported.append(mk)
    for o in scene.objects:
        o.select_set(False)
    for o in exported:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT_GLB), export_format='GLB', use_selection=True, export_apply=False,
                              export_lights=False, export_cameras=False, export_extras=False, export_yup=True)
    print('BAR2 GLB', OUT_GLB, 'MALHAS', len([o for o in exported if o.type == 'MESH']), 'TRIANGULOS', total)
