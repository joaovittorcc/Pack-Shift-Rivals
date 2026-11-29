"""Generates 100% original stylized cartoon NPC + 6 map decoration props (.glb) in Blender 5.3
for Pack Shift Rivals Cidade V3. Smooth-shaded, beveled, lightweight, vibrant palette.
"""
import math
import pathlib
import bpy
from mathutils import Vector

PROJ = pathlib.Path(r"c:\Users\Evojota\dev\Godot\Pack Shift Rivals")
OUT_NPCS = PROJ / "assets" / "models" / "npcs"
OUT_PROPS = PROJ / "assets" / "models" / "props"
OUT_NPCS.mkdir(parents=True, exist_ok=True)
OUT_PROPS.mkdir(parents=True, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, rgba, rough=0.65, metal=0.0, alpha=1.0, emission=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgba[:3], 1.0)
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Alpha"].default_value = alpha
    if emission > 0.0:
        bs.inputs["Emission Color"].default_value = (*rgba[:3], 1.0)
        bs.inputs["Emission Strength"].default_value = emission
    if alpha < 1.0 and hasattr(m, "surface_render_method"):
        m.surface_render_method = "DITHERED"
    return m


def smooth(obj):
    if obj.type == "MESH" and obj.data:
        for p in obj.data.polygons:
            p.use_smooth = True


