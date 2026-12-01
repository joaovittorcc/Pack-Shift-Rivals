"""
Creates the rigged GLB, Godot .glb.import (SkeletonProfileHumanoid retargeting),
and ready-to-instance .tscn wrapper for one character.

Usage:
  python tools/create_character_assets.py \
      --id dante \
      --input "NOVOS MODELOS 3D/dante.glb" \
      --display "Dante Rocha" \
      --height 1.82
"""

import argparse
import os
import subprocess
import sys

BLENDER_EXE = r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CHAR_DIR = os.path.join(REPO_ROOT, "assets", "models", "npcs", "characters")
RIG_SCRIPT = os.path.join(REPO_ROOT, "tools", "rig_character_ual.py")


IMPORT_TEMPLATE = """[remap]

importer="scene"
importer_version=1
type="PackedScene"

[deps]

source_file="res://assets/models/npcs/characters/{char_id}.glb"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
mesh_library/use_node_names_as_mesh_names=false
array_mesh/deduplicate_surfaces=true
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/create_shadow_meshes=true
meshes/light_baking=1
meshes/lightmap_texel_size=0.2
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=false
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
import_script/path=""
materials/extract=0
materials/extract_format=0
materials/extract_path=""
_subresources={{
"nodes": {{
"PATH:Armature/Skeleton3D": {{
"retarget/bone_map": Resource("res://assets/animations/ual/ual_bonemap.tres"),
"retarget/bone_renamer/rename_bones": true,
"retarget/bone_renamer/unique_node/make_unique": true,
"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",
"retarget/rest_fixer/apply_node_transforms": true,
"retarget/rest_fixer/fix_silhouette/enable": true,
"retarget/rest_fixer/fix_silhouette/filter": [],
"retarget/rest_fixer/normalize_position_tracks": true,
"retarget/rest_fixer/overwrite_axis": true,
"retarget/rest_fixer/reset_all_bone_poses_after_import": true
}}
}}
}}
gltf/naming_version=2
gltf/embedded_image_handling=1
gltf/texture_map_mode=1
"""


TSCN_TEMPLATE = """[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/city/character_ual_animator.gd" id="1_script"]
[ext_resource type="PackedScene" path="res://assets/models/npcs/characters/{char_id}.glb" id="2_model"]

[node name="{node_name}" type="Node3D"]
script = ExtResource("1_script")
character_id = "{char_id}"
display_name = "{display_name}"
default_animation = "Idle"

[node name="Model" parent="." instance=ExtResource("2_model")]
"""


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--id", required=True)
    parser.add_argument("--input", required=True)
    parser.add_argument("--display", required=True)
    parser.add_argument("--height", type=float, default=1.75)
    parser.add_argument("--skip-blender", action="store_true")
    args = parser.parse_args()

    os.makedirs(CHAR_DIR, exist_ok=True)
    in_path = args.input if os.path.isabs(args.input) else os.path.join(REPO_ROOT, args.input)
    out_glb = os.path.join(CHAR_DIR, f"{args.id}.glb")
    out_imp = f"{out_glb}.import"
    out_tscn = os.path.join(CHAR_DIR, f"{args.id}.tscn")

    if not args.skip_blender:
        cmd = [
            BLENDER_EXE,
            "--background",
            "--python",
            RIG_SCRIPT,
            "--",
            "--input",
            in_path,
            "--output",
            out_glb,
            "--height",
            f"{args.height:.3f}",
        ]
        res = subprocess.run(cmd, check=False)
        if res.returncode != 0:
            sys.exit(res.returncode)

    with open(out_imp, "w", encoding="utf-8", newline="\n") as f:
        f.write(IMPORT_TEMPLATE.format(char_id=args.id))

    node_name = "".join(part.capitalize() for part in args.id.split("_"))
    with open(out_tscn, "w", encoding="utf-8", newline="\n") as f:
        f.write(TSCN_TEMPLATE.format(char_id=args.id, node_name=node_name, display_name=args.display))

    # Remove stale cached import file for this character so Godot reimports cleanly
    imported_dir = os.path.join(REPO_ROOT, ".godot", "imported")
    if os.path.isdir(imported_dir):
        prefix = f"{args.id}.glb-"
        for fn in os.listdir(imported_dir):
            if fn.startswith(prefix):
                try:
                    os.remove(os.path.join(imported_dir, fn))
                except OSError:
                    pass

    print(f"OK: {args.id} -> {out_glb}, {out_imp}, {out_tscn}")


if __name__ == "__main__":
    main()
