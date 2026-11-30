# Status do Turno da Noite — Antigravity

Branch: `noite/antigravity`
Worktree: `C:\Users\Evojota\dev\Godot\PSR-noite-antigravity`

## Baseline (`00_antes`)
- Capturas: `docs/noite/capturas/00_antes/` (6 ângulos × 3 horários: manhã `08:15`, tarde `17:33`, noite `22:15`).
- Desempenho (1280×720, AMD Radeon RX 6650 XT, Forward+):
  - `01_praca_aerea` (tarde): `143.7 FPS` (`6.96 ms`), `2030 draw calls`, `1.694M tris`
  - `02_praca_entrada_sul` (tarde): `144.0 FPS` (`6.95 ms`), `1928 draw calls`, `1.999M tris`
  - `05_avenida_lojas` (tarde): `142.1 FPS` (`7.04 ms`), `4000 draw calls`, `2.462M tris`

---

## G1 — Acabamento da Praça Central V4
- **Estado:** FEITO
- **Commit:** `3cc8921`
- **Arquivos:**
  - `assets/blender/gerar_praca_v4_maquete.py` (atualizado com acabamento cozy completo)
  - `assets/blender/PackShiftRivals_Praca_V4_maquete.blend`
  - `assets/models/city/praca_v4.glb` (+ `.import`) — 11 malhas mescladas, `130.086` triângulos
  - `scripts/city/capture_night_shift_views.gd` (+ `.uid`)
  - `docs/noite/capturas/00_antes/*` e `docs/noite/capturas/G1_praca_v4/*`
- **O que foi entregue:**
  - **Bancos:** 12 bancos ripados em madeira mel/quente com braços e estrutura em ferro escuro.
  - **Lixeiras:** 10 lixeiras ripadas de madeira e ferro próximas a bancos, portais, fonte, pergolado e terraço.
  - **Postes e balizadores:** 14 postes clássicos ornamentados (lanterna de 4 lados + vidro quente `LUZ_POSTE_01..14`) + 10 balizadores baixos de caminho na alameda sul e entorno da fonte.
  - **Canteiros e floreiras:** canteiros com base de tijolo, borda chanfrada de pedra creme, folhagem em camadas e buquês floridos quentes + anel de flores abraçando a fonte + árvores com raízes, galhos e copas com sombreamento suave preservado.
  - **Bandeiras quadriculadas:** banners verticais quadriculados 3D nos flancos do palco `RIVALS CUP`, placas quadriculadas no letreiro, bandeiras quadriculadas onduladas em mastros ao redor das bases de rivais/arena, e pórtico de largada com banner xadrez e semáforo.
  - **Luzes penduradas (festões):** cabos catenários com lâmpadas Edison quentes (material `Lamp festao`, acendem automaticamente à noite) cruzando o Portal Sul, portais Leste/Oeste, alameda sul, pergolado NE e barracas do Terraço NO.
  - **Barracas e quiosque:** 3 barracas listradas com saia/bando, plaquinhas (`MINI BOX`, `PISTAS`, `CARDS`), vitrines com 3 miniaturas coloridas e lanternas no Terraço NO; pergolado NE com trepadeiras, mãos-francesas, mesas com cadeiras e lanternas + quiosque `CAFÉ PIT` com toldo listrado.
  - **Placas e palco:** 2 placas direcionais (`PALCO`, `FONTE`, `RIVAIS`, `TERRACO`, `ARENA`), 2 cavaletes A-frame com faixa xadrez, totem sul aprimorado, treliça do palco contraventada em X, pódio 1-2-3 e troféu com alças.
- **Verificação:**
  - Exportado no Blender 5.3 headless sem erros; reimportado na Godot 4.7.2 headless (`APPDATA` isolado em `%TEMP%\psr_antigravity`).
  - Capturado e inspecionado visualmente nos 6 ângulos (manhã, tarde e noite). Corrigida sobreposição de lixeira no canto do canteiro da cerejeira sul-oeste após revisão visual.
  - Todos os marcadores (`PONTO_CAMPEONATO_V4`, `NPC_PRACA_V4`, `ARENA_CENTRO_V4`, `RIVAL_PRACA_1..3`, `PEDESTAL_RIVAL_PRACA_1..3`, `LUZ_PALCO_1..4`, `ALVO_LUZ_PALCO`, `LUZ_POSTE_01..14`) mantidos intactos e caminhos livres.
- **Capturas:** `docs/noite/capturas/G1_praca_v4/` (`01_praca_aerea_*`, `02_praca_entrada_sul_*`, `03_praca_fonte_arena_*`, `04_praca_terraco_oito_*`, `05_avenida_lojas_*`, `06_casa_quintal_*` em `manha`, `tarde`, `noite`).
- **Desempenho:**
  - `01_praca_aerea`: `147.4 FPS` (`6.78 ms`, `2203 draw calls`, `1.817M tris`)
  - `02_praca_entrada_sul`: `144.1 FPS` (`6.94 ms`, `2198 draw calls`, `2.239M tris`)
  - `05_avenida_lojas`: `125.0 FPS` (`8.00 ms`, `4194 draw calls`, `2.614M tris`)
