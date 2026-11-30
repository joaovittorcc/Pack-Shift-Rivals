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

---

## Rodada 2 — A1: Piso e Cerejeiras Estourados de Dia
- **Estado:** FEITO
- **Commit:** `c1f2e02`
- **Arquivos:**
  - `scripts/city/day_night_sky_controller.gd` (exposição diurna `0.96 -> 0.79`, sol diurno `1.32 -> 1.12`, ambiente diurno `0.44 -> 0.35`, `glow_hdr_threshold` diurno `0.90 -> 1.38`, `glow_bloom` diurno `0.15 -> 0.04` — mantendo a noite `day_f = 0` 100% intacta)
  - `scripts/city/city_hub_v3_controller.gd` (`_polish_plaza_v4_material`: albedo dos pisos `-18%`, pedra `-15%`, rugosidade `>= 0.88` para preservar textura quente)
  - `scripts/city/city_v3_vegetation_system.gd` (aprofundamento suave do rosa das cerejeiras e redução de backlight `0.28 -> 0.13` em copas rosas)
  - `docs/noite/capturas/R2_A1_exposicao/*`
- **Verificação:** Capturas em manhã, tarde e noite inspecionadas visualmente: pisos perto do palco, fonte e arquibancadas mantêm detalhe quente sem estourar em branco; cerejeiras uniformes em rosa-sakura rico; noite preservada intacta.
- **Capturas:** `docs/noite/capturas/R2_A1_exposicao/`
- **Desempenho:** `01_praca_aerea` `145.3 FPS` (`2766 dc`), `02_praca_entrada_sul` `144.0 FPS` (`2775 dc`), `05_avenida_lojas` `110.6 FPS` (`5384 dc`).

---

## Rodada 2 — A2: Otimização de Desempenho e Draw Calls
- **Estado:** FEITO
- **Commit:** `27cb9fe`
- **Arquivos:**
  - `scripts/city/day_night_sky_controller.gd` (~880 `MeshInstance3D` de nuvens 3D unificados em 1 `MultiMeshInstance3D`; sombras direcionais calibradas em `SHADOW_PARALLEL_2_SPLITS` com `blend_splits = true` e `max_distance = 102 m`)
  - `scripts/city/city_v3_living_props.gd` (agrupamento automático em `MultiMeshInstance3D` para todos os props urbanos repetidos, sombras desligadas em props pequenos/planos como bueiros/AC/bollards/papéis/sacos e `visibility_range_end` por categoria)
  - `scripts/city/city_v3_vegetation_system.gd` (`visibility_range_end` por porte e sombras direcionais restritas às árvores; arbustos/vasos/flores/gramas ancorados via SSAO)
  - `scripts/city/city_hub_v3_controller.gd` (`PV4_01_PISO` sem `cast_shadow`, `PV4_11_MOBILIARIO` com `visibility_range_end = 135 m`, culling a `48 m` para miudezas internas `< 1.8 m` do Rivals Café e da Casa Principal)
  - `docs/noite/capturas/R2_A2_desempenho/*`
- **Desempenho (Antes A1 vs Depois A2 — 1280×720, Forward+, tarde):**
  | Vista | Antes (A1) | Depois (A2) | Ganho |
  |---|---|---|---|
  | `01_praca_aerea` | `145.3 FPS` · `2766 dc` · `1.96M tris` | `143.9 FPS` · `1766 dc` · `1.38M tris` | **-36.2% draw calls** (`-1000 dc`) |
  | `02_praca_entrada_sul` | `144.0 FPS` · `2775 dc` · `2.34M tris` | `143.8 FPS` · `1660 dc` · `1.51M tris` | **-40.2% draw calls** (`-1115 dc`) |
  | `05_avenida_lojas` | `110.6 FPS` (`9.04 ms`) · `5384 dc` · `3.25M tris` | `127.6 FPS` (`7.84 ms`) · `3039 dc` · `2.24M tris` | **-43.6% draw calls** (`-2345 dc`), **+17.0 FPS** (`-1.20 ms`) |
