import numpy as np, trimesh as t, math, random, os
from PIL import Image,ImageDraw,ImageFont
from collections import defaultdict
from trimesh.visual.material import PBRMaterial
from trimesh.visual.texture import TextureVisuals
from trimesh.transformations import rotation_matrix
from pathlib import Path
ROOT=Path(__file__).resolve().parent
random.seed(51)
S=t.Scene(); groups=defaultdict(list); mats={}; modules={}
def mat(n,c,metal=0,rough=.8,emit=None,alpha=None):
 m=PBRMaterial(name=n,baseColorFactor=tuple(c)+(255,) if len(c)==3 else c,metallicFactor=metal,roughnessFactor=rough,emissiveFactor=emit,alphaMode=alpha);mats[n]=m;return n
wood=mat('Madeira mel',(153,78,35)); dark=mat('Madeira nogueira',(76,39,28)); edge=mat('Madeira borda',(106,52,27)); gold=mat('Latão',(221,151,62),.35,.4); cream=mat('Reboco creme',(231,179,119)); plaster=mat('Teto creme',(236,194,145)); red=mat('Couro cereja',(161,32,46),0,.48); red2=mat('Tecido toldo vermelho',(175,39,52)); white=mat('Tecido marfim',(246,224,190)); black=mat('Metal grafite',(38,36,42),.25,.65); brick=mat('Tijolo vinho',(106,55,58)); rug=mat('Tapete bordô',(127,30,49)); light=mat('Luz âmbar',(255,225,151),0,.35,[1,.65,.24]); blueglow=mat('LED vitrine',(106,218,255),0,.4,[.15,.7,1]); screen=mat('Tela azul',(40,49,90),0,.4,[.04,.08,.18]); glass=mat('Vidro transparente',(177,222,240,42),0,.15,None,'BLEND'); soil=mat('Terra',(61,37,28)); pot=mat('Cerâmica',(176,115,88)); sidewalk=mat('Calçada',(167,148,138)); leaf=[mat('Folha_'+str(i),c) for i,c in enumerate([(53,108,34),(80,138,36),(116,163,43),(40,85,38)])]; flowers=[mat('Flor_'+str(i),c) for i,c in enumerate([(244,81,114),(255,194,39),(244,137,57)])]; colors=[mat('Coleção_'+str(i),c,0,.48) for i,c in enumerate([(238,62,62),(255,181,36),(40,154,216),(114,70,189),(53,177,131),(241,108,168),(240,125,35),(208,220,231)])]; floors=[mat('Assoalho_'+str(i),(r,g,b)) for i,(r,g,b) in enumerate([(154,88,47),(167,95,51),(180,106,61),(143,77,41),(171,97,48),(160,89,45)])]
def add(g,m,k): groups[(g,k)].append(m)
def box(g,p,s,k,ang=0):
 m=t.creation.box(extents=s);m.apply_transform(rotation_matrix(ang,[0,0,1]));m.apply_translation(p);add(g,m,k)
def cyl(g,p,r,h,k,n=16,axis='z'):
 m=t.creation.cylinder(radius=r,height=h,sections=n)
 if axis=='x':m.apply_transform(rotation_matrix(math.pi/2,[0,1,0]))
 if axis=='y':m.apply_transform(rotation_matrix(math.pi/2,[1,0,0]))
 m.apply_translation(p);add(g,m,k)
def ball(g,p,s,k,ang=0):
 m=t.creation.icosphere(subdivisions=1,radius=1);m.apply_scale(s);m.apply_transform(rotation_matrix(ang,[0,0,1]));m.apply_translation(p);add(g,m,k)
def rod(g,a,b,r,k,n=10):
 a=np.array(a);b=np.array(b);m=t.creation.cylinder(radius=r,height=np.linalg.norm(b-a),sections=n);m.apply_transform(t.geometry.align_vectors([0,0,1],b-a));m.apply_translation((a+b)/2);add(g,m,k)
