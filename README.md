# Pack Shift Rivals

Jogo 3D estilizado de coleção de miniaturas de carrinhos, digitalização por scanner e corridas estratégicas automáticas com cartas consumíveis, desenvolvido em **Godot 4.7.2 (GDScript)** para PC (single-player offline na V1).

> **Situação atual:** Marco **M0** (preparação inicial e documentação base). Nenhum sistema de gameplay foi implementado ainda.

## Documentação (Fonte Única de Verdade)

- [docs/PLANO_MESTRE.md](docs/PLANO_MESTRE.md) — visão completa (GDD, TDD inicial, roadmap e regras de escopo).
- [docs/DECISOES.md](docs/DECISOES.md) — decisões confirmadas pelo criador, com data.
- [docs/BACKLOG.md](docs/BACKLOG.md) — tarefas priorizadas por marco (P0–P3).
- [docs/STACK.md](docs/STACK.md) — versões exatas das ferramentas e ambiente local.
- [docs/TESTES.md](docs/TESTES.md) — roteiros e critérios de validação.
- [AGENTS.md](AGENTS.md) e [CLAUDE.md](CLAUDE.md) — regras compartilhadas de trabalho com agentes de IA.

## Requisitos

- **Godot Engine 4.7.2-stable** (edição padrão GDScript, não .NET).
- **Git** (com Git LFS disponível se necessário para assets binários futuros).

## Como abrir e validar

1. Abra a **Godot 4.7.2** e importe o arquivo `project.godot` na raiz deste repositório.
2. Pelo terminal (com `godot` no `PATH`):

```bash
godot --version
godot --headless --path . --editor --quit
godot --path .
```

## Próximo passo

Após aprovar o M0, iniciar o **Marco M1** (protótipo greybox da corrida automática 1v1 com tempo-base previsível e cartas).
