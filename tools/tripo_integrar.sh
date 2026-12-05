#!/bin/bash
# Integra um personagem gerado no Tripo (pose T): orienta, rigga, aplica as 19 animações.
# Uso: bash tools/tripo_integrar.sh <id> <tripo.glb>
set -e
id="$1"; src="$2"
B="C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
D="assets/models/npcs/characters"
W="$(mktemp -d)"; PW="$(pwd -W)"; W="$(cd "$W" && pwd -W)"
H=$("$B" -b --python-expr "import bpy;bpy.ops.import_scene.gltf(filepath=r'$PW/$D/_rig_src/$id.glb');m=[o for o in bpy.data.objects if o.type=='MESH'][0];zs=[(m.matrix_world@v.co).z for v in m.data.vertices];print('ALT',round(max(zs)-min(zs),3))" 2>&1 | grep '^ALT' | awk '{print $2}')
echo "[$id] altura $H"
"$B" -b --python tools/tripo_orient.py -- "$src" "$W/rot.glb" 2>&1 | grep -E "ORIENT|Error"
"$B" -b --python tools/rig_character_ual.py -- --input "$W/rot.glb" --output "$PW/$D/_rig_src/$id.glb" --height "$H" 2>&1 | grep -E "Pose T|Landmarks|Exported|Error"
"$B" -b --python tools/retarget_ual_blender.py -- "$PW/$D/_rig_src/$id.glb" "$PW/assets/animations/ual/UAL1_Standard.glb" "$PW/$D/$id.glb" 2>&1 | grep -E "EXPORT|Error|Trace"
rm -rf "$W"
echo "[$id] integrado"