def checker(g,x,y,z,w,h,plane='xy',k=white):
 for i in range(6):
  for j in range(2):
   if (i+j)%2==0:
    if plane=='xy': box(g,(x+(i-2.5)*w/6,y+(j-.5)*h/2,z),(w/6*.94,h/2*.92,.012),k)
    else: box(g,(x+(i-2.5)*w/6,y,z+(j-.5)*h/2),(w/6*.94,.012,h/2*.92),k)
def texture_plane(g,im,center,w,h,orientation='front'):
 x,y,z=center
 if orientation=='front': v=[[x-w/2,y,z-h/2],[x+w/2,y,z-h/2],[x+w/2,y,z+h/2],[x-w/2,y,z+h/2]]
 elif orientation=='back':v=[[x+w/2,y,z-h/2],[x-w/2,y,z-h/2],[x-w/2,y,z+h/2],[x+w/2,y,z+h/2]]
 elif orientation=='left':v=[[x,y-w/2,z-h/2],[x,y+w/2,z-h/2],[x,y+w/2,z+h/2],[x,y-w/2,z+h/2]]
 else:v=[[x,y+w/2,z-h/2],[x,y-w/2,z-h/2],[x,y-w/2,z+h/2],[x,y+w/2,z+h/2]]
 m=t.Trimesh(vertices=v,faces=[[0,1,2],[0,2,3]],process=False);m.visual=TextureVisuals(uv=[[0,0],[1,0],[1,1],[0,1]],material=PBRMaterial(name=g,baseColorTexture=im,roughnessFactor=.8,doubleSided=True));S.add_geometry(m,node_name=g,geom_name=g)
font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'; italic='/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf'
def sign(g,p,w,h,orientation='front'):
 im=Image.new('RGB',(1024,300),(74,37,27));d=ImageDraw.Draw(im);d.rounded_rectangle((8,8,1016,292),radius=34,outline=(166,92,46),width=12);d.text((225,20),'RIVALS',font=ImageFont.truetype(italic,126),fill=(255,231,206));d.text((240,170),'Café & Coleções',font=ImageFont.truetype(font,55),fill=(255,207,118));
 for i in range(4):
  for j in range(3):
   if (i+j)%2==0:d.rectangle((38+i*38,60+j*38,74+i*38,96+j*38),fill=(250,228,200))
 d.rounded_rectangle((842,95,961,202),radius=35,fill=(237,160,39));d.ellipse((930,105,1000,170),outline=(237,160,39),width=17);d.ellipse((846,83,957,110),fill=(72,39,27));d.ellipse((822,198,982,220),fill=(237,160,39));texture_plane(g,im,p,w,h,orientation)
def poster(g,x,y,z,w,h,ori,i):
 im=Image.new('RGB',(320,400),[(38,74,145),(173,53,78),(224,133,34),(89,53,146)][i%4]);d=ImageDraw.Draw(im);d.ellipse((40,65,280,305),fill=(245,174,66));d.polygon([(25,275),(85,190),(206,190),(296,265),(300,300),(20,300)],fill=(38,40,65));d.polygon([(92,191),(131,148),(198,148),(235,191)],fill=(145,203,218));d.rounded_rectangle((38,233,282,293),radius=20,fill=(233,68,51) if i%2 else (51,150,229));
 for xx in (79,243):d.ellipse((xx-30,267,xx+30,327),fill=(30,29,38));d.ellipse((xx-13,284,xx+13,310),fill=(176,181,185))
 d.text((19,10),'RIVALS',font=ImageFont.truetype(italic,46),fill=(255,239,207));d.text((20,350),['CITY CUP','COLLECT','SPEED CLUB','RACE NIGHT'][i%4],font=ImageFont.truetype(font,25),fill=(255,239,207));texture_plane(g,im,(x,y,z),w,h,ori)
# Front y=-7.5, back +7.5, x +/-6.0. Z up in generator.
box('Estrutura_Piso',(0,0,-.17),(12.3,15.3,.32),dark)
for row in range(38):
 x=-5.92+row*.32; start=-7.48; offset=(row%3)*.7
 while start<7.48:
  end=min(start+(1.35+offset if start==-7.48 else 2.1),7.48);box('Piso_Tabuas',(x,(start+end)/2,-.005),(.31,end-start-.012,.032),random.choice(floors));start=end
