# Backlog Priorizado

Baseado na Seção 36 de `docs/PLANO_MESTRE.md`. Novas ideias entram como `[PROPOSTA]` antes de serem aprovadas para o marco ativo.

## Marco Atual: M0 — Preparação

| ID | Entrega | Status | Prova de pronto |
|---|---|---|---|
| **P0-01** | Godot + Git + documentação base + cena mínima | **Concluído** | Editor carrega sem erros e primeiro commit limpo |

## P0 — Marco M1 (Protótipo da Corrida Automática — PRÓXIMO)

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

## P1 — Marco M2 (Vertical Slice — Implementado, aguardando playtest)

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

## P2 — Marco M3 (Expansão Pós-Slice: Pistas, Cartas, Rivais e Cidade — EM ANDAMENTO)

| ID | Entrega | Status | Objetivo |
|---|---|---|---|
| **P2-01** | 2 pistas novas contrastantes (Alta Velocidade + Circuito Técnico de Curvas) | **Concluído** | Carros diferentes da mesma classe brilham em pistas diferentes |
| **P2-02** | Cartas defensivas (`Escudo` e `Recuperação`) + contrajogadas | **Concluído** | Pelo menos 2 estratégias viáveis na mesma classe |
| **P2-02b** | Exploração da cidade em **3D Primeira Pessoa** + Praça + 3 rivais (1 por pista) | **Concluído** | Decisão confirmada: cidade/loja em 1ª pessoa, corridas em visão isométrica dinâmica |
| **P2-03** | Mais rivais (Classes C e A) + personalidades de bot (agressivo/defensivo/oportunista) | Próximo | Progressão real de classes e estilos distintos |
| **P2-04** | Loja 2 com catálogo distinto (Pacote Premium / Classe A) | Pendente | Cada ponto do mapa tem função real (sem menu duplicado) |
| **P2-05** | Mais carrinhos (10–12 modelos com silhuetas distintas) + filtros no Álbum | Pendente | Coleção variada com leitura clara de raridade e classe |
| **P2-06** | Teste do pipeline Blender → `.glb` → Godot (2–3 carros piloto) | Pendente | Validar escala, materiais e visual antes de produzir coleção grande |

## P2 (Futuro após M3) — M4 e M5

- [ ] Campeonato com 8 carrinhos na mesma pista (M4)
- [ ] Polimento visual, áudio, otimização e beta (M5)

## P3 — Congelado até após lançamento single-player PC

- [ ] Multiplayer online, MMR, servidor autoritativo, anti-cheat
- [ ] Adaptação para Roblox
- [ ] Mobile, cidade gigante, criador de pistas
