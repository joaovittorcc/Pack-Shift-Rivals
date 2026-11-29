# Registro de Licenças de Assets (`docs/ASSET_LICENSES.md`)

Controle obrigatório conforme `AGENTS.md` e `docs/PLANO_MESTRE.md` Seção 39.1. Todo asset externo adicionado ao projeto deve ser registrado aqui com origem, autor e licença verificada.

| Asset / Pasta | Origem | Autor | Licença | Data | Observação |
|---|---|---|---|---|---|
| `assets/models/cars/car_style_*.glb` (5 silhuetas 3D) | Criado no Blender 5.3 para este projeto | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Proporções originais, sem IP automotiva real |
| `scripts/core/pbr_material_factory.gd` (texturas PBR) | Procedural (Godot `FastNoiseLite`) | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Asfalto, concreto, madeira, piso, reboco e grama |
| `scripts/core/audio_manager.gd` (SFX e músicas) | Procedural (`AudioStreamWAV`) | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Sintetizado em tempo de execução |
| `assets/models/city/cidade_v3.glb` + `data/city/cidade_v3_manifest.json` | Gerado no Blender 5.3 (`gerar_cidade_pack_shift_rivals_v3.py` + `export_cidade_v3_godot.py`) | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Bairro V3 (9 quarteirões, 15 malhas otimizadas por setor) |
| `assets/models/city/casa_v3_acabamento.glb` | Gerado no Blender 5.3 (`gerar_acabamento_casa_v3.py`, `modelar_interiores_casa_v3.py` e `materiais_interiores_casa_v3.py`) | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Exterior, mobiliário, texturas, tela do computador e cartazes originais da casa principal |
| `assets/models/city/casa_v3_trofeu.glb` | Modelado no Blender 5.3 pelo gerador da casa | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | Taça de campeonato exposta na garagem |
| `assets/models/npcs/npc_stylized.glb` + `assets/models/props/prop_*.glb` (6 props) | Criado no Blender 5.3 (`generate_cartoon_npcs_and_props.py`) | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | NPC estilizado articulado + plantas, mesas de bistrô, pedestais, caixas de pacote, cavalete e cerejeira |
| `assets/ui/retro_hud/*.png` (31 molduras 9-patch, ícones pixel art, cursores e gráficos do celular) | Gerado via `assets/blender/generate_retro_hud_assets.py` | Projeto Pack Shift Rivals | Própria (100% original) | 2026-11-28 | HUD retrô moderna e celular (molduras pixeladas, ícones, cursores, skyline, wallpaper PhonePeek e mosaico) |
| `assets/models/npcs/npc_minibox.glb` (malha, rig e paleta) | Modelado no Blender 5.3 a partir da prancha da MiniBox | Projeto Pack Shift Rivals | Própria | 2026-11-28 | Vendedor da MiniBox Clássica |
| `assets/models/npcs/npc_minibox.glb` (`Idle_A`, `Interact`) | [KayKit Character Animations 1.1](https://kaylousberg.itch.io/kaykit-character-animations), `Rig_Medium_General.glb` | Kay Lousberg | **CC0 1.0** | 2026-11-28 | Animações adaptadas ao rig do vendedor no Blender. Licença original em `assets/models/npcs/LICENSE_KAYKIT.txt` |
| `assets/models/npcs/npc_garagem.glb` (modelo e texturas) | Criado no Blender 5.3 a partir da referência aprovada da Turbo Pro | Projeto Pack Shift Rivals | Própria | 2026-11-28 | Atendente da Garagem Turbo Pro. Exportação em `assets/blender/export_npc_garagem.py` |
| `assets/models/npcs/npc_garagem.glb` (`Idle_A`, `Interact`) | Clipes da MiniBox derivados de [KayKit Character Animations 1.1](https://kaylousberg.itch.io/kaykit-character-animations) | Kay Lousberg | **CC0 1.0** | 2026-11-28 | Clipes adaptados ao rig da Turbo Pro. Licença original em `assets/models/npcs/LICENSE_KAYKIT.txt` |
| `assets/kenney_racing/` (`engine.ogg`, `impact.ogg`, `smoke.png`, `decoration-tents.glb`, `decoration-forest.glb`, `track-finish.glb`, `vehicle-truck-*.glb`, `colormap.png`) | Kenney Starter Kit Racing (Godot) | Kenney (`kenney.nl`) | **CC0 1.0** (Domínio Público) | 2026-11-28 | Licença verificada no `README.md` do pacote; uso comercial permitido |
| `assets/kenney_racing/audio/skid.ogg` | Kenney Starter Kit Racing (Godot) | Landeplage (`github.com/Landeplage`) | **CC0 1.0** (Domínio Público) | 2026-11-28 | Som de derrapagem de pneu CC0 incluído no Starter Kit Racing |

> **Para novos downloads gratuitos (Kenney, Quaternius, Poly Haven, AmbientCG, Mixamo, Poly Pizza):** adicionar uma linha acima informando link exato e licença (`CC0` / `CC-BY` / `Standard`) antes de commitar.