for x in [-6,6]:
 box('Parede_Lateral_'+str(x),(x,0,2),( .24,15,4),cream);box('Lambril_'+str(x),(x*.98,0,.5),(.12,15,1),dark);box('Rodape_'+str(x),(x*.975,0,.12),(.12,15,.21),edge);box('Cimalha_'+str(x),(x*.98,0,3.65),(.18,15,.32),dark)
 for y in [-6.9,-3.5,0,3.5,6.9]:box('Pilares_Laterais',(x*.97,y,2),(.23,.25,4),dark)
box('Parede_Fundos',(0,7.5,2),(12.2,.25,4),cream);box('Lambril_Fundos',(0,7.32,.5),(12,.13,1),dark);box('Cimalha_Fundos',(0,7.32,3.65),(12,.18,.32),dark)
box('Teto_REMOVIVEL',(0,0,4.04),(12.3,15.3,.24),plaster)
for y in [-5.3,-1.6,2.1,5.8]:box('Vigas_Teto',(0,y,3.78),(12,.28,.26),dark)
for x in [-5.9,-1.38,1.38,5.9]:
 box('Fachada_Pilares',(x,-7.5,1.85),(.48,.45,3.7),cream);box('Fachada_Base',(x,-7.54,.39),(.61,.55,.78),brick)
for x in [-3.65,3.65]:
 box('Fachada_Peitoril',(x,-7.5,.43),(4.05,.42,.86),dark)
 box('Fachada_Moldura',(x,-7.54,3.34),(4.2,.35,.2),dark)
 for dx in [-2,-1,0,1,2]:box('Fachada_Janela_Montantes',(x+dx,-7.55,2.03),(.10,.2,2.48),dark)
 for z in [1.72,2.52]:box('Fachada_Janela_Travessas',(x,-7.55,z),(4.05,.2,.10),dark)
 box('Fachada_Vidro',(x,-7.49,2.05),(3.98,.028,2.37),glass)
# doorway stays open for navigation, decorative fixed sidelights
for x in [-.92,.92]:box('Portal_Entrada',(x,-7.53,1.58),(.17,.28,3.16),dark)
box('Portal_Entrada',(0,-7.53,3.13),(2.1,.28,.19),dark);box('Portal_Bandeira',(0,-7.53,3.39),(2.1,.28,.32),dark)
box('Fachada_Faixa',(0,-7.52,3.78),(12.35,.5,.45),dark);box('Fachada_Platibanda',(0,-7.44,4.15),(12.2,.35,.48),brick);box('Letreiro_Base',(0,-7.85,4.04),(5.9,.23,1.02),edge);sign('Letreiro_Exterior',(0,-7.98,4.04),5.75,.96)
for x0 in [-3.65,3.65]:
 for i in range(10):
  x=x0-2.12+(i+.5)*.424;k=red2 if i%2==0 else white
  m=t.creation.box(extents=(.422,1.08,.085));m.apply_transform(rotation_matrix(.30,[1,0,0]));m.apply_translation((x,-8.03,3.38));add('Toldos_Listrados',m,k);box('Toldos_Saia',(x,-8.55,3.12),(.422,.09,.29),k)
for x in [-5.52,-1.43,1.43,5.52]:
 box('Arandelas',(x,-7.84,2.48),(.24,.20,.42),light);box('Arandelas',(x,-7.84,2.74),(.34,.30,.08),black);box('Arandelas',(x,-7.84,2.22),(.30,.28,.07),black)
 for dx in [-.13,.13]:box('Arandelas',(x+dx,-7.96,2.48),(.035,.035,.44),black)
# outside modules
for x in [-3.55,3.55]:
 g='Banco_Externo_'+str(x)
 for j in range(4):box(g,(x,-8.85+j*.105,.46),(2.65,.095,.10),wood)
 for j in range(3):box(g,(x,-8.52,.65+j*.12),(2.65,.10,.10),wood)
 for dx in [-1.1,1.1]:
  box(g,(x+dx,-8.68,.23),(.09,.42,.46),black);box(g,(x+dx,-8.52,.66),(.08,.08,.70),black);box(g,(x+dx,-8.68,.68),(.09,.42,.07),black)
 g='Floreira_Exterior_'+str(x);box(g,(x,-7.94,.65),(3.5,.53,.52),wood);box(g,(x,-7.94,.92),(3.6,.57,.09),edge)
 for i in range(22):
  px=x-1.62+i*.154;py=-7.94+random.uniform(-.13,.13);ball(g,(px,py,1.02),(.20,.19,.19),random.choice(leaf));ball(g,(px,py-.03,1.15),(.09,.085,.065),random.choice(flowers))
