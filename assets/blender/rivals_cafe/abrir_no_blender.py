# Blender: Scripting > Open > Run Script. Execute com o GLB na mesma pasta.
import bpy, math
from pathlib import Path
from mathutils import Vector
p=Path(bpy.data.filepath).parent if bpy.data.filepath else Path.home()
if '__file__' in globals(): p=Path(__file__).resolve().parent
if not (p/'Rivals_Cafe.glb').exists():
    p=Path(bpy.context.space_data.text.filepath).resolve().parent
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(p/'Rivals_Cafe.glb'))
# glTF importer handles Y-up conversion, returning to Z-up in Blender.
for obj in list(bpy.context.scene.objects):
    if obj.type!='MESH': continue
    name=obj.name.split('__')[0]
    col=bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if col.name not in bpy.context.scene.collection.children: bpy.context.scene.collection.children.link(col)
    for old in list(obj.users_collection): old.objects.unlink(obj)
    col.objects.link(obj)
def area(name,loc,target,power,size,color):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.shape='DISK';data.size=size;data.color=color
    ob=bpy.data.objects.new(name,data);bpy.context.scene.collection.objects.link(ob);ob.location=loc;ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
def cam(name,loc,target,lens):
    data=bpy.data.cameras.new(name);data.lens=lens;ob=bpy.data.objects.new(name,data);bpy.context.scene.collection.objects.link(ob);ob.location=loc;ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler();return ob
for i,(x,y) in enumerate([(-2.1,-2.85),(2,-2.85),(-2.1,.4),(2,.4),(-4.75,-4.3),(-4.75,-1.3),(0,5)]):area('Luz_Pendente_'+str(i),(x,y,2.65),(x,y,0),100,.7,(1,.69,.42))
area('Preenchimento_Teto',(0,0,3.85),(0,0,0),450,8,(1,.77,.56));area('Sol_Fachada',(0,-13,8),(0,-7,1.5),1800,7,(1,.85,.65));area('Janela',(0,-7.2,2.5),(0,2,1),300,4,(.62,.77,1))
sc=bpy.context.scene;sc.camera=cam('01_Fachada',(0,-21,5),(0,-7.5,2.1),45);cam('02_Entrada',(0,-6.8,3.25),(0,4.5,1.25),19);cam('03_Balcao',(0,6.4,3.10),(0,-6.5,1.20),19)
sc.render.engine='BLENDER_EEVEE_NEXT' if bpy.app.version >= (4,2,0) else 'BLENDER_EEVEE';sc.render.resolution_x=1600;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
sc.world.color=(.18,.18,.18)
# Markers: no NPCs/game logic exported.
for name,loc in [('Spawn_Entrada',(0,-6.5,0)),('NPC_Vendedor',(0,6.1,0)),('Compra_Pacotes',(4.4,-4.2,0)),('Compra_Poderes',(4.4,.9,0)),('Desafio_01',(-2.1,-2.85,0)),('Desafio_02',(2,-2.85,0)),('Desafio_03',(-2.1,.4,0)),('Desafio_04',(2,.4,0))]:
    ob=bpy.data.objects.new(name,None);bpy.context.scene.collection.objects.link(ob);ob.location=loc;ob.empty_display_type='ARROWS'
bpy.ops.wm.save_as_mainfile(filepath=str(p/'Rivals_Cafe.blend'))
