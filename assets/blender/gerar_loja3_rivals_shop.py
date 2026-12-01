"""PACK SHIFT RIVALS | Loja 3 — Boutique Rivals Shop (fachada V4 + interior premium).

Uso (headless):
  blender -b PackShiftRivals_Cidade_V3.blend --python gerar_loja3_rivals_shop.py -- [pasta_renders] [--no-export]

Referências: exports/previews/loja3_rivals_shop/referencias/ (pranchas do criador, 30/11/2026).
Prédio 20 x 16 m, corpo de 10 m (3 andares, só o térreo é jogável), casa de máquinas até 11,7 m.
Mesmo lote da Boutique antiga (PSR_07_BOUTIQUE), frente para oeste na calçada x = 54.

Coordenadas locais: x para a direita de quem entra, +y para dentro, z para cima, porta em y = 0.
No mundo Blender: frente em (54, 12), local +y = mundo +x, local +x = mundo -y.
No mundo Godot: local (x, y, z) -> (54 + y, z + 0.27, x - 12).
Exporta assets/models/city/loja3_rivals_shop.glb com uma malha por área + marcadores.
O carro da vitrine central é um modelo provisório (malha LJ3_09_CARRO_DESTAQUE), a ser trocado.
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
OUT_BLEND = HERE / 'PackShiftRivals_Loja3_RivalsShop.blend'
OUT_GLB = HERE.parent / 'models' / 'city' / 'loja3_rivals_shop.glb'
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
RENDER_DIR = Path(argv[0]) if argv and not argv[0].startswith('--') else None
rng = random.Random(303)

W, D = 20.0, 16.0          # externo
T = .3                     # parede
XI = W / 2 - T             # face interna lateral (9.7)
YB = D - T                 # face interna do fundo (15.7)
FL = .12                   # topo do piso interno
CEIL = 4.6                 # forro do térreo
SLAB = 4.95                # topo da laje do térreo
STORY = 2.55               # andares de cima (só visual)
TOP = 10.0                 # topo do corpo
WORLD = Matrix.Translation((54.0, 12.0, .27)) @ Matrix.Rotation(-PI / 2, 4, 'Z')

scene = bpy.context.scene
old = bpy.data.collections.get('PSR_07_BOUTIQUE')
if old:
    old.hide_render = True
    old.hide_viewport = True
for c in list(bpy.data.collections):
    if c.name.startswith('PSR_07_LOJA3'):
        for o in list(c.all_objects):
            bpy.data.objects.remove(o, do_unlink=True)
        for ch in list(c.children_recursive):
            bpy.data.collections.remove(ch)
        bpy.data.collections.remove(c)
parent_col = bpy.data.collections.get('PSR_CIDADE_V3') or scene.collection
ROOT = bpy.data.collections.new('PSR_07_LOJA3')
parent_col.children.link(ROOT)
COL_KEYS = ['01_ESTRUTURA', '02_FACHADA', '03_EXTERNO', '04_MOVEIS', '05_VITRINE', '06_DECOR_SEMCOL',
            '07_LEDS_SEMCOL', '08_CARROS_SEMCOL', '09_CARRO_DESTAQUE_SEMCOL', '10_PLANTAS_SEMCOL',
            '11_VIDROS_SEMCOL', '12_MARCADORES', '13_LUZES_BLENDER']
COLS = {}
for k in COL_KEYS:
    c = bpy.data.collections.new('LJ3_' + k)
    ROOT.children.link(c)
    COLS[k] = c
S, F, X, MV, VT, DC, LD, CR, HC, PL, GL = (COLS[k] for k in COL_KEYS[:11])

# ---------------------------------------------------------------- materiais
def mat(name, color, rough=.6, metal=0., emit=0., alpha=1.):
    full = 'LJ3 | ' + name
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
    'black': mat('Preto fosco', (.018, .018, .02), .55),
    'panel': mat('Painel escuro', (.045, .042, .046), .5),
    'panel2': mat('Painel grafite', (.075, .07, .075), .45),
    'carbon': mat('Fibra carbono', (.035, .035, .04), .3, .35),
    'ceiling': mat('Forro escuro', (.03, .028, .03), .8),
    'white': mat('Fachada branco suave', (.82, .80, .76), .85),
    'white_trim': mat('Branco frisos', (.90, .89, .86), .6),
    'floor': mat('Piso porcelanato', (.13, .13, .14), .12),
    'grout': mat('Rejunte', (.04, .04, .045), .7),
    'sidewalk': mat('Calcada granito', (.36, .35, .34), .5),
    'carpet': mat('Tapete vermelho', (.40, .025, .03), .98),
    'carpet_line': mat('Tapete faixa', (.86, .72, .70), .95),
    'red': mat('Vermelho laca', (.62, .02, .02), .3),
    'red_dark': mat('Vermelho escuro', (.28, .01, .012), .5),
    'led': mat('LED vermelho', (1.0, .035, .025), .3, 0., 3.4),
    'led_soft': mat('LED vermelho suave', (1.0, .06, .04), .3, 0., 2.0),
    'led_facade': mat('LED fachada', (1.0, .03, .02), .3, 0., 7.0),
    'warm': mat('LED quente prateleira', (1.0, .66, .36), .3, 0., 3.5),
    'warm_facade': mat('Luz quente fachada', (1.0, .72, .42), .3, 0., 5.0),
    'bulb': mat('Lampada spot', (1.0, .86, .66), .3, 0., 11.0),
    'glass': mat('Vidro vitrine', (.75, .80, .85), .04, 0., 0., .16),
    'glass_case': mat('Vidro expositor', (.80, .84, .88), .03, 0., 0., .12),
    'acrylic': mat('Acrilico caixa', (.88, .90, .92), .05, 0., 0., .2),
    'win_upper': mat('Janela andar escuro', (.035, .04, .05), .1, .2),
    'win_glow': mat('Janela andar luz vermelha', (1.0, .08, .05), .3, 0., 3.0),
    'chrome': mat('Cromado', (.90, .90, .92), .12, 1.0),
    'steel': mat('Inox escovado', (.62, .62, .64), .32, .9),
    'gold': mat('Dourado', (1.0, .72, .26), .22, 1.0),
    'silver': mat('Prata', (.82, .82, .84), .2, 1.0),
    'marble': mat('Tampo marmore', (.80, .78, .76), .18),
    'leather': mat('Couro sofa', (.30, .055, .04), .45),
    'cushion_w': mat('Almofada clara', (.85, .82, .78), .9),
    'rug': mat('Tapete bege', (.55, .50, .44), .98),
    'wood': mat('Madeira escura', (.16, .09, .05), .55),
    'leaf': mat('Folha', (.10, .30, .07), .65),
    'leaf2': mat('Folha clara', (.24, .45, .09), .65),
    'pothos': mat('Jiboia', (.42, .55, .12), .65),
    'soil': mat('Terra', (.08, .05, .03), .95),
    'concrete': mat('Concreto vaso', (.42, .42, .43), .8),
    'screen': mat('Tela', (.02, .02, .03), .15),
    'screen_purple': mat('Tela poster roxo', (.22, .05, .32), .3, 0., .6),
    'screen_red': mat('Tela poster vermelho', (.85, .08, .06), .3, 0., 1.0),
    'screen_ui': mat('Tela monitor', (.20, .35, .60), .3, 0., .8),
    'tire': mat('Pneu', (.025, .025, .028), .85),
    'car_glass': mat('Vidro carro', (.03, .035, .045), .08, .3),
    'car_white': mat('Carro branco', (.92, .92, .93), .2),
    'car_black': mat('Carro preto', (.03, .03, .035), .25),
    'car_red': mat('Carro vermelho', (.80, .02, .02), .22),
    'text_w': mat('Letra branca', (.95, .95, .95), .3, 0., 1.0),
    'text_chrome': mat('Letra cromada', (.92, .92, .95), .1, 1.0, .6),
    'text_red': mat('Letra vermelha LED', (1.0, .05, .03), .3, 0., 4.0),
    'text_shop': mat('Letra SHOP', (1.0, .16, .1), .25, 0., 7.0),
    'text_gold': mat('Letra dourada', (1.0, .76, .32), .3, .8, 1.2),
    'check_w': mat('Xadrez branco', (.9, .9, .9), .4),
    'check_r': mat('Xadrez vermelho', (.85, .03, .03), .4, 0., 1.5),
    'box_red': mat('Caixa vermelha', (.55, .03, .03), .5),
    'box_black': mat('Caixa preta', (.05, .05, .06), .5),
    'box_blue': mat('Caixa azul', (.06, .14, .40), .5),
    'box_yellow': mat('Caixa amarela', (.80, .55, .05), .5),
    'poster': mat('Quadro corrida', (.15, .14, .16), .6, 0., .6),
    'paper': mat('Papel', (.88, .86, .82), .9),
}
CAR_PAINTS = [mat('Mini ' + n, c, .22, .2) for n, c in [
    ('amarelo', (.95, .70, .05)), ('vermelho', (.80, .03, .02)), ('azul', (.05, .25, .85)),
    ('roxo', (.42, .10, .75)), ('verde', (.10, .65, .15)), ('branco', (.90, .90, .90)),
    ('laranja', (.95, .38, .04)), ('prata', (.62, .63, .66)), ('preto', (.04, .04, .05))]]
BOX_MATS = [M['box_red'], M['box_black'], M['box_blue'], M['box_yellow'], M['box_red'], M['box_black']]

# ---------------------------------------------------------------- primitivas (coordenadas locais)
def link(o, col):
    col.objects.link(o)
    return o

def mesh_obj(name, verts, faces, m, col, loc=(0, 0, 0), rot=(0, 0, 0), mats_idx=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    for mm in (m if isinstance(m, list) else [m]):
        me.materials.append(mm)
    if mats_idx:
        for p, i in zip(me.polygons, mats_idx):
            p.material_index = i
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.rotation_euler = rot
    return link(o, col)

def box(name, loc, dims, m, col, rot=0., bevel=.012, rx=0., ry=0.):
    dx, dy, dz = [d / 2 for d in dims]
    v = [(-dx, -dy, -dz), (dx, -dy, -dz), (dx, dy, -dz), (-dx, dy, -dz),
         (-dx, -dy, dz), (dx, -dy, dz), (dx, dy, dz), (-dx, dy, dz)]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    o = mesh_obj(name, v, f, m, col, loc, (rx, ry, rot))
    w = min(bevel, dx * .45, dy * .45, dz * .45)
    if w > .004 and min(dx, dy, dz) >= .02:
        b = o.modifiers.new('Chanfro', 'BEVEL')
        b.width = w
        b.segments = 2 if min(dx, dy, dz) >= .3 else 1
        b.limit_method = 'ANGLE'
    return o

def bx(name, x0, x1, y0, y1, z0, z1, m, col, bevel=.012):
    """Caixa por limites (mais fácil de alinhar com paredes)."""
    return box(name, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), m, col, bevel=bevel)

def cyl(name, loc, r, h, m, col, n=16, r_top=None, rot=(0, 0, 0)):
    r2 = r if r_top is None else r_top
    v = [(rr * math.cos(i * 2 * PI / n), rr * math.sin(i * 2 * PI / n), z)
         for rr, z in [(r, -h / 2), (r2, h / 2)] for i in range(n)]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_obj(name, v, f, m, col, loc, rot)

def prism(name, pts, z0, z1, m, col):
    """Prisma vertical a partir de um polígono (x, y) em sentido anti-horário."""
    n = len(pts)
    v = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    f = [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return mesh_obj(name, v, f, m, col)

def slab_xz(name, pts, y0, y1, m, col):
    """Prisma com perfil no plano x-z (fachada), espessura em y."""
    n = len(pts)
    v = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    f = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    return mesh_obj(name, v, f, m, col)

def ico(name, loc, r, m, col, scale=(1, 1, 1), sub=1, rot=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = loc
    o.scale = scale
    o.rotation_euler = rot
    return link(o, col)

FONTS = {}
def font(path):
    if path not in FONTS:
        FONTS[path] = bpy.data.fonts.load(path, check_existing=True) if Path(path).exists() else None
    return FONTS[path]

def text(name, body, loc, size, m, col, rot=(PI / 2, 0, 0), extrude=.02, fnt='C:/Windows/Fonts/arialbd.ttf',
         shear=0., spacing=1.0, align='CENTER'):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = body
    cu.align_x = align
    cu.align_y = 'CENTER'
    cu.size = size
    cu.extrude = extrude
    cu.shear = shear
    cu.space_character = spacing
    f = font(fnt)
    if f:
        cu.font = f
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
    o.empty_display_size = .3
    return link(o, COLS['12_MARCADORES'])

def led_x(name, x0, x1, y, z, m=None, col=None, t=.032):
    return bx(name, x0, x1, y - t / 2, y + t / 2, z - t / 2, z + t / 2, m or M['led'], col or LD, bevel=0)

def led_y(name, x, y0, y1, z, m=None, col=None, t=.032):
    return bx(name, x - t / 2, x + t / 2, y0, y1, z - t / 2, z + t / 2, m or M['led'], col or LD, bevel=0)

def led_z(name, x, y, z0, z1, m=None, col=None, t=.032):
    return bx(name, x - t / 2, x + t / 2, y - t / 2, y + t / 2, z0, z1, m or M['led'], col or LD, bevel=0)

def frame_rect_xz(name, x0, x1, z0, z1, y, m, col, t=.05, depth=.04):
    """Moldura retangular de barras (LED ou metal) no plano da parede (normal em y)."""
    bx(name + ' base', x0, x1, y - depth / 2, y + depth / 2, z0, z0 + t, m, col, 0)
    bx(name + ' topo', x0, x1, y - depth / 2, y + depth / 2, z1 - t, z1, m, col, 0)
    bx(name + ' esq', x0, x0 + t, y - depth / 2, y + depth / 2, z0, z1, m, col, 0)
    bx(name + ' dir', x1 - t, x1, y - depth / 2, y + depth / 2, z0, z1, m, col, 0)

def frame_rect_yz(name, y0, y1, z0, z1, x, m, col, t=.05, depth=.04):
    bx(name + ' base', x - depth / 2, x + depth / 2, y0, y1, z0, z0 + t, m, col, 0)
    bx(name + ' topo', x - depth / 2, x + depth / 2, y0, y1, z1 - t, z1, m, col, 0)
    bx(name + ' a', x - depth / 2, x + depth / 2, y0, y0 + t, z0, z1, m, col, 0)
    bx(name + ' b', x - depth / 2, x + depth / 2, y1 - t, y1, z0, z1, m, col, 0)

def frame_rect_xy(name, x0, x1, y0, y1, z, m, col, t=.05, h=.04):
    """Moldura horizontal (teto)."""
    bx(name + ' a', x0, x1, y0, y0 + t, z - h / 2, z + h / 2, m, col, 0)
    bx(name + ' b', x0, x1, y1 - t, y1, z - h / 2, z + h / 2, m, col, 0)
    bx(name + ' c', x0, x0 + t, y0, y1, z - h / 2, z + h / 2, m, col, 0)
    bx(name + ' d', x1 - t, x1, y0, y1, z - h / 2, z + h / 2, m, col, 0)


def group(name, loc, yaw=0., col=None):
    o = bpy.data.objects.new(name, None)
    o.location = loc
    o.rotation_euler = (0, 0, yaw)
    o.empty_display_size = .2
    return link(o, col or DC)

def child(o, parent):
    o.parent = parent
    return o

def side_profile(name, pts_xz, width, m, col, y_off=0.):
    return slab_xz(name, pts_xz, y_off - width / 2, y_off + width / 2, m, col)

# ---------------------------------------------------------------- miniaturas e objetos
def mini_car(name, loc, L, paint, col, yaw=0., glass=None):
    """Carrinho colecionável estilizado (comprimento L, frente para +x local)."""
    g = group(name, loc, yaw, col)
    body = [(-.5 * L, .055 * L), (.5 * L, .055 * L), (.5 * L, .12 * L), (.34 * L, .175 * L), (-.38 * L, .2 * L), (-.5 * L, .19 * L)]
    child(side_profile(name + ' corpo', body, .44 * L, paint, col), g)
    cab = [(-.26 * L, .19 * L), (.2 * L, .175 * L), (.04 * L, .3 * L), (-.2 * L, .29 * L)]
    child(side_profile(name + ' cabine', cab, .34 * L, glass or M['car_glass'], col), g)
    for sx in (-.31 * L, .31 * L):
        for sy in (-.2 * L, .2 * L):
            child(cyl(name + ' roda', (sx, sy, .08 * L), .08 * L, .07 * L, M['tire'], col, n=8, rot=(PI / 2, 0, 0)), g)
    return g

def boxed_car(name, loc, paint, box_m, col, yaw=0., w=.34, h=.2, d=.16):
    """Caixa de colecionador com janela de acrílico e carrinho dentro (janela para -y local)."""
    g = group(name, loc, yaw, col)
    child(bx(name + ' fundo', -w / 2, w / 2, d / 2 - .02, d / 2, 0, h, box_m, col, 0), g)
    child(bx(name + ' base', -w / 2, w / 2, -d / 2, d / 2, 0, .035, box_m, col, 0), g)
    child(bx(name + ' topo', -w / 2, w / 2, -d / 2, d / 2, h - .045, h, box_m, col, 0), g)
    for s in (-1, 1):
        child(bx(name + ' lado', s * w / 2 - .012, s * w / 2 + .012, -d / 2, d / 2, 0, h, box_m, col, 0), g)
    child(bx(name + ' janela', -w / 2 + .01, w / 2 - .01, -d / 2 - .004, -d / 2 + .004, .035, h - .045, M['acrylic'], GL, 0), g)
    child(bx(name + ' faixa', -w / 2, w / 2, -d / 2 - .006, -d / 2 + .002, h - .04, h - .015, M['text_w'], col, 0), g)
    child(mini_car(name + ' carro', (0, 0, .035), w * .72, paint, col), g)
    return g

def acrylic_case(name, loc, paint, col, yaw=0., L=.42):
    """Carrinho em base preta com cúpula de acrílico (prateleiras e vitrine)."""
    g = group(name, loc, yaw, col)
    child(bx(name + ' base', -L * .62, L * .62, -L * .32, L * .32, 0, .03, M['black'], col, .005), g)
    child(bx(name + ' cupula', -L * .6, L * .6, -L * .3, L * .3, .03, L * .42, M['acrylic'], GL, 0), g)
    child(mini_car(name + ' carro', (0, 0, .03), L, paint, col), g)
    return g

def checker(name, x0, z0, cols, rows, cell, y, col, shear=.0, m1=None, m2=None, depth=.03):
    """Bandeira xadrez no plano x-z, opcionalmente inclinada (shear = deslocamento x por metro de z)."""
    for i in range(cols):
        for j in range(rows):
            m = (m1 or M['check_w']) if (i + j) % 2 == 0 else (m2 or M['black'])
            z = z0 + j * cell
            x = x0 + i * cell + shear * (z - z0)
            bx(f'{name} c{i}_{j}', x, x + cell * .97, y - depth / 2, y + depth / 2, z, z + cell * .97, m, col, 0)

def checker_yz(name, y0, z0, cols, rows, cell, x, col, m1=None, m2=None, depth=.03):
    for i in range(cols):
        for j in range(rows):
            m = (m1 or M['check_w']) if (i + j) % 2 == 0 else (m2 or M['black'])
            bx(f'{name} c{i}_{j}', x - depth / 2, x + depth / 2, y0 + i * cell, y0 + i * cell + cell * .97, z0 + j * cell, z0 + j * cell + cell * .97, m, col, 0)

def trophy(name, loc, s, col, m=None):
    g = group(name, loc, 0., col)
    m = m or M['gold']
    child(bx(name + ' base', -.11 * s, .11 * s, -.11 * s, .11 * s, 0, .12 * s, M['black'], col, .008), g)
    child(cyl(name + ' haste', (0, 0, .2 * s), .025 * s, .16 * s, m, col, n=10), g)
    child(cyl(name + ' taça', (0, 0, .38 * s), .05 * s, .22 * s, m, col, n=16, r_top=.13 * s), g)
    for sx in (-1, 1):
        child(ico(name + ' alça', (sx * .14 * s, 0, .4 * s), .045 * s, m, col, scale=(.5, .3, 1.2)), g)
    return g

def helmet(name, loc, m, col, yaw=0.):
    g = group(name, loc, yaw, col)
    child(ico(name + ' casco', (0, 0, .13), .14, m, col, scale=(1.05, .95, .9), sub=2), g)
    child(bx(name + ' viseira', -.1, .1, -.135, -.1, .08, .17, M['car_glass'], col, .01), g)
    child(bx(name + ' faixa', -.012, .012, -.15, .15, .2, .25, M['white_trim'], col, 0), g)
    return g

def leaf(name, loc, length, width, pitch, yaw, m, col):
    return ico(name, loc, .5, m, col, scale=(width, length, .03), sub=1, rot=(pitch, 0, yaw))

def plant(name, loc, h=1.3, pot=.42, pot_m=None, leaves=11, seed=0, pot_h=1.6):
    """Planta tropical em vaso (estrelícia estilizada)."""
    r = random.Random(seed)
    x, y, z = loc
    pm = pot_m or M['steel']
    ph = pot * pot_h
    prism(name + ' vaso', [(x - pot / 2, y - pot / 2), (x + pot / 2, y - pot / 2), (x + pot / 2, y + pot / 2), (x - pot / 2, y + pot / 2)], z, z + ph, pm, MV)
    bx(name + ' terra', x - pot / 2 + .03, x + pot / 2 - .03, y - pot / 2 + .03, y + pot / 2 - .03, z + ph - .04, z + ph - .01, M['soil'], PL, 0)
    top = z + ph
    for k in range(leaves):
        a = k * 2.4 + r.uniform(-.3, .3)
        lh = h * r.uniform(.5, 1.0)
        tilt = r.uniform(.25, .8)
        dx, dy = math.cos(a), math.sin(a)
        tx, ty, tz = x + dx * lh * .18, y + dy * lh * .18, top + lh * .45
        cyl(name + ' talo', (x + dx * lh * .09, y + dy * lh * .09, top + lh * .22), .012, lh * .48, M['leaf'], PL, n=5,
            rot=(-dy * .35, dx * .35, 0))
        leaf(name + ' folha', (tx + dx * lh * .14, ty + dy * lh * .14, tz + lh * .2), lh * .62, lh * .22,
             tilt, a - PI / 2, M['leaf'] if k % 3 else M['leaf2'], PL)

def hanging_vine(name, x, y, z, length, seed, spread=.25):
    r = random.Random(seed)
    n = max(3, int(length / .085))
    px, py = x, y
    for i in range(n):
        px += r.uniform(-.025, .025)
        py += r.uniform(-.02, .02)
        ico(f'{name} {i}', (px + r.uniform(-spread, spread) * .3, py, z - i * .085), .5,
            M['pothos'] if i % 3 else M['leaf2'], PL, scale=(.12, .09, .02), sub=1, rot=(r.uniform(.6, 1.2), 0, r.uniform(0, PI)))

def spot_fixture(name, loc, aim, col=None):
    """Spot de trilho (carcaça preta + lente acesa) apontado de loc para aim."""
    a, b = Vector(loc), Vector(aim)
    d = (b - a).normalized()
    g = group(name, loc, 0., col or DC)
    g.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    child(cyl(name + ' corpo', (0, 0, .02), .055, .2, M['black'], col or DC, n=10), g)
    child(cyl(name + ' lente', (0, 0, -.083), .05, .014, M['bulb'], LD, n=10), g)
    return g

def frame_art(name, x0, x1, z0, z1, y, art_m, col, face=-1, frame_m=None):
    """Quadro na parede (normal em y; face=-1 olha para -y)."""
    bx(name + ' moldura', x0, x1, y - .025, y + .025, z0, z1, frame_m or M['black'], col, .006)
    bx(name + ' arte', x0 + .05, x1 - .05, y + face * .03, y + face * .026, z0 + .05, z1 - .05, art_m, col, 0)

def frame_art_yz(name, y0, y1, z0, z1, x, art_m, col, face=1, frame_m=None):
    bx(name + ' moldura', x - .025, x + .025, y0, y1, z0, z1, frame_m or M['black'], col, .006)
    bx(name + ' arte', x + face * .026, x + face * .03, y0 + .05, y1 - .05, z0 + .05, z1 - .05, art_m, col, 0)

def r_logo(name, loc, size, m, col, rot=(PI / 2, 0, 0), extrude=.03):
    """Logo "R" com hachura de bandeira (letra itálica + 3 barras xadrez)."""
    text(name, 'R', loc, size, m, col, rot=rot, extrude=extrude, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.25)


def bar_xz(name, p0, p1, y, m, col, t=.05, depth=.05):
    """Barra reta entre dois pontos do plano x-z (LED ou perfil)."""
    (x0, z0), (x1, z1) = p0, p1
    L = math.hypot(x1 - x0, z1 - z0)
    return box(name, ((x0 + x1) / 2, y, (z0 + z1) / 2), (L, depth, t), m, col, bevel=0, ry=-math.atan2(z1 - z0, x1 - x0))

def poly_led(name, pts, y, m=None, col=None, t=.05, closed=False):
    n = len(pts)
    for i in range(n if closed else n - 1):
        bar_xz(f'{name} {i}', pts[i], pts[(i + 1) % n], y, m or M['led_facade'], col or LD, t)

# =================================================================== ESTRUTURA
bx('Piso interno', -XI, XI, T, YB, 0, FL, M['floor'], S, 0)
bx('Soleira inox', -1.45, 1.45, -.12, T, 0, FL + .005, M['steel'], S, .005)
# Paredes: térreo preto por fora com forro de painel escuro por dentro; andares brancos.
for s in (-1, 1):
    bx('Parede lateral térreo', s * XI if s > 0 else -W / 2, W / 2 if s > 0 else -XI, 0, D, 0, SLAB, M['black'], S, 0)
    bx('Revestimento lateral', (XI - .03) if s > 0 else -XI, XI if s > 0 else -XI + .03, T, YB, FL, CEIL, M['panel'], S, 0)
bx('Parede fundos térreo', -W / 2, W / 2, YB, D, 0, SLAB, M['black'], S, 0)
bx('Revestimento fundos', -XI, XI, YB - .03, YB, FL, CEIL, M['panel'], S, 0)
bx('Corpo andares', -W / 2, W / 2, 0, D, SLAB, TOP, M['white'], S, .02)
# Forro com rebaixo central (caixão de LED sobre a vitrine do carro)
CX0, CX1, CY0, CY1 = -3.9, 3.9, 5.0, 11.0
bx('Forro frente', -XI, XI, T, CY0, CEIL, CEIL + .06, M['ceiling'], S, 0)
bx('Forro fundo', -XI, XI, CY1, YB, CEIL, CEIL + .06, M['ceiling'], S, 0)
bx('Forro lado esq', -XI, CX0, CY0, CY1, CEIL, CEIL + .06, M['ceiling'], S, 0)
bx('Forro lado dir', CX1, XI, CY0, CY1, CEIL, CEIL + .06, M['ceiling'], S, 0)
bx('Caixão fundo', CX0, CX1, CY0, CY1, SLAB - .14, SLAB - .08, M['carbon'], S, 0)
for s in (-1, 1):
    bx('Caixão parede x', CX0 if s < 0 else CX1 - .05, CX0 + .05 if s < 0 else CX1, CY0, CY1, CEIL, SLAB - .08, M['black'], S, 0)
    bx('Caixão parede y', CX0, CX1, CY0 if s < 0 else CY1 - .05, CY0 + .05 if s < 0 else CY1, CEIL, SLAB - .08, M['black'], S, 0)
# Sanca rebaixada em volta do caixão (degrau com LED nas duas bordas)
bx('Sanca frente', CX0 - .9, CX1 + .9, CY0 - .9, CY0, CEIL - .28, CEIL, M['black'], S, .01)
bx('Sanca fundo', CX0 - .9, CX1 + .9, CY1, CY1 + .9, CEIL - .28, CEIL, M['black'], S, .01)
bx('Sanca esq', CX0 - .9, CX0, CY0, CY1, CEIL - .28, CEIL, M['black'], S, .01)
bx('Sanca dir', CX1, CX1 + .9, CY0, CY1, CEIL - .28, CEIL, M['black'], S, .01)
frame_rect_xy('LED sanca externa', CX0 - .92, CX1 + .92, CY0 - .92, CY1 + .92, CEIL - .29, M['led'], LD, t=.035, h=.035)
frame_rect_xy('LED sanca interna', CX0 + .02, CX1 - .02, CY0 + .02, CY1 - .02, CEIL - .29, M['led'], LD, t=.035, h=.035)
frame_rect_xy('LED caixão topo', CX0 + .3, CX1 - .3, CY0 + .3, CY1 - .3, SLAB - .16, M['led_soft'], LD, t=.04, h=.04)
for k in range(9):  # grelha de carbono no fundo do caixão
    yy = CY0 + .6 + k * .6
    bx('Grelha caixão', CX0 + .35, CX1 - .35, yy - .015, yy + .015, SLAB - .175, SLAB - .145, M['black'], DC, 0)
# Faixas de LED de coroamento nas paredes (rodeando o salão)
led_y('LED coroa esq', -XI + .06, T + .2, YB - .2, CEIL - .12)
led_y('LED coroa dir', XI - .06, T + .2, YB - .2, CEIL - .12)
led_x('LED coroa fundo', -XI + .2, XI - .2, YB - .06, CEIL - .12)
bx('Moldura coroa esq', -XI, -XI + .12, T, YB, CEIL - .3, CEIL - .16, M['black'], S, 0)
bx('Moldura coroa dir', XI - .12, XI, T, YB, CEIL - .3, CEIL - .16, M['black'], S, 0)
bx('Moldura coroa fundo', -XI, XI, YB - .12, YB, CEIL - .3, CEIL - .16, M['black'], S, 0)
# Trilhos de spots (paralelos às paredes laterais e ao fundo)
for s in (-1, 1):
    bx('Trilho spots', s * 6.4 - .03, s * 6.4 + .03, 1.2, 14.6, CEIL - .06, CEIL, M['black'], DC, 0)
bx('Trilho spots fundo', -6.4, 6.4, 13.4, 13.46, CEIL - .06, CEIL, M['black'], DC, 0)

# =================================================================== FACHADA
# Térreo: caixilho preto, vitrines e porta dupla de vidro
for x0, x1 in [(-W / 2, -9.45), (9.45, W / 2), (-2.6, -1.45), (1.45, 2.6)]:
    bx('Pilar frente', x0, x1, -.12, T, 0, SLAB, M['black'], F, .01)
bx('Peitoril vitrines', -9.45, -2.6, -.08, T, 0, .45, M['black'], F, .01)
bx('Peitoril vitrines', 2.6, 9.45, -.08, T, 0, .45, M['black'], F, .01)
bx('Verga térreo', -9.45, 9.45, -.12, T, 3.55, SLAB, M['black'], F, .01)
for x0, x1 in [(-9.45, -2.6), (2.6, 9.45)]:
    bx('Vidro vitrine', x0, x1, .1, .13, .45, 3.55, M['glass'], F, 0)
    for k in range(1, 3):
        xx = x0 + (x1 - x0) * k / 3
        bx('Montante vitrine', xx - .04, xx + .04, .04, .17, .45, 3.55, M['black'], F, 0)
bx('Bandeira porta', -1.45, 1.45, .1, .13, 3.02, 3.55, M['glass'], F, 0)
bx('Travessa porta', -1.45, 1.45, .02, .2, 2.96, 3.04, M['black'], F, 0)
for s in (-1, 1):  # folhas de correr abertas, encostadas nos pilares
    a0, a1 = sorted((s * 1.5, s * 2.85))
    bx('Folha porta', a0, a1, -.2, -.17, FL, 2.94, M['glass'], GL, 0)
    bx('Perfil folha', s * 1.53 - .03, s * 1.53 + .03, -.21, -.16, FL, 2.94, M['steel'], DC, 0)
    bx('Puxador', s * 1.62 - .015, s * 1.62 + .015, -.26, -.22, 1.0, 1.9, M['chrome'], DC, 0)
# Faixas vermelhas do térreo nas laterais (vista três quartos)
for s in (-1, 1):
    for k, zz in enumerate((1.2, 1.55, 1.9)):
        led_y('LED lateral térreo', s * (W / 2 + .02), 3.0, 7.5 - k * .6, zz, M['led_facade'], LD, .06)
# Portal da porta: lâmina inclinada com LED
slab_xz('Lâmina portal', [(-3.15, 0), (-2.45, 0), (-1.5, 3.62), (-2.2, 3.62)], -.45, -.05, M['black'], F)
bar_xz('LED portal', (-2.45, .05), (-1.5, 3.55), -.47, M['led_facade'], LD, .06, .04)
bar_xz('LED portal 2', (-3.15, .05), (-2.2, 3.55), -.47, M['led_facade'], LD, .04, .04)
bx('Pilar portal dir', 1.5, 1.95, -.45, -.05, 0, 3.62, M['black'], F, .01)
led_z('LED portal dir', 1.5, -.47, .05, 3.55, M['led_facade'], LD, .05)
# Marquise assimétrica em camadas
prism('Marquise', [(-10.4, -1.0), (-4.6, -1.65), (4.6, -1.65), (10.0, -1.2), (10.0, 0), (-10.4, 0)], 3.58, 3.86, M['black'], F)
def led_plan(name, pts, z, m=None, t=.06):
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        L = math.hypot(x1 - x0, y1 - y0)
        box(f'{name} {i}', ((x0 + x1) / 2, (y0 + y1) / 2, z), (L, t, t), m or M['led_facade'], LD, rot=math.atan2(y1 - y0, x1 - x0), bevel=0)
led_plan('LED marquise baixo', [(-10.4, -1.03), (-4.6, -1.68), (4.6, -1.68), (10.0, -1.23)], 3.57)
led_plan('LED marquise alto', [(-10.4, -1.03), (-4.6, -1.68), (4.6, -1.68), (10.0, -1.23)], 3.87, M['led_soft'], .04)
# Asas inclinadas (esquerda sobe até o pilar, direita até as aletas)
slab_xz('Asa marquise esq', [(-4.6, 3.86), (-9.4, 4.55), (-9.4, 4.85), (-4.6, 4.2)], -1.45, -.9, M['black'], F)
bar_xz('LED asa esq', (-4.6, 4.21), (-9.4, 4.86), -1.47, M['led_facade'], LD, .06, .05)
slab_xz('Asa marquise dir', [(4.6, 3.86), (9.9, 4.35), (9.9, 4.65), (4.6, 4.2)], -1.45, -.9, M['black'], F)
bar_xz('LED asa dir', (4.6, 4.21), (9.9, 4.66), -1.47, M['led_facade'], LD, .06, .05)
bar_xz('LED asa dir baixo', (4.6, 3.87), (9.9, 4.36), -1.47, M['led_soft'], LD, .04, .05)
# Bloco do logo (silhueta de carro em neon + BOUTIQUE / RIVALS SHOP)
LOGO = [(-4.9, 3.86), (4.9, 3.86), (4.5, 5.15), (2.9, 5.95), (-2.9, 5.95), (-4.5, 5.15)]
slab_xz('Bloco logo', LOGO, -1.85, -1.35, M['black'], F)
slab_xz('Bloco logo fundo', [(-3.9, 4.9), (3.9, 4.9), (2.5, 5.6), (-2.5, 5.6)], -1.35, -.6, M['black'], F)
poly_led('LED contorno logo', LOGO[2:] + [LOGO[0], LOGO[1], LOGO[2]], -1.87, M['led_soft'], t=.035)
CAR_LINE = [(-2.9, 5.32), (-2.0, 5.5), (-1.0, 5.72), (-.2, 5.8), (.7, 5.76), (1.6, 5.6), (2.2, 5.5), (2.95, 5.36)]
poly_led('Neon silhueta carro', CAR_LINE, -1.88, M['led_facade'], t=.06)
poly_led('Neon silhueta carro baixo', [(-2.3, 5.28), (-.6, 5.4), (1.2, 5.4), (2.4, 5.3)], -1.88, M['led_facade'], t=.04)
text('Letreiro BOUTIQUE', 'B O U T I Q U E', (0, -1.9, 5.07), .26, M['text_w'], F, extrude=.015, fnt='C:/Windows/Fonts/segoeuib.ttf', spacing=1.25)
text('Letreiro RIVALS SHOP', 'RIVALS SHOP', (0, -1.92, 4.45), .82, M['text_w'], F, extrude=.04, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.22)
text('Letreiro subtitulo', 'CARROS RAROS  ·  ITENS ESPECIAIS  ·  COLECIONÁVEIS', (0, -1.7, 3.72), .15, M['text_w'], F, extrude=.01, fnt='C:/Windows/Fonts/segoeuib.ttf', spacing=1.15)
# Pilar lâmina esquerdo (sobe além da cobertura) e painel das bandeiras
BLADE = [(-10.45, 0), (-9.55, 0), (-9.55, 4.0), (-8.45, 11.4), (-9.35, 11.4), (-10.45, 5.0)]
slab_xz('Lâmina esquerda', BLADE, -1.0, .05, M['black'], F)
bar_xz('LED lâmina a', (-9.55, 4.0), (-8.45, 11.35), -1.02, M['led_facade'], LD, .07, .05)
bar_xz('LED lâmina b', (-10.45, 5.0), (-9.35, 11.35), -1.02, M['led_facade'], LD, .05, .05)
bar_xz('LED lâmina c', (-9.55, .1), (-9.55, 4.0), -1.02, M['led_facade'], LD, .05, .05)
bx('Painel bandeiras', -9.25, -7.15, -.62, -.12, 5.6, 9.1, M['black'], F, .02)
frame_rect_xz('LED painel bandeiras', -9.2, -7.2, 5.65, 9.05, -.64, M['led_facade'], LD, t=.04, depth=.03)
# duas bandeiras quadriculadas cruzadas em X (vermelho e branco)
bar_xz('Mastro bandeira', (-7.55, 5.8), (-8.32, 8.45), -.67, M['chrome'], DC, .06, .035)
bar_xz('Mastro bandeira', (-8.85, 5.8), (-8.08, 8.45), -.67, M['chrome'], DC, .06, .035)
checker('Bandeira painel', -9.2, 7.78, 4, 3, .22, -.66, F, shear=-.12, m1=M['check_w'], m2=M['check_r'], depth=.02)
checker('Bandeira painel', -8.08, 7.78, 4, 3, .22, -.66, F, shear=.12, m1=M['check_w'], m2=M['check_r'], depth=.02)
# Aletas verticais à direita com LED entre elas
bx('Painel aletas', 7.5, W / 2, -.08, 0, SLAB - .3, TOP + .45, M['black'], F, 0)
for k in range(5):
    xx = 7.72 + k * .52
    bx('Aleta', xx - .07, xx + .07, -.55, -.05, SLAB - .3, TOP + .45, M['black'], F, .01)
    if k < 4:
        led_z('LED aleta', xx + .26, -.15, SLAB - .15, TOP + .3, M['led_facade'], LD, .06)
# Faixas pretas (laje e cornija) e cobertura
bx('Faixa laje', -W / 2 - .05, W / 2 + .05, -.12, D + .05, SLAB - .05, SLAB + .18, M['black'], F, .01)
bx('Cornija', -W / 2 - .1, W / 2 + .1, -.18, D + .1, TOP - .1, TOP + .35, M['black'], F, .02)
bx('Laje cobertura', -W / 2 + .2, W / 2 - .2, .2, D - .2, TOP, TOP + .2, M['carbon'], F, 0)
bx('Casa de máquinas', 1.5, 6.0, 6.5, 11.0, TOP, 11.7, M['black'], F, .03)
for j in range(3):
    bx('Ar condicionado', -6.0 + j * 1.6, -4.9 + j * 1.6, 9.0, 10.0, TOP + .2, TOP + .85, M['steel'], F, .03)
# Janelas dos andares de cima (só visual): caixilho preto, vidro escuro, LED vermelho lá dentro
FLOOR_Z = [SLAB + 1.3, SLAB + 1.3 + STORY]
def upper_window(name, u0, u1, zc, face, h=1.5):
    """face: 'F' frente (y=0), 'E'/'D' laterais, 'B' fundos."""
    def put(n, a0, a1, d0, d1, z0, z1, m, col):
        if face == 'F':
            bx(n, a0, a1, -d1, -d0, z0, z1, m, col, 0)
        elif face == 'B':
            bx(n, a0, a1, D + d0, D + d1, z0, z1, m, col, 0)
        elif face == 'E':
            bx(n, -W / 2 - d1, -W / 2 - d0, a0, a1, z0, z1, m, col, 0)
        else:
            bx(n, W / 2 + d0, W / 2 + d1, a0, a1, z0, z1, m, col, 0)
    z0, z1 = zc - h / 2, zc + h / 2
    put(name + ' caixilho', u0 - .14, u1 + .14, -.02, .1, z0 - .14, z1 + .14, M['black'], F)
    put(name + ' vidro', u0, u1, .1, .12, z0, z1, M['win_upper'], F)
    um = (u0 + u1) / 2
    put(name + ' divisória', um - .035, um + .035, .1, .14, z0, z1, M['black'], F)
    put(name + ' LED dentro', u0 + .25, u1 - .25, .13, .145, z1 - .42, z1 - .37, M['win_glow'], LD)
    put(name + ' LED dentro 2', u0 + .5, u0 + .9, .13, .145, z0 + .45, z0 + .49, M['win_glow'], LD)
    put(name + ' luz forro', u0 + .1, u1 - .1, .13, .145, z1 - .08, z1 - .02, M['warm_facade'], LD)
    put(name + ' peitoril', u0 - .2, u1 + .2, .1, .24, z0 - .2, z0 - .12, M['white_trim'], F)
    put(name + ' arandela', um - .14, um + .14, .1, .3, z1 + .26, z1 + .36, M['black'], F)
    put(name + ' arandela luz', um - .1, um + .1, .12, .31, z1 + .25, z1 + .27, M['warm_facade'], LD)
for fz in FLOOR_Z:
    for xc in (-5.7, -2.9, -.1, 2.7, 5.5):
        upper_window('Janela frente', xc - .95, xc + .95, fz, 'F')
    for yc in (2.4, 5.4, 8.4, 11.4, 14.0):
        upper_window('Janela lado esq', yc - .9, yc + .9, fz, 'E')
        upper_window('Janela lado dir', yc - .9, yc + .9, fz, 'D')
    for xc in (-6.0, -2.0, 2.0, 6.0):
        upper_window('Janela fundos', xc - .8, xc + .8, fz, 'B')
# Calçada: balizadores com luz vermelha e floreiras
for xx in (-9.6, -6.6, -3.6, 3.6, 6.6, 9.6):
    cyl('Balizador', (xx, -3.1, .45), .1, .9, M['black'], X, n=12)
    cyl('Balizador luz', (xx, -3.1, .84), .102, .12, M['led_facade'], LD, n=12)
    cyl('Balizador tampa', (xx, -3.1, .92), .11, .04, M['black'], X, n=12)
for xx in (-5.2, 5.2):
    bx('Floreira', xx - .55, xx + .55, -2.3, -1.2, 0, .55, M['concrete'], X, .03)
    bx('Floreira terra', xx - .5, xx + .5, -2.25, -1.25, .5, .53, M['soil'], PL, 0)
    r = random.Random(int(xx * 10))
    for k in range(16):  # folhagem pontuda amarelo-esverdeada
        a = k * 2.39
        ln = r.uniform(.45, .8)
        leaf('Floreira folha', (xx + math.cos(a) * .2, -1.75 + math.sin(a) * .18, .53 + ln * .42), ln, .12, r.uniform(.2, .6), a - PI / 2,
             M['pothos'] if k % 2 else M['leaf2'], PL)


# =================================================================== INTERIOR
LIGHTS = []  # (nome, posição, alvo) para os spots criados na Godot
def spot(prefix, loc, aim):
    i = len([l for l in LIGHTS if l[0].startswith(prefix)])
    LIGHTS.append((f'{prefix}_{i:02d}', loc, aim))
    spot_fixture(f'Spot {prefix} {i}', loc, aim)

PAINTS = CAR_PAINTS
def paint(i):
    return PAINTS[i % len(PAINTS)]

# ---- A) Estante de miniaturas na parede esquerda (4 módulos)
SX0, SX1 = -XI, -9.12
MODS = [(2.5 + k * 2.55, 2.5 + (k + 1) * 2.55) for k in range(4)]
SHELF_Z = [1.05, 1.55, 2.05, 2.55, 3.05]
ci = 0
for mi_, (y0, y1) in enumerate(MODS):
    bx('Estante armário', SX0, SX1 + .04, y0, y1, 0, .9, M['panel2'], MV, .01)
    led_y('LED rodapé estante', SX1 + .05, y0 + .05, y1 - .05, .05)
    led_y('LED tampo armário', SX1 + .05, y0 + .05, y1 - .05, .9, M['led_soft'])
    for dj in range(2):  # portas com bandeira quadriculada
        yc = y0 + (dj + .5) * (y1 - y0) / 2
        bx('Porta armário', SX1 + .04, SX1 + .06, yc - .58, yc + .58, .08, .82, M['panel'], MV, .005)
        checker_yz('Xadrez porta', yc - .27, .26, 4, 3, .135, SX1 + .075, DC, m1=M['panel2'], m2=M['black'], depth=.012)
    for z in SHELF_Z:
        bx('Prateleira', SX0, SX1, y0, y1, z - .025, z + .015, M['black'], MV, .004)
        led_y('LED quente prateleira', SX1 - .03, y0 + .05, y1 - .05, z - .035, M['warm'], t=.03)
        bx('Faixa luz fundo', SX0 + .01, SX0 + .03, y0 + .05, y1 - .05, z - .03, z - .015, M['warm'], LD, 0)
        for k in range(2):
            yc = y0 + .68 + k * 1.2
            mini_car('Mini estante', (-9.42, yc, z + .015), .62, paint(ci), CR, yaw=PI / 2 + (.25 if k else -.25))
            bx('Plaqueta', -9.2, -9.16, yc - .1, yc + .1, z + .015, z + .05, M['gold'], DC, 0)
            ci += 1
    bx('Estante topo', SX0, SX1 + .05, y0, y1, 3.3, 3.42, M['black'], MV, .01)
    led_y('LED topo estante', SX1 + .06, y0 + .05, y1 - .05, 3.36, M['led'])
for k in range(len(MODS) + 1):
    yy = 2.5 + k * 2.55
    bx('Montante estante', SX0, SX1 + .06, yy - .05, yy + .05, 0, 3.42, M['black'], MV, .005)
    led_z('LED montante', SX1 + .075, yy, .9, 3.3)
# Topo: troféu, quadros, capacete e plantas pendentes
trophy('Troféu campeão', (-9.4, 3.3, 3.42), 2.2, DC)
bx('Placa troféu', -9.35, -9.2, 3.0, 3.6, 3.42, 3.6, M['black'], DC, .005)
text('Placa RIVALS CHAMPION', 'RIVALS\nCHAMPION', (-9.19, 3.3, 3.51), .055, M['text_gold'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.004)
frame_art_yz('Quadro topo 1', 4.3, 5.1, 3.45, 4.35, -9.55, M['poster'], DC)
frame_art_yz('Quadro topo 2', 9.4, 10.3, 3.5, 4.3, -9.55, M['screen_red'], DC)
helmet('Capacete topo', (-9.4, 7.4, 3.42), M['red'], DC, yaw=PI / 2)
trophy('Troféu prata topo', (-9.4, 8.3, 3.42), 1.3, DC, M['silver'])
for k, (yy, ln) in enumerate([(2.7, 1.3), (6.0, .9), (11.0, 1.1), (12.3, 1.5)]):
    plant(f'Planta topo {k}', (-9.42, yy, 3.42), h=.55, pot=.26, pot_m=M['black'], leaves=6, seed=40 + k, pot_h=.9)
    hanging_vine(f'Jiboia {k}', -9.08, yy, 3.4, ln, 60 + k)
frame_art_yz('Painel acima', 12.9, 13.6, 3.6, 4.2, -9.55, M['poster'], DC)

# ---- B) Parede do fundo: letreiro + armário de 5 seções
bx('Painel carbono letreiro', -5.4, 5.4, YB - .08, YB - .03, 2.8, 4.3, M['carbon'], DC, .01)
frame_rect_xz('LED letreiro', -5.45, 5.45, 2.76, 4.34, YB - .09, M['led_soft'], LD, t=.03, depth=.02)
text('Letreiro RIVALS', 'RIVALS', (.1, YB - .12, 3.86), 1.08, M['text_chrome'], DC, extrude=.06, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.22)
text('Letreiro SHOP', 'SHOP', (.3, YB - .14, 3.02), 1.08, M['text_shop'], DC, extrude=.06, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.22)
text('Letreiro SHOP contorno', 'SHOP', (.34, YB - .1, 2.98), 1.08, M['text_w'], DC, extrude=.05, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.22)
text('Letreiro RIVALS sombra', 'RIVALS', (.14, YB - .09, 3.82), 1.08, M['red_dark'], DC, extrude=.05, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.22)
for s in (-1, 1):
    checker('Bandeira letreiro', s * 4.45 - .78, 3.0, 6, 4, .24, YB - .11, DC, shear=.4, m1=M['check_w'], m2=M['black'], depth=.03)
CAB_X0, CAB_X1 = -5.6, 5.6
SECW = (CAB_X1 - CAB_X0) / 5
LABELS = ['RARE', 'LIMITED', 'COLLECTOR', 'RACING', 'WORLD SERIES']
CY = YB - .55
bx('Armário fundo base', CAB_X0, CAB_X1, CY, YB, 0, .8, M['panel2'], MV, .01)
led_x('LED base armário fundo', CAB_X0, CAB_X1, CY - .01, .05)
bx('Armário fundo topo', CAB_X0, CAB_X1, CY, YB, 2.45, 2.75, M['black'], MV, .01)
led_x('LED topo armário fundo', CAB_X0, CAB_X1, CY - .01, 2.77)
led_x('LED rótulos', CAB_X0, CAB_X1, CY - .01, 2.43, M['led_soft'], t=.03)
for k in range(5):
    x0 = CAB_X0 + k * SECW
    x1 = x0 + SECW
    xc = (x0 + x1) / 2
    text(f'Rótulo {LABELS[k]}', LABELS[k], (xc + .1, CY - .02, 2.6), .1, M['text_w'], DC, extrude=.005, fnt='C:/Windows/Fonts/segoeuib.ttf', spacing=1.1)
    bx('Ícone rótulo', xc - .42 - len(LABELS[k]) * .028, xc - .34 - len(LABELS[k]) * .028, CY - .03, CY - .01, 2.56, 2.64, M['gold'], DC, 0)
    bx('Porta armário fundo', x0 + .06, x1 - .06, CY - .02, CY, .08, .74, M['panel'], MV, .005)
    for z in (1.0, 1.42, 1.84):
        bx('Prateleira fundo', x0, x1, CY, YB, z - .02, z + .015, M['black'], MV, .004)
        led_x('LED quente fundo', x0 + .05, x1 - .05, CY + .03, z - .03, M['warm'], t=.03)
        for j in range(4):
            boxed_car(f'Caixa fundo {k}', (x0 + .3 + j * .53, CY + .2, z + .015), paint(k * 7 + j + int(z * 10)), BOX_MATS[(k + j) % 6], CR, w=.4, h=.3, d=.2)
    for j in range(2):
        acrylic_case('Acrílico fundo', (x0 + .55 + j * 1.1, CY + .25, 2.2), paint(k + j * 3), CR, L=.5)
    led_x('LED fundo seção', x0 + .05, x1 - .05, CY + .03, 2.43, M['warm'], t=.03)
for k in range(6):
    xx = CAB_X0 + k * SECW
    bx('Montante armário fundo', xx - .05, xx + .05, CY - .02, YB, 0, 2.75, M['black'], MV, .005)
    led_z('LED montante fundo', xx, CY - .04, .8, 2.45)
bx('Parede acima armário', CAB_X0, CAB_X1, YB - .04, YB, 2.75, 2.85, M['black'], DC, 0)
# Cantos do fundo: torre de vidro (esq.) e porta trancada da escada (dir.)
def glass_tower(name, xc, yc, w=.9, h=2.85):
    bx(name + ' base', xc - w / 2, xc + w / 2, yc - w / 2, yc + w / 2, 0, .45, M['black'], VT, .01)
    bx(name + ' topo', xc - w / 2, xc + w / 2, yc - w / 2, yc + w / 2, h - .12, h, M['black'], VT, .01)
    for sx in (-1, 1):
        for sy in (-1, 1):
            led_z(name + ' LED canto', xc + sx * (w / 2 - .02), yc + sy * (w / 2 - .02), .45, h - .12, M['led'], t=.035)
    for sx in (-1, 1):
        bx(name + ' vidro', xc + sx * w / 2 - .01, xc + sx * w / 2 + .01, yc - w / 2, yc + w / 2, .45, h - .12, M['glass_case'], GL, 0)
        bx(name + ' vidro', xc - w / 2, xc + w / 2, yc + sx * w / 2 - .01, yc + sx * w / 2 + .01, .45, h - .12, M['glass_case'], GL, 0)
    for k, z in enumerate((.85, 1.25, 1.65, 2.05)):
        bx(name + ' prateleira', xc - w / 2 + .03, xc + w / 2 - .03, yc - w / 2 + .03, yc + w / 2 - .03, z - .012, z, M['glass_case'], DC, 0)
        bx(name + ' luz', xc - w / 2 + .05, xc + w / 2 - .05, yc + w / 2 - .06, yc + w / 2 - .04, z + .3, z + .32, M['warm'], LD, 0)
        mini_car(name + ' carro', (xc, yc, z), .42, paint(k * 2 + 1), CR, yaw=-.5)
    trophy(name + ' troféu', (xc, yc, 2.45), 1.25, DC)
glass_tower('Torre vidro fundo', -8.9, 14.75)
plant('Planta fundo esq', (-6.25, 15.05, 0), h=1.6, seed=3)
plant('Planta fundo dir', (6.25, 15.05, 0), h=1.6, seed=5)
bx('Porta trancada batente', 7.0, 8.6, YB - .06, YB, 0, 2.55, M['black'], DC, .01)
bx('Porta trancada folha', 7.1, 8.5, YB - .09, YB - .05, FL, 2.45, M['panel2'], DC, .01)
bx('Porta trancada maçaneta', 8.25, 8.4, YB - .13, YB - .09, 1.05, 1.12, M['chrome'], DC, 0)
bx('Placa PRIVADO', 7.45, 8.15, YB - .1, YB - .09, 1.95, 2.17, M['red_dark'], DC, 0)
text('Texto PRIVADO', 'PRIVADO', (7.8, YB - .11, 2.06), .1, M['text_w'], DC, extrude=.003)
frame_art('Quadro porta', 6.0, 6.75, 2.6, 3.4, YB - .04, M['screen_purple'], DC)

# ---- C) Lado direito: balcão, estante de caixas, TV, neon R, lounge
KX0, KX1, KY0, KY1 = 6.3, 7.3, 8.6, 13.0
bx('Balcão corpo', KX0, KX1, KY0, KY1, 0, 1.03, M['black'], MV, .015)
bx('Balcão retorno', KX0, XI, KY1, KY1 + .9, 0, 1.03, M['black'], MV, .015)
bx('Balcão tampo', KX0 - .08, KX1 + .05, KY0 - .08, KY1 + .9, 1.03, 1.1, M['marble'], MV, .01)
bx('Balcão tampo retorno', KX1, XI, KY1, KY1 + .95, 1.03, 1.1, M['marble'], MV, .01)
led_y('LED balcão alto', KX0 - .03, KY0 + .05, KY1 - .05, .95)
led_y('LED balcão baixo', KX0 - .03, KY0 + .05, KY1 - .05, .12)
led_y('LED balcão tampo', KX0 - .09, KY0, KY1, 1.0, M['led_soft'], t=.03)
for zz in (.55, .65):
    led_y('LED balcão friso', KX0 - .03, KY0 + .1, KY0 + 1.2, zz, t=.03)
r_logo('Logo R balcão', (KX0 - .04, 10.95, .52), .78, M['text_red'], DC, rot=(PI / 2, 0, -PI / 2))
checker_yz('Xadrez R balcão', 10.05, .55, 3, 3, .08, KX0 - .035, DC, m1=M['text_red'], m2=M['black'], depth=.01)
# Itens no balcão: monitor, maquininha, expositor e placa
bx('Monitor pé', 6.85, 6.95, 11.6, 11.75, 1.1, 1.35, M['black'], DC, 0)
bx('Monitor', 6.65, 6.75, 11.15, 12.2, 1.3, 1.95, M['black'], DC, .01)
bx('Monitor tela', 6.76, 6.78, 11.2, 12.15, 1.35, 1.9, M['screen_ui'], DC, 0)
text('Monitor logo', 'R', (6.64, 11.67, 1.62), .2, M['text_red'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.005, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.2)
bx('Maquininha', 6.55, 6.75, 10.2, 10.38, 1.1, 1.2, M['black'], DC, .01)
bx('Maquininha tela', 6.6, 6.72, 10.22, 10.36, 1.2, 1.21, M['screen_ui'], DC, 0)
acrylic_case('Expositor balcão', (6.8, 9.2, 1.1), paint(1), CR, yaw=PI / 2 + .4, L=.45)
bx('Placa edição limitada', 6.6, 6.62, 9.75, 10.05, 1.1, 1.32, M['black'], DC, 0)
text('Texto edição', 'LIMITED\nEDITION', (6.58, 9.9, 1.21), .045, M['text_gold'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.002)
plant('Planta balcão', (8.9, 13.45, 1.1), h=.5, pot=.24, pot_m=M['black'], leaves=6, seed=17, pot_h=.9)
hanging_vine('Jiboia balcão', 8.9, 13.2, 1.15, .8, 77, spread=.4)
# Estante de caixas atrás do balcão + TV
bx('Armário caixas', 9.15, XI, 8.3, 13.6, 0, 1.0, M['panel2'], MV, .01)
for z in (1.25, 1.7, 2.15, 2.6):
    bx('Prateleira caixas', 9.2, XI, 8.3, 13.6, z - .02, z + .015, M['black'], MV, .004)
    led_y('LED quente caixas', 9.24, 8.35, 13.55, z - .03, M['warm'], t=.03)
    if z < 2.6:
        for j in range(13):
            boxed_car('Caixa parede', (9.48, 8.55 + j * .39, z + .015), paint(j * 3 + int(z * 7)), BOX_MATS[j % 6], CR, yaw=-PI / 2, w=.34, h=.3, d=.2)
led_y('LED armário caixas', 9.13, 8.35, 13.55, .95)
bx('TV moldura', 9.6, XI, 8.8, 13.1, 2.85, 4.25, M['black'], DC, .01)
bx('TV tela', 9.58, 9.6, 8.88, 13.02, 2.93, 4.17, M['screen_purple'], DC, 0)
mini_car('TV carro', (9.55, 11.6, 3.05), 1.9, M['screen_red'], DC, yaw=-PI / 2 - .05)
text('TV texto', 'RIVALS\nCOLLECTION\nSERIES 01', (9.56, 9.55, 3.75), .15, M['text_w'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.004, align='LEFT')
# Pilastra com neon R
bx('Pilastra neon', 9.35, XI, 7.15, 8.25, 0, CEIL - .3, M['black'], S, .01)
r_logo('Neon R', (9.32, 7.7, 2.7), 1.15, M['text_red'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.04)
for k in range(3):
    led_y('Neon R bandeira', 9.32, 7.25 + k * .08, 7.52 + k * .08, 2.35 + k * .2, M['text_red'], t=.04)
led_z('LED pilastra a', 9.33, 7.16, .1, CEIL - .35)
led_z('LED pilastra b', 9.33, 8.24, .1, CEIL - .35)
# Painel PLAY / COLLECT / COMPETE / COMMUNITY
bx('Painel menu', 9.62, XI, 5.3, 6.95, 1.35, 3.25, M['black'], DC, .01)
frame_rect_yz('LED painel menu', 5.32, 6.93, 1.37, 3.23, 9.6, M['led'], LD, t=.03, depth=.02)
for k, w_ in enumerate(['PLAY', 'COLLECT', 'COMPETE', 'COMMUNITY']):
    zz = 2.92 - k * .46
    bx('Ícone menu', 9.58, 9.6, 5.5, 5.72, zz - .11, zz + .11, M['text_red'], DC, 0)
    text('Texto menu ' + w_, w_, (9.585, 5.85, zz), .13, M['text_w'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.004, align='LEFT')
    if k < 3:
        bx('Divisor menu', 9.59, 9.6, 5.45, 6.8, zz - .24, zz - .225, M['panel2'], DC, 0)
# Lounge (canto da frente à direita)
bx('Tapete lounge', 5.7, 9.5, 1.55, 4.9, FL, FL + .02, M['rug'], DC, 0)
bx('Sofá assento', 8.7, 9.65, 1.6, 4.7, 0, .45, M['leather'], MV, .08)
bx('Sofá encosto', 9.35, 9.68, 1.6, 4.7, .45, 1.0, M['leather'], MV, .08)
bx('Sofá canto assento', 6.9, 8.7, 1.6, 2.55, 0, .45, M['leather'], MV, .08)
bx('Sofá canto encosto', 6.9, 9.65, 1.45, 1.78, .45, 1.0, M['leather'], MV, .08)
bx('Sofá braço', 8.7, 9.68, 4.6, 4.9, 0, .7, M['leather'], MV, .06)
bx('Sofá braço 2', 6.75, 7.0, 1.45, 2.55, 0, .7, M['leather'], MV, .06)
for k, (cx, cy, m_) in enumerate([(9.1, 2.6, 'check'), (9.1, 3.7, 'w'), (7.6, 2.0, 'check'), (8.4, 2.0, 'w')]):
    if m_ == 'w':
        box('Almofada', (cx, cy, .7), (.18, .45, .4), M['cushion_w'], DC, rot=(0 if cx > 8.8 else PI / 2), bevel=.06)
    else:
        box('Almofada xadrez', (cx, cy, .7), (.18, .45, .4), M['black'], DC, rot=(0 if cx > 8.8 else PI / 2), bevel=.06)
        for i in range(3):
            for j in range(3):
                if (i + j) % 2 == 0:
                    if cx > 8.8:
                        bx('Almofada quadro', cx - .1, cx - .09, cy - .2 + i * .14, cy - .08 + i * .14, .52 + j * .12, .62 + j * .12, M['cushion_w'], DC, 0)
                    else:
                        bx('Almofada quadro', cx - .2 + i * .14, cx - .08 + i * .14, cy + .09, cy + .1, .52 + j * .12, .62 + j * .12, M['cushion_w'], DC, 0)
cyl('Mesa centro', (7.65, 3.35, .38), .55, .06, M['black'], MV, n=24)
cyl('Mesa centro pé', (7.65, 3.35, .18), .3, .34, M['black'], MV, n=16)
acrylic_case('Mesa centro carro', (7.65, 3.35, .41), paint(3), CR, yaw=.6, L=.36)
cyl('Puff', (6.55, 3.75, .22), .32, .42, M['red'], MV, n=16)
cyl('Luminária pé base', (9.25, 5.1, .03), .2, .04, M['gold'], DC, n=16)
cyl('Luminária pé haste', (9.25, 5.1, .8), .02, 1.55, M['gold'], DC, n=8)
cyl('Luminária cúpula', (9.25, 5.1, 1.62), .26, .26, M['warm'], DC, n=20, r_top=.16)
bx('TV lounge moldura', 9.62, XI, 1.85, 4.45, 2.2, 3.7, M['black'], DC, .01)
bx('TV lounge tela', 9.6, 9.62, 1.92, 4.38, 2.27, 3.63, M['screen_red'], DC, 0)
mini_car('TV lounge carro', (9.57, 3.55, 2.45), 1.6, M['car_black'], DC, yaw=-PI / 2 + .1)
text('TV lounge texto', 'RIVALS\nSHOP', (9.57, 2.3, 3.25), .19, M['text_w'], DC, rot=(PI / 2, 0, -PI / 2), extrude=.004, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.2, align='LEFT')
glass_tower('Torre vidro lounge', 5.35, 5.6)
plant('Planta lounge', (6.35, 5.0, 0), h=1.3, seed=9)
# Quadros pequenos e neon de pista acima do sofá
frame_art_yz('Quadro lounge 1', 6.0, 6.7, 3.55, 4.15, 9.66, M['poster'], DC, face=-1)

# ---- D) Centro: tapete, vitrine do carro destaque
bx('Tapete vermelho', -1.65, 1.65, .45, 6.15, FL, FL + .018, M['carpet'], DC, 0)
for s in (-1, 1):
    bx('Tapete faixa', s * 1.35 - .05, s * 1.35 + .05, .6, 6.0, FL + .018, FL + .022, M['carpet_line'], DC, 0)
bx('Tapete faixa topo', -1.35, 1.35, 5.9, 6.0, FL + .018, FL + .022, M['carpet_line'], DC, 0)
bx('Tapete faixa base', -1.35, 1.35, .6, .7, FL + .018, FL + .022, M['carpet_line'], DC, 0)
text('Tapete R', 'R', (.25, 3.2, FL + .022), 1.5, M['carpet_line'], DC, rot=(0, 0, 0), extrude=.002, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.25)
for k in range(3):
    for j in range(3 - k):
        bx('Tapete xadrez', -.95 + j * .14 - k * .05, -.84 + j * .14 - k * .05, 2.75 + k * .3, 2.95 + k * .3, FL + .018, FL + .022, M['carpet_line'], DC, 0)
# Capacho de fora
bx('Capacho', -1.1, 1.1, -1.25, -.25, 0, .015, M['carpet'], X, 0)
text('Capacho R', 'R', (.1, -.75, .016), .6, M['carpet_line'], DC, rot=(0, 0, PI), extrude=.002, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.25)
# Pódio octogonal em degraus com vidro
PCX, PCY = 0., 8.0
def octo(a, b, c):
    return [(PCX - a + c, PCY - b), (PCX + a - c, PCY - b), (PCX + a, PCY - b + c), (PCX + a, PCY + b - c),
            (PCX + a - c, PCY + b), (PCX - a + c, PCY + b), (PCX - a, PCY + b - c), (PCX - a, PCY - b + c)]
def octo_led(name, pts, z, m=None, t=.05, grow=.02):
    cx, cy = PCX, PCY
    big = [(cx + (x - cx) * (1 + grow / 2.5), cy + (y - cy) * (1 + grow / 1.5)) for x, y in pts]
    led_plan(name, big + [big[0]], z, m or M['led'], t)
P1 = octo(3.0, 1.75, .8)
P2 = octo(2.7, 1.5, .7)
P3 = octo(2.45, 1.3, .62)
prism('Pódio degrau 1', P1, 0, FL + .26, M['black'], VT)
prism('Pódio degrau 2', P2, FL + .26, FL + .6, M['carbon'], VT)
octo_led('LED pódio base', P1, FL + .03)
octo_led('LED pódio 1', P1, FL + .25)
octo_led('LED pódio 2', P2, FL + .59)
# Vitrine de vidro: painéis por aresta + montantes cromados + tampa
GZ0, GZ1 = FL + .6, FL + 2.2
for i in range(8):
    (x0, y0), (x1, y1) = P3[i], P3[(i + 1) % 8]
    L = math.hypot(x1 - x0, y1 - y0)
    box('Vitrine vidro', ((x0 + x1) / 2, (y0 + y1) / 2, (GZ0 + GZ1) / 2), (L, .02, GZ1 - GZ0), M['glass_case'], GL, rot=math.atan2(y1 - y0, x1 - x0), bevel=0)
    cyl('Vitrine montante', (x0, y0, (GZ0 + GZ1) / 2), .025, GZ1 - GZ0, M['chrome'], DC, n=8)
prism('Vitrine tampa', P3, GZ1, GZ1 + .025, M['glass_case'], GL)
octo_led('LED vitrine topo', P3, GZ1 + .01, M['led'], .04, grow=0)
octo_led('LED vitrine base', P3, GZ0 + .02, M['led'], .035, grow=0)
cyl('Base giratória', (PCX, PCY, GZ0 + .025), 1.25, .05, M['black'], VT, n=40)
cyl('Base giratória LED', (PCX, PCY, GZ0 + .052), 1.27, .012, M['led_soft'], LD, n=40)
# Placa dourada na frente do pódio
PY = PCY - 1.5 - .02
bx('Placa pódio', -.95, .95, PY - .02, PY, FL + .32, FL + .56, M['black'], DC, .005)
frame_rect_xz('Placa pódio moldura', -.95, .95, FL + .32, FL + .56, PY - .021, M['gold'], DC, t=.012, depth=.006)
text('Placa linha 1', 'LIMITED EDITION', (0, PY - .025, FL + .505), .045, M['text_gold'], DC, extrude=.002, fnt='C:/Windows/Fonts/segoeuib.ttf', spacing=1.15)
text('Placa linha 2', 'R-01 HYPERSPORT', (0, PY - .025, FL + .44), .085, M['text_w'], DC, extrude=.003, fnt='C:/Windows/Fonts/segoeuib.ttf')
text('Placa linha 3', '1:18  |  #001 / 500', (0, PY - .025, FL + .375), .04, M['text_w'], DC, extrude=.002)
for s in (-1, 1):
    for k in range(6):
        a = .3 + k * .22
        ico('Louro', (s * (.82 - math.cos(a) * .05) + 0, PY - .025, FL + .34 + k * .035), .5, M['gold'], DC,
            scale=(.03, .005, .014), rot=(0, s * (a - .8), 0))

# ---- E) Balcão de vidro "RARITY COLLECTION" e cavalete de boas-vindas
RX0, RX1, RY0, RY1 = -6.9, -3.9, 11.3, 12.1
bx('Rarity base', RX0, RX1, RY0, RY1, 0, .4, M['black'], VT, .01)
led_x('LED rarity base', RX0 + .05, RX1 - .05, RY0 - .01, .05)
for sx in (-1, 1):
    bx('Rarity vidro lado', (RX0 if sx < 0 else RX1 - .02), (RX0 + .02 if sx < 0 else RX1), RY0, RY1, .4, 1.05, M['glass_case'], GL, 0)
    bx('Rarity vidro frente', RX0, RX1, (RY0 if sx < 0 else RY1 - .02), (RY0 + .02 if sx < 0 else RY1), .4, 1.05, M['glass_case'], GL, 0)
bx('Rarity tampo', RX0, RX1, RY0, RY1, 1.05, 1.075, M['glass_case'], GL, 0)
frame_rect_xy('Rarity aro', RX0, RX1, RY0, RY1, 1.07, M['chrome'], DC, t=.025, h=.025)
for j in range(4):
    boxed_car('Rarity caixa', (RX0 + .45 + j * .7, (RY0 + RY1) / 2, .4), paint(j + 5), BOX_MATS[j % 4], CR, w=.42, h=.34, d=.22)
bx('Rarity placa', -5.85, -4.95, RY0 - .03, RY0 - .01, .9, 1.02, M['gold'], DC, 0)
text('Rarity texto', 'RARITY COLLECTION', (-5.4, RY0 - .035, .96), .045, M['black'], DC, extrude=.002, fnt='C:/Windows/Fonts/segoeuib.ttf')
# Cavalete na entrada
for s in (-1, 1):
    box('Cavalete', (-3.35, 1.95 + s * .12, .62), (.62, .04, 1.25), M['black'], DC, rx=s * .18, bevel=.004)
bx('Cavalete arte', -3.62, -3.08, 1.81, 1.815, .25, 1.1, M['poster'], DC, 0)
text('Cavalete texto', 'WELCOME TO\nRIVALS\nSHOP', (-3.35, 1.8, .9), .07, M['text_red'], DC, rot=(PI / 2 - .18, 0, 0), extrude=.002, fnt='C:/Windows/Fonts/ariblk.ttf')
plant('Planta entrada esq', (-8.9, 1.95, 0), h=1.5, seed=11)
plant('Planta entrada dir', (4.6, 1.95, 0), h=1.2, seed=13, pot=.36)

# ---- F) Vitrines da fachada (por trás do vidro)
for side, (x0, x1) in (('E', (-9.4, -2.68)), ('D', (2.68, 9.4))):
    bx('Vitrine estrado ' + side, x0, x1, .16, 1.35, 0, .5, M['black'], MV, .01)
    led_x('LED estrado ' + side, x0 + .05, x1 - .05, .15, .47, M['led'])
    bx('Vitrine fundo ' + side, x0, x1, 1.3, 1.36, .5, 2.32, M['carbon'], MV, .005)
    led_x('LED fundo vitrine ' + side, x0 + .05, x1 - .05, 1.28, 2.27, M['led'], t=.035)
    for z in (1.2, 1.8):
        bx('Vitrine prateleira ' + side, x0 + .1, x1 - .1, .5, 1.28, z - .012, z, M['glass_case'], DC, 0)
        led_x('LED vitrine prateleira ' + side, x0 + .15, x1 - .15, 1.24, z - .02, M['warm'], t=.025)
for k, (xx, s) in enumerate([(-8.4, 1.7), (-6.6, 2.1), (-4.6, 1.6)]):
    trophy('Troféu vitrine', (xx, .85, .5), s, DC, M['gold'] if k != 1 else M['gold'])
for xx in (-7.6, -5.5, -3.6):
    trophy('Troféu pequeno', (xx, .9, 1.2), .9, DC, M['silver'] if xx < -6 else M['gold'])
    acrylic_case('Vitrine carro', (xx + .9, .9, 1.8), paint(int(-xx)), CR, yaw=.3, L=.42)
helmet('Capacete vitrine', (3.8, .85, .5), M['red'], DC, yaw=-.5)
helmet('Capacete vitrine', (8.5, .85, .5), M['car_white'], DC, yaw=.4)
for xx in (3.6, 5.0, 7.8, 8.9):
    boxed_car('Vitrine caixa', (xx, .95, 1.2), paint(int(xx * 3)), BOX_MATS[int(xx) % 6], CR, w=.36, h=.3, d=.2)
helmet('Capacete prateleira', (5.4, .95, 1.8), M['red'], DC)
trophy('Troféu vitrine dir', (7.2, .95, 1.8), 1.0, DC)
# Face interna das vitrines: prateleira dupla (produtos virados para dentro da loja)
def inward_shelves(name, x0, x1, base=True, shelves=(.95, 1.4, 1.85), depth=.4, seed=0):
    y0, y1 = 1.36, 1.36 + depth
    r = random.Random(seed)
    if base:
        bx(name + ' armário', x0, x1, y0, y1, 0, .62, M['panel2'], MV, .01)
        led_x(name + ' LED rodapé', x0 + .05, x1 - .05, y1 + .01, .05)
        led_x(name + ' LED armário', x0 + .05, x1 - .05, y1 + .01, .62, M['led_soft'])
        n = max(1, int((x1 - x0) / 1.1))
        for k in range(n):
            xa = x0 + k * (x1 - x0) / n
            xb = xa + (x1 - x0) / n
            bx(name + ' porta', xa + .05, xb - .05, y1, y1 + .02, .07, .56, M['panel'], MV, .005)
            checker(name + ' xadrez', (xa + xb) / 2 - .2, .2, 4, 3, .1, y1 + .028, DC, m1=M['panel2'], m2=M['black'], depth=.01)
    for z in shelves:
        bx(name + ' prateleira', x0, x1, y0, y1, z - .02, z + .015, M['black'], MV, .004)
        led_x(name + ' LED quente', x0 + .05, x1 - .05, y1 - .04, z - .03, M['warm'], t=.025)
        bx(name + ' faixa fundo', x0 + .05, x1 - .05, y0 + .005, y0 + .02, z + .25, z + .27, M['warm'], LD, 0)
        xx = x0 + .3
        while xx < x1 - .25:
            kind = r.random()
            if kind < .55:
                boxed_car(name + ' caixa', (xx, (y0 + y1) / 2, z + .015), paint(r.randrange(9)), BOX_MATS[r.randrange(6)], CR, yaw=PI, w=.34, h=.28, d=.2)
                xx += .42
            elif kind < .85:
                acrylic_case(name + ' acrílico', (xx + .05, (y0 + y1) / 2, z + .015), paint(r.randrange(9)), CR, yaw=PI + r.uniform(-.3, .3), L=.38)
                xx += .55
            else:
                trophy(name + ' troféu', (xx, (y0 + y1) / 2, z + .015), .8, DC, M['gold'] if r.random() < .6 else M['silver'])
                xx += .35
    top = max(shelves) + .45
    bx(name + ' tampo', x0, x1, y0, y1, top - .04, top, M['black'], MV, .005)
    led_x(name + ' LED tampo', x0 + .05, x1 - .05, y1 + .005, top - .02, M['led'])
    n = max(1, int((x1 - x0) / 1.1))
    for k in range(n + 1):
        xx = x0 + k * (x1 - x0) / n
        bx(name + ' montante', xx - .04, xx + .04, y0, y1 + .02, .62 if base else min(shelves) - .05, top, M['black'], MV, .005)
        led_z(name + ' LED montante', xx, y1 + .03, .62 if base else min(shelves) - .05, top - .04)

inward_shelves('Vitrine dentro E', -9.4, -2.68, seed=31)
inward_shelves('Vitrine dentro D', 2.68, 6.7, seed=37)
inward_shelves('Vitrine dentro sofá', 6.75, 9.4, base=False, shelves=(1.5, 1.9), depth=.22, seed=41)
TRACK = [(5.5, 1.55), (6.4, 1.45), (7.0, 1.75), (6.8, 2.05), (6.2, 1.95), (5.9, 2.15), (5.3, 2.05), (5.1, 1.75)]
poly_led('Neon pista vitrine', TRACK, 1.26, M['led'], t=.045, closed=True)


# =================================================================== CARRO DESTAQUE (provisório)
def loft(name, stations, m, col, ring=10, cap=True, subsurf=2):
    """stations: (x, meia_largura, z_baixo, z_alto, fator_topo). Anel arredondado por estação."""
    verts, faces = [], []
    for (x, hw, zb, zt, tf) in stations:
        h = zt - zb
        prof = [(-1, 0), (-1.0, .35), (-.92, .62), (-.7 * tf, .9), (-.35 * tf, 1.0), (.35 * tf, 1.0), (.7 * tf, .9), (.92, .62), (1.0, .35), (1, 0)]
        for (u, v) in prof:
            verts.append((x, u * hw, zb + v * h))
    n = 10
    for i in range(len(stations) - 1):
        a, b = i * n, (i + 1) * n
        for k in range(n - 1):
            faces.append((a + k, b + k, b + k + 1, a + k + 1))
        faces.append((a + n - 1, b + n - 1, b, a))  # fundo
    if cap:
        faces.append(tuple(range(n)))
        last = (len(stations) - 1) * n
        faces.append(tuple(range(last, last + n)))
    o = mesh_obj(name, verts, faces, m, col)
    if subsurf:
        sm = o.modifiers.new('Suave', 'SUBSURF')
        sm.levels = subsurf
        sm.render_levels = subsurf
    return o

def hero_car(name, loc, yaw):
    g = group(name, loc, yaw, HC)
    body = [(-1.38, .78, .16, .6, .95), (-1.2, .86, .13, .7, .95), (-.75, .92, .11, .72, .9), (-.2, .88, .11, .62, .9),
            (.35, .87, .11, .56, .9), (.85, .84, .12, .45, .9), (1.2, .76, .13, .33, .85), (1.4, .58, .15, .24, .8)]
    child(loft(name + ' carroceria', body, M['car_white'], HC), g)
    cab = [(-.95, .45, .5, .66, .8), (-.5, .6, .52, .9, .72), (.0, .62, .5, .93, .7), (.4, .58, .48, .76, .7), (.72, .5, .46, .56, .7)]
    child(loft(name + ' cabine', cab, M['car_glass'], HC), g)
    # Saias pretas, faixas vermelhas e entradas de ar (pintura "Rivals")
    child(box(name + ' saia', (0, 0, .2), (2.5, 1.72, .14), M['car_black'], HC, bevel=.05), g)
    for s in (-1, 1):
        child(box(name + ' faixa lateral', (.1, s * .89, .42), (1.7, .02, .1), M['car_red'], HC, bevel=0, rx=0), g)
        child(box(name + ' faixa lateral 2', (-.5, s * .9, .3), (1.0, .02, .12), M['car_black'], HC, bevel=0), g)
        child(box(name + ' farol', (1.28, s * .5, .38), (.12, .32, .06), M['bulb'], HC, bevel=.01), g)
        child(box(name + ' lanterna', (-1.39, s * .5, .52), (.04, .4, .06), M['led'], HC, bevel=0), g)
    child(box(name + ' faixa capô', (.85, 0, .5), (.9, .36, .03), M['car_red'], HC, bevel=0, ry=.32), g)
    child(box(name + ' número', (0, 0, .94), (.5, .3, .01), M['car_red'], HC, bevel=0), g)
    # Asa traseira
    child(box(name + ' aerofólio', (-1.3, 0, 1.02), (.38, 1.78, .04), M['car_black'], HC, bevel=.01), g)
    for s in (-1, 1):
        child(box(name + ' placa asa', (-1.3, s * .9, .95), (.42, .03, .2), M['car_red'], HC, bevel=0), g)
        child(box(name + ' suporte asa', (-1.22, s * .45, .82), (.08, .04, .32), M['car_black'], HC, bevel=0), g)
    for sx in (-.86, .9):
        for s in (-1, 1):
            child(ico(name + ' paralama', (sx, s * .74, .42), .5, M['car_white'], HC, scale=(.95, .38, .6), sub=2), g)
            child(cyl(name + ' pneu', (sx, s * .8, .34), .34, .26, M['tire'], HC, n=24, rot=(PI / 2, 0, 0)), g)
            child(cyl(name + ' aro', (sx, s * .935, .34), .25, .02, M['gold'], HC, n=20, rot=(PI / 2, 0, 0)), g)
            for k in range(5):
                a = k * 2 * PI / 5
                child(box(name + ' raio', (sx + math.cos(a) * .12, s * .945, .34 + math.sin(a) * .12), (.24, .02, .04), M['gold'], HC, bevel=0, ry=-a), g)
    return g

hero_car('Carro destaque R-01', (PCX, PCY, GZ0 + .05), -.22)
marker('VITRINE_CARRO_DESTAQUE', (PCX, PCY, GZ0 + .05), -.22)

# =================================================================== SPOTS, LUZES E MARCADORES
for k in range(10):  # trilhos laterais: miram as estantes / parede direita
    yy = 1.9 + k * 1.3
    spot('LUZ_LJ3_SPOT_E', (-6.4, yy, CEIL - .2), (-9.3, yy + .2, 1.9))
    spot('LUZ_LJ3_SPOT_D', (6.4, yy, CEIL - .2), (9.2, yy + .2, 1.9 if yy < 8 else 2.0))
for k in range(8):  # trilho do fundo: armário de 5 seções e letreiro
    xx = -5.25 + k * 1.5
    spot('LUZ_LJ3_SPOT_F', (xx, 13.43, CEIL - .2), (xx, YB - .3, 1.6))
for k, (x, y) in enumerate([(-2.2, 6.4), (2.2, 6.4), (-2.2, 9.6), (2.2, 9.6), (0, 5.6), (0, 10.4)]):
    spot('LUZ_LJ3_DESTAQUE', (x, y, SLAB - .3), (PCX + x * .1, PCY + (y - PCY) * .1, GZ0 + .4))
for name, loc, aim in LIGHTS:
    marker(name, loc)
    marker(name.replace('LUZ_', 'ALVO_'), aim)
# Preenchimento vermelho dos LEDs (omni sem sombra) e quente das prateleiras
for k, (x, y, z) in enumerate([(-4.6, 4.2, 4.1), (4.6, 4.2, 4.1), (-4.6, 11.8, 4.1), (4.6, 11.8, 4.1),
                               (0, 15.2, 3.6), (-9.0, 7.5, 3.9), (9.0, 10.5, 3.9), (0, 8.0, 1.1)]):
    marker(f'LUZ_LJ3_LED_{k:02d}', (x, y, z))
for k, (x, y, z) in enumerate([(-8.7, 4.4, 2.1), (-8.7, 9.4, 2.1), (0, 14.9, 1.5), (8.8, 11.0, 1.9), (9.0, 3.3, 1.7), (-6.0, 1.0, 1.5), (6.0, 1.0, 1.5)]):
    marker(f'LUZ_LJ3_QUENTE_{k:02d}', (x, y, z))
marker('LUZ_LJ3_LUMINARIA', (9.25, 5.1, 1.55))
# Fachada: logo, marquise e arandelas (acendem à noite)
marker('LUZ_LJ3_LOGO', (0, -2.6, 4.9))
for k, xx in enumerate((-7.0, -3.0, 3.0, 7.0)):
    marker(f'LUZ_LJ3_MARQUISE_{k:02d}', (xx, -1.0, 3.4))
for fz in FLOOR_Z:
    for xc in (-5.7, -2.9, -.1, 2.7, 5.5):
        marker('LUZ_LJ3_ARANDELA', (xc, -.45, fz + .75 + .3))
marker('SONDA_LJ3', (0, 8.0, 2.4))
marker('PORTA_LJ3', (0, -1.4, .05), PI)
marker('INTERACT_LJ3', (5.45, 10.8, .05))
marker('NPC_LJ3', (8.25, 10.8, .05), PI / 2)
marker('SPAWN_SAIDA_LJ3', (0, -2.2, .05))

# =================================================================== MUNDO, CÂMERAS, SALVAR, EXPORTAR
bpy.context.view_layer.update()
for o in list(ROOT.all_objects):
    if o.parent is None:
        o.matrix_world = WORLD @ o.matrix_world
bpy.context.view_layer.update()

def camera(name, loc, aim, lens):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cam = bpy.data.objects.new(name, cd)
    cam.location = loc
    d = Vector(aim) - Vector(loc)
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    link(cam, COLS['13_LUZES_BLENDER'])
    return cam

def wv(x, y, z):
    return tuple(WORLD @ Vector((x, y, z)))

CAMS = [
    camera('LJ3 Câmera 01 fachada', wv(0, -17, 4.0), wv(0, 4, 5.2), 26),
    camera('LJ3 Câmera 02 tres quartos', wv(-14, -13, 3.0), wv(0, 4, 5.0), 24),
    camera('LJ3 Câmera 03 entrada', wv(0, .8, 1.7), wv(0, 15, 1.9), 18),
    camera('LJ3 Câmera 04 fundo para porta', wv(-1, 15.0, 2.2), wv(1, 0, 1.6), 18),
]
bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=True)
print('LJ3 SALVO', OUT_BLEND)

if RENDER_DIR:
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    r = scene.render
    r.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    r.resolution_x, r.resolution_y, r.resolution_percentage = 1280, 720, 100
    r.image_settings.file_format = 'PNG'
    for cam in CAMS:
        scene.camera = cam
        r.filepath = str(RENDER_DIR / ('blender_' + cam.name.replace('LJ3 Câmera ', '').replace(' ', '_') + '.png'))
        bpy.ops.render.render(write_still=True)
        print('LJ3 RENDER', r.filepath)

if '--no-export' not in argv:
    deps = bpy.context.evaluated_depsgraph_get()
    exp_col = bpy.data.collections.new('LJ3_EXPORT')
    scene.collection.children.link(exp_col)
    exported = []
    total = 0
    for key in COL_KEYS:
        if key in ('12_MARCADORES', '13_LUZES_BLENDER'):
            continue
        col = COLS[key]
        bm = bmesh.new()
        mats = []
        for o in list(col.all_objects):
            if o.type not in {'MESH', 'FONT', 'CURVE'} or o.hide_render:
                continue
            ev = o.evaluated_get(deps)
            me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=False, depsgraph=deps)
            me.transform(o.matrix_world)
            if not me.polygons:
                bpy.data.meshes.remove(me)
                continue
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
        ome = bpy.data.meshes.new('LJ3_' + key)
        bm.to_mesh(ome)
        bm.free()
        for mm in mats:
            ome.materials.append(mm)
        ob = bpy.data.objects.new('LJ3_' + key, ome)
        exp_col.objects.link(ob)
        exported.append(ob)
    for mk in list(COLS['12_MARCADORES'].objects):
        if mk.type == 'EMPTY':
            exported.append(mk)
    for o in scene.objects:
        o.select_set(False)
    for o in exported:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT_GLB), export_format='GLB', use_selection=True, export_apply=False,
                              export_lights=False, export_cameras=False, export_extras=False, export_yup=True)
    print('LJ3 GLB', OUT_GLB, 'MALHAS', len([o for o in exported if o.type == 'MESH']), 'TRIANGULOS', total)