box('Calcada_Opicional',(0,-8.7,-.10),(13.4,2.45,.18),sidewalk)
# rug
for y,ww,hh in [(-5.5,3.1,2.0),(4.15,2.7,1.0)]:
 g='Tapete_'+str(y);box(g,(0,y,.029),(ww,hh,.04),rug)
 for x in [-ww/2+.09,ww/2-.09]:box(g,(x,y,.054),(.04,hh-.13,.008),white)
 for dy in [-hh/2+.09,hh/2-.09]:box(g,(0,y+dy,.054),(ww-.13,.04,.008),white)
 checker(g,0,y,.058,1.45,.50)
# cars, x length
def car(g,x,y,z,s,k,ang=0):
 def tr(a,b,c):return (x+s*(a*math.cos(ang)-b*math.sin(ang)),y+s*(a*math.sin(ang)+b*math.cos(ang)),z+s*c)
 box(g,tr(0,0,.105),(s*.92,s*.43,s*.19),k,ang);box(g,tr(-.05,0,.235),(s*.43,s*.35,s*.15),k,ang);box(g,tr(.16,0,.24),(s*.045,s*.34,s*.105),screen,ang);box(g,tr(-.26,0,.23),(s*.045,s*.34,s*.09),screen,ang)
 for a in [-.29,.29]:
  for b in [-.21,.21]:
   p=tr(a,b,.065);m=t.creation.cylinder(radius=s*.105,height=s*.09,sections=12);m.apply_transform(rotation_matrix(math.pi/2,[1,0,0]));m.apply_transform(rotation_matrix(ang,[0,0,1]));m.apply_translation(p);add(g,m,black);ball(g,p,(s*.055,s*.055,s*.055),gold)
 for b in [-.13,.13]:box(g,tr(.46,b,.12),(s*.025,s*.10,s*.045),white,ang);box(g,tr(-.46,b,.12),(s*.025,s*.10,s*.045),red2,ang)
def plant(g,x,y,z=0,scale=1):
 box(g,(x,y,z+.23*scale),(.50*scale,.50*scale,.46*scale),pot);box(g,(x,y,z+.46*scale),(.56*scale,.56*scale,.08*scale),cream);box(g,(x,y,z+.50*scale),(.44*scale,.44*scale,.025),soil)
 for i in range(12):
  a=i*2.4; l=random.uniform(.28,.62)*scale;h=random.uniform(.45,.95)*scale;end=(x+math.cos(a)*l,y+math.sin(a)*l,z+.48*scale+h);rod(g,(x,y,z+.47*scale),end,.014*scale,leaf[0]);ball(g,end,(.25*scale,.10*scale,.14*scale),random.choice(leaf),a)
for i,(x,y) in enumerate([(-5.15,-6.35),(5.15,-6.35),(-5.2,6.4),(5.2,6.4),(-4.8,1.8),(4.8,4.6)]):plant('Planta_'+str(i),x,y,scale=.95)
# hanging vines
for n,(x,y) in enumerate([(-5.73,-5.1),(-5.73,1.1),(5.73,-4.0),(5.73,3.3),(-3.9,7.19),(3.9,7.19),(-4.6,-7.85),(4.6,-7.85)]):
 g='Trepadeira_'+str(n)
 for j in range(5):
  px=x+random.uniform(-.23,.23);py=y+random.uniform(-.23,.23);length=random.uniform(.55,1.15)
  for i in range(8):
   z=3.68-i*length/8;ball(g,(px+math.sin(i*1.7+j)*.12,py,z),(.15,.12,.13),random.choice(leaf))
