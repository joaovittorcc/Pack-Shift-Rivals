"""PACK SHIFT RIVALS | Cidade V3 — Blender 4.x / 5.x
Blender > Scripting > Open > Run Script. Execute em cena vazia ou cópia.
Gera um bairro modular original, sem downloads, e salva um .blend opcionalmente.
Unidades em metros; Z para cima (Blender). Exportar por coleção em glTF/GLB.
"""
import bpy
import math
import random
from mathutils import Vector
from pathlib import Path

# ========================== CONFIGURAÇÃO ==========================
SEED = 88
AUTO_SAVE = True
OUTPUT_BLEND = r'c:\Users\Evojota\dev\Godot\Pack Shift Rivals\assets\blender\PackShiftRivals_Cidade_V3.blend'
CLEAR_SCENE = True   # ATENÇÃO: limpa os objetos da cena atual
MAKE_INTERIORS = True
MAKE_TRAFFIC_CARS = True
MAKE_PREVIEW_LIGHTS = True
NIGHT_PREVIEW = False  # True: visual noturno
EXPORT_GLB = True     # False: somente BLEND e JSON
USE_CYCLES_PREVIEW = False
rng = random.Random(SEED)
PI = math.pi

if CLEAR_SCENE:
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for c in list(bpy.context.scene.collection.children):
        if c.name.startswith('PSR_') or (not c.objects and not c.children):
            bpy.data.collections.remove(c)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1.0

root = bpy.data.collections.new('PSR_CIDADE_V3')
scene.collection.children.link(root)
def collection(name, parent=root):
    c = bpy.data.collections.new(name); parent.children.link(c); return c
C = {k: collection('PSR_'+k) for k in ['00_TERRENO','01_VIAS','02_CALCADAS','03_PRACA','04_CASA','05_MINIBOX','06_TURBO_PRO','07_BOUTIQUE','08_BAR_ROTA_88','09_POSTO','10_EDIFICIOS','11_MOBILIARIO','12_VEICULOS','13_MARCADORES','14_CAMERAS_LUZES']}

# ============================ MATERIAIS ============================
def material(name, color, rough=.75, metal=0, alpha=1, emission=0):
    m=bpy.data.materials.new('PSR | '+name); m.diffuse_color=(*color,alpha); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal
    p.inputs['Alpha'].default_value=alpha
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1); p.inputs['Emission Strength'].default_value=emission
    if alpha<1 and hasattr(m,'surface_render_method'): m.surface_render_method='DITHERED'
    elif alpha<1 and hasattr(m,'blend_method'): m.blend_method='BLEND'
    return m
palette={
'asphalt':(.115,.128,.143),'asphalt2':(.15,.16,.17),'concrete':(.48,.49,.47),'curb':(.70,.70,.65),
'paver':(.57,.54,.49),'paver2':(.42,.46,.48),'grass':(.20,.35,.15),'grass2':(.27,.43,.19),'soil':(.20,.13,.075),
'white':(.91,.91,.84),'yellow':(.94,.67,.10),'red':(.58,.06,.045),'blue':(.075,.24,.48),'teal':(.06,.39,.39),
'cream':(.82,.72,.56),'sand':(.58,.47,.34),'brick':(.40,.17,.105),'rust':(.54,.23,.13),'sage':(.30,.42,.35),
'slate':(.30,.35,.40),'ivory':(.78,.77,.68),'purple':(.30,.20,.40),'charcoal':(.075,.09,.105),
'roof':(.20,.22,.24),'wood':(.38,.21,.105),'woodlight':(.56,.35,.18),'steel':(.31,.35,.37),
'black':(.025,.032,.038),'leaf':(.12,.30,.11),'leaf2':(.26,.46,.10),'leaf3':(.36,.50,.19),
'flower':(.78,.20,.12),'flower2':(.84,.63,.14),'water':(.045,.40,.50),'rubber':(.035,.038,.04),
'orange':(.92,.32,.055),'awning':(.63,.095,.055),'interior':(.63,.58,.50),'tile':(.35,.38,.38),
'window':(.13,.25,.33),'window2':(.25,.38,.44),'window3':(.49,.44,.29), 'lamp':(.96,.84,.57),
}
M={k: material(k,v,.25 if k.startswith('window') or k=='water' else .76,.48 if k=='steel' else 0,emission=.35 if k=='lamp' else 0) for k,v in palette.items()}
M['terracotta']=material('Telha terracota',(.58,.16,.07),.64)
M['terracotta_light']=material('Telha terracota clara',(.68,.23,.10),.68)
M['warm_glow']=material('LED quente',(.98,.73,.36),.34,emission=3.0)
M['cyan_glow']=material('Scanner LED',(.06,.65,.95),.28,emission=2.5)
M['glass']=material('Vidro vitrine',(.34,.58,.65),.16,alpha=.27)
M['chrome']=material('Metal cromado',(.62,.65,.67),.24,.8)
M['lightred']=material('Lanterna vermelha',(.9,.045,.025),.3,emission=.65)
M['screen']=material('Tela PC',(.08,.35,.58),.25,emission=.4)

# ===================== GEOMETRIA / INSTANCIAMENTO ==================
# Malhas compartilhadas por dimensão e material: edição independente por objeto;
# para alterar vértices de só uma cópia, Object > Relations > Make Single User.
cache={}
def mesh_data(key, verts, faces, mat):
    if key in cache: return cache[key]
    me=bpy.data.meshes.new('PSR_mesh_'+str(len(cache))); me.from_pydata(verts,[],faces); me.update()
    if mat: me.materials.append(M[mat])
    cache[key]=me; return me

def obj(name, data, loc, col, parent=None, rot=(0,0,0)):
    o=bpy.data.objects.new(name,data); col.objects.link(o)
    if parent: o.parent=parent
    o.location=loc; o.rotation_euler=rot; return o

def box(name, loc, dims, mat, col, parent=None, bevel=0, rot=0):
    dx,dy,dz=[round(float(t),4)/2 for t in dims]
    assert min(dx,dy,dz)>0, (name,dims)
    key=('box',dx,dy,dz,mat)
    v=[(-dx,-dy,-dz),(dx,-dy,-dz),(dx,dy,-dz),(-dx,dy,-dz),(-dx,-dy,dz),(dx,-dy,dz),(dx,dy,dz),(-dx,dy,dz)]
    f=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    o=obj(name,mesh_data(key,v,f,mat),loc,col,parent,(0,0,rot))
    if bevel:
        mod=o.modifiers.new('Micro chanfro','BEVEL'); mod.width=min(bevel,dx*.4,dy*.4,dz*.4); mod.segments=2
    return o

def cyl(name,loc,r,depth,mat,col,parent=None,n=12,rot=(0,0,0),r_top=None):
    r2=r if r_top is None else r_top; key=('cyl',round(r,4),round(r2,4),round(depth,4),n,mat)
    v=[(rad*math.cos(i*2*PI/n),rad*math.sin(i*2*PI/n),z) for rad,z in [(r,-depth/2),(r2,depth/2)] for i in range(n)]
    f=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return obj(name,mesh_data(key,v,f,mat),loc,col,parent,rot)

def ellipsoid(name,loc,scale,mat,col,parent=None):
    # UV simples, com polos únicos; copa estilizada facetada.
    n=10; rings=5; key=('sphere',mat)
    if key not in cache:
        v=[(0,0,-1)]
        for j in range(1,rings):
            t=-PI/2+PI*j/rings
            v.extend([(math.cos(t)*math.cos(i*2*PI/n),math.cos(t)*math.sin(i*2*PI/n),math.sin(t)) for i in range(n)])
        v.append((0,0,1)); f=[]
        for i in range(n): f.append((0,1+(i+1)%n,1+i))
        for j in range(rings-2):
            a=1+j*n; b=a+n
            for i in range(n): f.append((a+i,a+(i+1)%n,b+(i+1)%n,b+i))
        a=1+(rings-2)*n
        for i in range(n): f.append((a+i,a+(i+1)%n,len(v)-1))
        mesh_data(key,v,f,mat)
    o=obj(name,cache[key],loc,col,parent); o.scale=scale; return o

def empty(name,loc,col,parent=None,yaw=0,display='PLAIN_AXES',size=.6):
    o=obj(name,None,loc,col,parent,(0,0,yaw)); o.empty_display_type=display; o.empty_display_size=size; return o

def sign(name,text,loc,size,mat,col,parent=None,rot=(PI/2,0,0)):
    # Fonte em objeto próprio; converter em mesh antes da exportação glTF.
    cu=bpy.data.curves.new(name,'FONT'); cu.body=text; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.size=size; cu.extrude=.008; cu.materials.append(M[mat])
    return obj(name,cu,loc,col,parent,rot)

def polyline(name, points, col, cyclic=False):
    cu=bpy.data.curves.new(name,'CURVE'); cu.dimensions='3D'; sp=cu.splines.new('POLY'); sp.points.add(len(points)-1)
    for p,co in zip(sp.points,points): p.co=(*co,1)
    sp.use_cyclic_u=cyclic
    return obj(name,cu,(0,0,0),col)

def beam(name,a,b,r,mat,col,parent=None):
    va,vb=Vector(a),Vector(b); d=vb-va
    o=cyl(name,tuple((va+vb)/2),r,d.length,mat,col,parent,n=8)
    o.rotation_euler=d.to_track_quat('Z','Y').to_euler(); return o

