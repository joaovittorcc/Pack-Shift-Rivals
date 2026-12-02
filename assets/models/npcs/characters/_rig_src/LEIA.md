# Rigs-fonte dos 23 personagens (sem animação)

GLBs riggados por `tools/rig_character_ual.py` (pose A, ossos com nomes da UAL). A Godot ignora esta pasta (`.gdignore`).
Os GLBs usados no jogo (`../<id>.glb`) são gerados a partir destes por:

    blender -b --python tools/retarget_ual_blender.py -- _rig_src/<id>.glb assets/animations/ual/UAL1_Standard.glb <id>.glb

ou todos de uma vez com `tools/retarget_todos.sh`.
