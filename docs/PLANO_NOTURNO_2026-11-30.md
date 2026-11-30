# Plano Noturno v2 — Pack Shift Rivals

**Data:** 30/11/2026 · **Status:** aguardando aprovação final. Nada foi iniciado.

Marcação: **[CRIADOR]** = regra definida pelo criador · **[PROPOSTA]** = sugestão ainda não aprovada.

## 1. Regras de jogo

### Classes [CRIADOR]
- Quatro classes de desempenho: **C, B, A e S**.
- **C+, B+, A+, S+** indicam carro raro com pintura especial. O "+" é raridade e visual, não uma classe acima.
- [PROPOSTA] Carro "+" tem os mesmos atributos e entra nas mesmas provas da versão sem "+".

### Onde se corre [CRIADOR]
| Local | Classes | Funcionamento |
|---|---|---|
| Tutorial e começo: rival da esquina | C | Primeiras corridas |
| Loja 1 (loja de cartas) | C | Desafiante na loja |
| Praça: rivais | B, A, S | Derrotado, o rival sai e um novo entra na vaga |
| Praça: campeonatos | B, A, S | Três campeonatos |
| Bar Rota 88 | C, B, A, S | Todos os tipos de desafio, em rodízio |
| Mesa-pista do Bar (etapa posterior) | — | O jogador escolhe a pista; novas pistas entram com o tempo |

[PROPOSTA] Perder não troca o rival: dá para tentar de novo. Um rival derrotado só volta depois de o resto do elenco daquela classe aparecer.
[PROPOSTA] As 3 vagas da praça começam como uma B, uma A e uma S. A vaga mantém a classe.
[PROPOSTA] Marina e Kaio, hoje rivais de rua de classe B, passam para o elenco B da praça. Lucas vira o rival C da esquina.

### Economia e pacotes [CRIADOR]
- Rebalancear a economia inteira.
- Mais variedade: 1 carro, 3 carros e pacote misto (carros e cartas).
- Vender carro duplicado por dinheiro.

### Progressão [CRIADOR]
- Objetivo principal do jogo, tutorial e missões diárias.
- [PROPOSTA] Objetivo: "Chegar ao topo da praça": sair da classe C e vencer os campeonatos B, A e S.
- [PROPOSTA] O "dia" das missões é o dia do jogo, e dormir na cama avança o dia.

## 2. O que o código mostra hoje

- A classe **S já está na ordem de classes** (`content_catalog.gd`). Faltam carros, rivais e campeonato S, além de filtros do álbum, que listam só C, B e A.
- **Provável bug:** as 6 cartas são classe B (`data/cards/*.tres`) e a regra recusa carta acima do teto da prova (`player_profile.gd`). Pela leitura, **em prova de classe C o jogador não consegue equipar nenhuma carta**. Ainda não reproduzido em teste. É a primeira correção, pois o tutorial depende da classe C.
- Existem 12 carros: 3 C, 5 B, 4 A, nenhum S.
- Pacotes têm só dois tipos: carros ou cartas. O pacote misto precisa de um tipo novo.
- O save não guarda dia nem histórico por rival.

## 3. Divisão do trabalho [CRIADOR]

| Quem | Fica com |
|---|---|
| **Claude** (este chat) | Orquestração, código central, revisão de código, bugs, testes, integração |
| **Antigravity** | Trabalho pesado de design e tudo que altera visual: praça, vegetação, Blender, luz, shaders, pinturas "+", aparência das telas novas |
| **Codex** | O restante: sistemas e conteúdo em cima do código central |

### Como a comunicação funciona
- **Codex:** pela linha de comando, em segundo plano. O término de cada tarefa me avisa.
- **Antigravity:** escrevo os pedidos na janela dele, usando mouse e teclado. Ele não me avisa; cada tarefa termina com um arquivo de status, que eu acompanho.
- **Claude:** trabalho neste chat, sem precisar mandar mensagem para mim mesmo.

### Isolamento
Os apps já têm a pasta principal aberta. Para não sobrescreverem uns aos outros, cada um recebe uma **cópia de trabalho própria (git worktree) com branch própria**, e eu abro essa pasta no Antigravity e no Codex antes da primeira tarefa. A pasta principal fica só para a integração.

## 4. Tarefas

### Fase 0 — Base segura (Claude)
- F1: confirmar que ninguém está editando o projeto (inclusive o Bar Rota 88).
- F2: commit de segurança do trabalho pendente e criação das cópias de trabalho.
- F3: rodar todas as suítes e registrar o resultado real; medir FPS e capturar a cidade.

### Claude
| ID | Entrega | Pronto quando |
|---|---|---|
| K1 | Reproduzir e corrigir o bug das cartas em classe C | Teste falha antes e passa depois |
| K2 | Sistema de classes C/B/A/S e marca "+" nos dados, validações e filtros | Testes de elegibilidade para todas as classes |
| K3 | Save versionado: dia, histórico, rivais, missões, extrato, mensagens | Save antigo carrega sem perda |
| K4 | Simulador de economia: quantas corridas para cada pacote e classe | Relatório com números antes e depois |
| K5 | Balanceamento da classe S na simulação de corrida | Repetibilidade e vitórias medidas por classe |
| K6 | Revisão, integração e regressão de tudo | Projeto carrega e testes passam |