# ========================== MALHA URBANA ==========================
# 240x240 = 57.600 m². V1 = 180x160 = 28.800 m².
# 9 quarteirões; praça central, avenida no eixo Y=-40.
GRID=[-104,-40,40,104]
XW={-104:10.,-40:11.,40:11.,104:10.}
YW={-104:10.,-40:18.4,40:11.,104:10.}
AV=-40
box('Terreno 240 x 240',(0,0,-.32),(240,240,.64),'grass',C['00_TERRENO'])
# Horizontal contínua e vertical segmentada: sem sobreposição de faces nos cruzamentos.
for y in GRID:
    w=YW[y]; box(f'Via horizontal {y}',(0,y,.035),(218,w,.07),'asphalt',C['01_VIAS'])
for x in GRID:
    w=XW[x]
    for j in range(3):
        a=GRID[j]+YW[GRID[j]]/2; b=GRID[j+1]-YW[GRID[j+1]]/2
        box(f'Via vertical {x} setor {j}',(x,(a+b)/2,.035),(w,b-a,.07),'asphalt',C['01_VIAS'])
# Quadras: passeio contínuo elevado, lote central independente. 3,2 m nas laterais.
BLOCKS={}
for j in range(3):
    for i in range(3):
        l=GRID[i]+XW[GRID[i]]/2; r=GRID[i+1]-XW[GRID[i+1]]/2
        b=GRID[j]+YW[GRID[j]]/2; t=GRID[j+1]-YW[GRID[j+1]]/2
        name=f'Q{j+1}{i+1}'; BLOCKS[(i,j)]=(l,r,b,t)
        box(name+' passeio e meio-fio',((l+r)/2,(b+t)/2,.105),(r-l,t-b,.21),'curb',C['02_CALCADAS'],bevel=.055)
        box(name+' piso passeio',((l+r)/2,(b+t)/2,.225),(r-l-.24,t-b-.24,.03),'concrete',C['02_CALCADAS'])
        box(name+' lote',((l+r)/2,(b+t)/2,.255),(r-l-6.4,t-b-6.4,.03),'paver' if (i,j)!=(1,1) else 'grass2',C['02_CALCADAS'])
        # Juntas de passeio (linhas finas, sem cortar a calçada).
        for q in range(1,int((r-l)/4)):
            x=l+q*4
            for yy in (b+1.6,t-1.6): box(name+' junta',(x,yy,.244),(.035,3.0,.009),'paver2',C['02_CALCADAS'])
        for q in range(1,int((t-b)/4)):
            y=b+q*4
            for xx in (l+1.6,r-1.6): box(name+' junta',(xx,y,.244),(3.,.035,.009),'paver2',C['02_CALCADAS'])
# Demarcação: pares de faixas de 3.2m por sentido, 2.6m de estacionamento de cada lado.
def roadmark(name,x,y,dx,dy,mat='white'):
    return box(name,(x,y,.079),(dx,dy,.013),mat,C['01_VIAS'])
for y in GRID:
    w=YW[y]
    for i in range(3):
        a=GRID[i]+XW[GRID[i]]/2+4; b=GRID[i+1]-XW[GRID[i+1]]/2-4
        if y==AV:
            for off in (-.12,.12): roadmark('Dupla amarela avenida',(a+b)/2,y+off,b-a,.095,'yellow')
            for off in (-6.4,6.4): roadmark('Limite estacionamento',(a+b)/2,y+off,b-a,.12)
            for off in (-3.2,3.2):
                p=a+2
                while p+2<b: roadmark('Tracejado faixa',p,y+off,2.8,.115); p+=6
            for side in (-1,1):
                p=a+2
                while p<b-1:
                    roadmark('Vaga estacionamento',p,y+side*7.8,.11,2.6); p+=5.6
        else:
            p=a+2
            while p+2<b: roadmark('Eixo rua',p,y,2.6,.13,'yellow'); p+=6
        # Faixas de pedestres antes de cruzamentos, completas de meio-fio a meio-fio.
        for xx in (a-2,b+2):
            for k in range(int((w-.6)/.8)):
                yy=y-w/2+.6+k*.8
                roadmark('Zebra horizontal',xx,yy,2.2,.42)
for x in GRID:
    for j in range(3):
        a=GRID[j]+YW[GRID[j]]/2+4; b=GRID[j+1]-YW[GRID[j+1]]/2-4
        p=a+2
        while p+2<b: roadmark('Eixo rua vertical',x,p,.13,2.6,'yellow'); p+=6
        for yy in (a-2,b+2):
            for k in range(int((XW[x]-.6)/.8)):
                xx=x-XW[x]/2+.6+k*.8
                roadmark('Zebra vertical',xx,yy,.42,2.2)
# Piso tátil junto a cruzamentos internos. Rebaixamentos de colisão ficam para a Godot.
for x in GRID[1:-1]:
    for y in GRID[1:-1]:
        for sx in (-1,1):
            for sy in (-1,1):
                xx=x+sx*(XW[x]/2+1.0); yy=y+sy*(YW[y]/2+1.0)
                box('Piso tátil cruzamento',(xx,yy,.255),(1.2,1.2,.04),'yellow',C['02_CALCADAS'])

# ======================== EDIFÍCIOS MODULARES =====================
# Todas as fachadas voltadas localmente para -Y. Cada edifício tem raiz editável.
Z=.27

def window(name,u,v,z,w,h,side,col,p,balcony=False,lit=False):
    # Coordenadas locais a uma fachada; quatro orientações.
    def tr(x,y):
        if side==0: return x,y
        if side==1: return -y,x
        if side==2: return -x,-y
        return y,-x
    def part(n,x,y,zz,dims,mat):
        xx,yy=tr(x,y); return box(name+n,(xx,yy,zz),dims,mat,col,p,rot=side*PI/2)
    part(' moldura',u,v-.04,z,(w+.18,.12,h+.17),'charcoal')
    part(' vidro',u,v-.115,z,(w,.045,h),'window3' if lit else rng.choice(['window','window2']))
    part(' divisória',u,v-.15,z,(.07,.045,h),'steel')
    part(' peitoril',u,v-.18,z-h/2-.09,(w+.32,.31,.12),'ivory')
    if balcony:
        part(' laje varanda',u,v-.64,z-h/2-.16,(w+.85,1.40,.19),'concrete')
        part(' guarda-corpo',u,v-1.22,z-h/2+.38,(w+.75,.07,.82),'charcoal')
        part(' corrimão',u,v-1.26,z-h/2+.82,(w+.85,.12,.10),'steel')
        for off in (-(w+.6)/2,(w+.6)/2): part(' lateral varanda',u+off,v-.68,z-h/2+.38,(.065,1.1,.82),'charcoal')


def building(name,x,y,w,d,floors,facade,style='modern',yaw=0,col=None,public=None):
    col=col or collection(name,C['10_EDIFICIOS']); p=empty(name+' | RAIZ',(x,y,Z),col,yaw=yaw)
    p['tipo']='edificio'; p['andares']=floors; p['interativo']=bool(public)
    ground=3.8 if public else 3.45; story=3.1; h=ground+(floors-1)*story
    def b(n,loc,dims,m,bevel=0,rot=0): return box(name+' | '+n,loc,dims,m,col,p,bevel,rot)
    b('Fundação',(0,0,-.02),(w+.18,d+.18,.14),'concrete')
    if public:
        # Térreo com interior físico aberto, paredes independentes e vão real da porta.
        wall=.24; entrance=2.2; front=-d/2
        b('Piso interno',(0,0,.025),(w-.12,d-.12,.10),'tile' if public!='house' else 'woodlight')
        b('Parede fundos',(0,d/2-wall/2,ground/2),(w,wall,ground),facade)
        for s in (-1,1):
            b('Parede lateral',(s*(w/2-wall/2),0,ground/2),(wall,d,ground),facade)
            span=(w-entrance)/2; cx=s*(entrance/2+span/2)
            b('Soleira vitrine',(cx,front+.12,.37),(span,.26,.74),facade)
            b('Bandeira superior',(cx,front+.12,ground-.42),(span,.28,.84),facade)
            b('Vidro vitrine',(cx,front+.07,1.77),(span-.22,.07,2.06),'glass')
            for j in range(4):
                xx=cx-span/2+j*span/3
                b('Montante vitrine',(xx,front-.015,1.76),(.10,.12,2.15),'charcoal')
        b('Verga porta',(0,front+.12,ground-.52),(entrance,.28,1.04),facade)
        for s in (-1,1): b('Batente porta',(s*entrance/2,front-.04,1.39),(.12,.19,2.78),'charcoal')
        b('Marquise',(0,front-.7,3.14),(w+.45,1.45,.20),'charcoal',.045)
        accent={'house':'sage','mini':'yellow','turbo':'blue','boutique':'purple','bar':'rust'}[public]
        b('Painel marca',(0,front-.22,3.50),(w-.6,.27,.67),accent,.045)
        names={'house':'RESIDENCIA','mini':'MINIBOX','turbo':'GARAGEM TURBO PRO','boutique':'BOUTIQUE COLECIONADOR','bar':'BAR ROTA 88'}
        txt=names[public]; sign(name+' Letreiro',txt,(0,front-.39,3.51),min(.48,(w-1)/max(len(txt)*.62,1)),'charcoal' if public=='mini' else 'white',col,p)
        empty('PORTA_INTERACAO_'+name,(0,front-.9,.05),C['13_MARCADORES'],p,size=.7)
        if floors>1: b('Corpo andares superiores',(0,0,ground+(h-ground)/2),(w,d,h-ground),facade,.045)
        b('Laje teto térreo',(0,0,ground-.05),(w,d,.18),'interior')
    else:
        b('Corpo',(0,0,h/2),(w,d,h),facade,.075)
        b('Rodapé pedra',(0,0,.40),(w+.12,d+.12,.80),'sand' if style=='classic' else 'charcoal')
    # Faixas entre andares, janelas em quatro faces; arquitetura varia por estilo.
    for floor in range(floors):
        if floor==0 and public: continue
        z=ground/2 if floor==0 else ground+(floor-.5)*story
        for side in range(4):
            width,dep=(w,d) if side%2==0 else (d,w)
            n=max(2,int(width/(2.75 if style!='tower' else 2.3)))
            for k in range(n):
                u=-width/2+(k+.5)*width/n
                window(name+f' F{floor+1} L{side} J{k}',u,-dep/2,z,min(1.45,width/n-.4),1.64 if style=='tower' else 1.38,side,col,p,balcony=(style=='residential' and floor>0 and side in (0,2) and k%2==0),lit=rng.random()<.09)
        if floor>0 and style in ('classic','residential'):
            b('Friso horizontal',(0,0,ground+(floor-1)*story),(w+.22,d+.22,.15),'ivory' if style=='classic' else 'sand')
    if style in ('tower','modern'):
        for sx in (-1,1):
            for sy in (-1,1): b('Pilar vertical',(sx*(w/2-.16),sy*(d/2-.16),h/2),(.42,.42,h),'steel' if style=='tower' else 'ivory')
    if not public:
        b('Porta hall',(0,-d/2-.10,1.25),(1.65,.16,2.5),'charcoal')
        b('Vidro hall',(0,-d/2-.20,1.43),(1.30,.06,1.72),'window2')
        b('Marquise hall',(0,-d/2-.60,2.76),(2.9,1.45,.20),'roof')
    b('Laje cobertura',(0,0,h+.10),(w+.38,d+.38,.24),'roof',.06)
    for s in (-1,1):
        b('Platibanda X',(0,s*(d/2),h+.47),(w+.38,.23,.65),facade)
        b('Platibanda Y',(s*(w/2),0,h+.47),(.23,d,.65),facade)
    if floors>=2:
        b('Casa máquinas',(w*.22,d*.15,h+.90),(2.8,2.6,1.6),'roof',.06)
        for j in range(2):
            b('Ar condicionado rooftop',(-w*.24+j*1.35,d*.2,h+.47),(1.1,.85,.64),'steel')
            cyl(name+' ventoinha',(-w*.24+j*1.35,d*.2,h+.805),.30,.05,'charcoal',col,p)
    if floors>=5:
        cyl(name+' antena',(w*.22,d*.15,h+3.1),.055,3.2,'steel',col,p)
    if public and MAKE_INTERIORS: interior(public,name,w,d,col,p)
    return p


