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
- [ ] Turbo altera velocidade apenas durante sua duração.
- [ ] Míssil sem estoque não dispara nem consome.
- [ ] Míssil disparado 1 vez bloqueia nova ativação na mesma corrida.
- [ ] Carta selecionada mas não utilizada permanece em estoque.
- [ ] Rival/bot ativa carta sem travar a corrida.
- [ ] Validação visual da pista greybox, câmera inclinada e HUD na Godot Editor (F5).
