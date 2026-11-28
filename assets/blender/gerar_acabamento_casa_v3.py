"""Gera a casa principal da Cidade V3 no Blender 5.3.

Execute com blender -b --python ... -- <GLB de saída> <BLEND editável>.
A origem e a rotação correspondem à raiz CASA_JOGADOR do arquivo mestre.
"""
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import materiais_interiores_casa_v3 as interior_materials
import modelar_interiores_casa_v3 as rooms

def write_texture(name, rgb, folder, data=False):
    height, width, _ = rgb.shape
    image = bpy.data.images.new(name, width, height, alpha=False)
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    image.pixels.foreach_set(rgba.ravel())
    image.filepath_raw = str(folder / (name + ".png"))
    image.file_format = "PNG"
    image.save()
    path = image.filepath_raw
    bpy.data.images.remove(image)
    texture = bpy.data.images.load(path)
    texture.colorspace_settings.name = "Non-Color" if data else "sRGB"
    texture.pack()
    return texture


def material(name, hex_color, roughness, metallic=0.0):
    mat = bpy.data.materials.new(name)
    srgb = [int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    linear = [c / 12.92 if c < 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    mat.diffuse_color = (*linear, 1.0)
    mat.use_nodes = True
    shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    return mat


def texture_material(mat, hex_color, variation, folder, strength):
    rgb = np.array([int(hex_color[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])
    color = write_texture(mat.name + "_cor", (1.0 + variation[:, :, None]) * rgb, folder)
    dy = (np.roll(variation, -1, axis=0) - np.roll(variation, 1, axis=0)) * strength
    dx = (np.roll(variation, -1, axis=1) - np.roll(variation, 1, axis=1)) * strength
    z = np.ones_like(dx)
    vectors = np.stack((-dx, -dy, z), axis=2)
    vectors /= np.linalg.norm(vectors, axis=2, keepdims=True)
    normal = write_texture(mat.name + "_normal", vectors * 0.5 + 0.5, folder, data=True)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    albedo = nodes.new("ShaderNodeTexImage")
    albedo.image = color
    normal_texture = nodes.new("ShaderNodeTexImage")
    normal_texture.image = normal
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.36
    links.new(albedo.outputs["Color"], shader.inputs["Base Color"])
    links.new(normal_texture.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])


def create_materials(folder):
    size = 256
    y, x = np.mgrid[:size, :size] * (2 * math.pi / size)
    random = np.random.default_rng(241)
    grain = random.normal(0, 0.010, (size, size))
    wood = .015*np.sin(44*y+1.15*np.sin(3*x)) + .010*np.sin(73*y+.65*np.sin(5*x)) + .018*np.cos(9*y+np.sin(2*x)) + grain
    paint = .007*np.sin(36*x+12*y) + .008*np.cos(25*y-9*x) + grain
    clay = .026*np.sin(2*x+3*y) + .009*np.cos(54*x)*np.sin(49*y) + grain
    stone = .024*np.cos(4*x-3*y)+.016*np.sin(8*y+7*x)+grain
    palette = {}
    for name, color, roughness, pattern, normal_strength in [
        ("Carvalho", "9B603B", .64, wood, 3.8),
        ("Tinta_marinho", "355D79", .73, paint, 6.0),
        ("Reboco_quente", "E0C5AA", .81, paint, 7.0),
        ("Terracota", "AB522F", .77, clay, 6.0),
        ("Pedra_areia", "A3998B", .84, stone, 7.0),
    ]:
        mat = material(name, color, roughness)
        texture_material(mat, color, pattern, folder, normal_strength)
        palette[name] = mat
    palette["Metal_grafite"] = material("Metal_grafite", "35404A", .48, .20)
    palette["Junta_concreto"] = material("Junta_concreto", "8D8374", .92)
    palette["Folha_escura"] = material("Folha_escura", "50753B", .83)
    palette["Folha_clara"] = material("Folha_clara", "779645", .81)
    palette["Flor"] = material("Flor", "BD5850", .76)
    return palette


def build_finish(palette):
    root = Matrix.Translation((-83.0, -66.0, 0.27)) @ Matrix.Rotation(math.pi, 4, "Z")

    def box(name, point, size, finish, bevel=.015, rotation=None, fitted=False):
        bpy.ops.mesh.primitive_cube_add(size=1, location=point)
        obj = bpy.context.object
        obj.name = name
        for vertex in obj.data.vertices:
            for axis in range(3):
                vertex.co[axis] *= size[axis]
        uv = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
            axes = ((1, 2), (0, 2), (0, 1))[normal_axis]
            for loop in face.loop_indices:
                vertex = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                if fitted:
                    uv[loop].uv = tuple(vertex[axis] / size[axis] + .5 for axis in axes)
                else:
                    uv[loop].uv = tuple(vertex[axis] * .7 for axis in axes)
        obj.data.materials.append(palette[finish])
        if bevel > 0:
            chamfer = obj.modifiers.new("Chanfro", "BEVEL")
            chamfer.width = bevel
            chamfer.segments = 1 if bevel < .012 else 2
            chamfer.harden_normals = True
            bpy.ops.object.modifier_apply(modifier=chamfer.name)
        orientation = Euler(rotation).to_quaternion() if isinstance(rotation, tuple) else rotation
        basis = orientation.to_matrix().to_4x4() if orientation else Matrix.Identity(4)
        obj.matrix_world = root @ Matrix.Translation(point) @ basis
        return obj

    def beam(name, a, b, depth, height, finish, bevel=.014):
        origin, end = Vector(a), Vector(b)
        direction = end - origin
        box(name, (origin + end) * .5, (direction.length, depth, height),
            finish, bevel, direction.to_track_quat("X", "Y"))

    def mesh(name, verts, faces, finish, uv_map):
        data = bpy.data.meshes.new(name)
        data.from_pydata(verts, [], faces)
        data.update()
        data.materials.append(palette[finish])
        uv = data.uv_layers.new(name="UVMap")
        for loop in data.loops:
            uv.data[loop.index].uv = uv_map[loop.vertex_index]
        obj = bpy.data.objects.new(name, data)
        bpy.context.scene.collection.objects.link(obj)
        obj.matrix_world = root
        return obj

    def tube(name, a, b, radius, finish, sides=12):
        origin, end = Vector(a), Vector(b)
        direction = end-origin
        bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=radius, depth=direction.length,
                                          location=(origin+end)*.5)
        obj = bpy.context.object
        obj.name = name
        obj.data.materials.append(palette[finish])
        for face in obj.data.polygons:
            face.use_smooth = len(face.vertices) == 4
        basis = direction.to_track_quat("Z", "Y").to_matrix().to_4x4()
        obj.matrix_world = root @ Matrix.Translation((origin+end)*.5) @ basis

    def panel(name, point, size, finish, reverse=False):
        x,y,z = point
        width,height = size
        points = [(x-width/2,y,z-height/2),(x+width/2,y,z-height/2),
                  (x+width/2,y,z+height/2),(x-width/2,y,z+height/2)]
        mesh(name, points, [(3,2,1,0) if reverse else (0,1,2,3)], finish,
             [(0,0),(1,0),(1,1),(0,1)])

    def basin(name, point, size, finish):
        x,y,z = point
        width,depth,height = size
        verts, faces, uvs = [], [], []
        profiles = ((.96,.96,-height*.50), (1,1,height*.32), (.97,.97,height*.50),
                    (.74,.72,height*.51), (.68,.64,height*.30), (.43,.38,-height*.28))
        for wx,wy,dz in profiles:
            r=min(width*wx,depth*wy)*.17
            for sx,sy,angle in ((1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)):
                for i in range(4):
                    a=math.radians(angle+i*30)
                    px=sx*(width*wx*.5-r)+math.cos(a)*r
                    py=sy*(depth*wy*.5-r)+math.sin(a)*r
                    verts.append((x+px,y+py,z+dz))
                    uvs.append((px+.5,py+.5))
        sides=16
        faces.append(tuple(reversed(range(sides))))
        for row in range(len(profiles)-1):
            for i in range(sides):
                a=row*sides+i
                b=row*sides+(i+1)%sides
                faces.append((a,b,b+sides,a+sides))
        faces.append(tuple(range(len(verts)-sides,len(verts))))
        obj=mesh(name,verts,faces,finish,uvs)
        for face in obj.data.polygons:
            face.use_smooth=True

    def drape(name, point, size, finish):
        x,y,z = point
        width,depth = size
        verts, uv, faces = [], [], []
        columns, rows = 16, 20
        for row in range(rows+1):
            v = row/rows
            for column in range(columns+1):
                u = column/columns
                side = abs(2*u-1)
                edge = max(0.0, (side-.91)/.09)**2
                foot = max(0.0, (.065-v)/.065)**2
                ripple = .014*math.sin(u*25 + v*8) * max(edge,foot)
                verts.append((x+(u-.5)*width, y+(v-.5)*depth,
                              z-.22*edge-.19*foot+ripple))
                uv.append((u,v))
                if row < rows and column < columns:
                    index = row*(columns+1)+column
                    faces.append((index,index+1,index+columns+2,index+columns+1))
        obj = mesh(name, verts, faces, finish, uv)
        for face in obj.data.polygons:
            face.use_smooth = True
        obj.modifiers.new("Espessura da colcha","SOLIDIFY").thickness = .018

    def plant(point, scale):
        x,y,z = point
        tube("Vaso pequeno", (x,y,z), (x,y,z+.145*scale), .088*scale, "Terracota", 16)
        tube("Terra do vaso", (x,y,z+.143*scale), (x,y,z+.148*scale), .081*scale, "Metal_grafite", 16)
        for i in range(8):
            angle=i*2.4
            length=(.12+.013*(i%3))*scale
            px,py=x+math.cos(angle)*length,y+math.sin(angle)*length
            h=z+(.217+(i%3)*.033)*scale
            verts=[(x,y,z+.13*scale),((x+px)*.5-.042*math.sin(angle)*scale,(y+py)*.5+.042*math.cos(angle)*scale,h),
                   (px,py,h+.04*scale),((x+px)*.5+.042*math.sin(angle)*scale,(y+py)*.5-.042*math.cos(angle)*scale,h-.013*scale)]
            mesh("Folha de vaso",verts,[(0,1,2),(0,2,3)],"Folha_escura" if i%2 else "Folha_clara",
                 [(0,0),(0,1),(1,1),(1,0)])

    def roof_tiles(cx, half, base, rise):
        strips = 31
        pitch = 10.68/strips
        courses = math.ceil(half/.53)
        for side in (-1,1):
            # O telhado da garagem termina na parede do sobrado.
            limit = 2.79 if cx < 0 and side > 0 else half
            for course in range(courses):
                inner,outer = course*half/courses, (course+1)*half/courses
                if inner >= limit:
                    break
                verts,faces,uvs = [],[],[]
                for lane in range(strips):
                    cy = -3.84 + (lane+.5)*pitch
                    start = len(verts)
                    for distance,lip in ((inner,.012),(min(outer+.045,limit),.0)):
                        for step in range(7):
                            fraction=step/6
                            across=math.cos(math.pi*(1-fraction))*pitch*.52
                            crown=.030+.103*math.sin(math.pi*fraction)
                            z=base+rise*(1-distance/half)+.105+crown+lip
                            verts.append((cx+side*distance,cy+across,z))
                            uvs.append(((distance+cx)*1.12,(cy+across)*.86))
                    for step in range(6):
                        a=start+step
                        face=(a,a+7,a+8,a+1)
                        faces.append(face if side>0 else face[::-1])
                obj=mesh("Fiada de telhas curvas",verts,faces,"Terracota",uvs)
                for face in obj.data.polygons:
                    face.use_smooth=True

    def window(x, z, width, height, grille=False):
        front = -3.555
        for side in (-1, 1):
            box("Guarnição da janela", (x + side*width/2, front, z),
                (.105, .14, height + .12), "Metal_grafite")
            box("Travessa da janela", (x, front, z + side*height/2),
                (width, .14, .105), "Metal_grafite")
        if grille:
            box("Travessa fina", (x, front-.009, z-.20),
                (width, .11, .044), "Metal_grafite", .007)
        box("Peitoril com pingadeira", (x, front-.045, z-height/2-.075),
            (width+.25, .29, .095), "Pedra_areia", .021)

    for x, z, width, height in ((4.2, 1.85, 3.60, 1.86), (.7, 4.85, 2.2, 1.54), (4.4, 4.85, 3.1, 1.54)):
        window(x, z, width, height, True)

    for x in (-.65, .65):
        box("Guarnição da porta", (x,-3.575,1.29), (.12,.16,2.46), "Carvalho", .02)
    box("Verga da porta em madeira", (0,-3.575,2.54), (1.42,.16,.14), "Carvalho", .023)
    box("Degrau da entrada", (0,-3.68,.12), (1.47,.36,.13), "Pedra_areia", .018)

    for x, width in ((-6.65,.70),(-1.75,.70),(1.45,1.65),(6.47,.94)):
        box("Rodapé externo", (x,-3.531,.43), (width,.10,.76), "Pedra_areia", .017)
    box("Rodapé sob janela", (4.2,-3.531,.43), (3.55,.10,.76), "Pedra_areia", .017)
    box("Cornija do térreo", (2.65,-3.59,3.27), (8.85,.25,.18), "Reboco_quente", .028)
    box("Acabamento da sacada", (.8,-4.83,3.34), (3.94,.12,.20), "Pedra_areia", .024)
    box("Apoio de mão da sacada", (.8,-4.80,4.34), (3.68,.13,.105), "Carvalho", .024)

    for cx, half, base, rise in ((2.8,4.55,6.30,1.35),(-4.2,3.15,3.20,.85)):
        roof_tiles(cx, half, base, rise)
        for side in (-1, 1):
            for front in (-3.91,6.88):
                beam("Testeira do telhado", (cx,front,base+rise-.028),
                     (cx+half*side,front,base-.028), .16,.21,"Carvalho", .023)
                beam("Borda da telha", (cx,front-.01,base+rise+.105),
                     (cx+half*side,front-.01,base+.105), .245,.135,"Terracota", .027)
            box("Calha lateral", (cx+half*side,1.5,base-.09), (.24,10.78,.16),
                "Metal_grafite", .035)
        for offset in (-1,1):
            x = cx+half*offset
            box("Condutor pluvial", (x,6.76,base*.5), (.096,.095,base-.16),
                "Metal_grafite", .023)

    for x in (-6.43,-1.97):
        box("Perfil do portal da garagem", (x,-3.557,1.51), (.14,.16,2.84),
            "Metal_grafite", .018)
    box("Travessa sobre portão", (-4.2,-3.556,2.85), (4.55,.16,.14),
        "Metal_grafite", .018)
    for y in (-4.60,-5.65,-6.70):
        box("Junta da entrada da garagem", (-4.2,y,.131), (4.88,.018,.004),
            "Junta_concreto", 0)

    box("Fundo da coleção", (-4.2,6.287,2.455), (4.74,.065,1.12), "Tinta_marinho")
    for x in (-6.56,-1.83):
        box("Guarnição da coleção", (x,6.19,2.46), (.10,.22,1.18), "Carvalho")
    for y, width in ((-.88,5.03),(4.83,3.08)):
        box("Lambril da oficina", (-1.514,y,.46), (.041,width,.82), "Tinta_marinho", .009)
        box("Borda do lambril", (-1.538,y,.88), (.075,width,.055), "Carvalho", .010)
    rooms.office(box, beam, tube, panel, plant)
    scene = bpy.context.scene
    existing = set(scene.objects)
    rooms.living(box, beam, panel, plant)
    living_layout = root @ Matrix.Translation((1.96,.57,0)) @ Matrix.Rotation(-math.pi/2,4,"Z") @ Matrix.Translation((-1,-.05,0)) @ root.inverted()
    for obj in set(scene.objects) - existing:
        obj.matrix_world = living_layout @ obj.matrix_world
    rooms.kitchen(box, beam, tube, plant)
    rooms.bedroom(box, tube, panel, drape, plant)
    rooms.bathroom(box, tube, panel, basin, plant)

    mesh("Fechamento rebocado sob a escada",
         [(4.994,-1.91,.105),(4.994,3.75,3.235),(4.994,3.75,.105)],
         [(0,1,2)], "Reboco_quente", [(0,0),(3.84,2.14),(3.84,0)])
    box("Rodapé sob a escada", (4.977,.92,.154), (.031,5.65,.106), "Carvalho", .009)
    box("Moldura de corrida da sala", (.83,-3.412,1.96), (1.4,.065,.77), "Metal_grafite", .023)
    panel("Cartaz de corrida da sala", (.83,-3.376,1.96), (1.28,.66), "Poster_corrida", reverse=True)
    existing = set(scene.objects)
    box("Moldura de corrida da oficina", (0,0,0), (1.25,.065,.77), "Metal_grafite", .023)
    panel("Cartaz de corrida da oficina", (0,.037,0), (1.13,.66), "Poster_corrida", reverse=True)
    poster_placement = root @ Matrix.Translation((-6.769,.96,2.46)) @ Matrix.Rotation(-math.pi/2,4,"Z") @ root.inverted()
    for obj in set(scene.objects) - existing:
        obj.matrix_world = poster_placement @ obj.matrix_world
    for x in (2.48,5.94):
        for i in range(5):
            px=x+(.088*i if x<4 else -.088*i)
            box("Prega da cortina da sala", (px,-3.235+.032*math.sin(i*2.1),1.95),
                (.117,.13,1.84), "Tecido_azul", .044)
    tube("Varão da cortina da sala", (2.32,-3.2,2.932), (6.08,-3.2,2.932), .029, "Metal_grafite", 16)
    box("Guarnição da passagem da oficina", (-1.415,1.782,1.37), (.086,.09,2.52), "Carvalho", .015)
    box("Guarnição da passagem da oficina", (-1.415,3.222,1.37), (.086,.09,2.52), "Carvalho", .015)
    box("Verga da passagem da oficina", (-1.415,2.505,2.646), (.086,1.51,.105), "Carvalho", .015)

    box("Forro do andar superior", (2.81,1.49,6.265), (8.36,9.99,.09), "Reboco_quente", .015)
    box("Parede de destaque do quarto", (.40,1.641,4.805), (3.36,.142,2.89), "Tinta_marinho", .022)
    box("Rodapé da parede do quarto", (.40,1.548,3.430), (3.35,.045,.11), "Carvalho", .011)
    box("Rodapé oposto do quarto", (.40,1.735,3.430), (3.35,.045,.11), "Carvalho", .011)
    # Divide a parede dos fundos em torno da abertura real do banheiro.
    for x,z,w,h in ((-1.065,4.81,.67,2.90),(3.58,4.81,6.76,2.90),
                    (-.30,4.486,.90,2.30),(-.30,6.151,.90,.30)):
        box("Parede dos fundos com vão", (x,6.4,z), (w,.20,h), "Reboco_quente", .011)
    for x in (-.76,.16):
        box("Montante da janela do banheiro", (x,6.37,5.812), (.065,.235,.476),"Metal_grafite",.010)
    for z in (5.628,6.002):
        box("Caixilho horizontal do banheiro", (-.3,6.37,z), (.936,.235,.067),"Metal_grafite",.010)
    box("Vidro do banheiro", (-.30,6.372,5.812), (.87,.046,.31),"Vidro",.006)
    box("Luminária do banheiro", (-.19,4.90,6.198), (.46,.48,.085), "Carvalho", .015)
    box("Difusor do banheiro", (-.19,4.90,6.145), (.39,.41,.028), "LED_ambar", .014)
    box("Assoalho do térreo", (2.8,1.5,.045), (8.4,10,.09), "Piso_madeira", 0)
    for x,y,w,d in ((1.7,1.5,6.2,10),(5.9,-2.75,2.2,1.5),(5.9,5.15,2.2,2.7)):
        box("Assoalho do andar superior", (x,y,3.34), (w,d,.04), "Piso_madeira", 0)
    box("Piso fosco do banheiro", (0,5.15,3.372), (2.55,2.35,.04), "Ladrilho_claro", 0)

    # Fechamento leve aos lados da fachada. O passeio e as duas entradas ficam livres.
    for x in (-7.22, 7.19):
        for y in (-7.02,-3.97):
            box("Pilar do jardim", (x,y,.69), (.35,.35,1.37), "Pedra_areia", .020)
            box("Capa do pilar", (x,y,1.38), (.40,.40,.068), "Reboco_quente", .017)
        for z in (.43,.97):
            box("Travessa da grade", (x,-5.49,z), (.064,2.77,.055), "Metal_grafite", .009)
        for i in range(13):
            box("Barra da grade", (x,-6.78+i*.213,.735), (.044,.044,.91), "Metal_grafite", .009)
    for x,y in ((7.17,-7.02),(-7.22,-7.02)):
        box("Arandela de poste", (x,y-.211,1.01), (.134,.069,.162), "LED_ambar", .016)
    tube("Coluna da arandela da entrada", (-.94,-3.59,1.86), (-.94,-3.59,2.12), .052, "Metal_grafite", 14)
    box("Vidro da arandela da entrada", (-.94,-3.65,1.867), (.135,.119,.228), "LED_ambar", .016)

    rng = np.random.default_rng(260)
    for x,y,z in ((2.1,-5.11,.47),(3.35,-5.08,.47),(4.72,-5.09,.46),(5.98,-5.04,.45)):
        for i in range(35):
            theta = rng.uniform(0, math.tau)
            radius = rng.uniform(.31,.48)
            height = rng.uniform(-.14,.34)
            p = (x+math.cos(theta)*radius, y+math.sin(theta)*radius, z+height)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=p)
            obj = bpy.context.object
            obj.name = "Folhagem de jardim"
            for vertex in obj.data.vertices:
                for axis, size in enumerate((.15,.085,.065)):
                    vertex.co[axis] *= size * rng.uniform(.83,1.16)
            obj.rotation_euler = (0,rng.uniform(-.55,.55),theta)
            obj.data.materials.append(palette["Folha_escura" if i%3 else "Folha_clara"])
            obj.matrix_world = root @ obj.matrix_world
        for i in range(9):
            angle = i * 2.4
            radius = rng.uniform(.25,.50)
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=.055,
                location=(x+math.cos(angle)*radius,y+math.sin(angle)*radius,z+rng.uniform(.05,.36)))
            obj = bpy.context.object
            obj.name = "Flor de jardim"
            obj.data.materials.append(palette["Flor"])
            obj.matrix_world = root @ obj.matrix_world