def interior(kind,name,w,d,col,p):
    def b(n,l,s,m,bevel=0): return box(name+' interior '+n,l,s,m,col,p,bevel)
    def marker(n,l): return empty(n,l,C['13_MARCADORES'],p,size=.45)
    if kind=='house':
        b('mesa PC',(-w*.22,d*.20,.80),(3.0,1.1,.14),'woodlight',.04)
        for xx in (-w*.22-1.32,-w*.22+1.32): b('pé mesa',(xx,d*.20,.40),(.12,.85,.80),'charcoal')
        b('monitor',(-w*.22,d*.20+.33,1.34),(1.2,.16,.70),'black',.05)
        b('tela',(-w*.22,d*.20+.235,1.34),(1.10,.025,.60),'screen')
        b('teclado',(-w*.22,d*.20-.25,.90),(.74,.28,.06),'charcoal')
        b('scanner',(-w*.22+1.0,d*.20,.99),(.82,.75,.24),'steel',.045)
        b('scanner vidro',(-w*.22+1.0,d*.20,1.12),(.64,.57,.035),'screen')
        marker('INTERACT_PC',(-w*.22,d*.20-1,.05)); marker('INTERACT_SCANNER',(-w*.22+1,d*.20-1,.05))
        for j in range(5): b('prateleira coleção',(w/2-.55,1.0,.30+j*.50),(.74,4.6,.10),'woodlight')
        for yy in (-1.32,3.32): b('lateral estante',(w/2-.55,yy,1.45),(.74,.12,2.6),'wood')
        marker('ESTANTE_COLECAO',(w/2-1.2,1,.05))
        b('cama',(w*.24,d*.25,.38),(2.0,2.8,.62),'wood',.04); b('colchão',(w*.24,d*.25,.76),(1.92,2.7,.26),'ivory',.05); b('coberta',(w*.24,d*.25-.48,.92),(1.92,1.65,.10),'blue',.04)
        marker('SPAWN_JOGADOR',(0,-d/2+2,.05))
    elif kind=='bar':
        b('balcão',(0,d/2-1.8,.58),(w*.75,1.05,1.16),'wood'); b('tampo',(0,d/2-1.8,1.2),(w*.77,1.23,.15),'woodlight',.04)
        for j in range(4):
            xx=-w*.30+j*w*.20; cyl('Banco bar',(xx,d/2-3,.39),.12,.78,'steel',col,p); cyl('Assento',(xx,d/2-3,.82),.33,.13,'red',col,p)
        for j in (-1,0,1):
            xx=j*w*.27; cyl('Mesa bar',(xx,-d*.15,.44),.15,.88,'charcoal',col,p); cyl('Tampo mesa',(xx,-d*.15,.90),.65,.10,'woodlight',col,p)
            for sx in (-1,1): cyl('Assento bar',(xx+sx*.95,-d*.15,.43),.31,.15,'wood',col,p)
            marker('RIVAL_BAR_'+str(j+2),(xx,-d*.15-1.3,.05))
    else:
        b('balcão caixa',(w*.25,d/2-1.5,.55),(3.0,.95,1.1),'wood' if kind=='boutique' else 'charcoal'); b('tampo caixa',(w*.25,d/2-1.5,1.14),(3.15,1.12,.12),'ivory')
        b('terminal caixa',(w*.25,d/2-1.5,1.38),(.48,.30,.35),'black',.03)
        marker('NPC_BALCAO_'+name,(w*.25,d/2-.65,.05)); marker('INTERACT_LOJA_'+name,(w*.25,d/2-2.4,.05))
        for sx in (-1,1):
            for j in range(3):
                yy=-d*.25+j*d*.23; xx=sx*w*.32
                for k in range(4): b('prateleira',(xx,yy,.35+k*.48),(.65,2.0,.09),'woodlight' if kind=='boutique' else 'steel')
                for dy in (-.98,.98): b('montante',(xx,yy+dy,1.0),(.65,.08,1.9),'charcoal')
                for k in range(3):
                    for t in range(3): b('caixa produto',(xx,yy-.62+t*.62,.53+k*.48),(.35,.42,.25),rng.choice(['yellow','blue','red','purple','teal']),.02)
    for xx in (-w*.25,w*.25): b('luz teto',(xx,0,3.64),(2.1,.30,.08),'lamp')

