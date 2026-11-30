# Backlog Priorizado

Baseado na Seção 36 de `docs/PLANO_MESTRE.md`. Novas ideias entram como `[PROPOSTA]` antes de serem aprovadas para o marco ativo.

## Marco Atual: M6 — Publicação PC (M0 a M5 concluídos)

## M0 — Preparação

| ID | Entrega | Status | Prova de pronto |
|---|---|---|---|
| **P0-01** | Godot + Git + documentação base + cena mínima | **Concluído** | Editor carrega sem erros e primeiro commit limpo |

## P0 — Marco M1 (Protótipo da Corrida Automática — CONCLUÍDO)

> **Gate obrigatório:** só avançar para P1 (M2) depois de provar que a corrida automática com cartas é divertida em greybox.

| ID | Entrega | Depende de | Status | Prova de pronto |
|---|---|---|---|---|
| P0-02 | Cena de corrida greybox (pista oval/simples + câmera 3D inclinada) | P0-01 | **Concluído** | Pista e câmera dinâmica validadas pelo criador |
| P0-03 | Dados mínimos de 2 carrinhos e 1 pista | P0-01 | **Concluído** | Carros com atributos carregados via Resource/dados |
| P0-04 | Simulação lógica de avanço (`RaceSimulation` passo fixo) | P0-02, P0-03 | **Concluído** | Tempo de volta repetível sem cartas |
| P0-05 | Segundo competidor, voltas, chegada e classificação | P0-04 | **Concluído** | Vencedor e tempos corretos |
| P0-06 | HUD mínima de corrida (voltas, posição, tempo, cartas, reiniciar) | P0-05 | **Concluído** | Progresso, 3 slots de cartas, rival e resultado claros |
| P0-07 | Efeito de carta: Turbo | P0-04 | **Concluído** | Alteração temporária medida (`34.879s -> 33.668s`) |
| P0-08 | Efeito de carta: Míssil (limite 1 uso/corrida) + Congelamento | P0-05 | **Concluído** | 1º uso válido; 2º uso recusado sem gastar estoque |
| P0-09 | Bot adversário simples (Nível 1 determinístico) | P0-07, P0-08 | **Concluído** | Bot aciona cartas de forma determinística e sem travar |
| P0-10 | Testes automatizados de simulação (repetibilidade e limites) | P0-04 a P0-09 | **Concluído** | 10/10 casos verificados em execução real |
| P0-11 | Revisão de diversão (experimento A/B sem cartas vs. com cartas) | P0-10 | **Concluído (aprovado pelo criador)** | Conceito validado em playtest real (2026-11-28) |

## P1 — Marco M2 (Vertical Slice — CONCLUÍDO)

- [x] P1-01 Inventário persistente de carros (6 carros originais + duplicatas)
- [x] P1-02 Inventário persistente de cartas consumíveis
- [x] P1-03 Catálogo e abertura de pacotes (Miniaturas e Cartas, com probabilidades transparentes)
- [x] P1-04 Moeda virtual e compras
- [x] P1-05 Cena da casa, computador e estante 3D dinâmica
- [x] P1-06 Scanner de miniaturas e flags permanentes de scan
- [x] P1-07 Cena da loja (Loja MiniBox)
- [x] P1-08 Rua 3D compacta com 1 rival na esquina, tráfego leve e pedestres
- [x] P1-09 Ficha de inspeção do rival (carro, classe, cartas e prêmio)
- [x] P1-10 Seleção de carro escaneado + até 3 cartas (validação de classe/estoque)
- [x] P1-11 Consumo real de cartas usadas + preservação de não usadas + recompensa idempotente
- [x] P1-12 Sistema de save/load offline (`user://save_v1.json` + `.bak`) e Menu Principal
- [x] P1-13 Fluxo completo e orientação natural no HUD da cidade
- [x] P1-14 Playtest do vertical slice completo aprovado pelo criador (2026-11-28)

## P2 — Marco M3, M4 e M5 (V1 Single-Player PC — CONCLUÍDOS)

| ID | Entrega | Status | Objetivo |
|---|---|---|---|
| **P2-01** | 2 pistas novas contrastantes (Avenida do Porto + Circuito Técnico da Praça) | **Concluído** | Carros diferentes da mesma classe brilham em pistas diferentes |
| **P2-02** | Cartas defensivas e reviravolta (`Escudo`, `Recuperação`, `Impulso Final`) | **Concluído** | 6 cartas com contrajogadas reais e limites auditáveis |
| **P2-02b** | Exploração da cidade em **3D Primeira Pessoa** + Praça + 3 rivais de rua | **Concluído** | Cidade/lojas em 1ª pessoa, corridas em visão isométrica dinâmica |
| **P2-03** | Bar Rota 88 (Classes C, B e A) + 4 personalidades de bot | **Concluído** | Progressão de classes com IA agressiva, defensiva, oportunista e equilibrada |
| **P2-04** | 3 Lojas com catálogos distintos (`MiniBox`, `Garagem Turbo`, `Boutique Colecionador`) | **Concluído** | Cada loja vende pacotes próprios (incluindo Cofre Raro+ Garantido) |
| **P2-05** | 12 carrinhos originais (5 silhuetas 3D distintas, 5 raridades) + Álbum com filtros + Preview 3D | **Concluído** | Coleção variada exibida na estante 3D, Scanner 3D e Reveal 3D |
| **P2-06 (M4)** | Campeonatos com 8 carrinhos na Arena (Classes B e A) + seleção de alvo `[T]` + Troféus | **Concluído** | 8 carros simultâneos validados em 60/144 FPS com 28+ eventos |
| **P2-07 (M5)** | Áudio procedural 100% original (`AudioManager`), Tela de Opções, Contagem 3-2-1 e Pausa segura | **Concluído** | Experiência completa de PC offline com configurações persistentes |

## M6 — Publicação PC (Etapas Humanas / Arte Final)

- [x] Instalar Export Templates da Godot 4.7.2 e gerar/validar primeira build Windows standalone (`exports/PackShiftRivals.exe`, 2026-11-28)
- [ ] Playtest externo com jogadores reais e ajuste fino de economia/balanceamento
- [ ] (Opcional/Arte) Substituir silhuetas 3D procedurais por modelos `.glb` feitos no Blender (`docs/ART_BIBLE.md`)
- [ ] Preparar página da loja (itch.io / Steamworks), screenshots e trailer com OBS Studio

## P3 — Congelado até após lançamento single-player PC

- [ ] Multiplayer online, MMR, servidor autoritativo, anti-cheat
- [ ] Adaptação para Roblox
- [ ] Mobile, cidade gigante, criador de pistas

## Turno noturno 30/11/2026 (branch `noite/integracao`, aguardando playtest e aprovação)

- [x] Classes C/B/A/S e variantes "+"; correção das cartas em provas de Classe C; save versão 2
- [x] Rivais rotativos da praça, campeonato S, Bar em rodízio com escolha de pista
- [x] Pacotes de 3 carros e misto, venda de duplicatas, tutorial, objetivo, missões diárias e dormir
- [x] Estatísticas, sons de passos e ambiente
- [x] Praça V4 com acabamento, vegetação própria, iluminação, mural e pintura dos carros "+"
- [ ] Playtest do criador (jogabilidade, telas, som e visual)
- [ ] Aprovar e juntar `noite/integracao` na branch principal de trabalho
