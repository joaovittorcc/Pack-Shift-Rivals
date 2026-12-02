"""PACK SHIFT RIVALS | Loja 2 — Garagem Turbo Pro (fachada + interior a partir das pranchas aprovadas).

Uso (headless):
  blender -b PackShiftRivals_Cidade_V3.blend --python gerar_loja2_turbo_pro.py -- [pasta_renders] [--no-export]

Referências: exports/previews/loja2_turbo_pro/referencias/ (Garagem_Turbo_Pro_Referencias_Aprovadas.pdf,
15 pranchas do criador, 01/12/2026). Prédio 20 x 16 m, corpo de 10 m (3 andares, só o térreo é jogável),
casa de máquinas até 11,7 m. Mesmo lote da Turbo Pro antiga (PSR_06_TURBO_PRO), espelho da Loja 3:
frente para leste na calçada x = -54 (Godot), olhando para a rua X = -40.

Coordenadas locais: x para a direita de quem entra, +y para dentro, z para cima, porta em y = 0.
No mundo Blender: frente em (-54, 12), local +y = mundo -x, local +x = mundo +y.
No mundo Godot: local (x, y, z) -> (-54 - y, z + 0.27, -12 - x).
Lado local +x (esquerda de quem olha a fachada) = norte, faixa livre do lote: área de serviço.
Exporta assets/models/city/loja2_turbo_pro.glb com uma malha por área + marcadores.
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
OUT_BLEND = HERE / 'PackShiftRivals_Loja2_TurboPro.blend'
OUT_GLB = HERE.parent / 'models' / 'city' / 'loja2_turbo_pro.glb'
argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
RENDER_DIR = Path(argv[0]) if argv and not argv[0].startswith('--') else None
rng = random.Random(202)

W, D = 20.0, 16.0          # externo
T = .3                     # parede
XI = W / 2 - T             # face interna lateral (9.7)
YB = D - T                 # face interna do fundo (15.7)
FL = .12                   # topo do piso interno
CEIL = 4.6                 # forro do térreo
SLAB = 4.95                # topo da laje do térreo
TOP = 10.0                 # topo do corpo
WORLD = Matrix.Translation((-54.0, 12.0, .27)) @ Matrix.Rotation(PI / 2, 4, 'Z')

scene = bpy.context.scene
old = bpy.data.collections.get('PSR_06_TURBO_PRO')
if old:
    old.hide_render = True
    old.hide_viewport = True
for c in list(bpy.data.collections):
    if c.name.startswith('PSR_06_LOJA2'):
        for o in list(c.all_objects):
            bpy.data.objects.remove(o, do_unlink=True)
        for ch in list(c.children_recursive):
            bpy.data.collections.remove(ch)
        bpy.data.collections.remove(c)
parent_col = bpy.data.collections.get('PSR_CIDADE_V3') or scene.collection
ROOT = bpy.data.collections.new('PSR_06_LOJA2')
parent_col.children.link(ROOT)
COL_KEYS = ['01_ESTRUTURA', '02_FACHADA', '03_EXTERNO', '04_MOVEIS', '05_PRATELEIRAS', '06_DECOR_SEMCOL',
            '07_LEDS_SEMCOL', '08_CARROS_SEMCOL', '09_CARRO_DESTAQUE_SEMCOL', '10_PLANTAS_SEMCOL',
            '11_VIDROS_SEMCOL', '12_MARCADORES', '13_LUZES_BLENDER']
COLS = {}
for k in COL_KEYS:
    c = bpy.data.collections.new('LJ2_' + k)
    ROOT.children.link(c)
    COLS[k] = c
S, F, X, MV, VT, DC, LD, CR, HC, PL, GL = (COLS[k] for k in COL_KEYS[:11])

# ---------------------------------------------------------------- materiais (roxo, amarelo e grafite das pranchas)
def mat(name, color, rough=.6, metal=0., emit=0., alpha=1.):
    full = 'LJ2 | ' + name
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
    'black': mat('Preto fosco', (.018, .018, .022), .55),
    'facade': mat('Fachada grafite', (.075, .068, .085), .7),
    'facade2': mat('Fachada grafite junta', (.045, .04, .052), .75),
    'panel': mat('Painel roxo escuro', (.085, .06, .11), .55),
    'panel2': mat('Painel parede interna', (.11, .085, .14), .6),
    'ceiling': mat('Forro escuro', (.035, .03, .04), .8),
    'floor': mat('Piso porcelanato cinza', (.20, .19, .22), .12),
    'sign': mat('Letreiro roxo', (.16, .055, .30), .45),
    'sign_dark': mat('Letreiro grafite', (.06, .05, .075), .5),
    'sign_inner': mat('Letreiro miolo grafite roxo', (.085, .06, .12), .45),
    'yellow': mat('Amarelo', (1.0, .70, .04), .35),
    'yellow_glow': mat('Amarelo LED fachada', (1.0, .72, .06), .3, 0., 4.0),
    'yellow_led': mat('LED amarelo', (1.0, .62, .05), .3, 0., 3.2),
    'led': mat('LED roxo', (.62, .16, 1.0), .3, 0., 3.4),
    'led_soft': mat('LED roxo suave', (.55, .18, .95), .3, 0., 2.0),
    'led_facade': mat('LED roxo fachada', (.66, .18, 1.0), .3, 0., 7.0),
    'warm': mat('LED quente prateleira', (1.0, .66, .36), .3, 0., 3.5),
    'warm_facade': mat('Luz quente fachada', (1.0, .72, .42), .3, 0., 5.0),
    'bulb': mat('Lampada spot', (1.0, .86, .66), .3, 0., 11.0),
    'glass': mat('Vidro vitrine', (.75, .78, .85), .04, 0., 0., .16),
    'glass_case': mat('Vidro expositor', (.80, .84, .88), .03, 0., 0., .12),
    'acrylic': mat('Acrilico caixa', (.88, .90, .92), .05, 0., 0., .2),
    'win_glow': mat('Janela andar luz quente', (1.0, .62, .30), .3, 0., 2.6),
    'blind': mat('Persiana janela andar', (1.0, .70, .40), .6, 0., 1.4),
    'chrome': mat('Cromado', (.90, .90, .92), .12, 1.0),
    'steel': mat('Inox escovado', (.62, .62, .64), .32, .9),
    'gold': mat('Dourado', (1.0, .72, .26), .22, 1.0),
    'silver': mat('Prata', (.82, .82, .84), .2, 1.0),
    'white_trim': mat('Branco frisos', (.90, .89, .86), .6),
    'text_w': mat('Letra branca', (.96, .95, .97), .3, 0., 1.6),
    'text_y': mat('Letra amarela', (1.0, .70, .06), .3, 0., 1.8),
    'concrete': mat('Concreto vaso', (.55, .53, .52), .85),
    'leather': mat('Couro sofa grafite', (.07, .06, .08), .45),
    'cushion_y': mat('Almofada amarela', (1.0, .62, .05), .8),
    'rug': mat('Tapete grafite', (.06, .055, .065), .98),
    'leaf': mat('Folha', (.10, .30, .07), .65),
    'leaf2': mat('Folha clara', (.24, .45, .09), .65),
    'pothos': mat('Jiboia', (.42, .55, .12), .65),
    'shrub': mat('Arbusto', (.18, .36, .06), .8),
    'soil': mat('Terra', (.08, .05, .03), .95),
    'screen': mat('Tela', (.02, .02, .03), .15),
    'screen_ui': mat('Tela monitor', (.30, .20, .60), .3, 0., .8),
    'screen_car': mat('Tela quadro carro', (.40, .12, .75), .3, 0., 1.0),
    'tire': mat('Pneu', (.025, .025, .028), .85),
    'rim': mat('Aro prata', (.72, .72, .75), .25, .9),
    'rim_gold': mat('Aro dourado', (.95, .66, .10), .25, .8),
    'car_glass': mat('Vidro carro', (.03, .035, .045), .08, .3),
    'car_purple': mat('Carro roxo', (.30, .06, .62), .2, .3),
    'car_yellow': mat('Carro faixa amarela', (1.0, .70, .04), .25),
    'car_black': mat('Carro preto', (.03, .03, .035), .25),
    'check_w': mat('Xadrez claro', (.90, .88, .95), .5, 0., .35),
    'check_p': mat('Xadrez roxo', (.42, .14, .70), .5),
    'cone': mat('Cone laranja', (1.0, .35, .05), .5),
    'box_yellow': mat('Caixa amarela', (.92, .62, .06), .5),
    'box_purple': mat('Caixa roxa', (.32, .10, .55), .5),
    'box_black': mat('Caixa preta', (.05, .05, .06), .5),
    'oil_p': mat('Frasco roxo', (.45, .15, .78), .3),
    'oil_y': mat('Frasco amarelo', (1.0, .70, .06), .3),
    'cabinet': mat('Armario roxo', (.28, .08, .48), .35, .3),
    'hazard': mat('Faixa zebrada', (1.0, .70, .04), .5),
    'rollup': mat('Porta enrolar', (.10, .09, .12), .5, .3),
    'jacket': mat('Jaqueta', (.06, .05, .07), .7),
    'red': mat('Vermelho', (.80, .06, .05), .35),
    'sidewalk': mat('Calcada', (.36, .35, .34), .5),
}
# chaves que os auxiliares copiados da Loja 3 esperam
M['led'] = M['led']
CAR_PAINTS = [mat('Mini ' + n, c, .22, .2) for n, c in [
    ('amarelo', (.95, .70, .05)), ('roxo', (.42, .10, .75)), ('branco', (.90, .90, .90)), ('preto', (.04, .04, .05))]]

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


def loft(name, stations, m, col, cap=True, subsurf=2):
    """stations: (x, meia_largura, z_baixo, z_alto, fator_topo). Anel arredondado por estação."""
    verts, faces = [], []
    prof = None
    for (x, hw, zb, zt, tf) in stations:
        h = zt - zb
        prof = [(-1, 0), (-1.0, .35), (-.92, .62), (-.7 * tf, .9), (-.35 * tf, 1.0), (.35 * tf, 1.0), (.7 * tf, .9), (.92, .62), (1.0, .35), (1, 0)]
        for (u, v) in prof:
            verts.append((x, u * hw, zb + v * h))
    n = len(prof)
    for i in range(len(stations) - 1):
        a, b = i * n, (i + 1) * n
        for k in range(n - 1):
            faces.append((a + k, b + k, b + k + 1, a + k + 1))
        faces.append((a + n - 1, b + n - 1, b, a))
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

def poly_bar(name, pts, y, m, col, t=.12, depth=.1, closed=False):
    """Contorno de barras grossas (molduras amarelas do letreiro) no plano x-z."""
    n = len(pts)
    for i in range(n if closed else n - 1):
        bar_xz(f'{name} {i}', pts[i], pts[(i + 1) % n], y, m, col, t, depth)

def rim(name, loc, r, m, col, rot=(PI / 2, 0, 0), spokes=5, depth=.12):
    """Roda esportiva: pneu, aro e raios (rot = eixo da roda)."""
    g = group(name, loc, 0., col)
    g.rotation_euler = rot
    child(cyl(name + ' pneu', (0, 0, 0), r, depth, M['tire'], col, n=20), g)
    child(cyl(name + ' aro', (0, 0, depth / 2 + .003), r * .72, .01, m, col, n=18), g)
    child(cyl(name + ' cubo', (0, 0, depth / 2 + .012), r * .16, .02, M['black'], col, n=10), g)
    for k in range(spokes):
        a = k * 2 * PI / spokes
        child(box(name + ' raio', (math.cos(a) * r * .38, math.sin(a) * r * .38, depth / 2 + .01), (r * .7, r * .1, .015), m, col, a, 0), g)
    return g

def chevrons(name, x, y, z, s, m, col, face_rot=0., count=3):
    """Setas ">>>" (cada seta = duas barras em V) no plano da parede. face_rot gira em torno de z."""
    g = group(name, (x, y, z), face_rot, col)
    for k in range(count):
        cx = (k - (count - 1) / 2) * s * .55
        for sgn in (-1, 1):
            child(box(name + ' barra', (cx, 0, sgn * s * .16), (s * .5, .04, s * .12), m, col, 0, 0, ry=sgn * .75), g)
    return g

def tire_stack(name, x, y, z, n, col, r=.36, w=.24, lying=True):
    for k in range(n):
        if lying:
            cyl(name, (x, y, z + w / 2 + k * w), r, w, M['tire'], col, n=18)
            cyl(name + ' furo', (x, y, z + w / 2 + k * w + .002), r * .55, w + .01, M['black'], col, n=14)
        else:
            cyl(name, (x, y + k * w, z + r), r, w, M['tire'], col, n=18, rot=(PI / 2, 0, 0))

def bottle(name, loc, m, col, h=.28, r=.06):
    x, y, z = loc
    cyl(name, (x, y, z + h * .4), r, h * .8, m, col, n=8)
    cyl(name + ' gargalo', (x, y, z + h * .9), r * .45, h * .2, M['black'], col, n=6)
    bx(name + ' rótulo', x - r * .8, x + r * .8, y - r - .004, y - r + .004, z + h * .25, z + h * .55, M['text_w'], col, 0)

def banner(name, x, y, z, w, h, col):
    """Flâmula quadriculada roxa e branca pendurada (ponta em V embaixo)."""
    cell = w / 4
    rows = int(h / cell)
    for i in range(4):
        for j in range(rows):
            m = M['check_w'] if (i + j) % 2 == 0 else M['check_p']
            bx(f'{name} c{i}_{j}', x - w / 2 + i * cell, x - w / 2 + (i + 1) * cell, y - .01, y + .01, z - (j + 1) * cell, z - j * cell, m, col, 0)
    tip = z - rows * cell
    mesh_obj(name + ' ponta', [(x - w / 2, y, tip), (x + w / 2, y, tip), (x, y, tip - w * .45)], [(0, 1, 2)], M['check_p'], col)
    bx(name + ' haste', x - w / 2 - .05, x + w / 2 + .05, y - .02, y + .02, z, z + .05, M['black'], col, 0)

def r_badge(name, loc, size, col, rot=(PI / 2, 0, 0), m=None, swoosh=True, extrude=.03):
    """Logo R da Turbo Pro: letra itálica clara com risco roxo/vermelho no alto."""
    r_logo(name, loc, size, m or M['text_w'], col, rot=rot, extrude=extrude)
    if swoosh:
        x, y, z = loc
        rz = rot[2]
        ox, oy = -math.sin(rz) * -.02, math.cos(rz) * -.02
        box(name + ' risco', (x + math.cos(rz) * (-.05 * size) + ox, y + math.sin(rz) * (-.05 * size) + oy, z + .33 * size),
            (size * .42, .02, size * .055), M['led_facade'], col, rz, 0, ry=.22)

# =================================================================== ESTRUTURA
bx('Piso interno', -XI, XI, T, YB, 0, FL, M['floor'], S, 0)
bx('Soleira inox', -1.45, 1.45, -.12, T, 0, FL + .005, M['steel'], S, .005)
for s in (-1, 1):
    bx('Parede lateral térreo', XI if s > 0 else -W / 2, W / 2 if s > 0 else -XI, 0, D, 0, SLAB, M['facade'], S, 0)
    bx('Revestimento lateral', (XI - .03) if s > 0 else -XI, XI if s > 0 else -XI + .03, T, YB, FL, CEIL, M['panel2'], S, 0)
bx('Parede fundos térreo', -W / 2, W / 2, YB, D, 0, SLAB, M['facade'], S, 0)
bx('Revestimento fundos', -XI, XI, YB - .03, YB, FL, CEIL, M['panel2'], S, 0)
bx('Corpo andares', -W / 2, W / 2, 0, D, SLAB, TOP, M['facade'], S, .02)
bx('Forro', -XI, XI, T, YB, CEIL, CEIL + .06, M['ceiling'], S, 0)
# Vigas aparentes do teto (escuras) e pilares com faixas amarelas
for k in range(13):
    y = 1.2 + k * 1.15
    bx('Viga teto', -XI, XI, y - .07, y + .07, CEIL - .22, CEIL, M['black'], S, 0)
for s in (-1, 1):
    for y in (4.2, 8.4, 12.6):
        x0, x1 = (XI - .45, XI) if s > 0 else (-XI, -XI + .45)
        bx('Pilar interno', x0, x1, y - .3, y + .3, FL, CEIL, M['panel'], S, .02)
        bx('Pilar faixa amarela', x0 - .01, x1 + .01, y - .31, y + .31, CEIL - .9, CEIL - .45, M['yellow'], S, 0)
    # Faixa amarela horizontal nas paredes laterais (como nas pranchas)
    xw = XI - .035 if s > 0 else -XI + .035
    bx('Faixa amarela parede', xw - .01, xw + .01, 1.0, YB - .4, 3.05, 3.25, M['yellow'], S, 0)
# Faixas amarelas na parede do fundo, dos dois lados da porta de enrolar
for s in (-1, 1):
    bx('Faixa amarela fundo', s * 3.4 if s > 0 else -XI + .2, XI - .2 if s > 0 else -3.4, YB - .05, YB - .03, 3.05, 3.25, M['yellow'], S, 0)
# Calçada da frente do lote (por cima do passeio existente)
bx('Calçada loja', -W / 2 - .4, W / 2 + 1.4, -3.6, 0, -.02, .02, M['sidewalk'], X, 0)

# =================================================================== FACHADA
FY = -.02  # face externa da frente
# Térreo: pilares e vitrines
bx('Base vitrines', -9.0, 9.4, -.05, T, 0, .32, M['black'], F, .01)
bx('Pilar canto esq', -W / 2, -9.0, -.08, T, 0, 4.7, M['facade'], F, .02)
bx('Pilar central esq', -4.7, -3.7, -.1, T, 0, 4.7, M['facade'], F, .02)
bx('Pilar canto dir', 9.0, W / 2, -.1, T, 0, 4.7, M['facade'], F, .02)
DOOR_X0, DOOR_X1, DOOR_H = -1.2, 1.4, 2.95
WIN_TOP = 4.1
# vidros
for (x0, x1) in [(-9.0, -4.7), (-3.7, DOOR_X0), (DOOR_X1, 9.0)]:
    bx('Vidro vitrine', x0, x1, .08, .1, .32, WIN_TOP, M['glass'], GL, 0)
bx('Vidro bandeira porta', DOOR_X0, DOOR_X1, .08, .1, DOOR_H + .1, WIN_TOP, M['glass'], GL, 0)
# caixilhos pretos
for x in (-9.0, -6.85, -4.7, -3.7, -2.45, DOOR_X0, DOOR_X1, 3.3, 5.2, 7.1, 9.0):
    bx('Montante', x - .045, x + .045, -.02, .14, .32, WIN_TOP, M['black'], F, 0)
for (x0, x1) in [(-9.0, -4.7), (-3.7, 9.0)]:
    bx('Travessa topo', x0, x1, -.02, .14, WIN_TOP, WIN_TOP + .09, M['black'], F, 0)
    bx('Travessa base', x0, x1, -.02, .14, .3, .36, M['black'], F, 0)
bx('Travessa porta', DOOR_X0, DOOR_X1, -.02, .14, DOOR_H, DOOR_H + .1, M['black'], F, 0)
bx('Parede sobre vitrines', -W / 2, W / 2, -.02, T, WIN_TOP + .09, SLAB, M['facade'], F, 0)
# Porta dupla de vidro (folhas fechadas com vão central aberto para o jogador passar? -> folhas abertas para dentro)
for s in (-1, 1):
    hx = DOOR_X0 if s < 0 else DOOR_X1
    bx('Folha porta vidro', hx - (.05 if s > 0 else -.05) - .03, hx - (.05 if s > 0 else -.05) + .03, .3, 1.5, .14, DOOR_H - .05, M['glass'], GL, 0)
    bx('Folha porta quadro', hx - (.05 if s > 0 else -.05) - .035, hx - (.05 if s > 0 else -.05) + .035, .3, 1.5, DOOR_H - .1, DOOR_H - .04, M['black'], F, 0)
    bx('Puxador', hx - (.12 if s > 0 else -.12) - .015, hx - (.12 if s > 0 else -.12) + .015, 1.1, 1.14, .9, 1.9, M['steel'], F, 0)
# LED roxo na base das vitrines
led_x('LED base vitrines esq', -9.0, -4.7, -.06, .36, M['led_facade'], LD, .045)
led_x('LED base vitrines dir', -3.7, 9.0, -.06, .36, M['led_facade'], LD, .045)
# Arandelas nos pilares
for x in (-4.2, 9.5):
    bx('Arandela', x - .12, x + .12, -.22, -.08, 2.35, 2.75, M['black'], F, .01)
    bx('Arandela luz', x - .09, x + .09, -.24, -.2, 2.4, 2.7, M['warm_facade'], LD, 0)
    marker('LUZ_LJ2_ARANDELA', (x, -.45, 2.55))

# Marquise (testeira) com LED roxo, borda amarela e spots embaixo
bx('Marquise', -W / 2 - .3, W / 2 + .05, -1.0, 0, 4.45, 5.25, M['facade'], F, .03)
bx('Marquise forro', -W / 2 - .3, W / 2 + .05, -1.0, 0, 4.42, 4.47, M['black'], F, 0)
led_x('LED marquise', -W / 2 - .3, 5.0, -1.03, 4.62, M['led_facade'], LD, .07)
led_x('LED marquise 2', -W / 2 - .3, -5.8, -1.03, 4.92, M['led_facade'], LD, .05)
for k in range(10):
    x = -9.0 + k * 1.95
    cyl('Spot marquise', (x, -.55, 4.41), .07, .03, M['bulb'], LD, n=10)
    if k % 2 == 0:
        marker('LUZ_LJ2_MARQUISE', (x, -.55, 4.3))
# Degrau da marquise subindo para o letreiro (à esquerda), com LED roxo e borda amarela
step = [(-W / 2 - .3, 5.25), (-6.6, 5.25), (-5.9, 6.0), (-5.0, 6.0), (-5.0, 5.25)]
slab_xz('Degrau marquise', step + [(-W / 2 - .3, 5.25)], -1.0, 0, M['facade'], F)
poly_led('LED degrau', [(-W / 2 - .3, 5.18), (-6.7, 5.18), (-6.0, 5.93), (-5.0, 5.93)], -1.04, M['led_facade'], LD, .06)
poly_bar('Borda amarela degrau', [(-W / 2 - .3, 5.32), (-6.62, 5.32), (-5.92, 6.07), (-5.0, 6.07)], -1.03, M['yellow_glow'], LD, .09, .08)

# Coluna inclinada do canto esquerdo (cunha que desce da marquise até o chão, contornada de LED roxo)
wedge = [(-W / 2 - .35, 4.45), (-9.35, 4.45), (-8.55, .25), (-9.25, .25)]
slab_xz('Coluna inclinada', wedge + [(-W / 2 - .35, 4.45)], -1.0, -.05, M['facade'], F)
poly_led('LED coluna externa', [(-W / 2 - .38, 4.45), (-9.28, .22)], -1.03, M['led_facade'], LD, .07)
poly_led('LED coluna interna', [(-9.38, 4.45), (-8.58, .22)], -1.03, M['led_facade'], LD, .07)
poly_led('LED coluna base', [(-9.28, .22), (-8.58, .22)], -1.03, M['led_facade'], LD, .07)

# Letreiro principal inclinado "GARAGEM TURBO PRO"
SY = -1.25  # plano frontal do letreiro
sign = [(-5.6, 5.35), (5.4, 5.35), (6.15, 6.3), (5.6, 8.0), (-3.75, 8.0), (-5.6, 6.4)]
slab_xz('Letreiro painel', sign, SY, -.02, M['sign_dark'], F)
inner = [(-5.25, 5.55), (5.15, 5.55), (5.8, 6.3), (5.35, 7.78), (-3.6, 7.78), (-5.25, 6.45)]
slab_xz('Letreiro miolo', inner, SY - .03, SY, M['sign_inner'], F)
poly_bar('Moldura amarela letreiro', [(-3.5, 8.06), (-5.68, 6.4), (-5.68, 5.6)], SY - .02, M['yellow_glow'], LD, .14, .14)
poly_led('LED roxo base letreiro', [(-5.4, 5.3), (5.45, 5.3), (6.2, 6.25)], SY - .04, M['led_facade'], LD, .07)
poly_led('LED roxo topo letreiro', [(-3.75, 8.04), (5.55, 8.04)], SY - .04, M['led_soft'], LD, .04)
text('Letreiro GARAGEM', 'GARAGEM', (.2, SY - .06, 7.18), .82, M['text_w'], F, extrude=.06, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.18)
text('Letreiro TURBO PRO', 'TURBO PRO', (.2, SY - .07, 6.05), 1.18, M['text_y'], F, extrude=.08, fnt='C:/Windows/Fonts/ariblk.ttf', shear=.18)
# Painel das três faixas "///"
stripes = [(3.0, 6.9), (6.25, 6.9), (7.35, 9.55), (4.1, 9.55)]
slab_xz('Painel faixas', stripes, SY + .1, -.02, M['sign_dark'], F)
for k in range(3):
    x0 = 4.05 + k * .62
    bar_xz(f'Faixa amarela {k}', (x0, 7.35), (x0 + .62, 8.95), SY + .07, M['yellow_glow'], LD, .16, .08)
# Painel alto do "R" (sobe até o topo do prédio, inclinado para a direita)
rpanel = [(5.6, 5.0), (8.6, 5.0), (10.25, 9.9), (7.05, 9.9)]
slab_xz('Painel R', rpanel, SY + .15, -.02, M['sign'], F)
poly_bar('Moldura amarela R topo', [(6.6, 9.98), (10.35, 9.98), (10.0, 8.95)], SY + .12, M['yellow_glow'], LD, .16, .14)
poly_bar('Moldura amarela R base', [(8.5, 4.95), (9.15, 4.95), (9.95, 7.3)], SY + .12, M['yellow_glow'], LD, .16, .14)
poly_led('LED roxo painel R', [(5.62, 5.02), (7.07, 9.88)], SY + .11, M['led_facade'], LD, .05)
r_badge('Logo R fachada', (8.35, SY + .1, 7.75), 1.75, F, extrude=.08)
marker('LUZ_LJ2_LETREIRO', (.5, SY - 1.4, 6.8))
marker('LUZ_LJ2_LOGO', (8.3, SY - 1.2, 7.8))

# Andares de cima: painéis com juntas, janelas quentes com persiana, spots no beiral
for z in (SLAB + .02, 7.45):
    bx('Junta horizontal', -W / 2 - .01, W / 2 + .01, -.03, D + .03, z, z + .05, M['facade2'], F, 0)
for x in (-6.7, -3.3, 0.1):
    bx('Junta vertical', x - .03, x + .03, -.035, 0, SLAB, TOP, M['facade2'], F, 0)

def window(name, u0, u1, z0, z1, face, col=F):
    """Janela com caixilho, persiana e luz quente. face: 'front' (y=0), 'px' (x=+W/2), 'nx' (x=-W/2), 'back'."""
    def B(n, a0, a1, b0, b1, c0, c1, m, cl=col):
        # a = coordenada ao longo da parede, b = profundidade (positiva para dentro), c = z
        if face == 'front':
            return bx(n, a0, a1, b0, b1, c0, c1, m, cl, 0)
        if face == 'back':
            return bx(n, a0, a1, D - b1, D - b0, c0, c1, m, cl, 0)
        if face == 'px':
            return bx(n, W / 2 - b1, W / 2 - b0, a0, a1, c0, c1, m, cl, 0)
        return bx(n, -W / 2 + b0, -W / 2 + b1, a0, a1, c0, c1, m, cl, 0)
    B(name + ' luz', u0, u1, -.025, -.005, z0, z1, M['win_glow'], LD)
    n = int((z1 - z0) / .09)
    for k in range(n):
        zz = z0 + .04 + k * (z1 - z0) / n
        B(name + ' persiana', u0 + .04, u1 - .04, -.045, -.03, zz, zz + .035, M['blind'], LD)
    B(name + ' vidro', u0, u1, -.06, -.055, z0, z1, M['glass'], GL)
    B(name + ' moldura topo', u0 - .1, u1 + .1, -.16, -.005, z1, z1 + .1, M['black'])
    B(name + ' moldura base', u0 - .12, u1 + .12, -.22, -.005, z0 - .1, z0, M['black'])
    B(name + ' moldura e', u0 - .1, u0, -.16, -.005, z0, z1, M['black'])
    B(name + ' moldura d', u1, u1 + .1, -.16, -.005, z0, z1, M['black'])
    B(name + ' montante', (u0 + u1) / 2 - .035, (u0 + u1) / 2 + .035, -.1, -.005, z0, z1, M['black'])
    B(name + ' travessa', u0, u1, -.1, -.005, (z0 + z1) / 2 + .2, (z0 + z1) / 2 + .27, M['black'])

def downlight(x, y, z, face):
    """Spotzinho de beiral (luz quente para baixo)."""
    if face == 'front':
        cyl('Spot beiral', (x, y - .12, z), .06, .04, M['bulb'], LD, n=8)
    elif face == 'px':
        cyl('Spot beiral', (W / 2 + .12, x, z), .06, .04, M['bulb'], LD, n=8)
    elif face == 'nx':
        cyl('Spot beiral', (-W / 2 - .12, x, z), .06, .04, M['bulb'], LD, n=8)

FLOOR2 = (5.75, 7.0)
FLOOR3 = (8.1, 9.35)
for (u0, u1) in [(-9.2, -7.8), (-7.1, -5.7)]:
    window('Janela frente 2', u0, u1, *FLOOR2, 'front')
for (u0, u1) in [(-9.2, -7.8), (-7.1, -5.7), (-2.9, -0.7), (0.4, 2.6)]:
    window('Janela frente 3', u0, u1, *FLOOR3, 'front')
for x in (-8.5, -6.4, -1.8, 1.5):
    downlight(x, 0, 9.72, 'front')
# Cornija e platibanda
bx('Cornija', -W / 2 - .12, W / 2 + .12, -.12, D + .12, TOP - .35, TOP, M['facade2'], F, .02)
bx('Platibanda', -W / 2, W / 2, -0.0, D, TOP, TOP + .45, M['facade'], F, .02)
bx('Laje cobertura', -W / 2 + .3, W / 2 - .3, .3, D - .3, TOP + .02, TOP + .1, M['black'], F, 0)

# Lado +x (norte, área de serviço) — porta de enrolar com R, porta de serviço, setas, rack de pneus
PX = W / 2
for (u0, u1) in [(2.6, 4.6), (6.4, 8.4), (10.4, 12.4), (13.4, 15.2)]:
    window('Janela lado norte 2', u0, u1, *FLOOR2, 'px')
    window('Janela lado norte 3', u0, u1, *FLOOR3, 'px')
for y in (3.6, 7.4, 11.4, 14.3):
    downlight(y, 0, 9.72, 'px')
    downlight(y, 0, 4.2, 'px')
RU0, RU1, RU_H = 3.4, 7.6, 3.7
bx('Porta enrolar norte', PX - .02, PX + .06, RU0, RU1, .02, RU_H, M['rollup'], F, 0)
for k in range(int(RU_H / .16)):
    bx('Gomo porta', PX + .06, PX + .08, RU0, RU1, .1 + k * .16, .13 + k * .16, M['black'], F, 0)
for k in range(10):
    m = M['hazard'] if k % 2 == 0 else M['black']
    bx('Faixa zebrada', PX + .08, PX + .1, RU0 + k * (RU1 - RU0) / 10, RU0 + (k + 1) * (RU1 - RU0) / 10, .05, .42, m, F, 0)
bx('Caixa porta enrolar', PX - .02, PX + .35, RU0 - .15, RU1 + .15, RU_H, RU_H + .45, M['facade2'], F, .02)
r_badge('R porta norte', (PX + .11, (RU0 + RU1) / 2, 2.3), 1.1, F, rot=(PI / 2, 0, PI / 2), extrude=.03)
bx('Porta serviço', PX - .02, PX + .06, 8.6, 9.6, .02, 2.25, M['facade2'], F, .01)
bx('Visor porta serviço', PX + .06, PX + .07, 9.0, 9.2, 1.5, 1.85, M['warm_facade'], LD, 0)
bx('Maçaneta', PX + .06, PX + .1, 9.45, 9.5, 1.05, 1.1, M['steel'], F, 0)
bx('Arandela serviço', PX, PX + .2, 9.0, 9.2, 2.55, 2.75, M['warm_facade'], LD, 0)
marker('LUZ_LJ2_ARANDELA', (PX + .5, 9.1, 2.6))
bx('Grelha ventilação', PX - .02, PX + .06, 8.3, 9.9, 2.95, 3.55, M['black'], F, 0)
for k in range(6):
    bx('Aleta grelha', PX + .06, PX + .09, 8.35, 9.85, 3.0 + k * .09, 3.03 + k * .09, M['steel'], F, 0)
chevrons('Setas norte', PX + .07, 10.6, 2.4, .55, M['yellow_glow'], LD, face_rot=PI / 2)
# Faixa de LED roxo que sobe em degrau (fundo baixo, frente alta) e acento amarelo da esquina
for (a, b) in [((15.9, 4.35), (8.9, 4.35)), ((8.9, 4.35), (8.0, 5.1)), ((8.0, 5.1), (.3, 5.1))]:
    (y0, z0), (y1, z1) = a, b
    L = math.hypot(y1 - y0, z1 - z0)
    o = box('LED roxo lateral', (PX + .06, (y0 + y1) / 2, (z0 + z1) / 2), (.06, L, .07), M['led_facade'], LD, bevel=0)
    o.rotation_euler = (math.atan2(z1 - z0, y1 - y0), 0, 0)
bx('Acento amarelo esquina', PX, PX + .1, .35, .75, 1.6, 4.3, M['yellow_glow'], LD, 0)
# Equipamentos do lado de fora: rack de pneus, armário roxo, caixa elétrica, tubos e câmera
for k, y in enumerate((11.9, 12.6)):
    bx('Rack pneus coluna', PX + .3, PX + .36, y - .02, y + .02, 0, 1.9, M['steel'], X, 0)
    bx('Rack pneus coluna 2', PX + .9, PX + .96, y - .02, y + .02, 0, 1.9, M['steel'], X, 0)
for z in (.25, 1.05, 1.85):
    bx('Rack pneus barra', PX + .3, PX + .96, 11.88, 12.62, z, z + .04, M['steel'], X, 0)
for z in (.6, 1.4):
    for k in range(3):
        cyl('Pneu rack', (PX + .63, 11.95 + k * .23, z), .32, .2, M['tire'], X, n=16, rot=(PI / 2, 0, 0))
bx('Armário ferramentas', PX + .25, PX + .8, 10.9, 11.6, .1, 1.05, M['cabinet'], X, .02)
for k in range(4):
    bx('Gaveta', PX + .8, PX + .82, 10.95, 11.55, .2 + k * .2, .34 + k * .2, M['black'], X, 0)
for sx in (10.95, 11.55):
    cyl('Rodízio', (PX + .52, sx, .05), .05, .05, M['black'], X, n=8, rot=(PI / 2, 0, 0))
bx('Caixa elétrica', PX, PX + .3, 14.6, 15.3, .6, 1.6, M['steel'], X, .02)
bx('Placa raio', PX + .3, PX + .31, 14.85, 15.05, 1.2, 1.4, M['yellow'], X, 0)
for y in (15.45, 15.6):
    cyl('Tubo', (PX + .12, y, 3.5), .05, 6.4, M['steel'], X, n=8)
bx('Câmera', PX, PX + .35, 9.95, 10.15, 3.95, 4.1, M['white_trim'], X, .01)

# Lado -x (sul): janelas, faixas "///" amarelas, porta de enrolar xadrez, LED roxo no beiral
NX = -W / 2
for (u0, u1) in [(1.6, 3.6), (5.4, 7.4), (9.4, 11.4), (12.8, 14.8)]:
    window('Janela lado sul 2', u0, u1, *FLOOR2, 'nx')
    window('Janela lado sul 3', u0, u1, *FLOOR3, 'nx')
for k in range(3):
    o = box(f'Faixa sul {k}', (NX - .06, 5.3 + k * .62, 3.3), (.05, .32, 2.1), M['yellow_glow'], LD, bevel=0)
    o.rotation_euler = (-.42, 0, 0)
bx('Porta enrolar sul', NX - .06, NX + .02, 9.3, 13.3, .02, 3.6, M['rollup'], F, 0)
for k in range(int(3.6 / .16)):
    bx('Gomo porta sul', NX - .08, NX - .06, 9.3, 13.3, .1 + k * .16, .13 + k * .16, M['black'], F, 0)
checker_yz('Xadrez porta sul', 10.6, 1.4, 4, 3, .32, NX - .09, F, m1=M['yellow_glow'], m2=M['rollup'], depth=.02)
bx('Caixa porta sul', NX - .35, NX + .02, 9.15, 13.45, 3.6, 4.05, M['facade2'], F, .02)
led_y('LED roxo porta sul', NX - .3, 9.15, 13.45, 4.1, M['led_facade'], LD, .05)
led_y('LED roxo beiral sul', NX - .14, .2, 13.0, TOP - .4, M['led_facade'], LD, .05)
for y in (8.4, 14.2):
    bx('Arandela sul', NX - .2, NX, y - .1, y + .1, 2.4, 2.75, M['warm_facade'], LD, 0)
    marker('LUZ_LJ2_ARANDELA', (NX - .5, y, 2.55))
bx('Quadro medidor', NX - .2, NX, 14.6, 15.1, 1.0, 1.6, M['steel'], X, .02)

# Fundos: janelas e tubulação
for (u0, u1) in [(-7.0, -5.0), (-1.0, 1.0), (5.0, 7.0)]:
    window('Janela fundos 2', u0, u1, *FLOOR2, 'back')
    window('Janela fundos 3', u0, u1, *FLOOR3, 'back')

# Cobertura: casa de máquinas, condensadoras com grelhas, dutos e escada
bx('Casa de máquinas', 3.0, 7.6, 10.4, 14.6, TOP + .1, 11.7, M['facade'], F, .02)
bx('Porta casa máquinas', 4.6, 5.6, 10.36, 10.42, TOP + .1, TOP + 1.2, M['black'], F, 0)
for (x, y, w, d, h) in [(-6.5, 3.5, 2.4, 1.6, 1.2), (-2.0, 9.5, 2.2, 1.5, 1.0), (5.5, 5.0, 2.6, 1.7, 1.3)]:
    bx('Condensadora', x - w / 2, x + w / 2, y - d / 2, y + d / 2, TOP + .1, TOP + .1 + h, M['facade2'], F, .03)
    for k in range(int(w / .12)):
        xx = x - w / 2 + .1 + k * .12
        bx('Aleta', xx, xx + .04, y - d / 2 - .02, y - d / 2, TOP + .25, TOP + h - .05, M['black'], F, 0)
for (a, b) in [((-6.5, 4.3, 10.9), (-6.5, 9.5, 10.9)), ((-6.5, 9.5, 10.9), (-3.1, 9.5, 10.9)), ((5.5, 5.9, 11.0), (5.5, 10.4, 11.0))]:
    pa, pb = Vector(a), Vector(b)
    dd = pb - pa
    o = cyl('Duto', tuple((pa + pb) / 2), .22, dd.length, M['steel'], F, n=14)
    o.rotation_euler = dd.to_track_quat('Z', 'Y').to_euler()
for k in range(3):
    cyl('Exaustor', (-8.6 + k * .6, 14.8, TOP + .5), .14, .8, M['steel'], F, n=12)
for z in range(6):
    bx('Escada degrau', 7.65, 7.7, 11.6, 12.4, TOP + .3 + z * .25, TOP + .33 + z * .25, M['steel'], F, 0)

# =================================================================== EXTERNO (calçada)
def planter(x, y, w, d, seed):
    bx('Floreira concreto', x - w / 2, x + w / 2, y - d / 2, y + d / 2, 0, .55, M['concrete'], X, .03)
    r = random.Random(seed)
    for k in range(int(w * 3)):
        ico('Arbusto', (x - w / 2 + .25 + r.random() * (w - .5), y - d / 2 + .2 + r.random() * (d - .4), .7 + r.random() * .15),
            .26 + r.random() * .1, M['shrub'] if k % 3 else M['leaf2'], PL, scale=(1, 1, .85), sub=1)
def bollard(x, y):
    cyl('Balizador', (x, y, .45), .1, .9, M['black'], X, n=12)
    cyl('Balizador luz', (x, y, .82), .102, .1, M['warm_facade'], LD, n=12)
    marker('LUZ_LJ2_BALIZADOR', (x, y, .95))
planter(-7.9, -1.7, 2.2, 1.0, 1)
planter(-4.2, -1.7, 2.6, 1.0, 2)
planter(3.0, -1.7, 2.6, 1.0, 3)
planter(8.0, -1.7, 2.2, 1.0, 4)
planter(PX + .9, 2.0, 1.0, 1.8, 5)
planter(PX + .9, 14.3, 1.0, 1.4, 6)
for (x, y) in [(-9.6, -3.0), (-5.9, -3.0), (-.5, -3.0), (5.4, -3.0), (9.6, -3.0), (PX + 1.3, 3.0), (PX + 1.3, 8.2), (PX + 1.3, 10.3)]:
    bollard(x, y)

# =================================================================== INTERIOR
# Tapete de entrada com R
bx('Tapete entrada borda', -1.5, 1.5, .5, 2.2, FL, FL + .015, M['yellow'], MV, 0)
bx('Tapete entrada', -1.4, 1.4, .58, 2.12, FL, FL + .022, M['rug'], MV, 0)
r_badge('R tapete', (0, 1.35, FL + .03), .9, MV, rot=(0, 0, 0), extrude=.004, swoosh=False)

# Porta de enrolar da parede do fundo (dentro), com R, setas e LED
bx('Porta enrolar fundo', -2.5, 2.5, YB - .12, YB - .03, FL, 3.7, M['rollup'], MV, 0)
for k in range(int(3.5 / .16)):
    bx('Gomo porta fundo', -2.5, 2.5, YB - .14, YB - .12, FL + .1 + k * .16, FL + .13 + k * .16, M['black'], MV, 0)
frame_rect_xz('LED porta fundo', -2.75, 2.75, FL, 3.95, YB - .1, M['led'], LD, .06, .06)
bx('Placa amarela porta', -.9, .9, YB - .15, YB - .1, 4.05, 4.25, M['yellow_led'], LD, 0)
r_badge('R porta fundo', (0, YB - .16, 2.6), 1.15, MV, extrude=.03)
for s in (-1, 1):
    chevrons(f'Setas fundo {s}', s * 1.55, YB - .17, 1.75, .45, M['yellow_glow'], LD, face_rot=0. if s < 0 else PI)
    bx('Arandela fundo', s * 3.15 - .12, s * 3.15 + .12, YB - .2, YB - .04, 2.6, 3.0, M['warm_facade'], LD, 0)
    marker('LUZ_LJ2_QUENTE', (s * 3.15, YB - .6, 2.8))
# Porta do fundo à direita (para o estoque), com batente de LED
bx('Porta estoque', 4.7, 5.8, YB - .08, YB - .03, FL, 2.4, M['panel'], MV, .01)
frame_rect_xz('LED porta estoque', 4.55, 5.95, FL, 2.55, YB - .06, M['led'], LD, .05, .04)
bx('Placa saída', 4.85, 5.65, YB - .1, YB - .06, 2.65, 2.85, M['yellow_led'], LD, 0)
bx('Maçaneta estoque', 5.55, 5.62, YB - .12, YB - .08, 1.05, 1.1, M['steel'], MV, 0)

# Teto: molduras de neon roxo (caixão grande e um menor ao fundo), treliça amarela e pendentes
frame_rect_xy('Neon teto grande', -3.6, 3.6, 4.4, 10.6, CEIL - .3, M['led'], LD, .14, .1)
frame_rect_xy('Neon teto grande interno', -3.2, 3.2, 4.8, 10.2, CEIL - .12, M['led_soft'], LD, .06, .05)
bx('Caixão teto', -3.6, 3.6, 4.4, 10.6, CEIL - .3, CEIL - .24, M['ceiling'], S, 0)
for (a, b) in [((-3.6, 4.4), (-3.6, 10.6)), ((3.6, 4.4), (3.6, 10.6)), ((-3.6, 4.4), (3.6, 4.4)), ((-3.6, 10.6), (3.6, 10.6))]:
    pass
frame_rect_xy('Neon teto fundo', -2.1, 2.1, 12.4, 13.9, CEIL - .55, M['led'], LD, .1, .08)
for x in (-2.1, 2.1):
    for y in (12.4, 13.9):
        cyl('Tirante neon', (x, y, CEIL - .28), .01, .5, M['black'], DC, n=4)
TRUSS_Y, TZ0, TZ1 = 4.0, 3.55, 4.25
for z in (TZ0, TZ1):
    for dy in (-.18, .18):
        bx('Treliça banzo', -XI, XI, TRUSS_Y + dy - .05, TRUSS_Y + dy + .05, z - .05, z + .05, M['yellow'], S, 0)
n_tr = 18
for k in range(n_tr):
    x0 = -XI + k * (2 * XI / n_tr)
    x1 = x0 + 2 * XI / n_tr
    for dy in (-.18, .18):
        bar = box('Treliça diagonal', ((x0 + x1) / 2, TRUSS_Y + dy, (TZ0 + TZ1) / 2), (math.hypot(x1 - x0, TZ1 - TZ0), .06, .06), M['yellow'], S, bevel=0)
        bar.rotation_euler = (0, -math.atan2(TZ1 - TZ0, x1 - x0) if k % 2 == 0 else math.atan2(TZ1 - TZ0, x1 - x0), 0)
    bx('Treliça montante', x0 - .03, x0 + .03, TRUSS_Y - .2, TRUSS_Y + .2, TZ0, TZ1, M['yellow'], S, 0)
for s in (-1, 1):
    banner(f'Flâmula {s}', s * 3.3, TRUSS_Y + .25, TZ0 - .05, .78, 1.15, DC)
def pendant(name, x, y, drop, big=True):
    zc = CEIL - drop
    cyl(name + ' cabo', (x, y, (CEIL + zc) / 2), .012, drop, M['black'], DC, n=4)
    r = .48 if big else .3
    cyl(name + ' cúpula', (x, y, zc - .15), r, .32, M['black'], DC, n=20, r_top=.12)
    cyl(name + ' boca', (x, y, zc - .31), r * .92, .015, M['bulb'], LD, n=20)
    marker('LUZ_LJ2_PENDENTE', (x, y, zc - .4))
for (x, y) in [(-5.4, 3.0), (5.4, 3.0), (-5.6, 11.4), (5.6, 11.4)]:
    pendant('Pendente grande', x, y, 1.05)
for (x, y) in [(-2.6, 7.6), (2.6, 7.6), (-2.0, 13.0), (2.0, 13.0)]:
    pendant('Pendente pequeno', x, y, 1.4, big=False)

# Pódio do carro: base redonda, faixas de LED amarelo, balizadores e corda dourada
PCX, PCY = 0.0, 9.1
PR = 2.75
cyl('Pódio base', (PCX, PCY, FL + .18), PR, .36, M['black'], MV, n=40)
cyl('Pódio topo', (PCX, PCY, FL + .38), PR - .12, .06, M['panel'], MV, n=40)
cyl('Pódio rodapé', (PCX, PCY, FL + .03), PR + .08, .06, M['black'], MV, n=40)
def arc_band(name, cx, cy, r, a0, a1, z0, z1, m, col, steps=10, t=.03):
    """Faixa curva (casca de cilindro) entre os ângulos a0 e a1."""
    v, f = [], []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        for rr in (r, r + t):
            for z in (z0, z1):
                v.append((cx + rr * math.cos(a), cy + rr * math.sin(a), z))
    for i in range(steps):
        a, b = 4 * i, 4 * (i + 1)
        f += [(a + 2, b + 2, b + 3, a + 3), (a, a + 1, b + 1, b), (a, b, b + 2, a + 2), (a + 1, a + 3, b + 3, b + 1)]
    f += [(0, 2, 3, 1), (4 * steps, 4 * steps + 1, 4 * steps + 3, 4 * steps + 2)]
    return mesh_obj(name, v, f, m, col)
for k in range(8):
    a0 = k * 2 * PI / 8 + .12
    arc_band('LED pódio', PCX, PCY, PR, a0, a0 + 2 * PI / 8 - .24, FL + .15, FL + .25, M['yellow_led'], LD)
led_ring = []
for k in range(48):
    a = k * 2 * PI / 48
    led_ring.append((PCX + (PR - .25) * math.cos(a), PCY + (PR - .25) * math.sin(a)))
for k in range(48):
    (x0, y0), (x1, y1) = led_ring[k], led_ring[(k + 1) % 48]
    if k % 6 < 4:
        o = box('LED topo pódio', ((x0 + x1) / 2, (y0 + y1) / 2, FL + .42), (math.hypot(x1 - x0, y1 - y0) + .01, .06, .02), M['led'], LD, bevel=0)
        o.rotation_euler = (0, 0, math.atan2(y1 - y0, x1 - x0))
r_badge('R pódio', (PCX, PCY - PR - .01, FL + .2), .32, MV, extrude=.01, swoosh=False)
posts = []
for k in range(7):
    a = -PI / 2 + .45 + k * (2 * PI - .9) / 6
    px, py = PCX + (PR - .45) * math.cos(a), PCY + (PR - .45) * math.sin(a)
    cyl('Balizador pódio', (px, py, FL + .41 + .45), .045, .9, M['black'], MV, n=10)
    ico('Topo balizador', (px, py, FL + 1.34), .07, M['gold'], MV, sub=1)
    posts.append((px, py))
for k in range(len(posts) - 1):
    (x0, y0), (x1, y1) = posts[k], posts[k + 1]
    pts = []
    for j in range(7):
        t = j / 6
        pts.append(Vector((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, FL + 1.22 - .2 * math.sin(PI * t))))
    for j in range(6):
        dd = pts[j + 1] - pts[j]
        o = cyl('Corda dourada', tuple((pts[j] + pts[j + 1]) / 2), .02, dd.length, M['gold'], DC, n=6)
        o.rotation_euler = dd.to_track_quat('Z', 'Y').to_euler()
# Totem com tela ao lado do pódio
bx('Totem pé', 2.55, 2.7, PCY - PR + .05, PCY - PR + .2, FL, FL + .8, M['black'], MV, 0)
o = box('Totem tela', (2.62, PCY - PR + .1, FL + .95), (.6, .05, .45), M['screen_ui'], MV, bevel=0)
o.rotation_euler = (.5, 0, 0)

# Carro destaque roxo com faixas amarelas (esportivo, de frente para a entrada)
def hero_car(name, loc, yaw):
    g = group(name, loc, yaw, HC)
    body = [(-1.38, .78, .16, .6, .95), (-1.2, .86, .13, .7, .95), (-.75, .92, .11, .72, .9), (-.2, .88, .11, .62, .9),
            (.35, .87, .11, .56, .9), (.85, .84, .12, .45, .9), (1.2, .76, .13, .33, .85), (1.4, .58, .15, .24, .8)]
    child(loft(name + ' carroceria', body, M['car_purple'], HC), g)
    cab = [(-.95, .45, .5, .66, .8), (-.5, .6, .52, .9, .72), (.0, .62, .5, .93, .7), (.4, .58, .48, .76, .7), (.72, .5, .46, .56, .7)]
    child(loft(name + ' cabine', cab, M['car_glass'], HC), g)
    child(box(name + ' saia', (0, 0, .2), (2.5, 1.72, .14), M['car_black'], HC, bevel=.05), g)
    for s in (-1, 1):
        child(box(name + ' faixa dupla capô', (.75, s * .14, .55), (1.25, .14, .03), M['car_yellow'], HC, bevel=0, ry=.28), g)
        child(box(name + ' faixa dupla teto', (-.25, s * .14, .945), (1.15, .14, .02), M['car_yellow'], HC, bevel=0), g)
        child(box(name + ' faixa dupla traseira', (-1.2, s * .14, .72), (.5, .14, .02), M['car_yellow'], HC, bevel=0, ry=-.2), g)
        child(box(name + ' farol', (1.28, s * .5, .38), (.12, .32, .06), M['bulb'], HC, bevel=.01), g)
        child(box(name + ' lanterna', (-1.39, s * .5, .52), (.04, .4, .06), M['led'], HC, bevel=0), g)
        child(box(name + ' saia amarela', (0, s * .87, .26), (1.6, .02, .05), M['car_yellow'], HC, bevel=0), g)
    for s in (-1, 1):
        r_logo(name + ' R porta', (.0, s * .905, .48), .32, M['text_w'], HC, rot=(PI / 2, 0, 0 if s < 0 else PI), extrude=.005)
    child(box(name + ' aerofólio', (-1.3, 0, 1.02), (.38, 1.78, .04), M['car_black'], HC, bevel=.01), g)
    for s in (-1, 1):
        child(box(name + ' placa asa', (-1.3, s * .9, .95), (.42, .03, .2), M['car_purple'], HC, bevel=0), g)
        child(box(name + ' suporte asa', (-1.22, s * .45, .82), (.08, .04, .32), M['car_black'], HC, bevel=0), g)
    for sx in (-.86, .9):
        for s in (-1, 1):
            child(ico(name + ' paralama', (sx, s * .74, .42), .5, M['car_purple'], HC, scale=(.95, .38, .6), sub=2), g)
            child(cyl(name + ' pneu', (sx, s * .8, .34), .34, .26, M['tire'], HC, n=24, rot=(PI / 2, 0, 0)), g)
            child(cyl(name + ' aro', (sx, s * .935, .34), .25, .02, M['gold'], HC, n=20, rot=(PI / 2, 0, 0)), g)
            for k in range(5):
                a = k * 2 * PI / 5
                child(box(name + ' raio', (sx + math.cos(a) * .12, s * .945, .34 + math.sin(a) * .12), (.24, .02, .04), M['gold'], HC, bevel=0, ry=-a), g)
    return g
car = hero_car('Carro destaque Turbo', (PCX, PCY, FL + .41), -PI / 2 + .35)
# o R da porta foi criado solto (texto); prende no grupo do carro
for o in list(HC.objects):
    if o.name.startswith('Carro destaque Turbo R porta') and o.parent is None:
        o.parent = car
marker('VITRINE_CARRO_DESTAQUE', (PCX, PCY, FL + .41), -PI / 2 + .35)

# Estantes da parede esquerda (local -x): pneus, rodas, capacetes, frascos, caixas, gaveteiros, LED roxo
SX0 = -XI
def shelf_unit(name, y0, y1, shelves=(1.05, 1.85, 2.65, 3.35), base=True, depth=.62):
    x0, x1 = SX0, SX0 + depth
    for s in (y0, y1):
        bx(name + ' lateral', x0, x1, s - .04, s + .04, FL, 3.75, M['black'], VT, .005)
    bx(name + ' fundo', x0, x0 + .03, y0, y1, FL, 3.75, M['panel'], VT, 0)
    bx(name + ' topo', x0, x1 + .05, y0 - .04, y1 + .04, 3.75, 3.85, M['black'], VT, .005)
    led_y(name + ' LED topo', x1 + .04, y0, y1, 3.72, M['led'], LD, .04)
    for z in shelves:
        bx(name + ' prateleira', x0, x1, y0, y1, z - .03, z, M['black'], VT, .005)
        led_y(name + ' LED', x1 - .02, y0 + .05, y1 - .05, z - .05, M['warm'], LD, .03)
    if base:
        bx(name + ' gaveteiro', x0, x1, y0, y1, FL, .95, M['panel'], VT, .01)
        n = max(2, int((y1 - y0) / .6))
        for k in range(n):
            yy = y0 + (k + .5) * (y1 - y0) / n
            bx(name + ' porta', x1, x1 + .02, yy - (y1 - y0) / n / 2 + .03, yy + (y1 - y0) / n / 2 - .03, FL + .06, .9, M['panel2'], VT, 0)
            bx(name + ' puxador', x1 + .02, x1 + .04, yy - .1, yy + .1, .82, .85, M['steel'], VT, 0)
        led_y(name + ' LED rodapé', x1 + .01, y0, y1, FL + .03, M['led'], LD, .04)
    return x1

# Unidade 1 (frente): pneus deitados em cima, rodas na parede, capacete, cones
x1 = shelf_unit('Estante 1', .9, 3.9)
for k in range(5):
    tire_stack('Pneu estante', SX0 + .32, 1.25 + k * .62, 3.4, 1, VT, r=.3, w=.22, lying=False)
for k, (yy, zz) in enumerate([(1.35, 2.2), (2.05, 2.2), (2.75, 2.2), (1.35, 1.45), (2.05, 1.45)]):
    rim('Roda estante', (SX0 + .3, yy, zz), .3, M['rim_gold'] if k in (2, 4) else M['rim'], VT, rot=(0, PI / 2, 0), depth=.18)
helmet('Capacete estante', (SX0 + .35, 3.35, 1.4), M['car_purple'], VT, yaw=PI / 2)
for k in range(4):
    bottle('Óleo estante 1', (SX0 + .35, 1.2 + k * .2, 2.68), M['oil_p'] if k % 2 else M['oil_y'], VT)
# Unidade 2: rodas, capacete amarelo, caixas
shelf_unit('Estante 2', 4.6, 8.0)
for k, (yy, zz) in enumerate([(5.0, 2.25), (5.7, 2.25), (6.4, 2.25), (7.1, 2.25), (5.0, 1.45), (5.7, 1.45)]):
    rim('Roda estante 2', (SX0 + .3, yy, zz), .3, M['rim_gold'] if k % 3 == 1 else M['rim'], VT, rot=(0, PI / 2, 0), depth=.18)
helmet('Capacete amarelo', (SX0 + .35, 6.6, 1.15), M['car_yellow'], VT, yaw=PI / 2)
helmet('Capacete roxo', (SX0 + .35, 7.15, 1.15), M['car_purple'], VT, yaw=PI / 2)
for k in range(5):
    tire_stack('Pneu estante 2', SX0 + .32, 4.9 + k * .58, 2.7, 1, VT, r=.27, w=.2, lying=False)
for k in range(3):
    bx('Caixa amarela', SX0 + .1, SX0 + .55, 4.8 + k * .9, 5.5 + k * .9, 3.36, 3.7, M['box_yellow'], VT, .01)
# Unidade 3 e 4 (fundo): frascos roxos e amarelos, caixas R
for k, (y0, y1) in enumerate([(8.8, 12.2), (13.0, 15.1)]):
    shelf_unit(f'Estante {k + 3}', y0, y1)
    for zi, z in enumerate((1.05, 1.85, 2.65)):
        for j in range(int((y1 - y0 - .2) / .2)):
            yy = y0 + .2 + j * .2
            bottle('Frasco', (SX0 + .3, yy, z), M['oil_p'] if (j + zi + k) % 3 else M['oil_y'], VT, h=.3, r=.065)
    for j in range(3):
        bx('Caixa roxa R', SX0 + .1, SX0 + .55, y0 + .2 + j * .95, y0 + .95 + j * .95, 3.36, 3.7, M['box_purple'], VT, .01)
# Cones de trânsito e caixa de ferramentas no chão
for (x, y) in [(-8.5, 4.25), (-8.1, 4.05), (-8.7, 8.0)]:
    cyl('Cone', (x, y, FL + .3), .17, .55, M['cone'], DC, n=12, r_top=.03)
    bx('Cone base', x - .2, x + .2, y - .2, y + .2, FL, FL + .04, M['cone'], DC, 0)
    cyl('Cone faixa', (x, y, FL + .35), .115, .08, M['text_w'], DC, n=12, r_top=.1)
bx('Caixa ferramentas', -8.75, -8.05, 7.55, 7.95, FL, FL + .35, M['box_yellow'], MV, .02)

# Parede direita (local +x): balcão com R e LED em zigue-zague, cadeira gamer, monitor, estantes, neon da engrenagem
CX0, CX1, CY0, CY1 = 5.4, 6.3, 7.0, 12.2
bx('Balcão corpo', CX0, CX1, CY0, CY1, FL, 1.05, M['panel'], MV, .02)
bx('Balcão tampo', CX0 - .12, CX1 + .05, CY0 - .1, CY1 + .1, 1.05, 1.12, M['white_trim'], MV, .02)
led_y('LED roxo balcão', CX0 - .02, CY0, CY1, FL + .06, M['led'], LD, .05)
# zigue-zague amarelo na frente do balcão (visto de -x)
zig = [(CY0 + .15, .85), (CY0 + 1.2, .85), (CY0 + 1.9, .35), (CY1 - 1.9, .35), (CY1 - 1.2, .85), (CY1 - .15, .85)]
for k in range(len(zig) - 1):
    (y0, z0), (y1, z1) = zig[k], zig[k + 1]
    L = math.hypot(y1 - y0, z1 - z0)
    o = box('LED zigue balcão', (CX0 - .03, (y0 + y1) / 2, (z0 + z1) / 2), (.04, L, .07), M['yellow_led'], LD, bevel=0)
    o.rotation_euler = (math.atan2(z1 - z0, y1 - y0), 0, 0)
r_badge('R balcão', (CX0 - .05, (CY0 + CY1) / 2, .62), .55, MV, rot=(PI / 2, 0, -PI / 2), extrude=.02)
bx('Monitor pé', 5.95, 6.05, 9.8, 10.0, 1.12, 1.3, M['black'], MV, 0)
o = box('Monitor', (6.0, 9.9, 1.55), (.05, .75, .45), M['screen_ui'], MV, bevel=0)
bx('Teclado', 5.55, 5.75, 9.6, 10.2, 1.12, 1.14, M['black'], MV, 0)
bx('Caixa registradora', 5.6, 5.95, 11.2, 11.7, 1.12, 1.3, M['black'], MV, .01)
for k in range(3):
    bx('Pacote no balcão', 5.55, 5.85, 7.3 + k * .4, 7.6 + k * .4, 1.12, 1.4, M['box_purple'] if k % 2 else M['box_yellow'], DC, .01)
# Cadeira gamer atrás do balcão
GCX, GCY = 7.4, 11.3
cyl('Cadeira base', (GCX, GCY, FL + .05), .32, .05, M['black'], MV, n=5)
cyl('Cadeira coluna', (GCX, GCY, FL + .3), .04, .4, M['steel'], MV, n=8)
bx('Cadeira assento', GCX - .3, GCX + .3, GCY - .3, GCY + .3, FL + .48, FL + .6, M['leather'], MV, .03)
bx('Cadeira encosto', GCX + .22, GCX + .32, GCY - .28, GCY + .28, FL + .6, FL + 1.55, M['leather'], MV, .03)
bx('Cadeira faixa', GCX + .21, GCX + .22, GCY - .2, GCY + .2, FL + .75, FL + 1.45, M['cushion_y'], MV, 0)
r_badge('R cadeira', (GCX + .2, GCY, FL + 1.35), .16, MV, rot=(PI / 2, 0, -PI / 2), extrude=.005, swoosh=False)
# Estantes atrás do balcão (parede +x) com caixas, frascos e troféus
def wall_shelf_px(name, y0, y1, zs=(1.4, 2.0, 2.6)):
    x0, x1 = XI - .5, XI
    for s in (y0, y1):
        bx(name + ' lateral', x0, x1, s - .03, s + .03, FL, 3.0, M['black'], VT, 0)
    bx(name + ' base', x0, x1, y0, y1, FL, 1.0, M['panel'], VT, .01)
    for z in zs:
        bx(name + ' prateleira', x0, x1, y0, y1, z - .03, z, M['black'], VT, 0)
        led_y(name + ' LED', x0 + .02, y0, y1, z - .05, M['led'], LD, .03)
    return x0
wall_shelf_px('Estante balcão A', 8.85, 10.3)
wall_shelf_px('Estante balcão B', 10.8, 12.2)
for k in range(4):
    bx('Caixa estante A', XI - .45, XI - .1, 8.95 + k * .33, 9.25 + k * .33, 1.4, 1.75, M['box_yellow'] if k % 2 else M['box_purple'], VT, .01)
    bottle('Frasco balcão', (XI - .25, 10.95 + k * .3, 2.0), M['oil_p'] if k % 2 else M['oil_y'], VT)
    bx('Caixa estante B', XI - .45, XI - .1, 10.9 + k * .32, 11.18 + k * .32, 2.6, 2.92, M['box_purple'], VT, .01)
trophy('Troféu balcão', (XI - .25, 9.3, 2.6), 1.1, VT)
trophy('Troféu balcão 2', (XI - .25, 9.9, 2.0), .8, VT)
# Neon engrenagem + pistão na parede +x (acima e à frente do balcão)
GX, GY, GZ, GR = XI - .04, 9.8, 3.45, .75
teeth = 12
gear_pts = []
for k in range(teeth * 2):
    a = k * PI / teeth
    rr = GR if k % 2 == 0 else GR * .82
    gear_pts.append((GY + rr * math.cos(a), GZ + rr * math.sin(a)))
for k in range(len(gear_pts)):
    (y0, z0), (y1, z1) = gear_pts[k], gear_pts[(k + 1) % len(gear_pts)]
    L = math.hypot(y1 - y0, z1 - z0)
    o = box('Neon engrenagem', (GX, (y0 + y1) / 2, (z0 + z1) / 2), (.04, L + .02, .06), M['led_facade'], LD, bevel=0)
    o.rotation_euler = (math.atan2(z1 - z0, y1 - y0), 0, 0)
for k in range(24):
    a0, a1 = k * 2 * PI / 24, (k + 1) * 2 * PI / 24
    y0, z0 = GY + GR * .5 * math.cos(a0), GZ + GR * .5 * math.sin(a0)
    y1, z1 = GY + GR * .5 * math.cos(a1), GZ + GR * .5 * math.sin(a1)
    o = box('Neon engrenagem miolo', (GX, (y0 + y1) / 2, (z0 + z1) / 2), (.04, math.hypot(y1 - y0, z1 - z0) + .02, .05), M['led_facade'], LD, bevel=0)
    o.rotation_euler = (math.atan2(z1 - z0, y1 - y0), 0, 0)
o = box('Neon pistão haste', (GX - .02, GY + .05, GZ - .05), (.04, .12, .85), M['yellow_glow'], LD, bevel=0)
o.rotation_euler = (-.6, 0, 0)
o = box('Neon pistão cabeça', (GX - .02, GY - .2, GZ + .28), (.05, .34, .26), M['yellow_glow'], LD, bevel=0)
o.rotation_euler = (-.6, 0, 0)
cyl('Neon pistão olho', (GX - .03, GY + .25, GZ - .35), .09, .04, M['yellow_glow'], LD, n=12, rot=(0, PI / 2, 0))
marker('LUZ_LJ2_NEON', (XI - .6, GY, GZ))
# Quadro do carro roxo (tela) na parede +x perto da entrada, acima do sofá
frame_art_yz('Quadro carro roxo', 5.0, 6.6, 2.0, 3.0, XI - .03, M['screen_car'], DC, face=-1)

# Área de espera (frente, lado +x): tapete de borda amarela, dois sofás, mesa de centro com LED
RX0, RX1, RY0, RY1 = 3.4, 9.0, .9, 5.6
bx('Tapete espera borda', RX0, RX1, RY0, RY1, FL, FL + .012, M['yellow'], MV, 0)
bx('Tapete espera', RX0 + .1, RX1 - .1, RY0 + .1, RY1 - .1, FL, FL + .02, M['rug'], MV, 0)
def sofa(name, cx, cy, length, yaw):
    g = group(name, (cx, cy, FL), yaw, MV)
    child(box(name + ' base', (0, 0, .22), (length, .85, .34), M['leather'], MV, bevel=.05), g)
    child(box(name + ' assento', (0, -.05, .45), (length - .3, .7, .14), M['leather'], MV, bevel=.06), g)
    child(box(name + ' encosto', (0, .34, .72), (length, .22, .7), M['leather'], MV, bevel=.06), g)
    for s in (-1, 1):
        child(box(name + ' braço', (s * (length / 2 - .1), 0, .55), (.22, .85, .45), M['leather'], MV, bevel=.06), g)
    child(box(name + ' almofada', (length / 2 - .5, .12, .72), (.42, .14, .42), M['cushion_y'], MV, bevel=.05, rx=-.25), g)
    child(box(name + ' LED pé', (0, 0, .02), (length, .9, .03), M['led'], LD, bevel=0), g)
    return g
sofa('Sofá frente', 6.2, 1.55, 2.4, PI)        # encostado na vitrine, olhando para dentro
sofa('Sofá lateral', 8.5, 3.6, 2.1, -PI / 2)     # encostado na parede +x
bx('Mesa centro tampo', 5.3, 7.0, 3.0, 4.1, FL + .4, FL + .46, M['black'], MV, .02)
for (x, y) in [(5.4, 3.1), (6.9, 3.1), (5.4, 4.0), (6.9, 4.0)]:
    bx('Mesa centro pé', x - .05, x + .05, y - .05, y + .05, FL, FL + .4, M['black'], MV, 0)
for s in (-1, 1):
    bx('LED mesa', 5.3, 7.0, 3.55 + s * .55 - .015, 3.55 + s * .55 + .015, FL + .36, FL + .4, M['yellow_led'], LD, 0)
bx('LED mesa lado', 5.28, 5.31, 3.0, 4.1, FL + .36, FL + .4, M['yellow_led'], LD, 0)
bx('LED mesa lado 2', 6.99, 7.02, 3.0, 4.1, FL + .36, FL + .4, M['yellow_led'], LD, 0)
bx('Revista', 5.6, 6.0, 3.3, 3.65, FL + .46, FL + .47, M['box_purple'], DC, 0)
cyl('Lata', (6.6, 3.8, FL + .53), .035, .13, M['black'], DC, n=8)
plant('Planta mesa', (6.25, 3.45, FL + .46), h=.35, pot=.16, pot_m=M['concrete'], leaves=6, seed=4, pot_h=1.0)

# Vitrine de peças (frente, lado -x): amortecedores e caixas sob vidro, LED roxo na base
VX0, VX1, VY0, VY1 = -6.9, -4.7, 2.3, 3.4
bx('Expositor base', VX0, VX1, VY0, VY1, FL, .95, M['panel'], MV, .02)
led_x('LED expositor', VX0, VX1, VY0 - .02, FL + .08, M['led'], LD, .05)
led_x('LED expositor 2', VX0, VX1, VY1 + .02, FL + .08, M['led'], LD, .05)
bx('Expositor tampo', VX0, VX1, VY0, VY1, .95, .99, M['black'], MV, 0)
bx('Expositor vidro', VX0 + .02, VX1 - .02, VY0 + .02, VY1 - .02, .99, 1.55, M['glass_case'], GL, 0)
for k in range(4):
    x = VX0 + .35 + k * .5
    cyl('Amortecedor', (x, VY0 + .4, 1.05), .045, .5, M['steel'], DC, n=8, rot=(0, PI / 2, 0))
    for j in range(5):
        cyl('Mola', (x - .18 + j * .09, VY0 + .4, 1.05), .07, .03, M['yellow'], DC, n=10, rot=(0, PI / 2, 0))
for k in range(3):
    bx('Caixa peça', VX0 + .25 + k * .6, VX0 + .6 + k * .6, VY1 - .45, VY1 - .15, .99, 1.25, M['box_yellow'] if k != 1 else M['box_purple'], DC, .01)

# Plantas nos cantos e ao lado da porta de enrolar
for (x, y, h, seed) in [(-9.0, .9, 1.1, 1), (9.1, 6.5, .9, 2), (-3.4, YB - .6, 1.0, 3), (3.4, YB - .6, 1.0, 4), (9.0, 13.6, 1.0, 5)]:
    plant('Planta', (x, y, FL), h=h, pot=.42, pot_m=M['concrete'], leaves=11, seed=seed)

# =================================================================== LUZES (marcadores para a Godot)
for (x, y) in [(-2.6, 5.4), (2.6, 5.4), (-2.6, 9.6), (2.6, 9.6)]:
    marker('LUZ_LJ2_ROXO', (x, y, CEIL - .5))
for (x, y) in [(0, 13.2), (-6.5, 2.2), (6.5, 9.6), (-6.5, 12.0)]:
    marker('LUZ_LJ2_ROXO', (x, y, 3.2))
marker('LUZ_LJ2_AMARELO', (PCX, PCY - 1.6, FL + .6))
marker('LUZ_LJ2_AMARELO', (CX0 - .6, (CY0 + CY1) / 2, .7))
marker('LUZ_LJ2_AMARELO', ((RX0 + RX1) / 2, (RY0 + RY1) / 2, .6))
LIGHTS = []
for k, (x, y) in enumerate([(-2.0, PCY - 2.0), (2.0, PCY - 2.0), (0, PCY + 2.2)]):
    LIGHTS.append(('LUZ_LJ2_DESTAQUE_%d' % k, (x, y, CEIL - .35), (PCX + x * .15, PCY, FL + 1.0)))
for k in range(6):
    yy = 1.4 + k * 2.4
    LIGHTS.append(('LUZ_LJ2_SPOT_E%d' % k, (-6.6, yy, CEIL - .25), (-9.3, yy + .2, 2.2)))
for name, loc, aim in LIGHTS:
    spot_fixture(name.replace('LUZ_', 'Spot '), loc, aim)
    marker(name, loc)
    marker(name.replace('LUZ_', 'ALVO_'), aim)
marker('SONDA_LJ2', (0, 8.0, 2.4))
marker('PORTA_LJ2', (.1, -1.6, .05), PI)
marker('INTERACT_LJ2', (4.7, 9.6, .05))
marker('NPC_LJ2', (6.85, 9.6, .05), -PI / 2)
marker('SPAWN_SAIDA_LJ2', (.1, -2.4, .05))

# =================================================================== MUNDO, CÂMERAS, SALVAR, EXPORTAR
bpy.context.view_layer.update()
for o in list(ROOT.all_objects):
    if o.parent is None:
        o.matrix_basis = WORLD @ o.matrix_basis
bpy.context.view_layer.update()

def camera(name, loc, aim, lens):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_start = .05
    cam = bpy.data.objects.new(name, cd)
    cam.location = loc
    d = Vector(aim) - Vector(loc)
    cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
    link(cam, COLS['13_LUZES_BLENDER'])
    return cam

def wv(x, y, z):
    return tuple(WORLD @ Vector((x, y, z)))

CAMS = [
    camera('LJ2 Câmera 01 fachada', wv(1, -20, 3.2), wv(0, 4, 5.6), 24),
    camera('LJ2 Câmera 02 lateral esquerda', wv(17, -15, 3.5), wv(0, 6, 5.0), 24),
    camera('LJ2 Câmera 03 servico', wv(24, 9, 3.0), wv(W / 2, 8, 4.0), 24),
    camera('LJ2 Câmera 04 aerea', wv(-16, -18, 24), wv(0, 7, 2.0), 24),
    camera('LJ2 Câmera 05 entrada', wv(.1, .9, 1.7), wv(0, 15, 2.0), 18),
    camera('LJ2 Câmera 06 fundo para porta', wv(-1, 15.0, 2.2), wv(1, 0, 1.6), 18),
    camera('LJ2 Câmera 07 balcao', wv(-6, 2.0, 2.6), wv(7, 10, 1.6), 18),
]
bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND), copy=True)
print('LJ2 SALVO', OUT_BLEND)

if RENDER_DIR:
    RENDER_DIR.mkdir(parents=True, exist_ok=True)
    r = scene.render
    r.engine = 'BLENDER_WORKBENCH'
    sh = scene.display.shading
    sh.light = 'STUDIO'
    sh.color_type = 'MATERIAL'
    sh.show_shadows = True
    sh.show_cavity = True
    r.resolution_x, r.resolution_y, r.resolution_percentage = 1280, 720, 100
    r.image_settings.file_format = 'PNG'
    for cam in CAMS:
        scene.camera = cam
        r.filepath = str(RENDER_DIR / ('blender_' + cam.name.replace('LJ2 Câmera ', '').replace(' ', '_') + '.png'))
        bpy.ops.render.render(write_still=True)
        print('LJ2 RENDER', r.filepath)

if '--no-export' not in argv:
    deps = bpy.context.evaluated_depsgraph_get()
    exp_col = bpy.data.collections.new('LJ2_EXPORT')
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
        ome = bpy.data.meshes.new('LJ2_' + key)
        bm.to_mesh(ome)
        bm.free()
        for mm in mats:
            ome.materials.append(mm)
        ob = bpy.data.objects.new('LJ2_' + key, ome)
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
    print('LJ2 GLB', OUT_GLB, 'MALHAS', len([o for o in exported if o.type == 'MESH']), 'TRIANGULOS', total)