# shelving along right and left back. Backing, wood carcass, colored foil packs with mini car motif.
def shelf(g,x,y,side,kind='packs'):
 # local a = width, b = depth towards viewer
 a0=math.pi/2 if side=='right' else -math.pi/2 if side=='left' else 0
 # back wall shelves face front: b negative; right shelves local -b toward +x? rotation pi/2 makes -b +x so choose inverse
 a0=-math.pi/2 if side=='right' else math.pi/2 if side=='left' else 0
 def pos(a,b,z):return (x+a*math.cos(a0)-b*math.sin(a0),y+a*math.sin(a0)+b*math.cos(a0),z)
 def B(a,b,z,s,k):box(g,pos(a,b,z),s,k,a0)
 B(0,.23,1.53,(2.16,.12,3.02),dark);B(0,0,.32,(2.2,.62,.58),wood)
 for a in [-1.05,1.05]:B(a,0,1.78,(.13,.64,2.52),edge)
 for z in [.68,1.25,1.82,2.39,2.99]:B(0,0,z,(2.2,.65,.10),wood);B(0,-.30,z+.02,(2.2,.075,.08),gold)
 for row,z in enumerate([.76,1.33,1.90,2.47]):
  if kind=='cars':
   for i,a in enumerate([-.59,.59]):car(g,*pos(a,-.03,z),.67,colors[(row*2+i)%len(colors)],a0)
   B(0,.12,z+.45,(2.0,.035,.045),blueglow)
  else:
   for i in range(5):
    a=-.80+i*.40;k=colors[(row*3+i+(2 if kind=='power' else 0))%len(colors)];B(a,-.06,z+.22,(.32,.12,.42),k);B(a,-.128,z+.37,(.28,.025,.06),white);B(a,-.13,z+.19,(.23,.028,.10),gold if kind=='power' else black);B(a,-.15,z+.22,(.13,.025,.06),white)
    if kind!='power':
     for dx in [-.07,.07]: B(a+dx,-.15,z+.14,(.05,.03,.05),black)
 for a in [-.53,.53]:B(a,-.33,.33,(.10,.055,.035),gold)
for i,y in enumerate([-4.2,-1.65,.9,3.45]):shelf('Estante_Direita_'+str(i),5.51,y,'right','power' if i==2 else 'packs')
for i,y in enumerate([2.8,5.15]):shelf('Vitrine_Esquerda_'+str(i),-5.51,y,'left','cars')
for i,x in enumerate([-3.65,0,3.65]):shelf('Colecao_Fundos_'+str(i),x,7.0,'back','cars')
# left booths
for i,y in enumerate([-4.3,-1.3]):
 g='Booth_'+str(i)
 for dy in [-.68,.68]:
  # Recua 1,5 cm em cada face para que a base e o estofado não disputem profundidade.
  box(g,(-4.79,y+dy,.27),(1.55,.60,.48),dark);box(g,(-4.79,y+dy,.56),(1.58,.63,.16),red);box(g,(-4.79,y+dy+math.copysign(.25,dy),.98),(1.61,.20,.78),red)
  for dx in [-.50,-.17,.17,.50]:box(g,(-4.79+dx,y+dy+math.copysign(.135,dy),1.0),(.018,.025,.66),edge)
 box(g,(-4.75,y,.83),(1.45,.72,.13),wood);box(g,(-4.75,y,.42),(.17,.18,.78),black);box(g,(-4.75,y,.05),(.70,.48,.10),black)
 cyl(g,(-4.75,y,.97),.10,.13,light,12)
# tables 4, chairs red, aisle clear
for i,(x,y) in enumerate([(-2.1,-2.85),(2.0,-2.85),(-2.1,.4),(2.0,.4)]):
 g='Mesa_Desafio_'+str(i);cyl(g,(x,y,.77),.69,.14,wood,32);cyl(g,(x,y,.69),.65,.055,edge,32);cyl(g,(x,y,.36),.10,.69,black);cyl(g,(x,y,.06),.37,.10,black)
 for j,a in enumerate([0,2.1,4.2]):
  cx=x+.99*math.cos(a);cy=y+.99*math.sin(a);cg='Cadeira_'+str(i)+'_'+str(j);cyl(cg,(cx,cy,.47),.26,.12,red,20)
  for dx in [-.15,.15]:
   for dy in [-.15,.15]:rod(cg,(cx+dx,cy+dy,.04),(cx+dx*.9,cy+dy*.9,.43),.034,black)
  bx=cx+.18*math.cos(a);by=cy+.18*math.sin(a);box(cg,(bx,by,.75),(.12,.43,.40),red,a);rod(cg,(bx,by,.48),(bx,by,.82),.055,black)
 cyl(g,(x,y,.91),.14,.14,light,12);cyl(g,(x,y,.84),.16,.035,gold)
 for a in [-.27,.27]:box(g,(x+a,y-.12,.85),(.19,.12,.012),colors[(i+2)%8],a)
