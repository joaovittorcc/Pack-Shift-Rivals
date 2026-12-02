#!/usr/bin/env bash
# Regera os GLBs animados dos 23 personagens a partir dos rigs-fonte (retarget próprio, ver retarget_ual_blender.py).
set -e
cd "$(dirname "$0")/.."
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.3/blender.exe}"
D=assets/models/npcs/characters
for src in $D/_rig_src/*.glb; do
  id=$(basename "$src" .glb)
  "$BLENDER" -b --python tools/retarget_ual_blender.py -- "$PWD/$src" "$PWD/assets/animations/ual/UAL1_Standard.glb" "$PWD/$D/$id.glb" 2>&1 | grep -E "PONTES|EXPORTADO|FALTA|Error" | sed "s/^/[$id] /"
done