def add_uv_sphere(name, loc, scale, mat, segs=16, rings=10, parent=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    smooth(o)
    if parent:
        o.parent = parent
    return o


def add_bevel_box(name, loc, dims, mat, bevel=0.04, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mod = o.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    bpy.ops.object.modifier_apply(modifier="Bevel")
    o.data.materials.append(mat)
    smooth(o)
    if parent:
        o.parent = parent
    return o


def add_cyl(name, loc, r1, r2, depth, mat, verts=16, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat)
    smooth(o)
    if parent:
        o.parent = parent
    return o


def export_all_glb(path: pathlib.Path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_lights=False,
        export_cameras=False,
    )
    print(f"EXPORTED: {path.name} ({path.stat().st_size / 1024:.1f} KB)")


# =========================================================================
# 1. STYLIZED ARTICULATED CARTOON NPC (npc_stylized.glb)
# Facing -Y in Blender -> exports facing +Z in Godot!
# Separate named pivot empties for live Godot idle / wave / look-at animation.
# =========================================================================
def build_stylized_npc():
    reset_scene()
    m_skin = make_mat("Skin", (0.95, 0.78, 0.65), rough=0.58)
    m_shirt = make_mat("Shirt", (0.92, 0.28, 0.24), rough=0.65)
    m_accent = make_mat("Accent", (0.98, 0.84, 0.24), rough=0.5)
    m_pants = make_mat("Pants", (0.16, 0.22, 0.34), rough=0.78)
    m_shoes = make_mat("Shoes", (0.96, 0.96, 0.98), rough=0.52)
    m_hair = make_mat("Hair", (0.22, 0.14, 0.1), rough=0.72)
    m_cap = make_mat("Cap", (0.14, 0.48, 0.92), rough=0.62)
    m_eye = make_mat("Eye", (0.06, 0.08, 0.12), rough=0.15)
    m_white = make_mat("EyeWhite", (0.99, 0.99, 1.0), rough=0.2)

    def make_pivot(name, loc, parent=None):
        e = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(e)
        e.location = loc
        if parent:
            e.parent = parent
        return e

    root = make_pivot("NpcRig", (0, 0, 0))
    torso_piv = make_pivot("TorsoPivot", (0, 0, 0.88), root)
    head_piv = make_pivot("HeadPivot", (0, 0, 0.54), torso_piv)
    arm_l_piv = make_pivot("ArmLPivot", (-0.31, 0, 0.42), torso_piv)
    arm_r_piv = make_pivot("ArmRPivot", (0.31, 0, 0.42), torso_piv)
    leg_l_piv = make_pivot("LegLPivot", (-0.13, 0, 0.82), root)
    leg_r_piv = make_pivot("LegRPivot", (0.13, 0, 0.82), root)

    # Torso (stylized sporty jacket + chest stripe + collar)
    add_cyl("TorsoBody", (0, 0, 0.24), 0.21, 0.25, 0.56, m_shirt, verts=16, parent=torso_piv)
    add_uv_sphere("Shoulders", (0, 0, 0.45), (0.27, 0.18, 0.14), m_shirt, parent=torso_piv)
    add_bevel_box("ChestStripe", (0, -0.22, 0.28), (0.34, 0.05, 0.09), m_accent, bevel=0.015, parent=torso_piv)
    add_cyl("Collar", (0, 0, 0.53), 0.13, 0.14, 0.07, m_accent, verts=14, parent=torso_piv)
    add_uv_sphere("HipsMesh", (0, 0, 0.0), (0.21, 0.16, 0.11), m_pants, parent=torso_piv)

    # Head + cartoon eyes + brows + hair/cap
    add_cyl("Neck", (0, 0, 0.05), 0.075, 0.08, 0.1, m_skin, verts=12, parent=head_piv)
    add_uv_sphere("HeadMesh", (0, 0, 0.24), (0.22, 0.21, 0.24), m_skin, segs=20, rings=12, parent=head_piv)
    # Ears
    add_uv_sphere("EarL", (-0.21, 0.0, 0.23), (0.045, 0.04, 0.06), m_skin, segs=10, rings=8, parent=head_piv)
    add_uv_sphere("EarR", (0.21, 0.0, 0.23), (0.045, 0.04, 0.06), m_skin, segs=10, rings=8, parent=head_piv)
    # Expressive cartoon eyes facing -Y
    for sx, tag in [(-0.08, "L"), (0.08, "R")]:
        add_uv_sphere(f"EyeWhite_{tag}", (sx, -0.185, 0.25), (0.044, 0.025, 0.052), m_white, segs=12, rings=8, parent=head_piv)
        add_uv_sphere(f"Pupil_{tag}", (sx, -0.205, 0.25), (0.024, 0.016, 0.032), m_eye, segs=10, rings=8, parent=head_piv)
    # Friendly nose
    add_uv_sphere("Nose", (0, -0.21, 0.19), (0.032, 0.038, 0.028), m_skin, segs=10, rings=8, parent=head_piv)
    # Hair back + sporty cap
    add_uv_sphere("HairBack", (0, 0.04, 0.28), (0.23, 0.21, 0.21), m_hair, segs=16, rings=10, parent=head_piv)
    add_uv_sphere("CapCrown", (0, -0.01, 0.34), (0.235, 0.23, 0.15), m_cap, segs=16, rings=10, parent=head_piv)
    add_bevel_box("CapBrim", (0, -0.22, 0.32), (0.31, 0.18, 0.032), m_cap, bevel=0.012, rot=(0.12, 0, 0), parent=head_piv)

    # Arms + rounded cartoon hands
    for piv, tag in [(arm_l_piv, "L"), (arm_r_piv, "R")]:
        add_uv_sphere(f"Shoulder_{tag}", (0, 0, 0.0), (0.085, 0.085, 0.085), m_shirt, segs=12, rings=8, parent=piv)
        add_cyl(f"UpperArm_{tag}", (0, 0, -0.22), 0.068, 0.078, 0.44, m_shirt, verts=12, parent=piv)
        add_uv_sphere(f"Hand_{tag}", (0, 0, -0.47), (0.065, 0.06, 0.075), m_skin, segs=12, rings=8, parent=piv)

    # Legs + chunky cartoon sneakers
    for piv, tag in [(leg_l_piv, "L"), (leg_r_piv, "R")]:
        add_cyl(f"Leg_{tag}", (0, 0, -0.35), 0.078, 0.095, 0.68, m_pants, verts=12, parent=piv)
        add_bevel_box(f"Shoe_{tag}", (0, -0.05, -0.74), (0.16, 0.28, 0.13), m_shoes, bevel=0.035, parent=piv)
        add_bevel_box(f"ShoeSole_{tag}", (0, -0.05, -0.80), (0.17, 0.29, 0.035), m_accent, bevel=0.012, parent=piv)

    export_all_glb(OUT_NPCS / "npc_stylized.glb")


# =========================================================================
# 2. PROP: ROUNDED POTTED PLANT (prop_potted_plant.glb)
# =========================================================================
def build_potted_plant():
    reset_scene()
    m_pot = make_mat("Pot", (0.86, 0.38, 0.18), rough=0.62)
    m_soil = make_mat("Soil", (0.34, 0.22, 0.12), rough=0.92)
    m_leaf1 = make_mat("LeafBright", (0.22, 0.72, 0.26), rough=0.65)
    m_leaf2 = make_mat("LeafLime", (0.42, 0.84, 0.24), rough=0.65)

    add_cyl("PotBody", (0, 0, 0.28), 0.24, 0.32, 0.56, m_pot, verts=16)
    add_cyl("PotRim", (0, 0, 0.56), 0.34, 0.34, 0.08, m_pot, verts=16)
    add_cyl("SoilDisc", (0, 0, 0.54), 0.29, 0.29, 0.04, m_soil, verts=14)

    # Lush radiating stylized bush puffs + tall leaves
    add_uv_sphere("BushCenter", (0, 0, 0.88), (0.34, 0.34, 0.32), m_leaf1, segs=14, rings=10)
    for i in range(6):
        ang = i * (math.tau / 6.0)
        x = math.cos(ang) * 0.24
        y = math.sin(ang) * 0.24
        mat = m_leaf2 if i % 2 == 0 else m_leaf1
        add_uv_sphere(f"LeafPuff_{i}", (x, y, 0.78 + (i % 2) * 0.14), (0.22, 0.22, 0.2), mat, segs=12, rings=8)
    add_uv_sphere("BushTop", (0, 0, 1.15), (0.24, 0.24, 0.22), m_leaf2, segs=12, rings=8)

    export_all_glb(OUT_PROPS / "prop_potted_plant.glb")


# =========================================================================
# 3. PROP: CAFE TABLE + 2 CHAIRS + PARASOL (prop_cafe_table_set.glb)
# =========================================================================
def build_cafe_table_set():
    reset_scene()
    m_wood = make_mat("CafeWood", (0.72, 0.44, 0.2), rough=0.52)
    m_metal = make_mat("CafeMetal", (0.2, 0.24, 0.3), rough=0.35, metal=0.6)
    m_umbrella = make_mat("UmbrellaRed", (0.94, 0.26, 0.2), rough=0.68)
    m_cream = make_mat("UmbrellaCream", (0.98, 0.94, 0.82), rough=0.68)

    # Round table
    add_cyl("TableBase", (0, 0, 0.03), 0.36, 0.32, 0.06, m_metal, verts=16)
    add_cyl("TableLeg", (0, 0, 0.38), 0.055, 0.055, 0.72, m_metal, verts=12)
    add_cyl("TableTop", (0, 0, 0.76), 0.62, 0.62, 0.06, m_wood, verts=20)
    # Umbrella pole + stylized umbrella canopy
    add_cyl("UmbrellaPole", (0, 0, 1.55), 0.035, 0.035, 1.6, m_metal, verts=10)
    add_cyl("UmbrellaCanopy", (0, 0, 2.38), 1.25, 0.08, 0.42, m_umbrella, verts=8)
    add_cyl("UmbrellaTrim", (0, 0, 2.15), 1.26, 1.25, 0.08, m_cream, verts=8)

    # 2 stylized chairs facing the table
    for side in (-1.0, 1.0):
        cx = side * 0.92
        add_cyl(f"ChairSeat_{side}", (cx, 0, 0.46), 0.24, 0.24, 0.05, m_wood, verts=14)
        add_bevel_box(f"ChairBack_{side}", (cx + side * 0.22, 0, 0.74), (0.06, 0.42, 0.34), m_wood, bevel=0.02)
        for lx in (-0.15, 0.15):
            for ly in (-0.15, 0.15):
                add_cyl(f"ChairLeg_{side}_{lx}_{ly}", (cx + lx, ly, 0.23), 0.024, 0.024, 0.46, m_metal, verts=8)

    export_all_glb(OUT_PROPS / "prop_cafe_table_set.glb")


# =========================================================================
# 4. PROP: COLLECTOR DISPLAY PEDESTAL (prop_display_pedestal.glb)
# =========================================================================
def build_display_pedestal():
    reset_scene()
    m_base = make_mat("PedestalBody", (0.16, 0.2, 0.3), rough=0.38, metal=0.25)
    m_gold = make_mat("PedestalRing", (1.0, 0.8, 0.2), rough=0.24, metal=0.82, emission=0.4)
    m_top = make_mat("PedestalTop", (0.94, 0.95, 0.98), rough=0.28, metal=0.1)

    add_cyl("PedestalFoot", (0, 0, 0.06), 0.64, 0.56, 0.12, m_base, verts=24)
    add_cyl("PedestalColumn", (0, 0, 0.48), 0.46, 0.52, 0.76, m_base, verts=24)
    add_cyl("PedestalTrimRing", (0, 0, 0.86), 0.56, 0.56, 0.06, m_gold, verts=24)
    add_cyl("PedestalPlate", (0, 0, 0.91), 0.52, 0.52, 0.05, m_top, verts=24)

    export_all_glb(OUT_PROPS / "prop_display_pedestal.glb")


# =========================================================================
# 5. PROP: BOOSTER BOXES & PACK STACK (prop_pack_box_stack.glb)
# =========================================================================
def build_pack_box_stack():
    reset_scene()
    m_box_blue = make_mat("BoxBlue", (0.16, 0.54, 0.96), rough=0.38)
    m_box_red = make_mat("BoxRed", (0.96, 0.26, 0.22), rough=0.38)
    m_box_gold = make_mat("BoxGold", (1.0, 0.78, 0.14), rough=0.32, metal=0.35)
    m_box_purple = make_mat("BoxPurple", (0.64, 0.28, 0.92), rough=0.38)
    m_stripe = make_mat("PackStripe", (0.98, 0.98, 1.0), rough=0.3)

    # Display booster box + foil packs fanned neatly on table/island
    add_bevel_box("MainDisplayBox", (0.0, 0.0, 0.14), (0.42, 0.28, 0.28), m_box_blue, bevel=0.025)
    add_bevel_box("BoxHeader", (0.0, 0.12, 0.34), (0.4, 0.04, 0.22), m_box_gold, bevel=0.015)
    add_bevel_box("RedBox", (-0.38, -0.06, 0.1), (0.28, 0.22, 0.2), m_box_red, bevel=0.02, rot=(0, 0, 0.22))
    add_bevel_box("PurpleBox", (0.38, 0.04, 0.11), (0.26, 0.22, 0.22), m_box_purple, bevel=0.02, rot=(0, 0, -0.18))
    for i in range(4):
        add_bevel_box(
            f"FoilPack_{i}",
            (-0.14 + i * 0.09, -0.24, 0.025 + i * 0.018),
            (0.14, 0.2, 0.022),
            m_box_gold if i == 3 else m_stripe,
            bevel=0.008,
            rot=(0.0, 0.0, -0.15 + i * 0.1),
        )

    export_all_glb(OUT_PROPS / "prop_pack_box_stack.glb")


# =========================================================================
# 6. PROP: SIDEWALK A-FRAME RACING SIGN (prop_aframe_sign.glb)
# =========================================================================
def build_aframe_sign():
    reset_scene()
    m_frame = make_mat("SignFrame", (0.24, 0.16, 0.11), rough=0.55)
    m_board = make_mat("SignBoard", (0.09, 0.11, 0.15), rough=0.78)
    m_yellow = make_mat("SignAccent", (1.0, 0.78, 0.16), rough=0.42, emission=0.25)
    m_white = make_mat("SignWhite", (0.98, 0.98, 1.0), rough=0.45)

    tilt = 0.22
    # Right-side-up A-frame: tops meet at hinge (y=0, z~1.02), wide feet rest flat on floor (z=0)
    add_bevel_box("BoardFront", (0, -0.15, 0.52), (0.68, 0.05, 1.04), m_frame, bevel=0.015, rot=(-tilt, 0, 0))
    add_bevel_box("BoardBack", (0, 0.15, 0.52), (0.68, 0.05, 1.04), m_frame, bevel=0.015, rot=(tilt, 0, 0))
    add_bevel_box("TopHinge", (0, 0.0, 1.03), (0.70, 0.09, 0.06), m_frame, bevel=0.015)
    add_bevel_box("CrossBraceL", (-0.30, 0.0, 0.24), (0.03, 0.42, 0.03), m_frame, bevel=0.005)
    add_bevel_box("CrossBraceR", (0.30, 0.0, 0.24), (0.03, 0.42, 0.03), m_frame, bevel=0.005)

    # Chalkboard panels + yellow header + stylized racing checker on front and back slopes
    n_y = math.cos(tilt)
    n_z = math.sin(tilt)
    for side in (-1.0, 1.0):
        rot_x = -tilt if side < 0 else tilt
        by = side * 0.15
        bz = 0.55
        add_bevel_box(
            f"Face_{'F' if side < 0 else 'B'}",
            (0, by + side * 0.025 * n_y, bz + 0.025 * n_z),
            (0.56, 0.018, 0.80),
            m_board,
            bevel=0.006,
            rot=(rot_x, 0, 0),
        )
        # Yellow banner near top of board
        hy = side * 0.09
        hz = 0.83
        add_bevel_box(
            f"Header_{'F' if side < 0 else 'B'}",
            (0, hy + side * 0.035 * n_y, hz + 0.035 * n_z),
            (0.48, 0.016, 0.14),
            m_yellow,
            bevel=0.005,
            rot=(rot_x, 0, 0),
        )
        # Checker motif centered nicely below header
        for r in range(2):
            for c in range(4):
                if (r + c) % 2 == 0:
                    up_off = -0.06 + r * 0.10
                    cy = by + side * (0.036 * n_y - up_off * math.sin(tilt))
                    cz = bz + (0.036 * n_z + up_off * math.cos(tilt))
                    add_bevel_box(
                        f"Check_{'F' if side < 0 else 'B'}_{r}_{c}",
                        (-0.15 + c * 0.10, cy, cz),
                        (0.085, 0.014, 0.085),
                        m_white,
                        bevel=0.003,
                        rot=(rot_x, 0, 0),
                    )

    # Ground exact minZ to 0.0 so wide legs rest cleanly on the sidewalk
    bpy.context.view_layer.update()
    min_z = min((o.matrix_world @ Vector(co)).z for o in bpy.data.objects if o.type == "MESH" for co in o.bound_box)
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.location.z -= min_z

    export_all_glb(OUT_PROPS / "prop_aframe_sign.glb")


# =========================================================================
# 7. PROP: STYLIZED BLOSSOM / LUSH CARTOON TREE (prop_cherry_blossom_tree.glb)
# =========================================================================
def build_cherry_blossom_tree():
    reset_scene()
    m_trunk = make_mat("TreeTrunk", (0.48, 0.28, 0.16), rough=0.82)
    m_pink1 = make_mat("BlossomPink", (1.0, 0.48, 0.72), rough=0.72)
    m_pink2 = make_mat("BlossomLight", (1.0, 0.7, 0.84), rough=0.72)

    add_cyl("TrunkMain", (0, 0, 1.25), 0.36, 0.22, 2.5, m_trunk, verts=12)
    add_cyl("BranchA", (-0.55, 0.1, 2.45), 0.16, 0.1, 1.2, m_trunk, verts=10, rot=(0.1, 0.55, 0))
    add_cyl("BranchB", (0.52, -0.15, 2.55), 0.15, 0.09, 1.15, m_trunk, verts=10, rot=(-0.15, -0.5, 0))

    puffs = [
        ((0.0, 0.0, 3.65), (1.45, 1.35, 1.15), m_pink1),
        ((-1.05, 0.25, 3.15), (1.05, 1.0, 0.88), m_pink2),
        ((1.02, -0.28, 3.2), (1.08, 0.98, 0.9), m_pink1),
        ((0.2, 0.92, 3.25), (0.95, 0.95, 0.82), m_pink2),
        ((-0.25, -0.9, 3.1), (0.98, 0.92, 0.84), m_pink1),
        ((0.0, 0.1, 4.35), (1.0, 0.95, 0.75), m_pink2),
    ]
    for idx, (loc, sc, mat) in enumerate(puffs):
        add_uv_sphere(f"BlossomPuff_{idx}", loc, sc, mat, segs=14, rings=10)

    export_all_glb(OUT_PROPS / "prop_cherry_blossom_tree.glb")


if __name__ == "__main__":
    import sys
    if "--only-aframe" in sys.argv:
        build_aframe_sign()
        print("AFRAME SIGN EXPORTED OK!")
    else:
        build_stylized_npc()
        build_potted_plant()
        build_cafe_table_set()
        build_display_pedestal()
        build_pack_box_stack()
        build_aframe_sign()
        build_cherry_blossom_tree()
        print("ALL 7 STYLIZED CARTOON MODELS EXPORTED OK!")