# counter, computer and equipment
for x in [-2.15,-.75,.65,2.05]:
 g='Balcao_Vendedor';box(g,(x,5.45,.51),(1.38,.93,1.02),dark);box(g,(x,4.96,.52),(1.23,.075,.75),wood);box(g,(x,4.91,.52),(1.03,.045,.57),edge);box(g,(x,4.87,.77),(.18,.045,.055),gold)
box('Balcao_Vendedor',(0,5.45,1.08),(5.85,1.12,.17),wood);box('Balcao_Vendedor',(0,4.87,1.08),(5.88,.09,.16),gold)
for x in [-1.6,1.5]:
 g='Terminal_Caixa_'+str(x);box(g,(x,5.47,1.20),(.46,.32,.055),black);box(g,(x,5.51,1.42),(.09,.09,.42),black);box(g,(x,5.51,1.62),(.68,.13,.46),black);box(g,(x,5.43,1.62),(.61,.025,.39),screen);checker(g,x,5.409,1.62,.39,.15,'xz');box(g,(x,5.08,1.19),(.54,.18,.04),black)
 for j in range(8):box(g,(x-.21+j*.06,5.08,1.22),(.043,.10,.013),cream)
for x in [-.60,.35,2.45]:cyl('Canecas_Balcao',(x,5.25,1.28),.09,.20,white,16)
box('Letreiro_Interno_Base',(0,7.03,3.48),(3.55,.13,.65),dark);sign('Letreiro_Interno',(0,6.95,3.48),3.46,.60)
# wall posters; facing interior
for i,y in enumerate([-5.6,-2.7,.35,3.5]):
 x=-5.79;box('Molduras_Posters',(x,y,2.54),(.10,.92,1.12),edge);poster('Poster_E_'+str(i),x+.062,y,2.54,.81,1.01,'left',i)
for i,y in enumerate([-4.2,-1.65,.9,3.45]):
 x=5.77;box('Molduras_Posters',(x,y,3.25),(.12,1.15,.48),dark);poster('Poster_D_'+str(i),x-.07,y,3.25,1.02,.43,'right',i+1)
# lamps: red dome, glowing disk, ceiling rods
for i,(x,y) in enumerate([(-2.1,-2.85),(2,-2.85),(-2.1,.4),(2,.4),(-4.75,-4.3),(-4.75,-1.3),(0,5.0)]):
 g='Pendente_'+str(i);rod(g,(x,y,3.9),(x,y,2.91),.025,black);ball(g,(x,y,2.85),(.37,.37,.24),red);cyl(g,(x,y,2.70),.33,.055,light,24);cyl(g,(x,y,3.89),.13,.06,black)
for i,y in enumerate([-6.7,-.5,3.1,6.5]):cyl('Spots_Teto',(0,y,3.90),.13,.065,light,16)
# add grouped modular meshes and named nodes
for (g,k),ms in groups.items():
 m=t.util.concatenate(ms);m.visual=TextureVisuals(material=mats[k]);name=g+'__'+k;S.add_geometry(m,node_name=name,geom_name=name)
# local z-up to glTF y-up; scene transforms preserve geometry names
S.apply_transform(rotation_matrix(-math.pi/2,[1,0,0])); glb=ROOT/'Rivals_Cafe.glb';glb.write_bytes(S.export(file_type='glb'))
print('Saved',glb,'nodes',len(S.geometry),'triangles',sum(len(m.faces) for m in S.geometry.values()))
