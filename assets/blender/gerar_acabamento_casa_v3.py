"""Gera o acabamento visual da casa da Cidade V3 no Blender 5.3.

Execute com blender -b --python ... -- <GLB de saída> <BLEND editável>.
A origem e a rotação correspondem à raiz CASA_JOGADOR do arquivo mestre.
"""
import math
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import bpy
import numpy as np
from mathutils import Matrix, Vector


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
    wood = .031*np.sin(44*y+1.15*np.sin(3*x)) + .023*np.sin(73*y+.65*np.sin(5*x)) + .024*np.cos(9*y+np.sin(2*x)) + grain
    paint = .007*np.sin(36*x+12*y) + .008*np.cos(25*y-9*x) + grain
    clay = .026*np.sin(2*x+3*y) + .009*np.cos(54*x)*np.sin(49*y) + grain
    stone = .024*np.cos(4*x-3*y)+.016*np.sin(8*y+7*x)+grain
    palette = {}
    for name, color, roughness, pattern, normal_strength in [
        ("Carvalho", "9B603B", .59, wood, 9.0),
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

    def box(name, point, size, finish, bevel=.015, rotation=None):
        bpy.ops.mesh.primitive_cube_add(size=1, location=point)
        obj = bpy.context.object
        obj.name = name
        for vertex in obj.data.vertices:
            for axis in range(3):
                vertex.co[axis] *= size[axis]
        if rotation:
            obj.rotation_mode = "QUATERNION"
            obj.rotation_quaternion = rotation
        uv = obj.data.uv_layers.active.data
        for face in obj.data.polygons:
            normal_axis = max(range(3), key=lambda axis: abs(face.normal[axis]))
            axes = ((1, 2), (0, 2), (0, 1))[normal_axis]
            for loop in face.loop_indices:
                vertex = obj.data.vertices[obj.data.loops[loop].vertex_index].co
                uv[loop].uv = (vertex[axes[0]] * .7, vertex[axes[1]] * .7)
        obj.data.materials.append(palette[finish])
        if bevel > 0:
            chamfer = obj.modifiers.new("Chanfro", "BEVEL")
            chamfer.width, chamfer.segments = bevel, 2
            chamfer.harden_normals = True
            bpy.ops.object.modifier_apply(modifier=chamfer.name)
        obj.matrix_world = root @ obj.matrix_world
        return obj

    def beam(name, a, b, depth, height, finish, bevel=.014):
        origin, end = Vector(a), Vector(b)
        direction = end - origin
        box(name, (origin + end) * .5, (direction.length, depth, height),
            finish, bevel, direction.to_track_quat("X", "Y"))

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
    box("Acabamento da bancada", (-4.2,5.134,.905), (4.71,.052,.162), "Carvalho", .018)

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


def main():
    out_glb, out_blend = map(Path, sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    with TemporaryDirectory() as directory:
        palette = create_materials(Path(directory))
        build_finish(palette)
        details = list(bpy.context.scene.objects)
        finish_collection = bpy.data.collections.new("Acabamento editável")
        bpy.context.scene.collection.children.link(finish_collection)
        for obj in details:
            for old_collection in list(obj.users_collection):
                old_collection.objects.unlink(obj)
            finish_collection.objects.link(obj)

        city_source = Path(__file__).with_name("PackShiftRivals_Cidade_V3.blend")
        if city_source.is_file():
            with bpy.data.libraries.load(str(city_source)) as (_, target):
                target.collections = ["PSR_04_CASA"]
            bpy.context.scene.collection.children.link(target.collections[0])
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
        for obj in details:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = details[0]
        bpy.ops.object.join()
        model = bpy.context.object
        model.name = "AcabamentoCasaV3"
        model.data.calc_loop_triangles()
        print(f"Acabamento: {len(model.data.loop_triangles)} triângulos, {len(model.data.materials)} materiais")
        bpy.ops.export_scene.gltf(filepath=str(out_glb), export_format="GLB", use_selection=True,
            export_animations=False, export_cameras=False, export_lights=False)


main()
