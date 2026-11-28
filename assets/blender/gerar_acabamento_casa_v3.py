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


DISPLAY_LEVELS = (2.189, 2.412, 2.635, 2.858)
TROPHY_DECK = 3.088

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
    pixel_y, pixel_x = np.indices((size, size))
    row = pixel_y//22
    joint = (pixel_y%22 < 2) | ((pixel_x + 25*(row%2))%50 < 2)
    masonry = grain + .044*np.sin(5*row+3*(pixel_x//50)) - .16*joint
    palette = {}
    for name, color, roughness, pattern, normal_strength in [
        ("Carvalho", "9B603B", .64, wood, 3.8),
        ("Tinta_marinho", "355D79", .73, paint, 6.0),
        ("Reboco_quente", "E0C5AA", .81, paint, 7.0),
        ("Terracota", "AB522F", .77, clay, 6.0),
        ("Pedra_areia", "A3998B", .84, stone, 7.0),
        ("Alvenaria_rodape", "AF9384", .82, masonry, 3.5),
    ]:
        mat = material(name, color, roughness)
        texture_material(mat, color, pattern, folder, normal_strength)
        palette[name] = mat
    palette["Metal_grafite"] = material("Metal_grafite", "35404A", .48, .20)
    palette["Folha_escura"] = material("Folha_escura", "50753B", .83)
    palette["Folha_clara"] = material("Folha_clara", "779645", .81)
    palette["Flor"] = material("Flor", "BD5850", .76)
    palette["Flor_cor de brasa"] = material("Flor_cor de brasa", "E78449", .72)
    palette["Folha_nova"] = material("Folha_nova", "9AB44E", .79)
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

    def roof_tiles(cx, half, base, rise, span_low=-3.84, span=10.68, facing_street=False):
        strips = math.ceil(span/.35)
        pitch = span/strips
        courses = math.ceil(half/.53)
        for side in (-1,1):
            for course in range(courses):
                inner,outer = course*half/courses, (course+1)*half/courses
                verts,faces,uvs = [],[],[]
                for lane in range(strips):
                    cy = span_low + (lane+.5)*pitch
                    start = len(verts)
                    for distance,lip in ((inner,.012),(min(outer+.045,half),.0)):
                        for step in range(7):
                            fraction=step/6
                            across=math.cos(math.pi*(1-fraction))*pitch*.52
                            crown=.030+.103*math.sin(math.pi*fraction)
                            z=base+rise*(1-distance/half)+.105+crown+lip
                            longitudinal, transverse = cx+side*distance, cy+across
                            point = (transverse, longitudinal, z) if facing_street else (longitudinal, transverse, z)
                            verts.append(point)
                            uvs.append(((distance+cx)*1.12,(cy+across)*.86))
                    for step in range(6):
                        a=start+step
                        face=(a,a+7,a+8,a+1)
                        faces.append(face if (side>0) != facing_street else face[::-1])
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
    box("Capacho da entrada", (0, -3.70, .195), (.96, .42, .024), "Capacho", .008)
    # Marquise de madeira sobre a porta principal com luminária embutida (Prancha 06).
    box("Marquise da entrada", (0.0, -3.96, 2.96), (1.86, .96, .16), "Carvalho", .024)
    box("Difusor da marquise", (0.0, -3.94, 2.875), (.38, .38, .024), "LED_ambar", .010)

    for x, width in ((-6.65,.70),(-1.75,.70),(1.45,1.65),(6.47,.94)):
        box("Rodapé externo", (x,-3.531,.43), (width,.10,.76), "Alvenaria_rodape", .017)
    box("Rodapé sob janela", (4.2,-3.531,.43), (3.55,.10,.76), "Alvenaria_rodape", .017)
    box("Cornija do térreo", (2.65,-3.59,3.27), (8.85,.25,.18), "Reboco_quente", .028)
    box("Acabamento da sacada", (.8,-4.83,3.34), (3.94,.12,.20), "Pedra_areia", .024)
    box("Apoio de mão da sacada", (.8,-4.80,4.34), (3.68,.13,.105), "Carvalho", .024)

    for cx, half, base, rise in ((2.8,4.55,6.30,1.35),):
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
    # Cumeeira paralela à rua para as fiadas da garagem ficarem visíveis da calçada.
    ridge, run, eave, rise = 1.49, 5.38, 3.22, 1.12
    x0, x1 = -7.30, -1.42
    roof_tiles(ridge, run, eave, rise, x0, x1-x0, facing_street=True)
    for direction in (-1, 1):
        edge = ridge + direction*run
        corners = [(x0,ridge,eave+rise+.07),(x1,ridge,eave+rise+.07),
                   (x1,edge,eave+.07),(x0,edge,eave+.07)]
        deck = corners + [(x,y,z-.13) for x,y,z in corners]
        faces = [(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]
        if direction < 0:
            faces = [face[::-1] for face in faces]
        mesh("Base da água do telhado", deck, faces, "Carvalho", [(x*.7,y*.7) for x,y,_ in deck])
        box("Calha da garagem", ((x0+x1)*.5,edge,eave-.044),(x1-x0+.14,.174,.15),
            "Metal_grafite", .029)
        box("Testeira horizontal da garagem", ((x0+x1)*.5,edge+.06*direction,eave+.057),
            (x1-x0,.155,.146), "Carvalho", .023)
        beam("Testeira lateral da garagem", (x0,ridge,eave+rise+.047),(x0,edge,eave+.047),
             .13,.17,"Carvalho",.027)
        for i in range(12):
            x = x0+.22+i*.48
            beam("Caibro aparente da garagem", (x,edge,eave-.080),
                 (x,edge-direction*.46,eave+.052),.101,.094,"Carvalho",.014)
    beam("Cumeeira cerâmica da garagem", (x0-.05,ridge,eave+rise+.195),
         (x1+.05,ridge,eave+rise+.195),.19,.155,"Terracota",.041)
    mesh("Empena da garagem", [(x0+.13,ridge-run,eave-.12),(x0+.13,ridge,eave+rise),
         (x0+.13,ridge+run,eave-.12)], [(0,1,2)], "Reboco_quente", [(0,0),(2.6,1),(5.3,0)])

    for x in (-6.43,-1.97):
        box("Perfil do portal da garagem", (x,-3.557,1.51), (.14,.16,2.84),
            "Metal_grafite", .018)
    box("Travessa sobre portão", (-4.2,-3.556,2.85), (4.55,.16,.14),
        "Metal_grafite", .018)
    for index, y in enumerate((-3.98,-4.99,-6.0,-7.01)):
        for side in (-1,1):
            offset = side*(1.214 + .012*(index%2))
            box("Placa de acesso à garagem",(-4.2+offset,y,.095),(2.40,.938,.088),
                "Pedra_areia",.027)
    for y in (-3.96,-4.90,-5.84,-6.78,-7.68):
        box("Laje do caminho da entrada", (0,y,.091),(1.36,.866,.087),"Pedra_areia",.029)
    box("Difusor da entrada de veículos",(-4.2,-3.99,3.074),(.92,.267,.078),
        "LED_ambar",.027)

    box("Fundo da coleção", (-4.2,6.287,2.455), (4.74,.065,1.12), "Tinta_marinho")
    for x in (-6.56,-1.83):
        box("Guarnição da coleção", (x,6.13,2.455), (.10,.46,1.23), "Carvalho")
    for height in (*DISPLAY_LEVELS, TROPHY_DECK):
        level = height-.27-.033
        box("Prateleira em carvalho", (-4.20,6.08,level),(4.65,.58,.066),"Carvalho",.018)
        box("Fita de luz embutida na prateleira", (-4.20,5.827,level-.038),
            (4.48,.023,.016),"LED_ambar",.007)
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
    # Veda a faixa da laje (z 3.15..3.32) na parede direita ao longo do vão da escada.
    box("Fechamento faixa laje escada", (6.90, 1.50, 3.235), (.22, 10.02, .22), "Reboco_quente", .008)
    box("Rodapé sob a escada", (4.977,.92,.154), (.031,5.65,.106), "Carvalho", .009)
    # Forro limpo no térreo (sala e cozinha, preservando o vão da escada).
    box("Forro da sala e cozinha", (1.70, 1.50, 3.065), (6.20, 9.96, .04), "Forro_claro", 0)
    box("Forro frontal sob escada", (5.90, -2.75, 3.065), (2.18, 1.50, .04), "Forro_claro", 0)
    box("Forro fundos sob escada", (5.90, 5.15, 3.065), (2.18, 2.70, .04), "Forro_claro", 0)

    # Quadro centralizado na parede frontal da sala (x 0.60..2.40), totalmente fora do vão da porta.
    box("Moldura de corrida da sala", (1.50,-3.275,1.96), (1.18,.060,.72), "Metal_grafite", .020)
    panel("Cartaz de corrida da sala", (1.50,-3.242,1.96), (1.06,.61), "Poster_corrida", reverse=True)
    # Decoração de parede da sala (cartaz + prateleira flutuante + vaso de canto) para clima de casa real.
    existing = set(scene.objects)
    box("Moldura sala esquerda", (0,0,0), (1.36,.065,.82), "Carvalho", .022)
    panel("Cartaz sala esquerda", (0,.037,0), (1.22,.70), "Poster_corrida_amarelo", reverse=True)
    sala_poster = root @ Matrix.Translation((-1.265, -.25, 1.98)) @ Matrix.Rotation(-math.pi/2,4,"Z") @ root.inverted()
    for obj in set(scene.objects) - existing:
        obj.matrix_world = sala_poster @ obj.matrix_world
    box("Prateleira parede sala", (-1.16, -1.96, 1.84), (.26, 1.05, .052), "Carvalho", .012)
    box("Livro decorativo sala 1", (-1.16, -2.24, 1.95), (.18, .05, .18), "Tinta_marinho", .006)
    box("Livro decorativo sala 2", (-1.16, -2.18, 1.94), (.18, .05, .16), "Vermelho", .006)
    box("Livro decorativo sala 3", (-1.16, -2.12, 1.95), (.18, .05, .19), "Tecido_ocre", .006)
    plant((-1.15, -1.68, 1.87), .48)
    # Prateleira apoiada no trecho sólido da parede da escada (y 1.85..2.85, sem cruzar os degraus).
    box("Prateleira acima TV", (4.84, 2.38, 1.92), (.26, 1.02, .050), "Carvalho", .012)
    box("Caixa decorativa TV", (4.84, 2.66, 2.04), (.22, .32, .19), "Tinta_marinho", .014)
    plant((4.84, 2.04, 1.95), .46)
    plant((3.15, -1.55, .10), 1.05)

    existing = set(scene.objects)
    box("Moldura de corrida da oficina", (0,0,0), (1.25,.065,.77), "Metal_grafite", .023)
    panel("Cartaz de corrida da oficina", (0,.037,0), (1.13,.66), "Poster_corrida", reverse=True)
    poster_placement = root @ Matrix.Translation((-6.769,.96,2.46)) @ Matrix.Rotation(-math.pi/2,4,"Z") @ root.inverted()
    for obj in set(scene.objects) - existing:
        obj.matrix_world = poster_placement @ obj.matrix_world
    # Cartaz amarelo na parede direita da garagem perto do portão (Prancha 07).
    existing = set(scene.objects)
    box("Moldura garagem direita", (0,0,0), (1.10,.060,.74), "Metal_grafite", .020)
    panel("Cartaz garagem direita", (0,-.035,0), (.98,.62), "Poster_corrida_amarelo", reverse=False)
    gar_right_poster = root @ Matrix.Translation((-1.535, -2.72, 1.96)) @ Matrix.Rotation(-math.pi/2,4,"Z") @ root.inverted()
    for obj in set(scene.objects) - existing:
        obj.matrix_world = gar_right_poster @ obj.matrix_world
    for x in (2.48,5.94):
        for i in range(5):
            px=x+(.088*i if x<4 else -.088*i)
            box("Prega da cortina da sala", (px,-3.235+.032*math.sin(i*2.1),1.95),
                (.117,.13,1.84), "Tecido_azul", .044)
    tube("Varão da cortina da sala", (2.32,-3.2,2.932), (6.08,-3.2,2.932), .029, "Metal_grafite", 16)
    box("Guarnição da passagem da oficina", (-1.415,1.782,1.37), (.086,.09,2.52), "Carvalho", .015)
    box("Guarnição da passagem da oficina", (-1.415,3.222,1.37), (.086,.09,2.52), "Carvalho", .015)
    box("Verga da passagem da oficina", (-1.415,2.505,2.646), (.086,1.51,.105), "Carvalho", .015)

    box("Forro do andar superior", (2.81,1.49,6.265), (8.36,9.99,.09), "Forro_claro", .015)
    box("Parede de destaque do quarto", (.40,1.641,4.805), (3.36,.142,2.89), "Tinta_marinho", .022)
    box("Rodapé da parede do quarto", (.40,1.548,3.430), (3.35,.045,.11), "Carvalho", .011)
    box("Rodapé oposto do quarto", (.40,1.735,3.430), (3.35,.045,.11), "Carvalho", .011)
    # Divide a parede dos fundos sem frestas ao redor da janela alta do banheiro (x -0.75..+0.15, z 5.34..5.86).
    for x,z,w,h in ((-1.075,4.81,.66,2.98),(3.575,4.81,6.86,2.98),
                    (-.30,4.33,.92,2.02),(-.30,6.08,.92,.46)):
        box("Parede dos fundos com vão", (x,6.4,z), (w,.21,h), "Reboco_quente", .011)
    for x in (-.75,.15):
        box("Montante da janela do banheiro", (x,6.37,5.60), (.065,.24,.56),"Metal_grafite",.010)
    for z in (5.34,5.86):
        box("Caixilho horizontal do banheiro", (-.30,6.37,z), (.94,.24,.065),"Metal_grafite",.010)
    box("Vidro do banheiro", (-.30,6.372,5.60), (.86,.042,.46),"Vidro",.006)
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
    # Caixa de correio escura no pilar direito (Prancha 06) + pedras decorativas no canteiro.
    box("Caixa de correio", (6.94, -7.02, 1.02), (.16, .28, .24), "Metal_grafite", .016)
    box("Abertura caixa de correio", (6.855, -7.02, 1.07), (.02, .20, .032), "Couro", .004)
    for rx, ry, rs in ((2.65, -5.05, .24), (3.98, -5.22, .20), (5.45, -5.45, .26), (-6.42, -5.65, .22), (-6.78, -5.50, .18)):
        box("Pedra de jardim", (rx, ry, .14), (rs * 1.25, rs, rs * .72), "Pedra_areia", rs * .28)
    tube("Coluna da arandela da entrada", (-.94,-3.59,1.86), (-.94,-3.59,2.12), .052, "Metal_grafite", 14)
    box("Vidro da arandela da entrada", (-.94,-3.65,1.867), (.135,.119,.228), "LED_ambar", .016)

    garden(mesh, tube, box, palette, root)


def garden(mesh, tube, box, palette, root):
    rng = np.random.default_rng(260)
    geometry = {}

    def leaf(start, angle, length, width, rise, material, bank=0.0):
        vertices, faces = geometry.setdefault(material, ([], []))
        x, y, z = start
        dx, dy = math.cos(angle), math.sin(angle)
        first = len(vertices)
        vertices.extend([
            (x, y, z), (x+.44*dx*length-dy*width, y+.44*dy*length+dx*width, z+rise*.49+bank),
            (x+dx*length, y+dy*length, z+rise),
            (x+.49*dx*length+dy*width, y+.49*dy*length-dx*width, z+rise*.40-bank),
            (x+.50*dx*length, y+.50*dy*length, z+rise*.60+width*.30),
        ])
        faces.extend(tuple(first+i for i in face) for face in ((0,1,4),(1,2,4),(2,3,4),(3,0,4)))

    def crown(center, size, count):
        x, y, z = center
        directions = ((-.27,.15,-.09),(.24,.08,.11),(.06,-.29,.12),(.02,.12,.30))
        for i, (ox,oy,oz) in enumerate(directions):
            point = (x+ox*size[0],y+oy*size[1],z+oz*size[2])
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1, location=point)
            obj = bpy.context.object
            obj.name = "Volume interno da copa"
            for vertex in obj.data.vertices:
                perturbation = rng.uniform(.86,1.12)
                for axis in range(3):
                    vertex.co[axis] *= size[axis] * perturbation * .58
            for face in obj.data.polygons:
                face.use_smooth = True
            obj.data.materials.append(palette["Folha_escura" if i%2 else "Folha_clara"])
            obj.matrix_world = root @ Matrix.Translation(point)
        for i in range(count):
            azimuth = rng.uniform(0, math.tau)
            height = rng.uniform(-.94, .98)
            radius = math.sqrt(1-height*height) * rng.uniform(.43, .93)
            start = (x+math.cos(azimuth)*radius*size[0], y+math.sin(azimuth)*radius*size[1],
                     z+height*size[2])
            leaf_colors = ("Folha_escura", "Folha_clara", "Folha_nova")
            leaf(start, azimuth+rng.uniform(-.65,.65), rng.uniform(.21,.39)*size[0],
                 rng.uniform(.10,.19)*size[0], rng.uniform(-.25,.29)*size[2], leaf_colors[i%3],
                 rng.uniform(-.12,.12)*size[2])

    for x,y,z,scale in ((2.13,-4.51,.59,.43),(3.28,-4.83,.57,.48),(4.72,-5.18,.58,.48),
                        (6.10,-5.22,.67,.63),(-6.91,-5.20,.61,.50)):
        tube("Galho do canteiro",(x,y,.095),(x+.07,y+.03,z+.08),.030,"Carvalho",9)
        crown((x,y,z),(scale,scale*.89,scale*.73),115)
        if 2 < x < 5:
            for i in range(32):
                angle = i*2.4
                radius = rng.uniform(.22,.45)
                center = (x+math.cos(angle)*radius,y+math.sin(angle)*radius,z+rng.uniform(.09,.30))
                for petal in range(5):
                    leaf(center, angle+petal*math.tau/5,.077,.031,-.012,
                         "Flor" if i%3 else "Flor_cor de brasa")

    tube("Tronco do jardim",(-7.00,-5.89,.08),(-6.97,-5.87,2.49),.122,"Carvalho",10)
    for end in ((-7.41,-5.80,3.23),(-6.41,-5.53,3.44),(-7.02,-6.57,3.71),
                (-6.68,-6.1,4.29),(-7.27,-5.19,3.86)):
        tube("Ramo da árvore",(-6.97,-5.87,2.22),end,.064,"Carvalho",9)
        crown(end,(.91,.83,.64),145)

    tube("Vaso da entrada",(.93,-4.01,.10),(.93,-4.01,.47),.165,"Pedra_areia",18)
    tube("Borda do vaso da entrada",(.93,-4.01,.435),(.93,-4.01,.489),.179,"Pedra_areia",18)
    tube("Terra do vaso da entrada",(.93,-4.01,.49),(.93,-4.01,.498),.150,"Metal_grafite",18)
    for i in range(13):
        theta = i*2.4
        leaf((.93+math.cos(theta)*.075,-4.01+math.sin(theta)*.075,.47),theta,
             rng.uniform(.12,.33),rng.uniform(.032,.066),rng.uniform(.39,.90),
             ("Folha_escura","Folha_clara","Folha_nova")[i%3])
    box("Floreira da sacada", (-.82,-4.66,4.15), (.51,.34,.31), "Terracota",.036)
    for i in range(63):
        fall = rng.uniform(0,1.08)
        leaf((-.81+rng.uniform(-.23,.23),-4.81-rng.uniform(.02,.19),4.30-fall),
             rng.uniform(-math.pi,math.pi),rng.uniform(.12,.23),.085,-.068,
             ("Folha_escura","Folha_clara","Folha_nova")[i%3])

    # Baixa densidade nas bordas da grama e nos intervalos entre as placas.
    for i in range(380):
        if i < 160:
            x, y = rng.uniform(-6.57,-1.83), (-4.49,-5.50,-6.51)[i%3] + rng.uniform(-.025,.025)
        else:
            x, y = rng.uniform(1.15,6.89), rng.uniform(-7.02,-4.55)
        leaf((x,y,.083),rng.uniform(0,math.tau),.048,rng.uniform(.009,.014),
             rng.uniform(.055,.115), "Folha_nova" if i%3 else "Folha_clara")

    for material, (vertices, faces) in geometry.items():
        mesh("Vegetação • " + material, vertices, faces, material, [(0,0)]*len(vertices))


def base_meshes(house):
    replacements = {
        "CASA | Fachada e estrutura": ("Parede fundos superior", "Ripa telha", "Maçaneta"),
        "CASA | Jardim": ("Entrada garagem", "Passo jardim", "Casa arbusto", "Casa flor"),
        "CASA | Garagem colecionador": (
            "Bancada", "Gaveteiro", "Puxador gaveta", "Monitor", "Tela PC", "Base monitor",
            "Teclado", "Mouse", "Scanner", "Cadeira", "Mesa pacotes", "Pé mesa pacotes",
            "Tapete abertura", "Armário ferramentas", "Painel ferramentas", "Ferramenta decorativa",
            "Prateleira coleção", "LED coleção", "Lateral estante", "Prateleira troféus",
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
            garage_roof = group.name == "CASA | Fachada e estrutura" and obj.location.x < -1.5 and name.startswith(
                ("Telhado terracota", "Cumeeira", "Casa empena")
            )
            if garage_roof or name.startswith(prefixes + ("Pé cadeira", "Base cadeira")):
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


def display_mounts(scene):
    root = bpy.data.objects.new("SuportesExposicao", None)
    scene.collection.objects.link(root)
    for row, height in enumerate(DISPLAY_LEVELS):
        for column in range(6):
            slot = bpy.data.objects.new(f"COLLECTION_SLOT_{row*6+column+1:02}", None)
            scene.collection.objects.link(slot)
            slot.parent = root
            slot.location = (-76.92-column*.75, -71.97, height)
    for column in range(5):
        slot = bpy.data.objects.new(f"TROPHY_SLOT_{column+1:02}", None)
        scene.collection.objects.link(slot)
        slot.parent = root
        slot.location = (-77.10-column*.85, -72.01, TROPHY_DECK)
    return [root, *root.children]


def export_trophy(path, palette):
    gold = material("Latão polido", "DFB053", .31, .72)
    segments = 24
    profile = ((.054,.029),(.058,.039),(.049,.046),(.027,.052),(.015,.075),
               (.023,.096),(.047,.109),(.059,.131),(.067,.170),(.078,.205),
               (.078,.213),(.068,.214),(.063,.206),(.056,.176),(.045,.142),(.026,.121),(.008,.116))
    verts = [(radius*math.cos(a*math.tau/segments),radius*math.sin(a*math.tau/segments),height)
             for radius,height in profile for a in range(segments)]
    faces = [tuple(reversed(range(segments)))]
    for row in range(len(profile)-1):
        for a in range(segments):
            b = row*segments+a
            c = row*segments+(a+1)%segments
            faces.append((b,c,c+segments,b+segments))
    faces.append(tuple(range((len(profile)-1)*segments,len(profile)*segments)))
    for side in (-1,1):
        path_points = [Vector((side*x,0,z)) for x,z in
                       ((.061,.190),(.086,.199),(.102,.192),(.105,.175),
                        (.094,.152),(.078,.140),(.056,.137))]
        start = len(verts)
        for i, point in enumerate(path_points):
            tangent = (path_points[min(i+1,len(path_points)-1)]-path_points[max(i-1,0)]).normalized()
            across = tangent.cross(Vector((0,1,0)))
            for j in range(8):
                angle = j*math.tau/8
                verts.append(tuple(point+.0075*(across*math.cos(angle)+Vector((0,math.sin(angle),0)))))
        for row in range(len(path_points)-1):
            for j in range(8):
                a = start+row*8+j
                b = start+row*8+(j+1)%8
                faces.append((a,a+8,b+8,b))
    data = bpy.data.meshes.new("Taça e alças")
    data.from_pydata(verts, [], faces)
    data.update()
    data.materials.append(gold)
    for face in data.polygons:
        face.use_smooth = True
    cup = bpy.data.objects.new("Taça", data)
    bpy.context.scene.collection.objects.link(cup)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0,0,.017))
    base = bpy.context.object
    base.name = "Base do troféu"
    for vertex in base.data.vertices:
        vertex.co.x *= .129
        vertex.co.y *= .112
        vertex.co.z *= .034
    base.data.materials.append(palette["Metal_grafite"])
    bevel = base.modifiers.new("Borda da base", "BEVEL")
    bevel.width, bevel.segments = .005, 2
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    combine([cup,base], "TrofeuOficina")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                            export_apply=True, export_cameras=False, export_lights=False)


def furniture_collisions(details):
    solids = (
        "Assoalho", "Piso fosco", "Parede de destaque", "Parede dos fundos com vão",
        "Vidro do banheiro", "Forro do andar superior", "Rodapé externo", "Degrau da entrada",
        "Pilar do jardim", "Travessa da grade", "Placa de acesso", "Laje do caminho", "Tronco do jardim",
        "Bancada contínua", "Gaveteiro da oficina", "Tampo da mesa de abertura",
        "Carrinho de ferramentas", "Estante alta", "Estrutura da estante vertical",
        "Estrutura da estante direita", "Prateleira direita da garagem", "Gaveteiro vermelho da estante direita",
        "Prateleira lateral de carvalho", "Prateleira em carvalho", "Assento estofado", "Encosto de cadeira",
        "Assento da banqueta",
        "Base do sofá", "Braço estofado do sofá", "Encosto do sofá", "Tampo da mesa de centro",
        "Corpo do rack", "Estrutura da cozinha", "Bancada clara", "Armário suspenso", "Geladeira",
        "Mesa redonda", "Assento da cadeira de jantar", "Colchão", "Estrado", "Cabeceira",
        "Criado-mudo", "Corpo do guarda-roupa", "Vitrine superior", "Lateral vitrine superior",
        "Base do box", "Painel de vidro do box",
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
        mounts = display_mounts(bpy.context.scene)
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
        for mount in mounts:
            mount.select_set(True)
        bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", use_selection=True,
            export_animations=False, export_cameras=False, export_lights=False, export_apply=True)
        export_trophy(out_glb.with_name("casa_v3_trofeu.glb"), palette)


main()