def hero_house(name,x,y,w,d,f,mat,style,yaw,col):
    """Casa distinta, com garagem jogável e módulos substituíveis."""
    p=empty(name+' | RAIZ',(x,y,Z),col,yaw=yaw)
    p['tipo']='casa_jogador'; p['andares']=2; p['interativo']=True
    facade=collection('CASA | Fachada e estrutura',col)
    garage=collection('CASA | Garagem colecionador',col)
    living=collection('CASA | Sala e cozinha',col)
    upper=collection('CASA | Quarto e banheiro',col)
    garden=collection('CASA | Jardim',col)
    markers=C['13_MARCADORES']
    def b(n,l,s,m,bevel=0,rot=0,c=facade): return box('Casa | '+n,l,s,m,c,p,bevel,rot)
    def g(n,l,s,m,bevel=0,rot=0): return b(n,l,s,m,bevel,rot,garage)
    def l(n,loc,s,m,bevel=0,rot=0): return b(n,loc,s,m,bevel,rot,living)
    def u(n,loc,s,m,bevel=0,rot=0): return b(n,loc,s,m,bevel,rot,upper)
    def j(n,loc,s,m,bevel=0,rot=0): return b(n,loc,s,m,bevel,rot,garden)
    def marker(n,loc): return empty(n,loc,markers,p,size=.35)
    # Local -Y points to the avenue; all dimensions are metres.
    # Garage x=-7..-1.4, main house x=-1.4..7, both y=-3.5..6.5.
    H=3.15; floor2=3.32; top=6.30
    b('Fundação',(0,1.5,-.035),(14.1,10.1,.11),'concrete')
    g('Piso garagem',(-4.2,1.5,.045),(5.6,10,.09),'tile')
    l('Piso térreo',(2.8,1.5,.045),(8.4,10,.09),'woodlight')
    # Exterior walls with physical openings for doors/windows.
    for xx in (-6.9,6.9): b('Parede lateral térreo',(xx,1.5,H/2),(.2,10,H),'cream')
    b('Parede fundos térreo',(0,6.4,H/2),(14,.2,H),'cream')
    # Garage front: open passage, segmented door separately parented for animation.
    for xx in (-6.65,-1.75): b('Pilar garagem',(xx,-3.4,H/2),(.7,.24,H),'cream',.03)
    b('Verga garagem',(-4.2,-3.4,2.92),(5.6,.25,.46),'cream')
    door=empty('GARAGE_DOOR_ROOT',(-4.2,-3.51,2.78),garage,p)
    for i in range(10): box('Portão garagem painel',(0,0,-(i+.5)*.265),(4.2,.12,.255),'charcoal',garage,door,.018)
    # Preview open by default: door lifted over the entrance (separate editable root).
    door['closed_z']=2.79; door['open_z']=2.79
    # Better open-door representation: rotate slats into overhead position.
    door.location.z=2.79; door.rotation_euler.x=PI/2
    door['closed_rotation_x']=0.0; door['open_rotation_x']=PI/2
    # Main facade: door x=.0, picture window x=4.2.
    b('Parede fachada esquerda',(-1.0,-3.4,H/2),(.8,.2,H),'cream')
    b('Parede fachada central',(1.5,-3.4,H/2),(1.8,.2,H),'cream')
    b('Parede fachada direita',(6.5,-3.4,H/2),(1,.2,H),'cream')
    b('Verga entrada',(0,-3.4,2.80),(1.2,.2,.70),'cream')
    b('Soleira janela sala',(4.2,-3.4,.46),(3.6,.2,.92),'cream')
    b('Verga janela sala',(4.2,-3.4,2.79),(3.6,.2,.72),'cream')
    b('Vidro sala',(4.2,-3.4,1.85),(3.6,.06,1.86),'glass')
    for xx in (2.4,4.2,6): b('Montante sala',(xx,-3.51,1.85),(.09,.12,1.95),'charcoal')
    # Door is hinged inward, leaves clear opening.
    door2=empty('HOUSE_FRONT_DOOR_ROOT',(-.59,-3.32,.09),facade,p,yaw=PI/2)
    box('Porta madeira',(.55,0,1.13),(1.10,.10,2.26),'woodlight',facade,door2,.025)
    box('Maçaneta',(.93,-.08,1.1),(.12,.06,.18),'chrome',facade,door2,.01)
    # Partition garage/house with door opening at y=2.5.
    for a,z in [(-3.5,1.8),(3.2,6.5)]: b('Divisória garagem',(-1.4,(a+z)/2,H/2),(.2,z-a,H),'cream')
    b('Verga porta interna',(-1.4,2.5,2.75),(.2,1.4,.8),'cream')
    # Garage ceiling independent; roof over garage uses a shallow pitched shape.
    b('Teto garagem',(-4.2,1.5,H),(5.6,10,.15),'ivory')
    # Upper floor, stair hole x=4.8..6.6 and y=-2..3.8.
    for xx,yy,dx,dy in [(1.7,1.5,6.2,10),(5.9,-2.75,2.2,1.5),(5.9,5.15,2.2,2.7)]:
        b('Laje superior',(xx,yy,3.20),(dx,dy,.24),'concrete'); u('Piso superior',(xx,yy,3.34),(dx,dy,.04),'woodlight')
    # Stair treads rise toward +Y; accessible upper landing and handrail.
    for i in range(18):
        z=.09+(i+1)*(3.27/18); yy=-2.0+(i+.5)*.32
        l('Degrau %02d'%i,(5.8,yy,z/2),(1.55,.32,z),'woodlight',.015)
    beam('Corrimão escada',(4.95,-1.9,1.08),(4.95,3.75,4.3),.045,'steel',living,p)
    for i in range(0,18,3):
        z=.09+(i+1)*(3.27/18); yy=-2+(i+.5)*.32
        l('Montante escada',(4.96,yy,z+.45),(.07,.07,.9),'charcoal')
    # Upper external walls. Front bedroom window and balcony.
    hh=top-floor2; zz=(top+floor2)/2
    for xx in (-1.3,6.9): b('Parede lateral superior',(xx,1.5,zz),(.2,10,hh),'blue' if xx>0 else 'cream')
    b('Parede fundos superior',(2.8,6.4,zz),(8.4,.2,hh),'cream')
    for xx,dx in [(-.9,1.0),(2.35,1.0),(6.5,1.0)]: b('Fachada superior pilar',(xx,-3.4,zz),(dx,.2,hh),'blue' if xx>2 else 'cream')
    for xx,dx in [(.7,2.2),(4.4,3.1)]:
        b('Peitoril superior',(xx,-3.4,3.70),(dx,.2,.76),'cream'); b('Verga superior',(xx,-3.4,5.99),(dx,.2,.62),'blue' if xx>2 else 'cream')
        b('Janela superior',(xx,-3.4,4.85),(dx,.06,1.54),'glass'); b('Divisória superior',(xx,-3.51,4.85),(.08,.12,1.6),'charcoal')
    b('Sacada',(.8,-4.10,3.36),(3.8,1.45,.22),'ivory',.04)
    for xx in (-.95,.8,2.55): b('Sacada poste',(xx,-4.77,3.94),(.09,.09,1.02),'charcoal')
    for zz in (3.62,3.93,4.27): b('Sacada barra',(.8,-4.77,zz),(3.6,.07,.07),'steel')
    # Bathroom in back-left, with access from hall. Rest of upper floor bedroom.
    u('Parede banheiro frente',(.0,3.9,4.82),(2.5,.18,2.98),'cream')
    for yy,dy in [(4.2,.6),(6.0,.8)]: u('Parede banheiro lateral',(1.4,yy,4.82),(.18,dy,2.98),'cream')
    u('Verga banheiro',(1.4,5.1,5.93),(.18,1.2,.74),'cream')
    u('Piso banheiro',(0,5.15,3.37),(2.55,2.35,.04),'tile')
    u('Box ducha',(-.65,5.85,3.48),(1.1,1.05,.18),'ivory',.03); u('Vidro box',(-.65,5.30,4.40),(1.1,.05,1.8),'glass')
    u('Vaso base',(.64,5.92,3.66),(.45,.62,.58),'ivory',.07); u('Caixa descarga',(.64,6.15,3.98),(.48,.25,.48),'ivory',.04)
    u('Gabinete pia',(-.85,4.48,3.78),(.68,.56,.8),'blue',.04); u('Pia',(-.85,4.48,4.21),(.73,.60,.12),'ivory',.04)
    u('Espelho',(-.85,3.99,4.85),(.72,.06,.85),'chrome',.02)
    # Bedroom.
    u('Cama estrutura',(.3,.1,3.66),(2.05,2.55,.55),'wood',.05); u('Colchão',(.3,.1,4.00),(1.95,2.45,.25),'ivory',.07)
    u('Edredom',(.3,-.30,4.17),(1.98,1.65,.12),'blue',.04); u('Cabeceira',(.3,1.43,4.04),(2.12,.18,1.18),'woodlight',.04)
    for xx in (-.16,.76): u('Travesseiro',(xx,.96,4.18),(.72,.47,.17),'ivory',.06)
    u('Criado mudo',(1.8,1.0,3.65),(.65,.65,.60),'woodlight',.04); u('Abajur',(1.8,1.0,4.12),(.32,.32,.35),'lamp',.05)
    u('Armário',(3.6,5.65,4.47),(2.8,.9,2.18),'woodlight',.04)
    for xx in (2.69,3.6,4.51): u('Puxador armário',(xx,5.14,4.47),(.065,.09,.40),'steel',.01)
    u('Tapete quarto',(.3,-1.35,3.38),(2.7,1.0,.045),'blue',.02)
    # Guard rail at the upper stair opening.
    for yy in (-1.85,0,1.9,3.7): u('Guarda-corpo escada',(4.76,yy,3.88),(.09,.09,1.05),'charcoal')
    for zz in (3.65,4.34): u('Barra guarda-corpo',(4.76,.9,zz),(.09,5.6,.09),'steel')
    # Roofs: sloped panels with terracotta tile ridges, light geometric detailing.
    def roof(cx,cy,width,depth,base,rise):
        half=width/2+.35; slope=math.atan2(rise,half); sl=math.hypot(half,rise)
        for s in (-1,1):
            o=b('Telhado terracota',(cx+s*half/2,cy,base+rise/2),(sl,depth+.7,.18),'terracotta',.025); o.rotation_euler.y=s*slope
            for k in range(int((depth+.55)/.43)):
                yy=cy-(depth+.55)/2+(k+.5)*.43
                o=b('Ripa telha',(cx+s*half/2,yy,base+rise/2+.10),(sl,.12,.09),'terracotta_light',.025); o.rotation_euler.y=s*slope
        beam('Cumeeira',(cx,cy-depth/2-.35,base+rise+.12),(cx,cy+depth/2+.35,base+rise+.12),.13,'terracotta_light',facade,p)
        # triangular gable ends
        verts=[(-half,0,0),(half,0,0),(0,0,rise),(-half,.18,0),(half,.18,0),(0,.18,rise)]
        faces=[(0,2,1),(3,4,5),(0,1,4,3),(1,2,5,4),(2,0,3,5)]
        for yy in (cy-depth/2,cy+depth/2-.18): obj('Casa empena',mesh_data(('gable',half,rise),verts,faces,'cream'),(cx,yy,base),facade,p)
    roof(2.8,1.5,8.4,10,top,1.35); roof(-4.2,1.5,5.6,10,H+.05,.85)
    # Garage workspace: everything remains independent and replaceable.
    g('Bancada',(-4.2,5.65,.91),(4.7,1.0,.15),'woodlight',.04)
    for xx in (-6.02,-2.38): g('Gaveteiro',(xx,5.65,.45),(.82,.92,.85),'blue',.045)
    for xx in (-6.02,-2.38):
        for zz in (.25,.48,.71): g('Puxador gaveta',(xx,5.13,zz),(.52,.065,.06),'chrome',.01)
    g('Monitor',(-4.9,5.85,1.49),(1.1,.16,.72),'charcoal',.04); g('Tela PC',(-4.9,5.75,1.49),(1.0,.03,.62),'screen')
    g('Base monitor',(-4.9,5.85,1.03),(.45,.42,.09),'charcoal',.02); g('Teclado',(-4.9,5.35,1.02),(.68,.24,.05),'charcoal',.02)
    g('Mouse',(-4.40,5.35,1.03),(.13,.19,.07),'steel',.02)
    g('Scanner base',(-3.45,5.65,1.06),(1.25,.83,.20),'charcoal',.055)
    g('Scanner plataforma',(-3.45,5.65,1.18),(1.02,.64,.045),'cyan_glow',.01)
    g('Scanner topo',(-3.45,5.65,1.77),(1.25,.83,.14),'charcoal',.04)
    for xx in (-4.04,-2.86): g('Scanner coluna',(xx,5.65,1.46),(.09,.82,.60),'blue',.015)
    g('Scanner vidro fundo',(-3.45,6.02,1.46),(1.1,.04,.55),'glass')
    g('Cadeira assento',(-4.85,4.40,.55),(.65,.60,.15),'charcoal',.055); g('Cadeira encosto',(-4.85,4.13,.98),(.62,.15,.72),'blue',.055)
    cyl('Pé cadeira',(-4.85,4.40,.29),.10,.50,'steel',garage,p)
    for a in range(5): beam('Base cadeira',(-4.85,4.4,.12),(-4.85+.35*math.cos(a*2*PI/5),4.4+.35*math.sin(a*2*PI/5),.12),.045,'charcoal',garage,p)
    # Modular display with empty slots, not fake collected cars.
    for k in range(4):
        zz=1.95+k*.28; g('Prateleira coleção',(-4.2,6.12,zz),(4.65,.55,.07),'woodlight',.02)
        g('LED coleção',(-4.2,5.85,zz-.055),(4.5,.035,.035),'warm_glow')
        for i in range(6): marker('COLLECTION_SLOT_%02d'%(k*6+i+1),(-6.08+i*.75,6.05,zz+.05))
    for xx in (-6.55,-1.85): g('Lateral estante',(xx,6.1,2.35),(.09,.58,1.02),'charcoal')
    g('Prateleira troféus',(-4.2,6.09,3.0),(4.65,.52,.08),'woodlight')
    for i in range(5): marker('TROPHY_SLOT_%02d'%(i+1),(-5.9+i*.85,6.05,3.05))
    # Pack-opening station near left wall, aisle down the middle.
    g('Mesa pacotes',(-5.85,.1,.92),(1.75,2.25,.14),'woodlight',.04)
    for xx in (-6.55,-5.15):
        for yy in (-.82,1.02): g('Pé mesa pacotes',(xx,yy,.45),(.12,.12,.84),'charcoal')
    g('Tapete abertura',(-5.85,.1,1.0),(1.15,1.50,.025),'blue',.02)
    g('Armário ferramentas',(-6.53,2.65,.57),(.62,1.40,1.12),'red',.04)
    g('Painel ferramentas',(-6.78,2.65,1.70),(.08,1.65,.95),'wood',.025)
    for i in range(6): g('Ferramenta decorativa',(-6.70,2.05+i*.23,1.72),(.07,.085,.48),'steel',.02)
    # Clear expansion bay; paint markings flat on floor.
    for xx in (-4.0,-2.05): g('Limite expansão',(xx,-.65,.095),(.055,2.4,.012),'yellow')
    for yy in (-1.85,.55): g('Limite expansão',(-3.025,yy,.095),(1.95,.055,.012),'yellow')
    marker('GARAGE_UPGRADE_ANCHOR',(-3.025,-.65,.10)); marker('INTERACT_PC',(-4.9,4.75,.09)); marker('INTERACT_SCANNER',(-3.45,4.75,.09)); marker('INTERACT_PACK_OPEN',(-4.7,.1,.09)); marker('ESTANTE_COLECAO',(-4.2,4.9,.09)); marker('INTERACT_GARAGE_DOOR',(-4.2,-3.8,.09)); marker('SPAWN_JOGADOR',(-3.5,2.5,.09)); marker('PORTA_INTERACAO_CASA_JOGADOR',(0,-4.3,.09))
    # Living room & kitchen.
    l('Sofá base',(1.0,-1.15,.40),(2.5,.95,.65),'blue',.08); l('Sofá encosto',(1.0,-1.54,.88),(2.5,.20,.75),'blue',.07)
    for xx in (-.14,2.14): l('Braço sofá',(xx,-1.15,.76),(.22,.95,.35),'blue',.05)
    l('Mesa centro',(1.0,.12,.48),(1.15,.65,.10),'woodlight',.04)
    for xx in (.57,1.43):
        for yy in (-.1,.34): l('Pé mesa centro',(xx,yy,.24),(.08,.08,.42),'wood')
    l('Rack TV',(1.0,1.25,.38),(2.3,.46,.65),'woodlight',.04); l('TV',(1.0,1.25,1.11),(1.7,.12,.94),'charcoal',.04); l('Tela TV',(1.0,1.17,1.11),(1.58,.025,.82),'black')
    l('Tapete sala',(1.0,-.3,.10),(3.0,2.6,.025),'sand')
    l('Bancada cozinha',(3.1,5.9,.53),(3.7,.92,.98),'blue',.04); l('Tampo cozinha',(3.1,5.9,1.06),(3.8,1.0,.12),'ivory',.03)
    l('Armário aéreo',(3.1,6.05,2.2),(3.7,.65,.72),'blue',.03); l('Geladeira',(5.45,5.9,1.15),(.80,.95,2.2),'steel',.055)
    l('Mesa jantar',(2.9,3.5,.8),(1.45,1.0,.13),'woodlight',.04)
    for xx in (2.4,3.4):
        for yy in (3.15,3.85): l('Pé mesa jantar',(xx,yy,.4),(.10,.10,.72),'wood')
    for yy in (2.65,4.35): l('Cadeira jantar',(2.9,yy,.48),(.55,.55,.14),'woodlight',.04); l('Encosto cadeira',(2.9,yy+(.22 if yy>3 else -.22),.79),(.55,.10,.66),'wood')
    # Garden, recognizable blue/cream frontage, independent illuminated entry.
    j('Gramado frente',(0,-5.65,.035),(14.5,4.1,.07),'grass2')
    j('Entrada garagem',(-4.2,-5.65,.09),(5.0,4.1,.08),'concrete',.025)
    for i in range(4): j('Passo jardim',(0,-7.1+i*.95,.09),(1.35,.78,.10),'paver',.03)
    for xx in (2.1,3.4,4.7,6.0):
        ellipsoid('Casa arbusto',(xx,-5.0,.43),(.50,.42,.42),'leaf2',garden,p)
        for k in range(3): ellipsoid('Casa flor',(xx+.25*math.cos(k*2.1),-5+.25*math.sin(k*2.1),.77),(.11,.11,.09),'flower',garden,p)
    for xx in (-1.1,1.1): j('Balizador jardim',(xx,-6.5,.32),(.16,.16,.64),'charcoal',.025); j('Luz jardim',(xx,-6.5,.63),(.18,.18,.15),'warm_glow',.02)
    b('Luz entrada',(0,-3.7,2.68),(.45,.22,.15),'warm_glow',.025)
    for xx in (-5.6,-3.1): g('Luz teto garagem',(xx,1.5,3.05),(.55,2.6,.08),'warm_glow',.025)
    l('Luz sala',(2.7,0,3.05),(.65,.65,.10),'warm_glow',.03); u('Luz quarto',(2.2,0,6.16),(.65,.65,.1),'warm_glow',.03)
    return p


