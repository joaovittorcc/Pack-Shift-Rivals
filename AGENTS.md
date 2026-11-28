# AGENTS.md — Regras Compartilhadas de Desenvolvimento

Este arquivo define as regras obrigatórias para qualquer agente de IA (**Claude Code**, **Codex**, **Google Antigravity** ou equivalente) trabalhando neste repositório.

## 1. Fonte Única de Verdade

Antes de propor ou executar qualquer tarefa, leia:
1. `docs/PLANO_MESTRE.md` — visão completa e marcações `[CONFIRMADO]`, `[DIREÇÃO]`, `[PROPOSTA]`, `[ABERTO]`, `[FUTURO]`.
2. `docs/DECISOES.md` — decisões efetivamente aprovadas pelo criador. **Em caso de conflito, prevalece a decisão mais recente em `docs/DECISOES.md`.**
3. `docs/BACKLOG.md` — marco ativo, prioridades e dependências.
4. `docs/STACK.md` — versões exatas da engine e ferramentas.

Se dois documentos se contradisserem, **sinalize o conflito e peça decisão ao criador** em vez de escolher arbitrariamente.

## 2. Regras Técnicas

- **Engine:** Godot `4.7.2-stable` (edição padrão). Usar **GDScript tipado**; não introduzir C#/.NET sem aprovação explícita.
- **Alvo V1:** PC, single-player, **100% offline**.
- **Arquitetura:** separar simulação lógica (`RaceSimulation`), dados e apresentação (`RacePresenter` / cenas 3D / HUD). A simulação de corrida não pode depender de FPS de renderização.
- **Cenas e recursos:** após editar `.tscn` ou `.tres`, validar carregando o projeto na Godot (texto válido não garante cena válida).
- **Sem abstrações prematuras:** criar pastas e módulos apenas sob demanda do marco atual.

## 3. Controle de Escopo

- **Não implementar automaticamente tudo o que está no Plano Mestre.** Trabalhe exclusivamente no ticket/marco autorizado.
- **Fora de escopo na V1 (P3 congelado):** multiplayer online, MMR/ranqueadas, backend/nuvem, trocas, versão Roblox, mobile, cidade gigante.
- **Não inventar decisões abertas:** não fixar preços, drop rates, fórmulas definitivas de balanceamento ou regras de duplicatas sem aprovar com o criador (marque sugestões como `[PROPOSTA]`).
- **Propriedade intelectual:** nunca copiar marcas, nomes, logotipos ou designs reconhecíveis de carros reais; nunca importar assets sem licença verificada.

## 4. Trabalho Multiagente e Git

- **Nunca editar os mesmos arquivos simultaneamente com outro agente.** Para tarefas paralelas, usar branches ou worktrees isolados.
- Fazer commits pequenos, claros e focados no ticket concluído.
- Não fazer refactors amplos fora do escopo pedido.
- Nunca declarar algo "testado" apenas lendo código: execute comandos/testes reais (ou informe exatamente o que não pôde ser verificado visualmente).

## 5. Formato de Entrega de Cada Tarefa

Ao finalizar um ticket, informar sempre:
1. Arquivos criados/modificados (resumo do diff).
2. Comandos e testes executados (com resultado real).
3. Riscos, limitações ou itens pendentes de validação visual.
4. Próximo passo recomendado.