def base_meshes(house):
    replacements = {
        "CASA | Fachada e estrutura": ("Parede fundos superior", "Ripa telha", "Maçaneta"),
        "CASA | Garagem colecionador": (
            "Bancada", "Gaveteiro", "Puxador gaveta", "Monitor", "Tela PC", "Base monitor",
            "Teclado", "Mouse", "Scanner", "Cadeira", "Mesa pacotes", "Pé mesa pacotes",
            "Tapete abertura", "Armário ferramentas", "Painel ferramentas", "Ferramenta decorativa",
        ),
        "CASA | Sala e cozinha": (
            "Piso térreo", "Sofá", "Braço sofá", "Mesa centro", "Pé mesa centro", "Rack TV", "TV", "Tela TV",
            "Tapete sala", "Bancada cozinha", "Tampo cozinha", "Armário aéreo", "Geladeira",
            "Mesa jantar", "Pé mesa jantar", "Cadeira jantar", "Encosto cadeira", "Luz sala",
        ),
        "CASA | Quarto e banheiro": (
            "Piso superior", "Piso banheiro", "Box ducha", "Vidro box", "Vaso base", "Caixa descarga", "Gabinete pia", "Pia", "Espelho",
            "Cama estrutura", "Colchão", "Edredom", "Cabeceira", "Travesseiro", "Criado mudo",
            "Abajur", "Armário", "Puxador armário", "Tapete quarto", "Luz quarto",
        ),
    }
    meshes = []
    for group in house.children:
        prefixes = replacements.get(group.name, ())
        for obj in group.objects:
            if obj.type != "MESH" or obj.name.startswith(("Portão garagem painel", "Porta madeira")):
                continue  # As peças móveis continuam no modelo e controlador da cidade.
            name = obj.name.removeprefix("Casa | ")
            if name.startswith(prefixes + ("Pé cadeira", "Base cadeira")):
                obj.hide_set(True)
                obj.hide_render = True
            else:
                meshes.append(obj)
    return meshes