# ===================== IMPLANTAÇÃO DOS QUARTEIRÕES =================
# Coordenadas ajustadas para os lotes; alturas 2–9 andares. Cada entrada pública
# aponta para uma calçada/pátio, nunca para o interior de outro edifício.
landmarks=[]
def landmark(name,x,y,w,d,f,mat,style,yaw,key,kind):
    p=hero_house(name,x,y,w,d,f,mat,style,yaw,C[key]) if kind=='house' else building(name,x,y,w,d,f,mat,style,yaw,C[key],kind); landmarks.append((name,x,y,w,d,yaw)); return p
# Lado sul: casa (oeste), MiniBox (centro); bar na esquina sudeste.
landmark('CASA_JOGADOR',-83,-66,15,15,2,'cream','residential',PI,'04_CASA','house')
landmark('MINIBOX',-16,-65,20,15,2,'sand','modern',PI,'05_MINIBOX','mini')
landmark('BAR_ROTA_88',60,-66,18,15,2,'brick','classic',PI,'08_BAR_ROTA_88','bar')
# Lado oeste e leste da praça: lojas espalhadas.
landmark('TURBO_PRO',-60,12,20,16,3,'slate','modern',PI/2,'06_TURBO_PRO','turbo')
landmark('BOUTIQUE_COLECIONADOR',62,12,20,16,3,'ivory','classic',-PI/2,'07_BOUTIQUE','boutique')
# Demais edifícios, intencionalmente espaçados e de silhuetas diferentes.
B=[
('Residencial Pinheiros',-84,-87,17,15,5,'sage','residential',0),('Edificio Horizonte',-58,-84,18,20,7,'slate','tower',PI/2),
('Edificio Atlas',17,-82,22,19,8,'slate','tower',0),('Comercial Sul',-17,-87,21,14,4,'brick','classic',0),('Apartamentos Aurora',17,-64,20,13,4,'cream','residential',PI),
('Hotel Rota',84,-67,19,16,6,'sand','classic',PI),('Edificio Mirante',60,-88,18,15,7,'slate','modern',0),('Residencial Cedro',85,-88,18,15,4,'rust','residential',0),
('Comercial Oeste',-83,16,18,21,5,'brick','classic',PI/2),('Residencial Alameda',-61,-18,17,18,6,'sage','residential',0),('Torre Oeste',-85,-18,17,18,8,'slate','tower',0),
('Edificio Prisma',85,17,18,20,9,'slate','tower',-PI/2),('Galeria Central',62,-19,17,17,4,'cream','classic',0),('Residencial Parque',85,-18,17,18,5,'sage','residential',0),
('Residencial Norte',-82,60,18,17,5,'sand','residential',0),('Torre Pinhal',-58,83,18,21,7,'slate','tower',PI),('Edificio Brisa',-84,85,17,17,4,'ivory','classic',PI),('Galeria Norte',-58,60,17,17,3,'rust','modern',0),
('Centro Empresarial',-17,80,23,25,9,'slate','tower',PI),('Residencial Estacao',15,83,21,20,6,'sage','residential',PI),('Comercial Praca',-17,58.5,23,13,4,'brick','classic',0),('Edificio Sol',15,60,21,14,5,'cream','modern',0),
('Torre Leste',84,83,18,20,8,'slate','tower',PI),('Residencial Arvoredo',58,84,18,18,5,'sage','residential',PI),
]
for data in B: building(*data)

