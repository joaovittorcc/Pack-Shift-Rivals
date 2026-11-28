# Pack Shift Rivals

Jogo 3D estilizado de coleção de miniaturas de carrinhos, exploração urbana em primeira pessoa, digitalização por scanner e corridas estratégicas automáticas (1v1 e Campeonatos de 8 carrinhos) com cartas consumíveis, desenvolvido em **Godot 4.7.2 (GDScript)** para PC (**100% single-player offline**).

> **Situação atual:** Marcos **M0 a M5 concluídos e validados** (25/25 testes automatizados passando). Próxima etapa: playtest geral e preparação de build/arte final (**M6**, ver [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)).

## O que está jogável

- **Menu Principal & Opções:** `Continuar`, `Novo Jogo`, `Opções` (volumes independentes, tela cheia, sensibilidade do mouse, pular animações) e save offline automático (`user://save_v1.json` + backup `.bak`).
- **Cidade 3D em Primeira Pessoa (`WASD` + `Shift` + Mouse + `E`):**
  - **Sua Casa:** computador, **Scanner 3D** com preview giratório, estante 3D com suas miniaturas e mesa com seus **Troféus de Campeonato**.
  - **3 Lojas distintas:** **MiniBox Clássica** (Série 1 & Cartas), **Garagem Turbo Pro** (Classes B/A & Cartas Pro) e **Boutique Colecionador** (Cofre Raro/Épico/Lendário garantido).
  - **Bar Rota 88:** 3 rivais de **Classes C, B e A** com personalidades de IA distintas.
  - **3 Rivais de Rua:** Lucas (Circuito Oval), Marina (Avenida do Porto — Velocidade) e Kaio (Circuito Técnico — Curvas).
  - **Praça de Campeonatos:** 2 eventos de **8 carrinhos simultâneos** (Classe B e Classe A) na Arena do Campeonato.
- **Corridas 3D Isométricas Dinâmicas (`1`, `2`, `3` Cartas · `T` Alvo · `C` Travar Carro · `V` Ângulo · `Scroll` Zoom · `Esc` Pausa):**
  - 12 carros originais (5 silhuetas 3D, 5 raridades), 6 cartas consumíveis (`Turbo`, `Míssil`, `Gelo`, `Escudo`, `Recuperação`, `Impulso Final`), 4 pistas 3D e áudio 100% procedural original.

## Como abrir e rodar testes

1. Abra a **Godot 4.7.2** → se o editor já estava aberto, clique em **Projeto → Recarregar Projeto Atual** (para carregar os autoloads `AudioManager` e `GameState`) → aperte **F5**.
2. Pelo terminal:

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/unit/test_race_simulation.gd
godot --headless --path . --script res://tests/unit/test_m2_systems.gd
godot --headless --path . --script res://tests/unit/test_m4_m5_championship_and_polish.gd
```

## Documentação

- [docs/PLANO_MESTRE.md](docs/PLANO_MESTRE.md) · [docs/DECISOES.md](docs/DECISOES.md) · [docs/BACKLOG.md](docs/BACKLOG.md) · [docs/STACK.md](docs/STACK.md) · [docs/TESTES.md](docs/TESTES.md) · [docs/ART_BIBLE.md](docs/ART_BIBLE.md) · [docs/RELEASE_CHECKLIST.md](docs/RELEASE_CHECKLIST.md)
