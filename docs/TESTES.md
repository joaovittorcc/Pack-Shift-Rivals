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
- [ ] Playtest de diversão do M1 com cartas + bot (gate `P0-11` antes do M2).