# ============================= POSTO ===============================
# Quarteirão nordeste: esquina da praça, pátio aberto ao sul e oeste.
c=C['09_POSTO']; p=empty('POSTO_OCTANE | RAIZ',(72,59,Z),c)
def pb(n,l,s,m,b=0): return box('Posto '+n,l,s,m,c,p,b)
pb('pátio concreto',(0,0,.015),(47,23,.04),'concrete')
pb('loja conveniência',(12,6,1.85),(13,10,3.7),'ivory',.06)
pb('vitrine',(12,.95,1.65),(9,.12,2.3),'window2'); pb('porta',(12,.82,1.30),(1.8,.12,2.6),'charcoal')
pb('letreiro loja',(12,.75,3.35),(12,.22,.60),'red'); sign('Posto letreiro','OCTANE MARKET',(12,.59,3.35),.43,'white',c,p)
for xx in (-17,-4):
    for yy in (-5,5): pb('pilar cobertura',(xx,yy,2.32),(.43,.43,4.64),'steel',.03)
pb('cobertura',(-10.5,0,4.85),(19,13,.48),'ivory',.06)
for yy in (-6.55,6.55): pb('faixa canopy',(-10.5,yy,4.84),(19,.16,.37),'red')
sign('OCTANE posto','OCTANE',(-10.5,-6.66,4.84),.37,'white',c,p)
for xx in (-14,-7):
    pb('ilha bomba',(xx,0,.13),(2.1,6.0,.26),'curb',.08)
    for yy in (-1.7,1.7):
        pb('bomba',(xx,yy,1.12),(.90,.72,1.75),'red',.08); pb('display',(xx,yy-.39,1.37),(.54,.07,.45),'screen'); pb('base',(xx,yy,.34),(1.04,.85,.18),'charcoal')
        beam('Mangueira bomba',(xx+.52,yy,1.58),(xx+.66,yy,.66),.04,'rubber',c,p); beam('Mangueira retorno',(xx+.66,yy,.66),(xx+.47,yy,1.03),.04,'rubber',c,p)
pb('totem',(-20,-8,2.7),(1.4,.55,5.4),'charcoal',.07); pb('topo totem',(-20,-8,5.0),(2.8,.65,.85),'red'); sign('Totem OCTANE','OCTANE',(-20,-8.38,5.0),.34,'white',c,p)
for k,txt in enumerate(['REGULAR','PREMIUM','DIESEL']): sign('Totem '+txt,txt,(-20,-8.32,4.0-k*.52),.23,'white',c,p)
empty('PONTO_POSTO',(0,-8,.05),C['13_MARCADORES'],p)

# ====================== PRAÇA / PARQUE CENTRAL ====================
c=C['03_PRACA']; p=empty('PRACA_CENTRAL | RAIZ',(0,0,Z),c)
def park(n,l,s,m,b=0,rot=0,col=c,parent=p): return box('Praça '+n,l,s,m,col,parent,b,rot)
# Área central ~69 x 65m. Eixos largos, fonte, jardim, evento e skate.
park('passeio principal',(0,0,.025),(65,5.8,.05),'paver'); park('eixo transversal',(0,0,.035),(6.0,61,.055),'paver')
park('esplanada evento',(0,-19,.055),(24,19,.09),'paver2',.07)
park('palco',(-1,-25,.42),(11,4.5,.82),'concrete',.10)
park('painel campeonato',(-1,-26.85,2.3),(10,.24,3.4),'blue',.07)
sign('Título campeonato','RIVALS CUP',(-1,-27.03,2.7),.68,'white',c,p)
sign('Título lado praça','RIVALS CUP',(-1,-26.66,2.7),.68,'white',c,p,rot=(PI/2,0,PI))
for k,h in enumerate((.45,.75,.30)):
    park('pódio '+str(k+1),(-3+k*2.0,-21,h/2),(1.8,1.6,h),'ivory',.045)
empty('PONTO_CAMPEONATO',(0,-15,.05),C['13_MARCADORES'],p)
# Fonte circular com anéis de pedra, água, pedestal e pequenos jatos.
for rr,zz,dd,m in [(5.45,.14,.28,'paver2'),(4.75,.40,.60,'concrete'),(4.43,.73,.08,'water'),(1.12,1.03,1.28,'ivory'),(1.85,1.73,.24,'concrete'),(1.64,1.87,.05,'water'),(.38,2.18,.60,'steel')]: cyl('Fonte '+m,(0,0,zz),rr,dd,m,c,p,n=48 if rr>2 else 24)
# Borda segmentada com pedra separada, sem tampar a superfície d'água.
for i in range(32):
    a=i*2*PI/32; park('borda fonte',(4.62*math.cos(a),4.62*math.sin(a),.83),(1.00,.38,.18),'ivory',.04,a+PI/2)
for i in range(8):
    a=i*2*PI/8; x=2.95*math.cos(a); y=2.95*math.sin(a)
    beam('Jato decorativo',(x,y,.79),(x*.62,y*.62,1.95),.045,'water',c,p)
# Caminhos diagonais da metade norte para a fonte.
for s in (-1,1): park('alameda diagonal',(s*17.5,15,.04),(31,2.7,.065),'paver',rot=s*PI/4)
# Skatepark a nordeste. Rampas feitas como malha de perfil extrudado.
park('skatepark piso',(19,17,.08),(24,22,.16),'concrete',.07)
def ramp(name,center,width,profile,mat='concrete'):
    v=[(x,y,z) for x in (-width/2,width/2) for y,z in profile]; n=len(profile)
    f=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
    return obj(name,mesh_data(('ramp',width,tuple(profile),mat),v,f,mat),center,c,p)
ramp('Skate quarter pipe norte',(19,24,.16),9,[(-4,0),(4,0),(4,3),(2.8,3),(2.1,2.2),(1.2,1.25),(0,.55),(-1.4,.18),(-4,.08)])
ramp('Skate bank sul',(19,10,.16),8,[(-3,0),(3,0),(3,.12),(-1.2,1.6),(-3,1.6)])
park('Skate funbox',(25,18,.48),(3.8,5,.78),'paver2',.05)
for yy in (14,20): cyl('Suporte corrimão skate',(13,yy,.48),.055,.80,'steel',c,p)
beam('Corrimão skate',(13,13.5,.91),(13,20.5,.91),.065,'steel',c,p)
park('Letreiro skate',(29,26,1.1),(4,.16,1.2),'charcoal'); sign('SKATE','SKATE',(29,25.89,1.1),.44,'white',c,p)
# Área de descanso noroeste com pérgola, mesas, canteiros.
park('pátio jardim',(-19,18,.05),(20,17,.08),'paver')
for x in (-26,-12):
    for y in (12,24): park('Pilar pérgola',(x,y,1.65),(.35,.35,3.3),'wood',.03)
for x in range(-26,-11,2): park('Viga pérgola',(x,18,3.30),(.22,13.0,.25),'wood')
for y in (12,24): park('Travessa pérgola',(-19,y,3.15),(15,.30,.38),'wood')
for x in (-23,-15):
    cyl('Mesa jardim',(x,18,.78),.85,.12,'woodlight',c,p); cyl('Pé mesa',(x,18,.39),.16,.78,'steel',c,p)
    for sy in (-1,1): park('Banco jardim',(x,18+sy*1.3,.48),(1.7,.42,.15),'woodlight',.04)
# ====================== MOBILIÁRIO E VEGETAÇÃO ====================
c=C['11_MOBILIARIO']
def tree(x,y,scale=1,col=c,parent=None,z=.25):
    n='Árvore'; h=3.0*scale
    cyl(n+' tronco',(x,y,z+h/2),.22*scale,h,'wood',col,parent,n=9,r_top=.15*scale)
    for i,(dx,dy,dz,r) in enumerate([(0,0,0,1.55),(.83,.16,-.45,1.08),(-.72,.20,-.38,1.14),(.1,-.72,-.35,1.05),(0,.15,.80,1.12)]):
        ellipsoid(n+' copa',(x+dx*scale,y+dy*scale,z+(3.55+dz)*scale),(r*scale,r*.88*scale,r*.87*scale),['leaf','leaf2','leaf2','leaf','leaf3'][i],col,parent)
def bench(x,y,yaw=0,col=c,parent=None,z=.25):
    p=empty('Banco | raiz',(x,y,z),col,parent,yaw)
    for xx in (-.77,.77): box('Banco perna',(xx,0,.24),(.16,.50,.48),'charcoal',col,p)
    for yy in (-.18,0,.18): box('Banco assento',(0,yy,.52),(2.0,.16,.10),'woodlight',col,p,.02)
    for zz in (.78,.99): box('Banco encosto',(0,.25,zz),(2.0,.09,.16),'woodlight',col,p,.02)
    for xx in (-.77,.77): box('Banco suporte',(xx,.25,.77),(.10,.12,.58),'charcoal',col,p)