### Codex
| ID | Entrega | Depende de |
|---|---|---|
| X1 | Dados de carros S [PROPOSTA: 4, usando as silhuetas atuais] e variantes "+" | K2 |
| X2 | Elenco de rivais B, A e S [PROPOSTA: 4 por classe] e substituição ao derrotar | K2, K3 |
| X3 | Campeonato S e ajuste dos campeonatos B e A | X1 |
| X4 | Rodízio de desafios C a S no Bar e rivais C da esquina e da Loja 1 (lógica e dados) | K1, K2 |
| X5 | Pacotes novos: 1 carro, 3 carros e misto | K2 |
| X6 | Venda de duplicatas, mantendo sempre 1 unidade | K3 |
| X7 | Objetivo principal e tutorial | K1, K3 |
| X8 | Missões diárias e dormir para passar o dia | K3 |
| X9 | Escolha de pista no Bar: lógica e seleção (a mesa 3D fica para depois) | X4 |

### Antigravity
| ID | Entrega | Pronto quando |
|---|---|---|
| G1 | Acabamento da Praça V4 pela imagem de referência: bancos, postes, canteiros, bandeiras, luzes, barracas, placas | Capturas nos mesmos ângulos |
| G2 | Biblioteca de vegetação: árvores, arbustos, flores, grama, vasos | Peças reaproveitáveis |
| G3 | Vegetação na cidade toda, com folhas ao vento | Caminhos livres |
| G4 | Iluminação aconchegante: sombras, SSAO, postes e vitrines à noite | Capturas de manhã, tarde e noite |
| G5 | Mural da praça e identificação visual das vagas de rival | Lê os dados de X2 |
| G6 | Pinturas especiais dos carros "+" no material atual | Visíveis na estante e na corrida |
| G7 | Aparência das telas novas: pacotes, venda, missões, tutorial | Mesmo estilo da interface atual |

Antigravity usa Blender para praça e vegetação. Personagens, interiores de lojas, loja do Treinador, Turbo Pro e o modelo do Bar ficam fora, pois exigem aprovação de estilo.

### Fila extra, se sobrar tempo
Estatísticas e resumo pós-corrida (Codex) · sons de passos e ambiente (Codex) · teste automático do ciclo completo (Claude) · colisões e desempenho (Claude) · acessibilidade e controle (Codex) · props em outras ruas (Antigravity) · build Windows de teste (Claude).

## 5. Ordem

Estimativas, não garantias.

| Hora | Claude | Codex | Antigravity |
|---|---|---|---|
| 0:00 a 0:30 | Fase 0 | aguarda | aguarda |
| 0:30 a 1:45 | K1, K2, K3 | prepara dados (X1, desenho de X2 e X5) | G1, G2 |
| 1:45 a 3:30 | K4, K5, revisão | X1 a X6 | G3, G4 |
| 3:30 a 5:00 | Integração e bugs | X7, X8, X4 e X9 | G5, G6, G7 |
| 5:00 a 6:00 | Regressão, capturas, relatório | correções | correções |

**Prioridade se faltar tempo:** Fase 0, K1 a K3, rivais e classes (X1 a X4), pacotes e venda (X5, X6), praça (G1, G2), relatório. O restante fica registrado como pendente.

## 6. Números iniciais [PROPOSTA]

Todos ficam em arquivos de dados e podem mudar depois do simulador (K4).

| Tema | Valor inicial |
|---|---|
| Prêmio por vitória | C 60–95 · B 120–170 · A 200–260 · S 320–420 |
| Campeonatos | B 320 · A 480 · S 750 |
| Pacote de 1 carro | 90 (mantido) |
| Pacote de 3 carros | 240 |
| Pacote misto (1 carro e 2 cartas) | 130 |
| Venda de duplicata | Comum 15 · Incomum 25 · Raro 45 · Épico 80 · Lendário 150 |
| Missões diárias | 3 por dia, 30–60 moedas cada |

Hoje a duplicata já dá +25 moedas na abertura. [PROPOSTA] Remover esse bônus quando a venda existir, para não pagar duas vezes.

## 7. Regras de segurança

- Cópia do save do criador antes de executar o jogo.
- Commits locais pequenos. Sem push e sem merge na `main`.
- Uma entrega só entra depois de carregar na Godot, passar nos testes e ter o diff revisado.
- Sem gasto de créditos; assets só com licença verificada e registrada.
- Tarefa travada por mais de 30 minutos é anotada e pulada.
- Ações destrutivas ou fora deste plano ficam para o criador decidir.

## 8. Entrega da manhã

Feito, falhado e não feito · resultado real dos testes · FPS antes e depois · capturas antes e depois · branches e commits · roteiro curto de teste jogando · `vault/vault.md`, `DECISOES.md` e `BACKLOG.md` atualizados · cópia no Obsidian.

## 9. Limites

Seis horas contínuas não são garantidas. Computador e apps precisam ficar ligados e sem uso de mouse e teclado enquanto o Antigravity é operado. Pedidos de permissão pausam o trabalho, e limites de uso de Claude, Codex ou Antigravity podem interromper. Visual e diversão só são aprovados pelo criador.
