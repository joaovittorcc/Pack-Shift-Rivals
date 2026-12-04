"""PACK SHIFT RIVALS | Árvores finas de calçada (modelos próprios, low poly).

Gera 4 árvores de rua com tronco fino e copa estreita (~1,6-1,8 m de largura, ~4,5 m de altura),
pensadas para caber na faixa de 3,2 m do passeio sem invadir a rua nem as fachadas:
  arvore_rua_redonda   (avenida)       copa de 3 bolas facetadas
  arvore_rua_coluna    (ruas da praça) copa alongada em coluna
  arvore_rua_conica    (anel externo)  pinheirinho de 3 cones
  arvore_rua_vermelha  (destaques)     igual à redonda, folhas vermelhas de outono
Cada árvore sai como UM objeto (malha única com materiais Tronco/FolhaA/FolhaB) para a Godot montar MultiMesh.

Uso: blender -b --factory-startup --python tools/gerar_arvores_rua.py
"""
import math
import random
from pathlib import Path

import bpy
import bmesh

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'assets' / 'models' / 'vegetation' / 'street'

TRUNK = (0.40, 0.25, 0.15)
GREEN_A = (0.19, 0.44, 0.13)
GREEN_B = (0.29, 0.55, 0.17)
RED_A = (0.62, 0.13, 0.08)
RED_B = (0.80, 0.27, 0.10)


def mat(name, col, rough=0.85):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = (*col, 1.0)
    p.inputs['Roughness'].default_value = rough
    m.diffuse_color = (*col, 1.0)
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def jitter(bm, rng, amount):
    for v in bm.verts:
        v.co.x += rng.uniform(-amount, amount)
        v.co.y += rng.uniform(-amount, amount)
        v.co.z += rng.uniform(-amount * 0.6, amount * 0.6)


def add_trunk(bm, height, r0, r1, mat_index, sides=7):
    geom = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=sides,
                                 radius1=r0, radius2=r1, depth=height)
    verts = geom['verts']
    bmesh.ops.translate(bm, verts=verts, vec=(0, 0, height / 2))
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_index


def add_blob(bm, rng, center, radius, scale_z, mat_index, subdiv=2, jit=0.05):
    tmp = bmesh.new()
    bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=radius)
    for v in tmp.verts:
        v.co.z *= scale_z
    jitter(tmp, rng, radius * jit / 0.6)
    for v in tmp.verts:
        v.co.x += center[0]
        v.co.y += center[1]
        v.co.z += center[2]
    _merge(bm, tmp, mat_index)


def add_cone(bm, rng, base_z, radius, height, mat_index, sides=8):
    tmp = bmesh.new()
    bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=True, segments=sides,
                          radius1=radius, radius2=0.0, depth=height)
    jitter(tmp, rng, radius * 0.06)
    for v in tmp.verts:
        v.co.z += base_z + height / 2
    _merge(bm, tmp, mat_index)


def _merge(bm, tmp, mat_index):
    tmp.verts.ensure_lookup_table()
    vmap = {}
    for v in tmp.verts:
        vmap[v] = bm.verts.new(v.co)
    for f in tmp.faces:
        nf = bm.faces.new([vmap[v] for v in f.verts])
        nf.material_index = mat_index
    tmp.free()


def finish(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = False
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def export(ob, name):
    OUT.mkdir(parents=True, exist_ok=True)
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=str(OUT / f'{name}.glb'), export_format='GLB',
                              use_selection=True, export_apply=True, export_yup=True)
    d = ob.dimensions
    print(f'EXPORT {name}: largura {max(d.x, d.y):.2f} m, altura {d.z:.2f} m, tris {sum(len(p.vertices) - 2 for p in ob.data.polygons)}')


def redonda(name, leaf_a, leaf_b, seed):
    reset()
    rng = random.Random(seed)
    mats = [mat('Tronco', TRUNK), mat(name + '_FolhaA', leaf_a), mat(name + '_FolhaB', leaf_b)]
    bm = bmesh.new()
    add_trunk(bm, 2.6, 0.11, 0.07, 0)
    add_blob(bm, rng, (0.0, 0.0, 2.95), 0.9, 1.08, 1)
    add_blob(bm, rng, (0.22, 0.12, 3.75), 0.58, 1.05, 2)
    add_blob(bm, rng, (-0.24, -0.14, 3.45), 0.52, 1.0, 2)
    export(finish(name, bm, mats), name)


def coluna(name, seed):
    reset()
    rng = random.Random(seed)
    mats = [mat('Tronco', TRUNK), mat(name + '_FolhaA', GREEN_A), mat(name + '_FolhaB', GREEN_B)]
    bm = bmesh.new()
    add_trunk(bm, 2.0, 0.10, 0.07, 0)
    add_blob(bm, rng, (0.0, 0.0, 3.0), 0.74, 1.7, 1)
    add_blob(bm, rng, (0.12, -0.08, 4.05), 0.42, 1.3, 2)
    add_blob(bm, rng, (-0.14, 0.10, 2.35), 0.48, 1.0, 2)
    export(finish(name, bm, mats), name)


def conica(name, seed):
    reset()
    rng = random.Random(seed)
    mats = [mat('Tronco', TRUNK), mat(name + '_FolhaA', (0.16, 0.38, 0.20)), mat(name + '_FolhaB', (0.22, 0.47, 0.24))]
    bm = bmesh.new()
    add_trunk(bm, 1.2, 0.09, 0.06, 0)
    add_cone(bm, rng, 0.9, 0.85, 1.7, 1)
    add_cone(bm, rng, 2.0, 0.66, 1.5, 2)
    add_cone(bm, rng, 3.0, 0.44, 1.5, 1)
    export(finish(name, bm, mats), name)


redonda('arvore_rua_redonda', GREEN_A, GREEN_B, 11)
coluna('arvore_rua_coluna', 23)
conica('arvore_rua_conica', 37)
redonda('arvore_rua_vermelha', RED_A, RED_B, 53)