def trash(x,y,z=.25):
    cyl('Lixeira urbana',(x,y,z+.5),.28,1.0,'charcoal',c,n=12); cyl('Tampa lixeira',(x,y,z+1.02),.32,.12,'steel',c,n=12)
def streetlight(x,y,yaw=0,z=.25):
    p=empty('Poste | raiz',(x,y,z),c,yaw=yaw)
    cyl('Base poste',(0,0,.20),.22,.40,'charcoal',c,p); cyl('Haste poste',(0,0,2.85),.095,5.7,'steel',c,p,n=10,r_top=.065)
    beam('Braço luminária',(0,0,5.45),(0,-1.25,5.85),.07,'steel',c,p); box('Cabeça luminária',(0,-1.25,5.84),(.42,.88,.16),'charcoal',c,p,.04); box('Lente luminária',(0,-1.25,5.73),(.32,.68,.06),'lamp',c,p)
# Árvores nos jardins da praça, preservando acessos e pista de skate.
for x,y in [(-29,-25),(-29,-18),(-29,-10),(-23,-8),(-14,-10),(14,-10),(23,-8),(29,-10),(29,-19),(29,-25),(-27,8),(-29,28),(-10,28),(-10,19),(9,29),(29,29),(0,28),(-15,-28),(15,-28)]:
    park('Canteiro',(x,y,.16),(3.8,3.8,.32),'curb',.08); park('Terra canteiro',(x,y,.33),(3.40,3.40,.04),'soil'); tree(x,y,rng.uniform(.86,1.20),C['03_PRACA'],p,.34)
    for k in range(4):
        a=k*PI/2; ellipsoid('Arbusto praça',(x+1.1*math.cos(a),y+1.1*math.sin(a),.62),(.38,.38,.33),'leaf2',C['03_PRACA'],p)
for x,y,a in [(-9,4,PI/2),(9,4,-PI/2),(-9,-4,PI/2),(9,-4,-PI/2),(-25,-13,PI/2),(25,-13,-PI/2),(-10,24,PI/2),(10,27,0)]: bench(x,y,a,C['03_PRACA'],p,.06)
# Postes e árvores nas calçadas, alternados. Mantém faixa caminhável ~2 m.
for (i,j),(l,r,b,t) in BLOCKS.items():
    for x in (l+9,(l+r)/2,r-9):
        for y,a in [(b+.75,0),(t-.75,PI)]: streetlight(x,y,a)
    for y in (b+9,t-9):
        for x,a in [(l+.75,-PI/2),(r-.75,PI/2)]: streetlight(x,y,a)
    for x in (l+16,r-16):
        # não bloquear entrada de lojas na margem central; árvores próximas ao meio-fio
        for y in (b+.92,t-.92):
            if abs(x-(l+r)/2)<6: continue
            box('Canteiro rua',(x,y,.255),(1.55,1.55,.035),'soil',c); tree(x,y,.72,c,z=.28)
    trash(l+2,b+7)
# Semáforos nos quatro cruzamentos principais (modelos estáticos).
for x in GRID[1:-1]:
    for y in GRID[1:-1]:
        for sx,sy in [(-1,-1),(1,1)]:
            xx=x+sx*(XW[x]/2+.65); yy=y+sy*(YW[y]/2+2.5)
            pp=empty('Semáforo | raiz',(xx,yy,.25),c,yaw=0 if sy<0 else PI)
            cyl('Poste semáforo',(0,0,2.05),.105,4.1,'steel',c,pp); box('Caixa semáforo',(0,-.13,3.68),(.38,.30,1.0),'charcoal',c,pp,.06)
            for zz,mat in [(3.98,'lightred'),(3.68,'yellow'),(3.38,'leaf2')]: cyl('Lente semáforo',(0,-.30,zz),.105,.055,mat,c,pp,n=16,rot=(PI/2,0,0))
# ========================= VEÍCULOS DECORATIVOS ====================
# Modelos simples independentes para escala visual, não substituem os carros do jogo.
if MAKE_TRAFFIC_CARS:
    c=C['12_VEICULOS']
    for i,(x,y,ang) in enumerate([(-84,-47.8,0),(-65,-47.8,0),(-22,-47.8,0),(13,-47.8,0),(61,-47.8,0),(80,-32.2,PI),(21,-32.2,PI),(-18,-32.2,PI),(-81,-32.2,PI),(-44,15,PI/2),(44,-9,-PI/2),(73,55,0)]):
        pp=empty('Carro decorativo %02d'%i,(x,y,.08 if y<0 or i<11 else .28),c,yaw=ang); color=rng.choice(['blue','red','white','sage','yellow','charcoal','teal'])
        box('Carro carroceria',(0,0,.60),(4.25,1.82,.74),color,c,pp,.15); box('Carro cabine',(-.18,0,1.12),(2.18,1.53,.70),'window',c,pp,.18); box('Carro teto',(-.18,0,1.45),(1.46,1.39,.12),color,c,pp,.05)
        for xx in (-1.32,1.32):
            for yy in (-.90,.90): cyl('Pneu',(xx,yy,.36),.36,.26,'rubber',c,pp,n=16,rot=(PI/2,0,0)); cyl('Calota',(xx,yy*1.13,.36),.19,.05,'chrome',c,pp,n=12,rot=(PI/2,0,0))
        for yy in (-.57,.57): box('Farol',(2.15,yy,.70),(.10,.42,.23),'lamp',c,pp,.03); box('Lanterna',(-2.15,yy,.70),(.10,.42,.21),'lightred',c,pp,.03)

# ======================== INTEGRAÇÃO GODOT =========================
c=C['13_MARCADORES']
for name,loc in [('RIVAL_RUA_LUCAS',(-12,-28,.29)),('RIVAL_RUA_MARINA',(30,12,.29)),('RIVAL_RUA_KAIO',(-30,13,.29)),('NPC_PRACA',(-8,-15,.31)),('NPC_POSTO',(58,51,.31))]: empty(name,loc,c,display='SPHERE')
# Trajetos de exemplo por sentido, com margem dentro da faixa; não são lógica de trânsito.
polyline('TRAFFIC_OUTER_CLOCKWISE',[(-106, -106,.12),(-106,106,.12),(106,106,.12),(106,-106,.12)],c,True)
polyline('TRAFFIC_OUTER_COUNTERCLOCKWISE',[(-102,-102,.12),(102,-102,.12),(102,102,.12),(-102,102,.12)],c,True)
for off in (-4.8,-1.6,1.6,4.8):
    pts=[(-104,AV+off,.12),(-40,AV+off,.12),(40,AV+off,.12),(104,AV+off,.12)]
    if off>0: pts.reverse()
    polyline('TRAFFIC_AVENIDA_'+str(off),pts,c)
empty('ORIGEM_MAPA',(0,0,0),c,size=2)
# ============================ APRESENTAÇÃO =========================
c=C['14_CAMERAS_LUZES']
def camera(name,loc,target,ortho=None,lens=35):
    data=bpy.data.cameras.new(name); o=obj(name,data,loc,c); o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler(); data.clip_end=1500; data.lens=lens
    if ortho: data.type='ORTHO'; data.ortho_scale=ortho
    return o
scene.camera=camera('01 Vista geral cidade',(278,-320,285),(0,0,8),ortho=355)
camera('02 Vista praça',(29,-28,14),(0,9,1),lens=26)
camera('03 Avenida quatro faixas',(-93,-39,3.0),(45,-39,4),lens=25)
camera('04 Vista aérea praça',(55,-65,88),(0,0,0),ortho=112)
camera('05 Posto de gasolina',(43,45,3.1),(72,59,3),lens=28)
if MAKE_PREVIEW_LIGHTS:
    data=bpy.data.lights.new('PSR Sol','SUN'); data.energy=2.1; data.angle=math.radians(12); o=obj('Sol',data,(0,0,70),c,rot=(.48,-.55,-.25))
    world=bpy.data.worlds.new('PSR Céu'); world.use_nodes=True; bg=world.node_tree.nodes.get('Background'); bg.inputs['Color'].default_value=(.45,.59,.78,1); bg.inputs['Strength'].default_value=.45; scene.world=world
scene.render.resolution_x=1600; scene.render.resolution_y=1000; scene.render.resolution_percentage=100
# Vista de inspeção com cores dos materiais e sem milhares de contornos laranja.
for o in scene.objects: o.select_set(False)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            sp=area.spaces.active; sp.clip_end=1500; sp.shading.color_type='MATERIAL'; sp.overlay.show_extras=False
            if sp.region_3d:
                sp.region_3d.view_distance=310; sp.region_3d.view_location=(0,0,3); sp.region_3d.view_rotation=scene.camera.rotation_euler.to_quaternion()