- **Pedidos para o orquestrador:** Nenhum para G1 (100% compatível com o `city_hub_v3_controller.gd` atual).

---

## G2 — Biblioteca de Vegetação Própria
- **Estado:** FEITO
- **Commit:** `52b734a`
- **Arquivos:**
  - `assets/blender/gerar_biblioteca_vegetacao.py`
  - `assets/blender/PackShiftRivals_Biblioteca_Vegetacao.blend`
  - `assets/models/vegetation/*.glb` (+ `.import`): 14 modelos próprios
    - 5 árvores: `tree_oak_cozy.glb` (992 tris), `tree_maple_warm.glb` (742 tris), `tree_cherry_blossom.glb` (854 tris), `tree_cypress_slim.glb` (764 tris), `tree_linden_canopy.glb` (1096 tris)
    - 2 arbustos: `bush_round_dark.glb` (480 tris), `bush_flowering_cozy.glb` (1660 tris)
    - 2 flores: `flower_patch_warm.glb` (1210 tris), `flower_patch_lavender.glb` (880 tris)
    - 2 tufos de grama: `grass_tuft_a.glb` (240 tris), `grass_tuft_b.glb` (270 tris)
    - 3 vasos/floreiras: `pot_terracotta_bush.glb` (1126 tris), `pot_stone_flowers.glb` (1264 tris), `pot_wood_planter.glb` (1660 tris)
  - `docs/ASSET_LICENSES.md` (registrados como criação própria 100% original)
  - `docs/noite/capturas/G2_biblioteca_vegetacao/catalogo_vegetacao.png`
- **Verificação:**
  - Todos os 14 `.glb` exportados no Blender 5.3 com origem na base `(0,0,0)`, malha única pronta para `MultiMesh` e materiais nomeados (`Veg_Trunk_*`/`Veg_Pot_*` estáticos vs. `Veg_Leaf_*`/`Veg_Blossom_*`/`Veg_Flower_*`/`Veg_Grass_*` animáveis).
  - Prancha de catálogo renderizada no Blender (`catalogo_vegetacao.png`) e revisada visualmente; todos os 14 modelos importados sem erros na Godot 4.7.2 headless.
- **Capturas:** `docs/noite/capturas/G2_biblioteca_vegetacao/catalogo_vegetacao.png`
- **Pedidos para o orquestrador:** Nenhum para G2.

---

## G3 — Vegetação na Cidade Toda com MultiMesh e Vento Suave
- **Estado:** FEITO
- **Commit:** `3b53bba`
- **Arquivos:**
  - `assets/shaders/city/foliage_wind.gdshader` (+ `.uid`)
  - `scripts/city/city_v3_vegetation_system.gd` (+ `.uid`)
  - `scripts/city/city_v3_living_props.gd` (ligação com `CityV3VegetationSystem` e remoção das árvores antigas desalinhadas de estilo)
  - `docs/noite/capturas/G3_vegetacao_cidade/*`
- **O que foi entregue:**
  - Substituição das árvores/arbustos mistos anteriores pela biblioteca própria G2 em toda a cidade (calçadas da avenida principal, ruas laterais da praça, rua norte, quarteirões externos, quintal/jardim da casa principal e fachadas das 3 lojas + 24 prédios secundários).
  - Repetição agrupada em `MultiMeshInstance3D` (1 lote por ativo da biblioteca, sem sombras em tufos baixos de grama/flores para manter FPS alto).
  - Shader de vento suave (`foliage_wind.gdshader`) com ancoragem pela altura local, defasagem orgânica por posição no mundo, leve variação tonal por instância e `BACKLIGHT` quente para contraluz de fim de tarde — aplicado também às copas/arbustos/flores da Praça V4.
  - Validação estrita de zonas de exclusão: ruas, rotas de tráfego, `PLAZA_LOT_RECT`, `BAR_V2_RECT`, portas/garagem da casa, entradas das lojas, portais da praça e colisores dos 24 prédios secundários ficam livres.
- **Verificação:**
  - Carregado na Godot 4.7.2 sem erros (`APPDATA` isolado); 18 capturas geradas e revisadas visualmente. Corrigido conflito de 2 árvores na calçada norte da avenida com postes existentes em `X=±25.5` e afastada árvore/floreira do canto oeste do Rivals Café após revisão visual.
