# Roteiros e Critérios de Teste (QA)

Registro dos testes executados por marco. Nenhuma tarefa deve ser marcada como concluída sem evidência real de execução.

## Marco M0 — Checklist de Validação

- [x] `godot --version` responde `4.7.2.stable.official.ed1daf0bf` (validado em 2026-11-28).
- [x] `godot --headless --path . --editor --quit` importa/abre o projeto sem erros (exit code `0`, validado em 2026-11-28).
- [x] `godot --headless --path . --quit` executa a cena principal (`scenes/bootstrap/main.tscn`) sem erros (exit code `0`, validado em 2026-11-28).
- [x] `git status` limpo após commit inicial e `.godot/` ignorado pelo `.gitignore`.
- [x] Abertura visual no Godot Editor confirmada pelo criador (`main.tscn` aberta sem erros em `4.7.2.stable`, 2026-11-28).

## Casos Técnicos Planejados para M1 (Seção 21.6 do Plano Mestre)

- [x] Sem cartas: 10 execuções consecutivas produzem tempos de volta e resultado idênticos (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Empate exato: regra de desempate determinística validada (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Mudança de FPS (30 / 60 / 144 FPS) não altera o resultado lógico da simulação (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Atributo `handling` influencia desempenho em curvas (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Turbo altera velocidade apenas durante sua duração e melhora o tempo final (`34.879s -> 33.668s`, 2026-11-28).
- [x] Míssil sem estoque não dispara nem consome (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Míssil disparado 1 vez bloqueia nova ativação na mesma corrida sem gastar estoque (`10 -> 9`, 2026-11-28).
- [x] Carta selecionada mas não utilizada permanece em estoque ao fim da corrida (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Congelamento desacelera rival temporariamente e expira corretamente (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Rival/bot ativa cartas de forma determinística entre 60/144 FPS e nunca dispara após a chegada (`tests/unit/test_race_simulation.gd`, 2026-11-28).
- [x] Validação visual da pista greybox e câmera dinâmica confirmada pelo criador (2026-11-28).
- [x] Playtest de diversão do M1 com cartas + bot aprovado pelo criador (`"testei e o conceito funciona"`, 2026-11-28).

## Casos Técnicos Executados para M2 (`tests/unit/test_m2_systems.gd`, 2026-11-28)

- [x] Catálogo carrega 6 carros, 3 cartas, 1 pista, 2 pacotes e 1 rival.
- [x] Miniatura não escaneada é barrada antes da corrida; scan desbloqueia permanentemente e recusa duplicata.
- [x] Compra e abertura de pacotes (carros e cartas) desconta moedas, entrega itens e recusa saldo insuficiente.
- [x] Validação de classe bloqueia carro acima do teto da prova (ex.: Classe S em desafio Classe B).
- [x] Fechamento da corrida desconta apenas cartas usadas, preserva não usadas e garante idempotência por `race_id`.
- [x] Save/Load offline em `user://` preserva estado completo e recupera automaticamente de `.bak` se corrompido.
- [x] Boot headless das 3 cenas (`main_menu.tscn`, `city_hub.tscn`, `race_greybox.tscn`) com `0` erros.
- [x] Playtest visual completo do loop M2 aprovado pelo criador (`"Testei aqui e funciona"`, 2026-11-28).

## Casos Técnicos Executados para M3 (`P2-01` + `P2-02`, 2026-11-28)

- [x] `Escudo` bloqueia Míssil recebido, consome o escudo, mantém velocidade do alvo e contabiliza uso do atacante.
- [x] `Recuperação` é recusada sem consumir estoque se não houver debuff, e limpa Gelo/Míssil imediatamente quando há debuff.
- [x] Pistas contrastantes: `Vento GT` vence `Sirocco GT` na `Avenida do Porto` (`37.65s` vs `38.27s`), e `Sirocco GT` vence `Vento GT` no `Circuito Técnico da Praça` (`34.55s` vs `35.48s`).
- [x] Catálogo expandido (6 carros, 5 cartas, 3 pistas, 2 pacotes, 3 rivais) e boot headless de `city_hub.tscn` em 1ª pessoa com `0` erros.
- [ ] Playtest visual da cidade em 1ª pessoa + 3 pistas + Escudo/Recuperação pelo criador.

## Casos Técnicos Executados para M4 + M5 (`tests/unit/test_m4_m5_championship_and_polish.gd`, 2026-11-28)

- [x] Campeonato com 8 carrinhos conclui 3 voltas sem intervenção humana, 100% determinístico entre 60 e 144 FPS (`28` eventos de bots), zero disparos após a chegada.
- [x] Seleção de alvo em corrida de 8 carros atinge exatamente o competidor escolhido.
- [x] `Impulso Final` é recusado nas voltas anteriores sem gastar estoque e ativa corretamente na última volta.
- [x] Pausa (`paused = true`) congela ticks e impede qualquer ativação/consumo de carta.
- [x] 3 lojas têm catálogos próprios e o Cofre da Boutique garante 100% Raro/Épico/Lendário em 30 sorteios.
- [x] Persistência de Troféus de Campeonato (`save_v1.json`) e Configurações de PC (`settings_v1.json`) validada.
- [x] Total: **25/25 testes automatizados passando** + boot headless de `main_menu.tscn`, `city_hub.tscn` e `race_greybox.tscn` com `0` erros.
- [ ] Playtest geral do criador (1ª pessoa, 3 lojas, Bar Rota 88, Campeonato 8 carros, áudio e opções).

## Casos Técnicos Executados para M5.5 + M6 (Arte Estilo Simulador + Exportação Windows, 2026-11-28)

- [x] 5 modelos `.glb` originais gerados no Blender 5.3 (`assets/models/cars/car_style_*.glb`) e importados na Godot `4.7.2-stable` com `0` erros (`--headless --editor --quit`).
- [x] Materiais PBR procedurais (`scripts/core/pbr_material_factory.gd`), SSAO, Glow sutil e interiores entráveis (Casa, 3 Lojas e Bar Rota 88) verificados em renderização Vulkan real na RX 6650 XT (capturas da rua, interior de loja, interior de casa e pista com carros `.glb` virados corretamente para frente).
- [x] Suíte completa reexecutada após upgrade visual: `test_race_simulation.gd` (**13/13**), `test_m2_systems.gd` (**6/6**) e `test_m4_m5_championship_and_polish.gd` (**6/6**) — **25/25 PASSED**.
- [x] Exportação Windows 64-bit (`exports/PackShiftRivals.exe` + `exports/PackShiftRivals.pck`) concluída com templates oficiais `4.7.2.stable` e smoke-testada (`.\exports\PackShiftRivals.exe --headless --quit-after 25`, exit code `0`).
- [ ] Playtest visual interativo do executável standalone e da nova estética "Steam Simulator+" pelo criador.

## Casos Técnicos Executados para Cidade V3 + Kenney CC0 Racing (2026-11-28)

- [x] `PackShiftRivals_Cidade_V3.blend` gerado no Blender 5.3 (com correção da linha 784) e exportado via BMesh em 15 malhas otimizadas por setor (`assets/models/city/cidade_v3.glb`, `17,67 MB`) + `data/city/cidade_v3_manifest.json` (58 marcadores, 6 rotas de tráfego, 24 colisores de prédios).
- [x] Assets CC0 do Kenney Starter Kit Racing importados na Godot `4.7.2-stable` com `0` erros (`engine.ogg`, `skid.ogg`, `impact.ogg`, `smoke.png`, `decoration-tents.glb`, `decoration-forest.glb`, `vehicle-truck-*.glb`) e licenciados em `docs/ASSET_LICENSES.md`.
- [x] Inspeção visual real em Vulkan (AMD RX 6650 XT) das 6 telas: Garagem-Hub (com carros `.glb` nos slots da prateleira e scanner), fachada da casa + avenida, Praça Central / Rivals Cup, Bar Rota 88, MiniBox e pista de corrida com tendas de box e pinheiros CC0.
- [x] Suíte automatizada completa reexecutada: **25/25 PASSED** + boot headless com `0` erros nas 4 cenas (`main_menu.tscn`, `city_hub.tscn`, `city_hub_v3.tscn`, `race_greybox.tscn`).
- [x] Reexportação Windows 64-bit com `include_filter="*.json"` confirmando `cidade_v3_manifest.json` dentro de `PackShiftRivals.pck` (`6,5 MB`) e boot standalone de `city_hub_v3.tscn` (`exit code 0`).
- [ ] Playtest humano da Cidade V3 (caminhada 1ª pessoa, escada da casa, portão da garagem, GPS `[G]`, 3 lojas, Bar Rota 88, Rivals Cup e áudio real das corridas).