- **Verificação:** Capturas `R2_A2_desempenho/` comparadas visualmente com `R2_A1_exposicao/` em manhã, tarde e noite — mesma fidelidade visual com ~40% menos draw calls (abaixo inclusive do baseline `00_antes`).
- **Capturas:** `docs/noite/capturas/R2_A2_desempenho/`

---

## Rodada 2 — A3: Desobstrução de Fachadas e Letreiros
- **Estado:** FEITO
- **Commit:** `98c62f4`
- **Arquivos:**
  - `scripts/city/city_v3_vegetation_system.gd` (removido carvalho em `-28.2, 51.4` substituído por canteiro baixo; cerejeira deslocada para `-1.8, 51.3`; ciprestes da Turbo Pro e Boutique afastados para `Z = 0.8` e `-24.5`; tília perto do Bar Rota 88 movida para `79.5, 51.4`; cerejeiras norte afastadas do rival Lucas da esquina para `±16.8, 28.9`)
  - `scripts/city/city_hub_v3_controller.gd` (recortada a árvore antiga da calçada em `-18.5, 50.12` dentro de `Sector_11_Mobiliario` que encobria o canto esquerdo do letreiro do Rivals Café)
  - `scripts/city/capture_night_shift_views.gd` (adicionado modo `--facades` com 4 ângulos diretos de fachada)
  - `docs/noite/capturas/R2_A3_fachadas/*`
- **Verificação:** Todas as 4 fachadas principais auditadas visualmente (`07_fachada_rivals_cafe`, `08_fachada_turbo_pro`, `09_fachada_boutique`, `10_fachada_bar_rota88`) além de `05_avenida_lojas` — nenhum letreiro ou vitrine tapado.
- **Capturas:** `docs/noite/capturas/R2_A3_fachadas/`
- **Desempenho:** `01_praca_aerea` `143.8 FPS` (`1772 dc`), `02_praca_entrada_sul` `144.1 FPS` (`1658 dc`), `05_avenida_lojas` `127.1 FPS` (`3066 dc`).

---

## Rodada 2 — G5: Mural da Praça e Identificação Visual das Vagas de Rival (B / A / S)
- **Estado:** FEITO
- **Commit:** `8cc1fb2`
- **Arquivos:**
  - `scripts/city/city_v3_plaza_rivals_signage.gd` (+ `.uid`)
  - `scripts/city/city_hub_v3_controller.gd` (ligação do mural e badges de vaga por classe em `_build_rival_interactables` + rótulo com classe e histórico no NPC)
  - `scripts/city/capture_night_shift_views.gd` (modo `--g5` com capturas de close do mural e das 3 vagas)
  - `docs/noite/capturas/R2_G5_mural_vagas/*`
- **O que foi entregue:**
  - **Mural na entrada sul** (`(6.65, 0.27, 15.8)` voltado para quem chega pelo Portal Sul, fora do caminho principal): estrutura de madeira/pedra com telhadinho e luminárias noturnas, exibindo o dia atual, os 3 desafiantes ativos (`GameState.get_active_plaza_rivals()`), carro, pista, localização e histórico real (`GameState.profile.get_rival_record(id)`).
  - **Vagas B, A e S:** anel luminoso na cor da classe (`B` azul, `A` roxo, `S` dourado) em volta do pedestal + totem elevado dupla-face (`4.24 m`) com `VAGA CLASSE B/A/S`, nome do rival e histórico, legíveis de longe.
- **Verificação:** Capturas revisadas visualmente (`02_praca_entrada_sul`, `11_mural_praca_close`, `12_vaga_rival_B`, `13_vaga_rival_A`, `14_vaga_rival_S` em manhã, tarde e noite); corrigida quebra de linha de pistas longas no mural e separação vertical entre placa elevada e rótulo do NPC.
- **Capturas:** `docs/noite/capturas/R2_G5_mural_vagas/`
- **Desempenho:** `01_praca_aerea` `143.6 FPS` (`1869 dc`), `02_praca_entrada_sul` `143.6 FPS` (`1742 dc`), `05_avenida_lojas` `125.0 FPS` (`3141 dc`).