- **Capturas:** `docs/noite/capturas/G3_vegetacao_cidade/` (6 ângulos × manhã/tarde/noite).
- **Desempenho:**
  - `01_praca_aerea`: `143.3 FPS` (`6.98 ms`, `2386 draw calls`, `1.845M tris`)
  - `02_praca_entrada_sul`: `144.1 FPS` (`6.94 ms`, `2436 draw calls`, `2.291M tris`)
  - `05_avenida_lojas`: `121.3 FPS` (`8.24 ms`, `4466 draw calls`, `3.091M tris`)
- **Pedidos para o orquestrador:** Nenhum para G3 (ligado diretamente pelo `city_v3_living_props.gd`, sem tocar `city_hub_v3_controller.gd`).

---

## G4 — Iluminação Aconchegante (Sombras Suaves, SSAO, Fim de Tarde Quente, Postes e Vitrines à Noite)
- **Estado:** FEITO
- **Commit:** `a30ffbf`
- **Arquivos:**
  - `scripts/city/day_night_sky_controller.gd` (calibragem completa de céu, sombras 4-splits suaves, SSAO, fim de tarde quente e registro de janelas/vitrines noturnas)
  - `scripts/city/city_v3_cozy_lighting.gd` (+ `.uid`) — cones de luz para postes do `manifest["lights"]` (com `distance_fade`), poças de luz quente nas vitrines das lojas, bar, posto, casa e festões da praça, além de sincronização de materiais emissivos de janelas/vitrines
  - `scripts/city/city_v3_living_props.gd` (ligação com `CityV3CozyLighting.setup(...)`)
  - `docs/noite/capturas/G4_iluminacao/*`
- **O que foi entregue:**
  - **Sombras suaves:** `SHADOW_PARALLEL_4_SPLITS` + `directional_shadow_blend_splits = true`, `shadow_blur = 2.85`, `shadow_bias = 0.045`, `shadow_normal_bias = 1.15`, `max_distance = 135m` com `fade_start = 0.84`.
  - **SSAO calibrado:** `radius = 0.86`, `intensity = 1.28`, `power = 1.45`, `detail = 0.48`, `sharpness = 0.94`, `light_affect = 0.16` (sombras de contato macias sob bancos, vasos, árvores e meios-fios sem sujeira).
  - **Manhã e Fim de Tarde Quente:** névoa calibrada para não lavar o horizonte nem os verdes profundos; luz dourada quente de fim de tarde com LUT quente, contraste limpo e transição suave para crepúsculo índigo-pêssego.
  - **Postes e Vitrines à Noite:** até 28 postes reais do manifesto em `SpotLight3D` quentes (sem sombra e com `distance_fade`) cobrindo avenidas e cruzamentos + 21 `OmniLight3D` quentes nas vitrines do Rivals Café, Garagem Turbo Pro, Boutique Colecionador, Bar Rota 88, Posto Octane, varanda/jardim da Casa Principal e festões da Praça V4 + controle dia/noite de materiais emissivos de janelas.
- **Verificação:**
  - Capturado e inspecionado visualmente nos 6 ângulos em manhã (`08:15`), fim de tarde (`17:33`) e noite (`22:15`).
  - Regressão headless executada com `APPDATA` isolado: `test_casa_principal.gd` e `test_rivals_cafe.gd` passaram com saída `0`.
- **Capturas:** `docs/noite/capturas/G4_iluminacao/` (6 ângulos × manhã/tarde/noite).
- **Desempenho (Resumo Comparativo — 1280×720, AMD Radeon RX 6650 XT, Forward+, tarde):**
  | Etapa | `01_praca_aerea` | `02_praca_entrada_sul` | `05_avenida_lojas` |
  |---|---|---|---|
  | `00_antes` (Baseline) | `143.7 FPS` (`6.96 ms`) | `144.0 FPS` (`6.95 ms`) | `142.1 FPS` (`7.04 ms`) |
  | `G1` (Praça V4) | `147.4 FPS` (`6.78 ms`) | `144.1 FPS` (`6.94 ms`) | `125.0 FPS` (`8.00 ms`) |
  | `G3` (Vegetação MultiMesh + Vento) | `143.3 FPS` (`6.98 ms`) | `144.1 FPS` (`6.94 ms`) | `121.3 FPS` (`8.24 ms`) |
  | `G4` (Iluminação Cozy Completa) | `145.4 FPS` (`6.88 ms`) | `144.1 FPS` (`6.94 ms`) | `112.9 FPS` (`8.86 ms`) |
- **Pedidos para o orquestrador:**
  - Nenhum arquivo bloqueado foi editado (`city_hub_v3_controller.gd`, `scripts/core/`, `data/`, `tests/`, `project.godot`, `vault/` intactos).
  - Na integração final, atualizar `vault/vault.md` e `docs/BACKLOG.md` com o resumo visual G1–G4 e decidir se `scripts/city/capture_night_shift_views.gd` permanece como ferramenta utilitária de QA ou é movido/removido após a revisão da manhã.

TURNO_G1_G4_CONCLUIDO
