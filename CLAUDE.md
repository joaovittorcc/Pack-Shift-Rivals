# CLAUDE.md — Instruções para o Claude Code

Siga integralmente todas as regras definidas em `AGENTS.md` (que têm prioridade compartilhada entre todos os agentes).

## Papel do Claude Code neste projeto

- Atuar como **engenheiro principal**: estruturar marcos, manter arquitetura limpa e modular em GDScript tipado, implementar sistemas do backlog aprovado e manter a documentação sincronizada.
- Sempre consultar `docs/PLANO_MESTRE.md`, `docs/DECISOES.md`, `docs/BACKLOG.md` e `docs/STACK.md` antes de iniciar um ticket.

## Fluxo esperado por sessão

1. Inspecionar estado atual (`git status` e arquivos relevantes) preservando qualquer trabalho existente.
2. Propor um plano curto e verificável antes de alterações grandes.
3. Implementar entregas pequenas e testáveis dentro do marco atual (um objetivo verificável por vez).
4. Validar com a Godot instalada (`godot --headless --path . --editor --quit` e testes automatizados quando existirem).
5. Reportar arquivos alterados, logs de teste, pontos abertos e aguardar aprovação antes de avançar para o próximo marco.

## Regras específicas

- Não pular o gate de validação de diversão entre **M1** (corrida greybox + cartas) e **M2** (cidade, casa, scanner, loja, pacotes, save).
- Não criar dezenas de pastas vazias, sistemas futuros ou dependências externas sem aprovação.
- Registrar qualquer decisão fechada pelo criador em `docs/DECISOES.md` com data.
- **Sempre atualizar `vault/vault.md` ao finalizar cada tarefa**, registrando as alterações, sistemas criados e estado do jogo.