---

## Rodada 2 — G6: Pintura Especial dos Carros "+"
- **Estado:** FEITO
- **Commit:** `03e542c`
- **Arquivos:**
  - `assets/shaders/cars/car_plus_pearl.gdshader` (+ `.uid`) — shader perolado/metálico com verniz clearcoat, iridescência Fresnel na cor de trim, faixa dupla acetinada sutil e micro-flocos metálicos bem finos e arredondados.
  - `scripts/race/car_mesh_factory.gd` — `_build_body_material` e `_build_trim_material` aplicam acabamento especial perolado/clearcoat + trim metálico polido quando `car.is_plus == true` (com fallback `StandardMaterial3D` claro/metálico para headless/shader indisponível); `create_preview_viewport` adiciona luz de recorte quente e halo na plataforma na cor do trim para carros `+`. Nenhum atributo de corrida foi alterado.
  - `scripts/city/capture_night_shift_views.gd` — adicionado modo `--g6` com comparativo lado a lado dos 4 pares (normal vs `+`), close-up e foto na estante da garagem.
  - `docs/noite/capturas/R2_G6_carros_plus/*`
- **Verificação:**
  - Inspecionadas visualmente as 3 capturas (`01_comparativo_normal_vs_plus.png`, `02_closeup_plus_perolado.png`, `03_estante_garagem_plus.png`): todos os 4 modelos `+` (`Breeze C1+`, `Apex RS+`, `Valkyrie Aero+`, `Zenith Flux+`) destacam-se imediatamente das versões normais tanto no estúdio quanto lado a lado na estante da garagem, e compartilham o mesmo `CarMeshFactory` usado no preview 3D e na pista de corrida.
  - Refinado o shader após primeira captura para trocar micro-flocos quadrados por pontos metálicos ultra-finos e reduzir brilho do chão do estúdio comparativo.
- **Capturas:** `docs/noite/capturas/R2_G6_carros_plus/`

---

## Regressão Final — Rodada 2 (12/12 Suítes Unitárias)
Executadas todas as 12 suítes em `tests/unit/` via Godot 4.7.2-stable headless com `$env:APPDATA="$env:TEMP\psr_antigravity"`:
- `test_casa_principal.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_full_cycle.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_hud_and_phone.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_m2_systems.gd` — **PASS** (`exit 0`, 6/6 testes M2 OK, 0 `SCRIPT ERROR`; apenas erro esperado no teste `[6/6]` de recuperação de JSON corrompido)
- `test_m4_m5_championship_and_polish.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_main_menu.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_night_content.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_night_core.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_night_round_2.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_night_round_3.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_race_simulation.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)
- `test_rivals_cafe.gd` — **PASS** (`exit 0`, 0 `SCRIPT ERROR`)

**Resumo Final Rodada 2:**
- **Escopo respeitado:** todas as edições ficaram estritamente em `C:\Users\Evojota\dev\Godot\PSR-noite-antigravity` (branch `noite/antigravity`), sem tocar `Pack Shift Rivals`, `vault/`, `data/`, `tests/`, `scripts/core/`, `scripts/inventory/`, `scripts/packs/` ou `project.godot`, sem push e sem merge.
- **Pendências para integração da manhã:**
  - Atualizar `vault/vault.md` e `docs/BACKLOG.md` na integração principal com as entregas da Rodada 2 (A1, A2, A3, G5, G6).
  - Validar visualmente em corrida ao vivo o brilho perolado dos carros `+` sob as câmeras de pista (o material já é compartilhado via `CarMeshFactory`).

TURNO_R2_CONCLUIDO