scene['PSR_LAYOUT_VERSION']='V2_MODULAR'; scene['PSR_MAP_SIZE_METERS']='240 x 240'; scene['PSR_ROAD_MAIN']='4 x 3.2m + 2 x 2.6m parking + paint allowance'; scene['PSR_BLOCKS']=9
scene['PSR_NOTE']='Geometria e materiais-base; colisões, IA, navmesh, gameplay e acabamento de produção são implementados na Godot.'
# =========================== V3 POLIMENTO =========================
import json
bpy.context.view_layer.update()
# Shared procedural materials for Blender preview. Image-free, editable.
# glTF exports base PBR values, not arbitrary procedural shader nodes.
for key,scale,strength in [('asphalt',22,.12),('asphalt2',19,.10),('concrete',12,.10),('paver',9,.08),('cream',14,.055),('brick',10,.08),('woodlight',6,.08),('grass',14,.13),('grass2',15,.13),('terracotta',11,.08)]:
    mat=M[key]; nt=mat.node_tree; nodes=nt.nodes; links=nt.links; pbr=nodes.get('Principled BSDF')
    tex=nodes.new('ShaderNodeTexNoise'); tex.inputs['Scale'].default_value=scale; tex.inputs['Detail'].default_value=2.0
    coords=nodes.new('ShaderNodeTexCoord'); links.new(coords.outputs['Object'],tex.inputs['Vector'])
    base=tuple(pbr.inputs['Base Color'].default_value); ramp=nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position=.15; ramp.color_ramp.elements[0].color=tuple(max(0,v*(1-strength)) for v in base[:3])+(1,)
    ramp.color_ramp.elements[1].position=.85; ramp.color_ramp.elements[1].color=tuple(min(1,v*(1+strength)) for v in base[:3])+(1,)
    links.new(tex.outputs['Fac'],ramp.inputs['Fac']); links.new(ramp.outputs['Color'],pbr.inputs['Base Color'])
    bump=nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value=.17; bump.inputs['Distance'].default_value=.025
    links.new(tex.outputs['Fac'],bump.inputs['Height']); links.new(bump.outputs['Normal'],pbr.inputs['Normal'])
# Light positions use matrix_world so each pole follows the original orientation.
light_col=collection('PSR_V3_LUZES_NOITE',C['14_CAMERAS_LUZES'])
interior_lights=collection('PSR_V3_LUZES_INTERIORES',C['14_CAMERAS_LUZES'])
def add_light(name,location,energy,color,typ='POINT',parent=None,rotation=(0,0,0),col=light_col):
    dat=bpy.data.lights.new(name,typ); dat.energy=energy; dat.color=color
    if typ=='POINT': dat.shadow_soft_size=.45
    if typ=='SPOT': dat.spot_size=math.radians(105); dat.spot_blend=.65; dat.shadow_soft_size=.35
    o=obj(name,dat,location,col,parent,rotation); return o
for o in list(C['11_MOBILIARIO'].objects):
    if o.name.startswith('Poste | raiz'):
        lamp=add_light('PSR Luz poste',(0,-1.25,5.64),850,(1,.72,.40),'SPOT',o)
        lamp['godot_range_m']=13.0
for key in ('04_CASA','05_MINIBOX','06_TURBO_PRO','07_BOUTIQUE','08_BAR_ROTA_88'):
    for o in list(C[key].all_objects):
        if o.type=='MESH' and ('Luz teto' in o.name or 'luz teto' in o.name or 'Luz sala' in o.name or 'Luz quarto' in o.name or 'Luz entrada' in o.name):
            pos=o.matrix_world.translation.copy(); pos.z-=.22
            add_light('PSR Luz ambiente '+key,tuple(pos),160 if key=='04_CASA' else 240,(1,.79,.56),col=interior_lights)
# Highlight fountain and stage; no costly volumetrics.
for xx,yy in [(-3,0),(3,0),(0,3),(0,-3)]: add_light('PSR Luz fonte',(xx,yy,1.05),65,(.35,.75,1))
# Extra visual cues along avenue: colored shop banners attached to posts.
for i,o in enumerate(list(C['11_MOBILIARIO'].objects)):
    if o.name.startswith('Poste | raiz') and abs(o.location.y-AV)<14 and i%3==0:
        box('Suporte bandeira',(0,.0,3.95),(.72,.09,.07),'steel',C['11_MOBILIARIO'],o)
        box('Bandeira Rivals',(.32,0,3.34),(.58,.045,1.15),'red',C['11_MOBILIARIO'],o,.015)
        for k in range(4):
            for q in range(2):
                if (k+q)%2==0: box('Xadrez bandeira',(.32-.22+k*.145,-.028,2.88+q*.14),(.14,.015,.14),'white',C['11_MOBILIARIO'],o)
# House inspection cameras at street-level, garage and interior.
hero=next(o for o in C['04_CASA'].objects if o.name.startswith('CASA_JOGADOR | RAIZ'))
bpy.context.view_layer.update()
def hc(name,loc,target,lens=27): return camera(name,hero.matrix_world @ Vector(loc),hero.matrix_world @ Vector(target),lens=lens)
hc('06 Casa fachada',(11,-19,3.5),(0,0,2.6),32)
hc('07 Garagem scanner',(-3.0,-2.4,1.65),(-4.6,5.5,1.45),22)
hc('08 Sala e cozinha',(4.5,-2.9,1.68),(1.8,4,1.35),23)
hc('09 Quarto',(3.9,2.8,4.95),(.1,-.3,4.1),23)
# Day/night settings (preview toggle at script top, no animated runtime cycle).
if USE_CYCLES_PREVIEW:
    scene.render.engine='CYCLES'
else:
    try: scene.render.engine='BLENDER_EEVEE_NEXT'
    except (TypeError,ValueError): scene.render.engine='BLENDER_EEVEE'
if USE_CYCLES_PREVIEW: scene.cycles.samples=32
try: scene.view_settings.view_transform='AgX'; scene.view_settings.look='AgX - Medium High Contrast'
except (TypeError,ValueError): pass
scene.view_settings.exposure=.2 if not NIGHT_PREVIEW else .0
if MAKE_PREVIEW_LIGHTS:
    sun=bpy.data.objects.get('Sol'); bg=scene.world.node_tree.nodes.get('Background')
    if NIGHT_PREVIEW:
        sun.data.energy=.12; sun.data.color=(.45,.58,1); bg.inputs['Color'].default_value=(.09,.14,.29,1); bg.inputs['Strength'].default_value=.22
    else:
        sun.data.energy=2.4; sun.data.color=(1,.89,.74); bg.inputs['Strength'].default_value=.65
for o in light_col.objects: o.hide_render=not NIGHT_PREVIEW; o.hide_set(not NIGHT_PREVIEW)
# Preview lights are not game runtime lighting; export positions and recommendations.
scene['PSR_LAYOUT_VERSION']='V3_STYLIZED'; scene['PSR_PREVIEW']='NIGHT' if NIGHT_PREVIEW else 'DAY'
scene['PSR_NOTE']='V3 concept-inspired modular scene; game logic, collisions, navigation, lighting and baked texture maps require Godot integration.'
bpy.context.view_layer.update()
def xyz_godot(v): return [round(v.x,5),round(v.z,5),round(-v.y,5)]
base_path=Path(OUTPUT_BLEND).expanduser(); base_path.parent.mkdir(parents=True,exist_ok=True)
manifest={'version':'V3','units':'meters','coordinates':'Godot Y up; Blender (x,y,z) -> (x,z,-y)','markers':{},'traffic_paths':{},'lights':[],'notes':['Markers are positions only, not gameplay.','Use slot positions to spawn real collected cars.','Recreate spot lights in Godot with range and quality settings.']}
for o in C['13_MARCADORES'].all_objects:
    if o.type=='EMPTY': manifest['markers'][o.name]=xyz_godot(o.matrix_world.translation)
    elif o.type=='CURVE':
        manifest['traffic_paths'][o.name]=[xyz_godot(o.matrix_world @ p.co.to_3d()) for s in o.data.splines for p in s.points]
for o in list(light_col.objects)+list(interior_lights.objects):
    manifest['lights'].append({'name':o.name,'position':xyz_godot(o.matrix_world.translation),'direction':xyz_godot(o.matrix_world.to_quaternion() @ Vector((0,0,-1))),'type':o.data.type,'color':list(o.data.color),'preview_energy_w':o.data.energy,'night_only':o.name in light_col.objects,'suggested_range_m':o.get('godot_range_m',7.0)})
with open(base_path.with_suffix('.json'),'w',encoding='utf-8') as fp: json.dump(manifest,fp,indent=2,ensure_ascii=False)
# Save editable scene BEFORE exporting. Temporary text conversion for glTF.
if AUTO_SAVE:
    bpy.ops.wm.save_as_mainfile(filepath=str(base_path)); print('Arquivo Blender salvo:',base_path)
if EXPORT_GLB:
    tmp=[]
    try:
        # Material nodes with procedural inputs are not transferable. Export flat PBR
        # base values by temporarily removing procedural input links, restored below.
        removed=[]
        for mat in M.values():
            if not mat.use_nodes: continue
            nt=mat.node_tree; bs=nt.nodes.get('Principled BSDF')
            if bs:
                for slot in ('Base Color','Normal'):
                    for link in list(bs.inputs[slot].links):
                        removed.append((nt,link.from_socket,link.to_socket)); nt.links.remove(link)
        for o in list(scene.objects): o.select_set(False)
        dg=bpy.context.evaluated_depsgraph_get()
        for o in list(root.all_objects):
            if o.type in ('MESH','EMPTY'): o.select_set(True)
            elif o.type=='FONT':
                me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),depsgraph=dg)
                new=bpy.data.objects.new(o.name+' | GLB',me); scene.collection.objects.link(new); new.matrix_world=o.matrix_world.copy(); new.select_set(True); tmp.append(new)
        bpy.ops.export_scene.gltf(filepath=str(base_path.with_suffix('.glb')),export_format='GLB',use_selection=True,export_apply=True,export_lights=False,export_cameras=False)
        print('GLB salvo:',base_path.with_suffix('.glb'))
    except Exception as exc:
        print('GLB não exportado: ',repr(exc),'O BLEND e JSON foram preservados. Exporte manualmente se necessário.')
    finally:
        for nt,src,dst in removed: nt.links.new(src,dst)
        for o in tmp:
            me=o.data; bpy.data.objects.remove(o,do_unlink=True)
            if me.users==0: bpy.data.meshes.remove(me)
        for o in scene.objects: o.select_set(False)
print('Pack Shift Rivals V3 concluído:',len(scene.objects),'objetos; veja o BLEND e JSON na pasta de saída.')