def combine(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    model = bpy.context.object
    model.name = name
    model.data.calc_loop_triangles()
    print(f"{name}: {len(model.data.loop_triangles)} triângulos, {len(model.data.materials)} materiais")
    return model


def furniture_collisions(details):
    solids = (
        "Assoalho", "Piso fosco", "Parede de destaque", "Parede dos fundos com vão",
        "Vidro do banheiro", "Forro do andar superior", "Rodapé externo", "Degrau da entrada",
        "Pilar do jardim", "Travessa da grade",
        "Bancada contínua", "Gaveteiro da oficina", "Tampo da mesa de abertura",
        "Carrinho de ferramentas", "Estante alta", "Estrutura da estante vertical",
        "Prateleira lateral de carvalho", "Assento estofado", "Encosto de cadeira",
        "Base do sofá", "Braço estofado do sofá", "Encosto do sofá", "Tampo da mesa de centro",
        "Corpo do rack", "Estrutura da cozinha", "Bancada clara", "Armário suspenso", "Geladeira",
        "Mesa redonda", "Assento da cadeira de jantar", "Colchão", "Estrado", "Cabeceira",
        "Criado-mudo", "Corpo do guarda-roupa", "Base do box", "Painel de vidro do box",
        "Bacia arredondada", "Caixa acoplada", "Gabinete do banheiro", "Bancada de cerâmica",
    )
    vertices, faces = [], []
    for obj in details:
        if not obj.name.startswith(solids):
            continue
        start = len(vertices)
        bounds = [Vector(v) for v in obj.bound_box]
        lower = [min(v[axis] for v in bounds) for axis in range(3)]
        upper = [max(v[axis] for v in bounds) for axis in range(3)]
        for tz in (0,1):
            for tx,ty in ((0,0),(1,0),(1,1),(0,1)):
                local = Vector((upper[0] if tx else lower[0],
                                upper[1] if ty else lower[1],
                                upper[2] if tz else lower[2]))
                vertices.append(obj.matrix_world @ local)
        for face in ((3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)):
            faces.append(tuple(start+i for i in face))
    data = bpy.data.meshes.new("Volumes simplificados")
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new("CasaPrincipalColisao", data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    out_glb, out_blend = map(Path, sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    with TemporaryDirectory() as directory:
        folder = Path(directory)
        palette = create_materials(folder)
        interior_materials.configure(palette, folder, material, texture_material, write_texture)
        build_finish(palette)
        details = list(bpy.context.scene.objects)
        finish_collection = bpy.data.collections.new("Acabamento editável")
        bpy.context.scene.collection.children.link(finish_collection)
        for obj in details:
            for old_collection in list(obj.users_collection):
                old_collection.objects.unlink(obj)
            finish_collection.objects.link(obj)

        city_source = Path(__file__).with_name("PackShiftRivals_Cidade_V3.blend")
        with bpy.data.libraries.load(str(city_source)) as (_, target):
            target.collections = ["PSR_04_CASA"]
        house = target.collections[0]
        bpy.context.scene.collection.children.link(house)
        original = base_meshes(house)
        bpy.ops.object.select_all(action="DESELECT")
        for screen in bpy.data.screens:
            for area in screen.areas:
                if area.type == "VIEW_3D":
                    space = area.spaces.active
                    space.shading.color_type = "MATERIAL"
                    space.overlay.show_extras = False
                    space.region_3d.view_location = (-83.0, -66.0, 2.9)
                    space.region_3d.view_rotation = Vector((-11, -15, -4)).to_track_quat("-Z", "Y")
                    space.region_3d.view_distance = 24.0
        bpy.context.preferences.filepaths.save_version = 0
        bpy.ops.wm.save_as_mainfile(filepath=str(out_blend))
        for mat in {m for obj in original for m in obj.data.materials if m is not None}:
            if mat.node_tree is None:
                continue
            shaders = [node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED"]
            for shader in shaders:
                for slot in ("Base Color","Roughness","Normal"):
                    for link in list(shader.inputs[slot].links):
                        mat.node_tree.links.remove(link)
        collision_model = furniture_collisions(details)
        original_model = combine(original, "CasaPrincipalBase")
        detail_model = combine(details, "CasaPrincipalDetalhes")
        original_model.select_set(True)
        detail_model.select_set(True)
        collision_model.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", use_selection=True,
            export_animations=False, export_cameras=False, export_lights=False, export_apply=True)


main()
