# PLANO MESTRE — JOGO DE MINIATURAS, COLEÇÃO E CORRIDAS ESTRATÉGICAS

> **Codinome provisório:** Projeto Miniaturas (nome comercial ainda não definido)  
> **Documento:** GDD + TDD inicial + plano de produção + manual de colaboração com agentes de IA  
> **Versão:** 0.1 — planejamento inicial, sujeito a revisão  
> **Data:** 27/11/2026  
> **Idioma:** português brasileiro  
> **Situação:** pré-produção; **não** representa um jogo já implementado  
> **Responsável pelo projeto:** criador solo, utilizando Claude Code, Codex e Google Antigravity  
> **Engine escolhida para começar:** Godot 4.x estável, com GDScript e renderização 3D  
> **Primeira plataforma-alvo:** PC, **single-player e jogável offline**  
> **Distribuição desejada:** Steam e, se fizer sentido, outras lojas como itch.io  
> **Depois:** multiplayer online e possível reconstrução/adaptação ao Roblox

---

## SUMÁRIO — COMO NAVEGAR

| Parte | Conteúdo | Seções |
|---|---|---|
| **I. Visão criativa** | Premissa, decisões tomadas na conversa, fantasia central | 1–4 |
| **II. Design do jogo** | Cidade, casa, scanner, miniaturas, pacotes, cartas, corridas, IA, economia, UI, áudio | 5–17 |
| **III. Arquitetura** | Engine, módulos, dados, simulação, save, organização, modelos, multiplayer e Roblox futuro | 18–27 |
| **IV. Roadmap** | Marcos M0–M8, backlog por prioridade, aceitação e publicação | 28–37 |
| **V. Ferramentas** | Programas necessários, opcionais e pipeline Blender → Godot | 38–40 |
| **VI. Agentes de IA** | Claude Code, Codex, Antigravity e **prompts prontos para copiar** | 41–49 |
| **VII. Decisões e riscos** | Problemas previstos, perguntas em aberto e controle de escopo | 50–55 |
| **VIII. Apêndices** | Passo a passo, comandos, mockups, contratos, QA, referências e glossário | 56–63 |

**Para começar diretamente:** leia as seções **28–30** (primeiros marcos), **38** (ferramentas), **41–44** (organização dos agentes e prompt inicial) e **56** (passos práticos). O Claude Code deve ler o **documento completo**, não apenas o sumário.

---

## COMO LER ESTE DOCUMENTO

Este arquivo registra a conversa de concepção do jogo **sem tratar sugestões do assistente como decisões do criador**. Para evitar escopo inflado, todos os pontos usam uma das seguintes marcações:

- **[CONFIRMADO]** — foi explicitamente estabelecido na conversa.
- **[DIREÇÃO]** — intenção clara, mas ainda sem especificação final.
- **[PROPOSTA]** — sugestão técnica ou de game design a testar; não é regra definitiva.
- **[ABERTO]** — decisão pendente.
- **[FUTURO]** — parte da visão de longo prazo, mas fora do primeiro marco de desenvolvimento.

**Regra suprema:** se existir conflito entre uma sugestão deste documento e uma decisão posterior do criador, prevalece a decisão mais recente, registrada em `docs/DECISOES.md`. **Não implementar automaticamente tudo que está aqui.** Este é o mapa da visão completa, e o trabalho deve começar por uma versão mínima comprovável.

---

# PARTE I — A VISÃO CRIATIVA

## 1. Visão de uma frase

**Um jogo 3D estilizado, inicialmente single-player, em que o protagonista vive em uma cidade pequena, coleciona miniaturas de carros encontradas em pacotes, digitaliza os carrinhos no computador de casa e os usa em corridas automáticas decididas por atributos e por cartas de habilidades consumíveis, enfrentando rivais da cidade, participando de campeonatos e aumentando sua coleção.**

## 2. Fantasia central e identidade

O jogador não é simplesmente um piloto e não precisa dirigir manualmente. Ele é **um colecionador que transforma seu hobby em competições**. O prazer está em três momentos interligados:

1. **Descoberta:** comprar e abrir pacotes, ver quais miniaturas vieram, conseguir modelos diferentes e encontrar peças raras.
2. **Preparação:** colocar uma miniatura no scanner, analisá-la, montar sua seleção de carrinhos e escolher cartas para superar um adversário ou uma pista.
3. **Competição:** assistir a um duelo ou campeonato 3D em câmera inclinada, interferir com habilidades no momento certo, vencer e obter recursos para ampliar a coleção.

A cidade conecta essas atividades fisicamente: a casa é o lugar da coleção e do computador; lojas vendem pacotes; NPCs desafiam; a praça recebe eventos; um bar reúne rivais. A circulação de carros e pedestres faz o cenário parecer habitado mesmo sem simulação urbana complexa.

### 2.1 Pilares obrigatórios

| Pilar | O que significa | O que não significa |
|---|---|---|
| Coleção com personalidade | Muitos carrinhos diferentes, design próprio, surpresa e exclusividade | Apenas aumentar números de poder sem identidade visual |
| Estratégia acessível | Corridas automáticas; a habilidade está em **escolher e usar cartas** | Física de pilotagem ou direção manual como mecânica principal |
| Mundo pequeno e vivo | Cidade explorável com pontos de interesse, poucos pedestres e tráfego leve | Mundo aberto gigante, simulação social ou trânsito realista |
| Progressão justa | Desafios por classes e vitórias que recompensam preparo | Um raríssimo sempre vencer automaticamente |
| Produção sustentável | Godot, 3D estilizado, arquitetura modular, escopo validado por etapas | Construir um MMO ou dezenas de sistemas antes do primeiro protótipo |
| Evolução por fases | Offline primeiro; online e Roblox mais tarde | Multiplayer como dependência do primeiro lançamento |

## 3. Público e posicionamento [PROPOSTA]

- Pessoas que gostam de colecionar miniaturas e jogos com abertura de pacotes.
- Jogadores de progressão, desbloqueios, coleções e desafios curtos.
- Quem aprecia corridas vistas de cima, mas prefere estratégia ao controle direto.
- Público de PC que gosta de jogos indie estilizados e sessões curtas ou médias.
- Não assumir um público infantil ou monetização agressiva só por haver pacotes.

**Pitch de trabalho:** “Colecione carrinhos, escaneie sua coleção e vença corridas com cartas e estratégia em uma cidade cheia de rivais.”

## 4. O que foi dito na conversa — registro fiel das decisões

Abaixo está a consolidação do brainstorm, incluindo nuances que não devem se perder durante a implementação.

### 4.1 Plataforma e ferramentas

- **[CONFIRMADO]** O criador está finalizando o jogo *Legendary Catch* e quer começar um projeto novo.
- **[CONFIRMADO]** Quer aprender a desenvolver **fora do Roblox**, com um jogo independente para PC, distribuível na Steam e possivelmente em outras plataformas.
- **[CONFIRMADO]** Avaliou Unity e Godot, lembrando da Godot por ser leve/rápida, e se inclinou a **começar na Godot**.
- **[CONFIRMADO]** A prioridade agora é **o jogo independente**, não a versão Roblox.
- **[FUTURO]** Depois, considera adaptar/recriar a experiência no Roblox; projetos distintos, ainda que possam compartilhar conceitos e alguns arquivos de arte.
- **[CONFIRMADO]** O desenvolvimento contará com **Claude Code**, **Codex** e **Google Antigravity**.
- **[DIREÇÃO]** Quer planejamento muito detalhado antes de iniciar a implementação.

### 4.2 Cenário e protagonista

- **[CONFIRMADO]** O protagonista é uma pessoa que vive numa **cidadezinha** e possui **sua própria casa**.
- **[CONFIRMADO]** A cidade terá prédios, ruas, alguns carros passando e NPCs caminhando.
- **[CONFIRMADO]** Não precisa de grande escala ou grande detalhamento; apenas de um ambiente que pareça vivo.
- **[CONFIRMADO]** O hobby do personagem é **abrir pacotes de carrinhos em miniatura** e colecioná-los.
- **[DIREÇÃO]** O mundo não precisa de realismo extremo; deve ser visualmente agradável, divertido e relativamente simples de produzir.

### 4.3 Colecionismo

- **[CONFIRMADO]** Deve existir uma **grande variedade de carrinhos** na visão completa do jogo.
- **[CONFIRMADO]** Há diferentes graus de raridade, incluindo carrinhos extremamente raros.
- **[CONFIRMADO]** A sensação de abrir pacote e descobrir um item valioso é importante; a apresentação deve gerar expectativa e satisfação.
- **[CONFIRMADO]** O **mais raro não é necessariamente o mais rápido**; raridade e desempenho não são sinônimos.
- **[CONFIRMADO]** As representações dos carrinhos (cartas/cards, apresentações e modelos 3D) devem ser bonitas e deixar evidente sua exclusividade.
- **[DIREÇÃO]** Carros reais servem de inspiração geral, como esportivos japoneses, superesportivos italianos e hipercarros; **não copiar marcas, nomes, logotipos nem reproduzir fielmente modelos conhecidos**.
- **[CONFIRMADO]** O jogo terá modelos tridimensionais; o objetivo é equilíbrio entre acabamento e leveza.

### 4.4 Casa, scanner e computador

- **[CONFIRMADO]** O protagonista tem **um computador em casa**.
- **[CONFIRMADO]** Cada miniatura obtida pode ser colocada num **scanner** e transformada em um carro utilizável no ambiente de competição do computador.
- **[CONFIRMADO]** Nesse universo digital o jogador enfrenta competidores e ganha dinheiro/moeda do jogo.
- **[DIREÇÃO]** O scanner é um momento memorável que conecta o hobby físico ao jogo digital.

### 4.5 Economia e lojas

- **[CONFIRMADO]** O dinheiro ganho competindo é usado para comprar novos pacotes de carrinhos.
- **[CONFIRMADO]** A cidade deverá ter lojas de carrinhos; foram mencionadas **cerca de três** na visão final, podendo oferecer variedade.
- **[CONFIRMADO]** Jogador compra pacotes, abre, amplia a coleção e repete o ciclo.
- **[ABERTO]** Preços, quantidade de cartas por pacote, taxas de raridade, diferenças entre lojas, duplicatas e ritmo de progressão.

### 4.6 Rivais, eventos e corridas

- **[CONFIRMADO]** NPCs desafiantes estarão espalhados pela cidade; um pode estar na esquina.
- **[CONFIRMADO]** Um **bar** pode reunir vários desafiantes.
- **[CONFIRMADO]** A **praça** poderá receber eventos, torneios e desafios com recompensas especiais.
- **[CONFIRMADO]** Haverá **1 contra 1** e **campeonatos com oito carrinhos na mesma pista**.
- **[CONFIRMADO]** A visão maior inclui **múltiplas pistas**, com variadas aparências e formatos de corrida.
- **[CONFIRMADO]** Algumas pistas serão especiais para campeonatos.
- **[CONFIRMADO]** Os bots/NPCs de corrida poderão usar **cartas ativamente contra o jogador**.
- **[ABERTO]** Como serão estruturados mata-mata, pontuação, classificação, formatos de prova e premiações.

### 4.7 Funcionamento da corrida

- **[CONFIRMADO]** O jogador **não dirige diretamente** o carrinho.
- **[CONFIRMADO]** O carrinho faz o circuito sozinho, seguindo regras pré-programadas com base nas estatísticas.
- **[CONFIRMADO]** Sem nenhuma habilidade ativada, o tempo de cada volta de um mesmo carrinho na mesma pista deve ser **previsível/consistente**; o exemplo informal citado foi uma volta sempre de aproximadamente um minuto.
- **[CONFIRMADO]** A intervenção real do jogador ocorre por **cartas de habilidades**.
- **[CONFIRMADO]** Exemplos mencionados: turbo/aceleração, congelamento, míssil e sabotagens ou benefícios semelhantes aos poderes de corrida arcade.
- **[CONFIRMADO]** A visão deve mostrar a pista e os modelos 3D em uma câmera **vista de cima inclinada**, com profundidade — estética próxima de **2.5D**, não um plano visto exatamente a 90 graus nem câmera tradicional atrás do volante.
- **[DIREÇÃO]** *GTA: Chinatown Wars* foi usado como referência aproximada de ângulo de câmera, não de gameplay nem para copiar sua arte.

### 4.8 Cartas como itens colecionáveis e consumíveis

- **[CONFIRMADO]** Cartas/modificadores também são obtidos abrindo **pacotinhos específicos**.
- **[CONFIRMADO]** Podem vir repetidas e suas quantidades acumulam no inventário.
- **[CONFIRMADO]** As cartas são **consumíveis**: quem tinha dez mísseis e usa um passa a ter nove.
- **[CONFIRMADO]** Há limite de ativação por corrida: exemplo do criador, **um míssil por corrida**, mesmo quando tem mais unidades em estoque.
- **[CONFIRMADO]** Em vez de cartas aleatórias sorteadas no início da corrida, o criador **preferiu que o jogador escolhesse três cartas** para levar.
- **[DIREÇÃO]** Cartas que foram equipadas e não foram usadas **não deveriam ser consumidas**; recomendação aceita como lógica coerente, mas ainda precisa de especificação final.
- **[CONFIRMADO]** Oponentes controlados pelo jogo também utilizam cartas.
- **[ABERTO]** Se todas as três cartas precisam ser de tipos diferentes; limites de raridade por modo; quais habilidades existem de fato; como a raridade das cartas impacta seu poder.

### 4.9 Inspeção do oponente e classes

- **[CONFIRMADO]** Ao desafiar um NPC no single-player, o jogo mostra **quem ele é**, **qual carrinho traz** e **quais cartas ele possui/equipou**.
- **[CONFIRMADO]** Há **classes de carrinhos** e restrições/classes para cartas; foi citado um desafio classe **B**, no qual carrinho e cartas precisam obedecer ao limite da classe B.
- **[CONFIRMADO]** O jogador escolhe o melhor conjunto **permitido** para superar o adversário.
- **[DIREÇÃO]** Ver o equipamento inimigo permite pensar em contrajogadas, mas não deve revelar com exatidão o instante em que a IA usará suas cartas.
- **[ABERTO]** Nomes exatos das classes, se classe é um teto (`até B`) ou exigência (`somente B`), e como conciliar “classe de carta” com “raridade de carta”.

### 4.10 Offline, online e Roblox

- **[CONFIRMADO]** O **single-player é prioridade e primeira etapa**; deve funcionar offline.
- **[FUTURO]** O multiplayer online será desenvolvido **depois**, quando a base estiver estável; não há promessa de data.
- **[FUTURO]** No modo online, haverá desafios contra outros jogadores, regras de equivalência de força e algum sistema de ranqueamento/MMR.
- **[FUTURO]** Uma possível versão Roblox virá depois de o jogo de PC existir; não desenvolver duas bases em paralelo.

---

# PARTE II — DESIGN DO JOGO

## 5. Loop principal de jogo

```text
EXPLORAR A CIDADE
      ↓
VISITAR LOJA E COMPRAR PACOTES
      ↓
ABRIR PACOTES DE MINIATURAS / CARTAS
      ↓
VER COLEÇÃO E EXPOR CARRINHOS
      ↓
ESCANEAR NOVAS MINIATURAS EM CASA
      ↓
ENCONTRAR NPC / ESCOLHER DESAFIO
      ↓
INSPECIONAR RIVAL E REGRAS DA PROVA
      ↓
ESCOLHER CARRINHO + ATÉ 3 CARTAS
      ↓
ASSISTIR À CORRIDA E ATIVAR CARTAS
      ↓
RECEBER RESULTADO / RECOMPENSAS
      ↓
APRIMORAR E EXPANDIR A COLEÇÃO
      ↺
```

### 5.1 Loops de duração diferente [PROPOSTA]

| Duração | Objetivo | Exemplo |
|---|---|---|
| 30–90 segundos | Uma escolha/recompensa rápida | Abrir pacote, ver item e guardar |
| 2–5 minutos | Uma corrida contra rival | Escolher 3 cartas, competir, receber prêmio |
| 10–20 minutos | Pequena sessão | Compras, escanear, fazer 2–3 desafios |
| Sessões longas | Concluir objetivos | Ganhar torneio, procurar um modelo difícil, vencer classe nova |

Os tempos acima são **alvos exploratórios**, não características fechadas. Primeiro protótipo deve medir se a diversão existe mesmo sem animações elaboradas ou dezenas de modelos.

## 6. Cidade — estrutura, interação e sensação de vida

### 6.1 Estilo urbano

- Pequena cidade estilizada em 3D, com quarteirões reconhecíveis, boas fachadas e poucos elementos interativos significativos.
- Não precisa reproduzir uma cidade real. Cenário compacto é preferível a uma cidade grande e vazia.
- Exploração leve: caminhar, observar, visitar casa, lojas e NPCs.
- A cidade é o **hub**; o simulador de corridas é um ambiente/atividade conectado a esse hub.
- Estética: formas interessantes, iluminação confortável, materiais simples, detalhes selecionados onde o jogador realmente olha.

### 6.2 Locais planejados

| Local | Papel | Primeiro protótipo? | Versão ampliada? |
|---|---|---|---|
| Casa do jogador | Coleção, scanner, computador, inventário | **Sim, pequena** | Decoração, expositores, melhorias |
| Loja de miniaturas 1 | Pacotes básicos, ponto inicial de compra | **Sim** | Catálogo, rotações, raridades |
| Loja de miniaturas 2 | Variação de estoque | Não | Sim |
| Loja de miniaturas 3 | Catálogo especial/eventos | Não | Sim |
| Rua/esquina com rival | Primeiro desafio 1v1 | **Sim** | Vários rivais |
| Praça central | Landmark e ponto de encontro | Elemento simples | Eventos e campeonatos |
| Bar dos desafiantes | Reúne NPCs de dificuldade diferente | Não | Sim |
| Ruas com veículos | Sensação de mundo vivo | 1–2 trajetos | Mais rotas e variedade |
| Calçadas com pedestres | Sensação de mundo vivo | 2–4 NPCs | Rotinas e aparências variadas |

**Mapa mínimo ilustrativo [PROPOSTA]:** casa numa ponta do quarteirão, loja ao lado da praça, rival na esquina, duas ruas com carros circulando em ciclos. Isso já valida a proposta urbana sem virar um projeto de cidade inteira.

### 6.3 Tráfego e pedestres

- **NPCs andando:** `NavigationRegion3D`/`NavigationMesh` e `NavigationAgent3D`, ou waypoints para os primeiros protótipos; rotinas simples (andar, esperar, olhar, retornar).
- **Carros de rua:** rotas definidas com curvas e um seguidor (`Path3D` + `PathFollow3D`) ou pontos de passagem; não exigir física realista.
- **Otimização:** limitar agentes simultâneos, não simular NPCs distantes desnecessariamente, usar animações simples e colisões mínimas.
- **Não incluir agora:** semáforos inteligentes complexos, economia real dos moradores, sistema completo de trânsito, diálogos generativos ou mundo procedural.

### 6.4 Controles de exploração [PROPOSTA]

- Teclado WASD ou setas para mover, mouse para câmera quando aplicável, tecla `E` para interagir; opções configuráveis mais tarde.
- Jogador representado por personagem 3D simples, com movimento confortável e sem combate.
- Ícone de interação discreto perto de lojas, computador, scanner e rivais.
- Camera de exploração e camera de corridas **podem ser diferentes**, mantendo coerência estilística.

## 7. Casa, hobby, coleção física e scanner

### 7.1 Casa inicial

**[CONFIRMADO]** Existe casa própria e computador. **[PROPOSTA]** Ter ambiente compacto com mesa, computador, scanner e uma estante de miniaturas visível. Não investir em sistema completo de decoração na V1.

### 7.2 Estado da miniatura

Uma miniatura deve possuir identidade persistente. Sugestão de estados:

1. **Descoberta:** saiu do pacote e foi adicionada ao inventário físico.
2. **Disponível para scan:** ainda não foi digitalizada, ou scan ainda não foi registrado.
3. **Escaneada:** modelo desbloqueado no simulador de corridas do computador.
4. **Exibida/equipada:** miniatura física colocada em estante ou carro digital escolhido para a próxima prova.

**[ABERTO]** O scan deve ser permanente? **Recomendação:** sim; o jogador não deve precisar escanear a mesma miniatura a cada corrida, salvo alguma decisão deliberada de gameplay.

### 7.3 Experiência do scanner [PROPOSTA]

- Selecionar miniatura da coleção.
- Mostrar modelo 3D sobre a área de scanner.
- Animação breve de luz/varredura, identificação, revelação das estatísticas.
- Resultado: “Disponível no simulador”.
- Efeito visual escalável pela raridade, sem ficar longo e cansativo.
- Pular animações repetidas; evitar obrigar o jogador a assistir a cenas demoradas a cada duplicata.

### 7.4 Computador de casa

- Interface in-world: aproximar do computador, interagir e abrir a interface do simulador.
- O computador é o elo narrativo para o sistema digital das corridas.
- **[ABERTO]** Se todo desafio iniciado na cidade leva o jogador ao computador ou se rivais oferecem uma transição direta à corrida. Não decidir silenciosamente.
- **[PROPOSTA]** Primeira implementação: NPC desafiante abre ficha e, após aceitar, faz uma transição para a arena digital; manter a justificativa visual do computador/carrinho digitalizado.

## 8. Coleção de miniaturas

### 8.1 Separar raridade, classe e atributos

**Esta distinção é essencial e já nasce da fala do criador.**

- **Raridade:** quão difícil é obter o modelo; pode influenciar a aparência da carta, a história e a exclusividade.
- **Classe de desempenho:** categoria competitiva em que o carro participa (por exemplo C, B, A, S — **nomes provisórios**).
- **Estatísticas:** propriedades que determinam o desempenho real nos circuitos.
- **Variante cosmética:** cor, acabamento, edição, efeito visual ou decoração que não necessariamente altera desempenho.

Exemplo puramente ilustrativo: um modelo de coleção “ultrarraro” pode pertencer à classe B e ser especialmente bom em curvas; um modelo comum classe A pode ter mais velocidade em linha reta. **Não atrelar automaticamente raridade a vitória.**

### 8.2 Ficha sugerida de cada modelo [PROPOSTA]

| Campo | Exemplo demonstrativo | Observação |
|---|---|---|
| ID único | `car_sirocco_01` | Identificador técnico estável |
| Nome original | `Sirocco GT` | Nome inventado, sujeito a verificação de disponibilidade |
| Família | esportivo urbano | Categoria estética |
| Raridade | raro | Coleção e animação de abertura |
| Classe | B | Regras de inscrição |
| Velocidade máxima | 72/100 | Atributo a balancear |
| Aceleração | 67/100 | Atributo a balancear |
| Curvas/controle | 84/100 | Atributo a balancear |
| Recuperação | 55/100 | Reação a efeitos negativos, **se existir** |
| Modelo 3D | caminho para `.glb`/cena | Mesmo conceito para miniatura e corrida |
| Imagem | arte de card | UI, coleção e pacotes |
| Edição | padrão | Diferenciar de versões especiais |
| Estado | escaneado/quantidade | Persistido no save |

**Importante:** as estatísticas acima e o nome são **exemplos inventados para documentação**, não o balanceamento oficial.

### 8.3 Duplicatas [ABERTO]

O criador quer grande variedade, mas ainda não definiu o destino das duplicatas. Alternativas a decidir após testar: guardar cópias, vender por moeda virtual, trocar por materiais ou usar para exibição. **Não criar automaticamente um complexo sistema de fusão/evolução** que transforme repetição em poder excessivo.

### 8.4 Identidade visual das raridades [PROPOSTA]

- **Comum:** ficha limpa, acabamento simples e carro com design agradável.
- **Incomum:** detalhes de pintura, rodas ou decalques originais.
- **Raro:** card com iluminação, combinação de cores mais marcante.
- **Épico:** silhueta ousada, spoiler/entradas de ar bem definidos, apresentação mais impactante.
- **Lendário/ultrarraro:** edição exclusiva, construção visual memorável, animações e acabamento premium.

Esses tiers são apenas um vocabulário inicial. **[ABERTO]** Definir nomenclatura e quantidade final de raridades. Mostrar exclusividade pelo desenho, material e card; evitar que só a cor da borda indique o valor.

## 9. Pacotes e revelações

### 9.1 Dois tipos básicos

1. **Pacotes de miniaturas:** novos modelos físicos, diferentes raridades e eventuais repetidos.
2. **Pacotes de modificadores/cartas:** unidades consumíveis de habilidades, incluindo repetições que aumentam estoque.

O usuário descreveu esses dois circuitos de coleção; não confundir “card de apresentação de carro” com “carta de habilidade”.

### 9.2 Fluxo da abertura [PROPOSTA]

1. Escolha o pacote e veja custo/conteúdo básico.
2. Confirmar compra, descontar moeda e salvar transação.
3. Determinar o resultado com lógica centralizada; não determinar pela animação.
4. Tocar animação curta e revelação por item.
5. Mostrar raridade, nome e quantidade nova.
6. Acrescentar ao inventário/coleção.
7. Exibir resumo e oferecer opção de abrir outro pacote ou sair.

### 9.3 Garantias de qualidade

- Resultado é definido uma vez por compra; evitar duplicação por fechar janela ou recarregar save.
- Animação pode ser acelerada ou pulada depois da primeira experiência.
- Mostrar probabilidades reais de obtenção se houver sistema de chances; elas devem vir de dados confiáveis.
- Registrar resultados no save antes ou junto da conclusão da transação.
- Evitar comportamento que pressiona o jogador a comprar por dinheiro real; **nenhuma monetização paga de pacotes foi definida**.
- Se no futuro houver pacotes pagos ou negociáveis, reavaliar classificação indicativa, regras regionais, transparência e condições das lojas.

### 9.4 Parâmetros pendentes

| Decisão | Status |
|---|---|
| Pacotes oferecem 1, 3, 5 ou 10 itens? | [ABERTO] |
| Chances exatas por raridade | [ABERTO] |
| Existe proteção contra azar (*pity*)? | [ABERTO] |
| Pacotes especiais por loja | [DIREÇÃO] |
| Modelos sazonais/eventos | [FUTURO] |
| O que fazer com carrinhos repetidos | [ABERTO] |
| Valor de revenda de cartas/miniaturas | [ABERTO] |

## 10. Estatísticas, classes e desempenho

### 10.1 Modelo de corrida

**[CONFIRMADO]** Carrinhos seguem trajetos automaticamente; o desempenho vem das estatísticas; sem cartas o resultado deve ser previsível. Não construir um jogo de direção física tradicional.

**[PROPOSTA]** Cada pista descreve comprimento, curvas, retas e eventos do trajeto; cada carro informa velocidade, aceleração e controle. O motor de corrida calcula o **progresso pelo circuito ao longo do tempo**. A posição visual do carrinho é obtida a partir desse progresso, preservando uma simulação lógica independente da renderização.

Um modelo simples para testar:

```text
avanço_no_tick = velocidade_base(carro, trecho_da_pista) × delta_tempo
avanço_final   = avanço_no_tick × modificadores_ativos
progresso      = progresso_anterior + avanço_final
```

*Isto é um princípio ilustrativo, não uma fórmula pronta para copiar sem testes.* Se o carro, a pista e as condições são iguais, a volta deve ter sempre o mesmo tempo base. Cartas aplicadas em instantes diferentes alteram a corrida. **Não gerar números aleatórios a cada quadro para velocidade.**

### 10.2 Desempenho por pista

- Retas podem valorizar velocidade máxima.
- Curvas podem valorizar controle/aderência.
- Partidas curtas podem valorizar aceleração.
- Efeitos de cartas alteram velocidade, posição, proteção ou capacidade de interferência.
- Tipos de pista e regras de campeonato devem dar utilidade a diferentes carrinhos dentro da mesma classe.

**Risco:** se todos os atributos forem apenas somados numa nota global, haverá um único “melhor” carro. Prefira perfis com vantagens e limitações reais.

### 10.3 Classes como teto competitivo

O criador citou classe B para carro e cartas. **[PROPOSTA]** Cada evento declara uma classe máxima e valida ambos separadamente. Exemplo: campeonato classe B aceita carros até B e cartas até B, mas essa regra depende de confirmação. Uma carta “épica” pode ser classe B ou A conforme potência; **raridade da carta não precisa ser sua classe competitiva**.

### 10.4 Balanceamento justo

- Modelos de mesma classe devem ter condições de vitória em alguma pista/situação, mesmo se um for mais raro.
- Cartas têm limites, duração, alvos e contrajogadas legíveis.
- Um carro mais forte pode oferecer vantagem, mas não deve eliminar o fator tático.
- Usar simulações automatizadas de centenas/milhares de corridas para medir vitórias por classe, pista e conjunto de cartas.
- Achar “divertido” em um duelo real importa mais do que equilibrar somente uma planilha.

## 11. Cartas de habilidade — design detalhado

### 11.1 Regras já estabelecidas

- Itens consumíveis com quantidade persistente no inventário.
- Obtidos por pacotes de cartas/modificadores.
- Jogador **seleciona três cartas** para levar ao desafio, em vez de sorteio automático.
- Oponente humano ou bot também pode ter cartas.
- Exemplo explícito: míssil só pode ser usado **uma vez por corrida**, mesmo com várias unidades em estoque.
- Unidade é gasta **quando efetivamente ativada**, não simplesmente ao equipar, salvo decisão futura diferente.

### 11.2 Proposta de interface de seleção

- Painel mostra oponente, pista, classe da prova e cartas conhecidas do rival.
- Inventário exibe apenas as cartas com quantidade positiva e permitidas nas regras.
- Três espaços de equipamento: `slot_1`, `slot_2`, `slot_3`.
- Cada carta mostra nome, efeito, duração/condição, estoque, limite de uso e classe.
- Botão para confirmar carga e iniciar corrida.
- Aviso quando a seleção é inválida: classe excedida, sem estoque ou restrição duplicada.

### 11.3 Exemplos de cartas — ainda NÃO aprovadas

| Carta | Efeito sugerido | Contrajogo/limite inicial | Papel |
|---|---|---|---|
| Turbo | Aumenta temporariamente o avanço do próprio carro | Duração curta; boa decisão de timing | Ataque/progresso |
| Míssil | Aplica breve penalidade ao adversário selecionado | Máximo **1 uso por corrida** como exemplo confirmado | Sabotagem |
| Congelamento | Reduz/pausa temporariamente o avanço de um alvo | Indicador visual claro; tempo curto | Controle |
| Escudo | Anula uma agressão recebida em pequena janela | Precisa ser usado na hora certa | Defesa |
| Recuperação | Remove uma penalidade ativa | Não produz vantagem sem debuff | Defesa |
| Impulso final | Ajuda numa reta/fim de prova | Mais situacional | Reviravolta |

As três primeiras foram mencionadas na conversa. As demais são **propostas para testes**, não conteúdo já combinado. Evitar adicionar dezenas antes de verificar se **três cartas já criam escolhas interessantes**.

### 11.4 Máquina de estados da carta [PROPOSTA]

```text
INVENTÁRIO (quantidade N)
        ↓ selecionar
EQUIPADA (reserva visual; quantidade ainda N)
        ↓ ativar durante a corrida
VALIDAR: permitido? em estoque? limite disponível? alvo válido?
        ↓ sim
CONSUMIR 1 UNIDADE + APLICAR EFEITO + REGISTRAR EVENTO
        ↓
CARTA USADA / BLOQUEADA PELO LIMITE DA PROVA
```

Em caso de ativação inválida, **não gastar a unidade**. Para a versão offline, a simulação valida o comando. Num futuro multiplayer, o **servidor** deverá validar consumo, alvos, tempo e efeitos.

### 11.5 Questões de design a observar

- Cartas de uso único podem gerar medo de gastar: recompensas de desafios comuns precisam ser razoáveis.
- Cartas fortes nunca devem tornar inevitável uma vitória após a largada.
- Efeitos negativos não podem produzir paralisias longas ou partidas frustrantes.
- Não exigir reflexo de milissegundos; estratégia e leitura devem prevalecer.
- Mostrar visualmente quando o oponente ativa cartas e como isso afeta seu carro.
- Caso o jogador ganhe sem usar duas cartas, **preservar essas duas unidades**.

## 12. Estrutura das corridas

### 12.1 Tipos mencionados

| Modalidade | Situação | Status |
|---|---|---|
| Duelo 1v1 | Rival da cidade | **[CONFIRMADO] — primeira modalidade** |
| Campeonato com 8 carrinhos | Grande prova simultânea | **[CONFIRMADO] — etapa posterior** |
| Pistas especiais de campeonato | Locais emblemáticos | **[CONFIRMADO] — visão ampliada** |
| Vários outros formatos | Variação de provas | **[DIREÇÃO] — detalhes em aberto** |
| Online 1v1 ou torneio | Jogadores reais | **[FUTURO]** |

### 12.2 Modelo básico de 1v1 [PROPOSTA]

1. Conversar/interagir com NPC.
2. Abrir ficha do adversário e prêmio.
3. Mostrar classe permitida, pista, distância/voltas e conjunto rival.
4. Selecionar miniatura escaneada e até três cartas disponíveis.
5. Confirmar e entrar na pista 3D.
6. Ambos os veículos correm automaticamente.
7. Jogador aciona cartas; bot reage/ataca conforme sua lógica.
8. Apurar chegada, gastos de carta e premiação.
9. Retornar ao mundo ou menu de desafios.

### 12.3 Campeonato com 8 carrinhos [FUTURO DA V1 COMPLETA]

- Oito modelos 3D em uma pista especial, legíveis com a câmera inclinada.
- Ranking atualizado durante a prova, com posição atual e diferença de progresso.
- Cartas de alvo devem indicar claramente em quem serão aplicadas.
- Regras de classe e inscrições continuam válidas.
- **[ABERTO]** Competição única de oito ou campeonato com várias etapas e pontuação acumulada.
- **[ABERTO]** O jogador controla um único carro por prova ou uma equipe; assumir **um carro** apenas no protótipo.

### 12.4 Pistas

Cada pista tem um nome, identidade visual, traçado, comprimento, zonas de curvas e regras de evento. A variedade desejada deve ser criada progressivamente, não toda de uma vez.

Sugestões temáticas **não confirmadas**: circuito urbano noturno, estrada litorânea, parque industrial leve, pista de parque, circuito de campeonato. O importante é **diferença de estratégia**, não apenas mudar textura.

### 12.5 Visibilidade e câmera de corrida

- **[CONFIRMADO]** Modelos tridimensionais e pista tridimensional.
- **[CONFIRMADO]** Visão elevada, **inclinada**, com sensação de profundidade; não totalmente vertical.
- **[PROPOSTA]** Câmera com projeção ortográfica ou perspectiva com campo de visão moderado; testar ambas com protótipo rápido.
- **[PROPOSTA]** Inclinação inicial de experimentação, e.g. entre 35° e 60° em relação ao chão, ajustada por legibilidade; **não é especificação fechada**.
- Câmera deve conseguir mostrar simultaneamente dois carros no 1v1 e permitir seguir o pelotão no modo 8 carros.
- Antes de produzir cenários ricos, verificar se carros, obstáculos visuais e efeitos das cartas permanecem compreensíveis.

## 13. Inteligência dos oponentes

### 13.1 Comportamento desejado

- NPCs têm um carrinho, classe, atributos e cartas conhecidos antes do desafio.
- A escolha de momento para ativar cartas não deve ser idêntica em todas as corridas.
- Rivais diferentes podem ter temperamentos/estratégias: agressivo, defensivo, oportunista, conservador.
- Dificuldade não pode depender somente de “trapacear” aumentando estatísticas ocultas.

### 13.2 Implementação em camadas [PROPOSTA]

**Nível 0 — bot básico:** utiliza uma carta quando está disponível e em uma janela simples. Serve para provar o funcionamento.

**Nível 1 — bot com regras:** usa turbo em boa reta, escudo diante de ameaça, míssil quando o alvo está vulnerável. Aplica pequenos atrasos variáveis ou escolha entre janelas válidas.

**Nível 2 — personalidades:** perfis por rival e leitura do estado da partida; conserva recursos ou toma riscos conforme posição.

**Nível 3 — balanceamento:** testar taxas de vitória e não dar à IA acesso a informações que o jogador não tem, exceto vantagens narrativas declaradas em chefes/eventos.

**Não usar LLM/IA generativa para o comportamento de corrida.** Regras determinísticas com decisão tática são mais baratas, testáveis e controláveis. “Bot inteligente” não exige serviço de IA.

## 14. Economia, progressão e recompensas

### 14.1 Fluxo de moeda virtual

```text
VITÓRIA / PARTICIPAÇÃO / EVENTO
             ↓
       MOEDA DO JOGO
             ↓
  PACOTES DE MINIATURAS OU CARTAS
             ↓
        COLEÇÃO / ESTOQUE
             ↓
  NOVAS ESTRATÉGIAS E DESAFIOS
```

### 14.2 Regras de equilíbrio [PROPOSTA]

- Dar ao jogador recursos de início para abrir um pacote e participar de um duelo.
- Evitar que duas derrotas consecutivas impeçam continuar a jogar.
- Se cartas são gastas, oferecer meios previsíveis e acessíveis de recuperá-las.
- Premiação superior em campeonatos e eventos mais difíceis.
- Progressão via desbloqueio de locais, rivais ou provas conforme vitórias, não apenas acumular números.
- Evitar “obrigar” a compra constante de consumíveis para toda corrida simples.
- Fazer projeções em planilha sobre renda por vitória, custo médio por tentativa e tempo até o próximo pacote.

### 14.3 Dados que precisam de playtest

- Quantas corridas são necessárias para comprar um pacote.
- Quanto custa perder uma corrida em cartas.
- Diferença de poder permitida dentro de uma classe.
- Percentual de partidas em que vale a pena usar 0, 1, 2 ou 3 cartas.
- Se abrir pacotes é mais divertido do que vencer provas — ou vice-versa.
- Se a melhor estratégia vira usar sempre o mesmo trio de cartas.

## 15. UX, HUD, menus e feedback

### 15.1 Telas prioritárias

1. Menu principal: Continuar, Novo Jogo, Opções, Sair.
2. HUD da cidade: moeda, interação, orientação simples.
3. Loja: pacotes, preço, descrição, confirmação.
4. Abertura de pacote: animação, reveal e resumo.
5. Álbum/inventário: miniaturas, filtros por raridade/classe, duplicatas e estado de scan.
6. Scanner: selecionador, animação de leitura e desbloqueio.
7. Ficha de rival: identidade, carrinho, três cartas, restrições da prova, recompensa.
8. Seleção para corrida: seu carro escaneado e três cartas.
9. HUD de corrida: posição/voltas, progresso, status dos carrinhos, três botões de cartas e limites.
10. Resultado: vencedor, recompensa, cartas gastas, acesso a próxima ação.
11. Configurações: resolução, gráficos, volumes, idioma, controles básicos.

### 15.2 Diretrizes visuais [PROPOSTA]

- UI 2D limpa sobre cenários 3D; clareza antes de ornamentos.
- Miniaturas e cartas devem ser visualmente atraentes mesmo sem ultra-realismo.
- Revelações raras com câmera, áudio e brilho **na medida certa**.
- Mostrar explicitamente o saldo de cartas: `Míssil × 10` no preparo; `Míssil × 9` após ativação.
- Preferir ícones acompanhados de texto ou tooltip; não depender exclusivamente de cores.
- Ajustar para 16:9 em PC, com adaptação a resoluções comuns; outros formatos como evolução.
- A estética candy do projeto Roblox anterior **não é automaticamente a identidade deste jogo**. Definir visual próprio por testes de referência.

### 15.3 Feedback de corrida

- Identificar facilmente qual carro é do jogador.
- Sinais claros de turbo, míssil, gelo e defesa, sem ocultar a pista.
- Feedback imediato de ação válida, inválida e card esgotado.
- Exibir limite por corrida e se a carta está em cooldown/indisponível.
- Indicar estado do rival e eventos que justificam mudança de posição.

## 16. Áudio e atmosfera [PROPOSTA]

- Cidade: música leve, passos, poucos sons de veículos e ambiente urbano.
- Loja: cliques, compra e revelações de pacote com sons curtos.
- Scanner: sequência de leitura/digitalização com conclusão clara.
- Corrida: motor estilizado sutil, efeitos de cartas, largada, chegada, vitória e derrota.
- Campeonatos: música e efeitos mais empolgantes.
- Sons repetidos não devem cansar. Volume por categoria: música, efeitos, ambiente.
- Criar **trilha original** ou usar conteúdo com licença adequada; evitar copiar música de jogos conhecidos.

## 17. Narrativa ambiental e rivais [PROPOSTA]

- Cada NPC pode ter nome, visual, frase curta, preferência por marca fictícia/família de carro e estilo de cartas.
- Um rival de esquina funciona como tutorial natural; o bar apresenta competidores mais variados; a praça comunica eventos relevantes.
- Pequenas descrições nos cards de carros dão valor de coleção sem uma campanha narrativa gigante.
- **[ABERTO]** Existência de história, diálogos extensos, missões principais e final do jogo. Não criar uma campanha longa na V1 por conta própria.


---

# PARTE III — DECISÕES TÉCNICAS E ARQUITETURA

## 18. Stack tecnológica recomendada

### 18.1 Resumo

| Camada | Escolha inicial | Por quê | Obrigatório agora? |
|---|---|---|---|
| Motor de jogo | **Godot 4.x estável** | Bom para 3D estilizado, projeto independente, distribuição PC | **Sim** |
| Linguagem | **GDScript tipado** | Integração direta com Godot e ciclo de iteração rápido | **Sim** |
| Renderizador | Forward+ ou Mobile, após teste no PC-alvo | Escolher por performance real, sem compromisso prematuro | Escolher no setup |
| Modelagem 3D | **Blender** | Criar/editar carrinhos, prédios, scanner, NPCs | Muito recomendado |
| Formato de intercâmbio 3D | **glTF 2.0 / `.glb`** | Pipeline portátil e bem suportado | **Sim**, para assets 3D |
| Edição gráfica | **Krita ou GIMP** | Cartas, imagens, texturas, mockups | Pelo menos um |
| Vetores/UI | Inkscape ou Figma | Layout, ícones e protótipos | Opcional |
| Versionamento | **Git + GitHub/repositório remoto** | Histórico, branches, colaboração com agentes | **Sim** |
| Assistente principal | **Claude Code** | Inicializar arquitetura e implementar marcos fechados | **Sim**, preferência do criador |
| Agente de revisão | **Codex** | Implementar módulos específicos, testes, revisão de diffs | **Sim**, preferência do criador |
| Ambiente agentic complementar | **Google Antigravity** | Fluxos visuais/código e inspeção adicional | Desejado, não obrigatório para rodar |
| Editor | Godot Editor + editor de código (VS Code ou Antigravity) | Cenas no motor e código versionado | **Sim** |
| Áudio | Audacity, Reaper, LMMS ou equivalente | Produção e edição de efeitos/música | Quando entrar áudio |
| Planilhas | LibreOffice Calc ou Google Sheets | Balancear classes, chances e economia | Recomendado |
| Distribuição | Export templates da Godot, depois Steamworks/itch.io | Publicar builds testadas | Só na fase de release |

**Evitar no começo:** servidor multiplayer, banco de dados na nuvem, autenticação, marketplace, framework de microserviços, engine de física de automobilismo e ferramentas de live ops.

### 18.2 Por que Godot, e não Unity/Unreal, neste começo?

- O jogo não demanda fotorrealismo nem direção automotiva física de alto nível.
- A mecânica central pode ser simulada com código claro e uma pista em 3D, sem depender de recursos proprietários.
- A Godot permite um protótipo pequeno e iterável; não exige contratos complexos para iniciar.
- **O maior desafio não será “a engine aguenta oito carros?”**, mas desenhar uma corrida estratégica boa e um loop de coleção que prenda sem se tornar repetitivo.
- Unity continua alternativa viável se houver algum bloqueio específico, mas **não trocar de engine por ansiedade antes do protótipo**.

### 18.3 Versões e compatibilidade

- Ao iniciar, escolher **a versão estável de Godot 4.x** disponível naquele dia; registrar a versão exata em `docs/STACK.md` e evitar atualizações no meio de uma milestone.
- Escolher a edição padrão de GDScript, não a versão .NET, a menos que uma necessidade real de C# surja.
- Usar Blender estável e exportações `.glb`, testar materiais e escala desde o primeiro modelo.
- Conferir documentação **da mesma versão da Godot instalada**, evitando exemplos incompatíveis de Godot 3 ou de builds experimentais.
- Registrar sistema operacional de desenvolvimento, resolução base e máquinas de teste.

## 19. Arquitetura: separar simulação e apresentação

**Esta é a recomendação técnica mais importante do documento.**

```text
                     DADOS DO CONTEÚDO
         (carros, pistas, cartas, desafios)
                             │
                             ▼
                   REGRAS / SIMULAÇÃO
    (avanço, posição, tempo, efeitos, limites, vencedor)
                    /               \
                   ▼                 ▼
           CONTROLE DE BOTS      REGRAS DE PREMIAÇÃO
                   │                 │
                   └────────┬────────┘
                            ▼
                      EVENTOS DA PROVA
              (turbo, míssil, ultrapassagem, fim)
                            │
                            ▼
                    APRESENTAÇÃO GODOT
                (pista 3D, câmera, HUD, VFX, SFX)
```

### 19.1 Por que isso importa

A lógica que determina quem está na frente **não deve depender** de um `CharacterBody3D` derrapando, de FPS ou de colisões gráficas. O núcleo calcula posições e tempos; o visual representa os resultados. Assim:

- Corridas têm comportamento previsível quando não se usam cartas.
- Bugs de câmera/animação não mudam ganhador.
- É mais fácil testar partidas em lote sem abrir janela gráfica.
- Bots e jogador passam comandos para o mesmo mecanismo de regras.
- Uma versão online poderá usar validação no servidor.
- Uma versão Roblox pode **reimplementar as mesmas fórmulas e dados**, mesmo sem reutilizar código GDScript diretamente.

### 19.2 Módulos conceituais

| Módulo | Responsabilidade | Dependências a evitar |
|---|---|---|
| `CarCatalog` | Definições únicas dos modelos | Não depende de UI |
| `CardCatalog` | Definições e limites das cartas | Não depende de tela |
| `TrackCatalog` | Dados da pista e segmentos | Não depende de player |
| `InventoryService` | Posse, estoque, duplicatas, estado de scan | Não determina animações |
| `EconomyService` | Moeda, compras e recompensa | Não desenha UI |
| `PackService` | Sorteio, validação, concessão de itens | Não depende de reveal |
| `RaceSimulation` | Movimento lógico, efeitos, laps, classificação | Não depende da cena 3D |
| `RaceRules` | Verificação de classes, slots e limites | Não depende de bot |
| `CardEffectSystem` | Aplicar e encerrar habilidades | Não edita diretamente HUD |
| `BotController` | Decide quando emitir comandos de carta | Não manipula resultado manualmente |
| `RacePresenter` | Sincroniza progresso lógico com modelos 3D | Não calcula prêmios |
| `SaveService` | Persistência e migração | Não conhece detalhes de UI |
| `ChallengeService` | Dados de rivais e desafios | Não controla câmera |
| `UIControllers` | Mostra menus e recebe input | Sem fórmulas ocultas de gameplay |

**Nota:** são responsabilidades conceituais. **Não criar 20 singletons globais** logo no primeiro commit. Primeiro implementar só os componentes que o protótipo precisa.

## 20. Dados orientados a conteúdo

### 20.1 Formatos

- Definições de catálogo estático: Godot `Resource`/`.tres` tipado **ou** JSON validado; escolher uma abordagem predominante, sem misturar aleatoriamente.
- Proposta inicial: `Resource` tipado para conteúdo integrado ao editor e JSON para save e exportação de testes.
- Dados não devem conter referências a instâncias da cena quando isso impedir testes independentes.
- IDs estáveis não devem mudar quando o título exibido ao jogador for editado.

### 20.2 Exemplo de definição conceitual de carro

```json
{
  "id": "car_sirocco_gt",
  "display_name": "Sirocco GT",
  "collection_rarity": "rare",
  "performance_class": "B",
  "stats": {
    "top_speed": 72,
    "acceleration": 67,
    "handling": 84
  },
  "model_asset_id": "sirocco_gt"
}
```

### 20.3 Exemplo conceitual de carta

```json
{
  "id": "card_missile_basic",
  "display_name": "Míssil",
  "collection_rarity": "uncommon",
  "allowed_class": "B",
  "effect_type": "slow_target",
  "parameters": {
    "duration_seconds": 2.0,
    "speed_multiplier": 0.60
  },
  "max_uses_per_race": 1
}
```

**Todos os números exemplificam formato de dados, não são valores aprovados.** A regra real do míssil pode incluir outro tipo de penalidade, duração ou alvo.

### 20.4 Exemplo conceitual de desafio

```json
{
  "challenge_id": "corner_rival_01",
  "npc_id": "rival_c01",
  "track_id": "training_circuit",
  "laps": 2,
  "race_mode": "one_vs_one",
  "performance_class_cap": "B",
  "card_class_cap": "B",
  "opponent_car_id": "car_sirocco_gt",
  "opponent_card_ids": [
    "card_turbo_basic",
    "card_missile_basic",
    "card_freeze_basic"
  ],
  "reward_id": "reward_first_rival"
}
```

## 21. Motor de corrida: especificação para o protótipo

### 21.1 Entradas e saídas

**Entradas:** pista, lista de competidores, atributos, regras, configurações de cartas, comandos com timestamp/tick, parâmetros de simulação.

**Saídas:** progresso por carro, volta atual, classificação, estados temporários, eventos de carta, conclusão, tempo final e vencedor.

### 21.2 Passo fixo

Usar um passo de tempo fixo (por exemplo, lógica ligada ao tick físico ou um acumulador fixo) para que diferenças de FPS de renderização não alterem o resultado. Para replay/online futuro, registrar sequência de comandos e versão das regras. **Não prometer determinismo perfeito entre diferentes plataformas antes de testar aritmética, seeds e ordem de eventos.**

### 21.3 Trajetória

- Pista tem uma curva/linha central para visualização do percurso.
- Cada carro tem um **progresso lógico** pelo traçado (distância acumulada ou parâmetro equivalente).
- `Path3D`/`PathFollow3D` pode converter progresso em transform 3D; validar relação distância real × progresso normalizado.
- Regras de posição relativa e ultrapassagem devem nascer do valor de progresso, não de “quem aparece visualmente na frente”.
- Deslocamentos laterais podem ser estéticos para evitar sobreposição; não alterar vencedor sem regra expressa.

### 21.4 Tempo-base previsível

Se um carro possui determinada configuração e pista, rodar 100 provas **sem cartas** deve resultar no mesmo tempo-base dentro de tolerância definida. Quando uma carta é usada, a mudança deve ocorrer apenas pelo efeito que foi acionado e pelas regras de competição.

### 21.5 Fluxo de execução

```text
VALIDAR INSCRIÇÃO
  ↓
CARREGAR PISTA / CARROS / LOADOUTS
  ↓
CONTAGEM REGRESSIVA
  ↓
A CADA TICK:
  - ler comandos do jogador
  - consultar ações disponíveis do bot
  - validar efeitos/estoque/limites
  - avançar duração dos efeitos ativos
  - calcular avanço de cada competidor
  - atualizar voltas, posições e eventos
  - verificar cruzamento de chegada
  ↓
GERAR RESULTADO
  ↓
CONSUMIR CARTAS UTILIZADAS / PAGAR PRÊMIO
  ↓
SALVAR PROGRESSO E MOSTRAR RESULTADO
```

**Atenção à persistência:** decisões de consumo e premiação devem ser processadas como uma **transação idempotente** ao fechar a prova. Evitar que reabrir a tela duplique dinheiro ou que uma queda do jogo consuma cartas sem registrar resultado. Para o protótipo, implementar uma solução offline simples, testada, com identificador da corrida e salvamento consistente.

### 21.6 Casos de teste técnicos desde o começo

- Sem cartas: uma volta do carro X tem resultado estável.
- Dois carros empatam exatamente: regra de desempate conhecida.
- Turbo altera velocidade somente durante o efeito.
- Míssil sem estoque não dispara nem consome.
- Míssil disparado uma vez não pode ser disparado novamente na prova.
- Carta bloqueada por classe não entra no loadout.
- Carta selecionada, mas não usada, continua em estoque após prova.
- Rival pode ativar carta sem travar corrida.
- Encerrar prova não paga recompensa duas vezes.
- Queda de FPS durante a corrida não altera sua lógica.
- Reiniciar o jogo recupera moeda, coleção, scans e estoque corretos.

## 22. Sistema de save offline

### 22.1 Informações persistidas

- Versão do formato de save.
- Moeda do jogador.
- Carros obtidos, contagens/duplicatas e modelos escaneados.
- Quantidade por tipo de carta consumível.
- Desafios liberados/concluídos, melhores resultados e progresso.
- Preferências de gráficos, volume e controles.
- Opcional futuro: decoração da casa, conquistas, eventos e metadados.

### 22.2 Convenções [PROPOSTA]

- Saves em `user://` conforme convenções da Godot.
- Arquivo JSON ou binário próprio com `schema_version` explícito.
- Escrever novo arquivo temporário e substituir o anterior somente após gravação validada, de maneira compatível com o SO; manter backup de última gravação íntegra.
- Ao ler, validar tipos, limites de estoque, IDs conhecidos e migrações de versão.
- Testar “novo jogo”, continuar, apagar save e dados faltantes/corrompidos.
- Não guardar dados sensíveis do usuário; modo offline não requer conta externa.

## 23. Organização recomendada do repositório

```text
projeto-miniaturas/
├── project.godot
├── README.md
├── CLAUDE.md                   # instruções de projeto para Claude Code
├── AGENTS.md                   # instruções compartilhadas com agentes
├── .gitignore
├── .gitattributes              # Git LFS se necessário
├── docs/
│   ├── PLANO_MESTRE.md         # cópia deste arquivo, fonte da visão
│   ├── DECISOES.md             # decisões finais, com data
│   ├── BACKLOG.md              # tarefas priorizadas
│   ├── STACK.md                # versões das ferramentas
│   ├── CHANGELOG_DESENV.md     # entregas e riscos
│   ├── TESTES.md               # roteiros de QA
│   ├── GAME_BALANCE.md         # regras e planilhas
│   └── ART_BIBLE.md            # estilo e limites de assets
├── scenes/
│   ├── bootstrap/
│   ├── city/
│   ├── home/
│   ├── shops/
│   ├── race/
│   ├── cars/
│   ├── npc/
│   └── ui/
├── scripts/
│   ├── core/
│   ├── content/
│   ├── inventory/
│   ├── economy/
│   ├── packs/
│   ├── race/
│   ├── ai/
│   ├── city/
│   └── ui/
├── data/
│   ├── cars/
│   ├── cards/
│   ├── tracks/
│   ├── challenges/
│   └── rewards/
├── assets/
│   ├── models/
│   ├── materials/
│   ├── textures/
│   ├── ui/
│   ├── audio/
│   └── fonts/
├── tests/
│   ├── unit/
│   ├── integration/
│   └── fixtures/
├── tools/
│   ├── validation/
│   └── balance/
└── exports/                     # preferencialmente fora do Git
```

Estrutura **sugerida, não ordem para gerar todas as pastas vazias**. Criar sob demanda, com nomes consistentes. Arquivos `.tscn`, `.tres`, `.gd` e seus UIDs/metadados pertinentes devem ser versionados conforme as boas práticas da versão Godot escolhida. Ignorar cache/importação temporária e builds, não ignorar assets de origem necessários ao projeto.

## 24. Arte 3D, estilo e desempenho

### 24.1 Direção visual

- Estilo **3D estilizado de média simplicidade**, limpo e agradável, sem pretensão de fotografia.
- Carros possuem formas reconhecíveis, faróis, rodas, materiais e silhueta diferenciados.
- “Simples” não pode parecer asset genérico sem acabamento; foco em materiais, iluminação e bons contornos.
- Cidade com detalhes apenas onde ajudam navegação, identidade e atmosfera.
- Câmera de corrida inclinada deixa volumes visíveis; testar se detalhes minúsculos são perceptíveis antes de modelá-los.
- Não reaproveitar automaticamente o visual cartoon-candy do Fish Clicker; desenvolver uma identidade compatível com miniaturas e cidade.

### 24.2 Requisitos de modelagem por carrinho [PROPOSTA]

- Pivot, orientação frontal e escala padronizados.
- Rodas independentes **apenas se animação visual exigir**.
- Carroceria otimizada, sem interior complexo se nunca for visto.
- Modelos exportados `.glb` e cenas de apresentação com materiais ajustados na Godot.
- Materiais reduzidos, texturas compactas e compartilháveis; evitar texturas 4K por miniatura.
- Colisores simplificados — visual da corrida não depende de colisão física detalhada.
- Trabalhar a silhueta com zoom de corrida, de coleção e de abertura de pacote.
- Usar instanciamento/reuso de materiais onde for vantajoso.

### 24.3 Referências automotivas e propriedade intelectual

O criador mencionou inspiração em GTR, Ferrari, Bugatti, Koenigsegg e hipercarros como referências **de categoria visual**, não para reprodução. Procedimento seguro:

1. Reunir referências de **múltiplos** tipos de carro.
2. Desenhar uma silhueta própria, alterando proporções, grafismos e detalhes característicos.
3. Criar marcas **fictícias** e nomenclaturas originais, com pesquisa de conflito antes da publicação.
4. Não usar logotipo, insígnia, grade, farol ou conjunto visual que torne o produto uma reprodução reconhecível e muito fiel de um modelo protegido.
5. Não copiar ilustrações promocionais, fotografias ou renders comerciais para os cards.
6. Verificar licenças de qualquer malha, textura, decalque, fonte e música usados.

**Observação:** remover um logotipo não garante ausência de problemas de marca, trade dress ou design. Revisão jurídica especializada pode ser necessária antes de comercializar.

### 24.4 Etapas de qualidade

1. `Greybox`: cubos/veículos genéricos, validar diversão.
2. `Blockout`: modelos simples com silhuetas diferentes.
3. `Art pass 1`: materiais, rodas, luz, cards legíveis.
4. `Polimento`: acabamento de raridade, animação de scanner e UI.
5. `Otimização`: profiling real, LODs e reduzir draw calls se necessário.

**Evitar começar pela modelagem de 100 carros.** Criar primeiro 2–3 modelos que representem diferenças importantes (comum, raro, ultrarraro) e testar todo o pipeline.

## 25. Qualidade, acessibilidade e plataforma PC

- Input por teclado e mouse em todas as ações essenciais.
- Configurações de volume independentes e legenda para eventos essenciais.
- Ícones compreensíveis sem depender só de cor; contraste e fonte legível.
- Opção de pular revelações repetidas.
- Garantir que consequências dos cards sejam reconhecíveis sem exigir reflexos impossíveis.
- Jogo pausa corretamente ao abrir menu offline e não consome cartas por clicar enquanto pausado.
- Metas de desempenho definidas **após medir** em um PC-alvo modesto, sem comprometer FPS exatos antes dos testes.
- Salvar e carregar funciona em build exportada, não só dentro do editor.
- Não assumir suporte a controle, macOS, Linux ou mobile sem etapa própria de teste e garantia.

## 26. Multiplayer futuro — preparar, não implementar

### 26.1 Visão

- Jogadores desafiam outras pessoas online.
- O sistema considera classe do carro, cartas permitidas e equivalência de competição.
- Pode existir classificação por desempenho/temporadas/MMR após validação.
- Multiplayer é **uma fase posterior ao jogo offline estável**.

### 26.2 Diferença importante: MMR ≠ poder do carro

O criador usou “MMR” para falar de calcular força considerando raridade, velocidade etc. Tecnicamente, convém separar:

- **Power Rating / elegibilidade:** força estimada do carrinho, classe, regras e loadout.
- **MMR (rating de habilidade):** desempenho do jogador ao longo de partidas competitivas.

**[PROPOSTA]** Buscar adversários por classe compatível e, dentro dela, por nível de habilidade. Raridade sozinha não é medida de competência. Essa distinção reduz partidas injustas e evita que o jogador ganhe rating apenas por ter sorte num pacote.

### 26.3 Arquitetura pensando no online

- Regras de corrida e de cartas isoladas de interface.
- Comandos de jogador estruturados (`use_card`, `target_id`, `simulation_tick`).
- Versão de regras e IDs de conteúdo consistentes.
- IDs de corrida e registro de eventos permitem depurar partidas.
- No online, **servidor autoritativo** validará uso de carta, estado, consumo, economia e resultados.
- Sincronizar resultados e estado lógico, evitando transmitir física complexa desnecessária.
- Definir depois solução de backend, rede, autenticação, anti-cheat e hospedagem **com base no tamanho real da comunidade e orçamento**.

### 26.4 O que NÃO fazer agora

- Não instalar plugins de rede sem necessidade.
- Não desenvolver lobby online, chat, amigos, temporadas, ranqueadas ou contas próprias nesta fase.
- Não garantir anti-cheat apenas por usar simulação determinística.
- Não migrar a economia offline para nuvem antes de existir demanda.

## 27. Versão Roblox futura — estratégia realista

- Godot **não exporta diretamente** um projeto jogável para Roblox.
- Reutilizáveis: conceito, modelos de autoria própria convertidos para formatos aceitos, referências de animação, texturas, ícones, sons com licença compatível, dados de balanceamento e documentação.
- A reimplementar: cenas, UI, lógica GDScript em Luau, persistência, sistemas online e experiência adaptada às regras/serviços Roblox.
- **[PROPOSTA]** Guardar definições de carros/pistas/cartas em formatos facilmente conversíveis para JSON ou tabelas, mas sem comprometer o projeto Godot por antecipação.
- Fazer a adaptação **após** existir um jogo funcional, não simultaneamente.


---

# PARTE IV — ROADMAP DE EXECUÇÃO

## 28. Estratégia de produção: validar o coração antes do tamanho

Este jogo possui várias ideias atraentes, mas o risco principal é o escopo explodir enquanto o loop central ainda não foi validado. A ordem correta é **provar que a corrida automática + cartas é divertida**, depois **provar que coleção + scanner + economia dão vontade de repetir**, e só então ampliar a cidade, quantidade de carros, pistas e campeonatos.

### 28.1 Marcos resumidos

| Marco | Objetivo | Escopo deliberadamente limitado | Condição de saída |
|---|---|---|---|
| **M0 — Preparação** | Projeto limpo e reprodutível | Godot, Git, agentes, docs, pasta, cena de teste | Abre sem erros no editor e executa build de teste |
| **M1 — Protótipo da corrida** | Provar a estratégia | Uma pista cinza, 2 carrinhos simples, 2–3 cartas, 1 bot | Corrida termina, cartas alteram resultado, tempo base é estável |
| **M2 — Slice jogável** | Provar o loop completo | Casa simples, scanner, uma loja, pacote, 1 NPC, 1v1, save | Jogador consegue completar ciclo sem comandos de dev |
| **M3 — Alfa de conteúdo** | Introduzir variedade | Mais carros/cartas, classes, 2–3 pistas, praça, melhorias de UI | Existem escolhas estratégicas e progressão sem travamentos graves |
| **M4 — Campeonatos** | Validar 8 carros | Arena/circuito específico, oito competidores, ranking, bots | Campeonato funciona e é legível em tela |
| **M5 — Polimento e beta** | Produto de PC testável por terceiros | Arte, som, performance, QA, economia, tutorial | Testadores conseguem jogar sozinhos e salvar |
| **M6 — Distribuição** | Publicar versão single-player | Export PC, página da loja, demo opcional | Release aprovado e executável estável |
| **M7 — Multiplayer** | Disputar com jogadores reais | Rede, lobby, matching, autoridade, rating | Após validar comunidade, custo e viabilidade |
| **M8 — Roblox** | Adaptação como produto separado | Luau, Roblox Studio, interfaces próprias | Apenas se o projeto de PC justificar |

**Estimativas de prazo:** não prometer calendário sem medir horas disponíveis e experiência prática com Godot/Blender. O primeiro marco funcional é pequeno; lançar um jogo com arte polida, economia e dezenas de conteúdos é trabalho de meses, possivelmente mais para uma pessoa. Usar marcos **por resultados verificáveis**, não datas fixas.

## 29. Marco M0 — Primeiro dia de projeto

### 29.1 Instalar e configurar

- [ ] Instalar **Godot 4.x estável** e seus *export templates* apropriados.
- [ ] Instalar **Git**; configurar nome e e-mail de commits.
- [ ] Escolher repositório local e remoto privado/público conforme preferência.
- [ ] Instalar/configurar **Claude Code** no ambiente de trabalho.
- [ ] Configurar **Codex** no editor/terminal escolhido.
- [ ] Instalar/configurar **Google Antigravity** se for utilizá-lo no mesmo repositório.
- [ ] Instalar Blender.
- [ ] Escolher Krita ou GIMP para UI e texturas.
- [ ] Abrir projeto Godot **vazio** e configurar resolução inicial de PC.
- [ ] Registrar versões de ferramentas e sistema em `docs/STACK.md`.
- [ ] Inserir este arquivo em `docs/PLANO_MESTRE.md`.
- [ ] Criar `README.md`, `CLAUDE.md`, `AGENTS.md`, `.gitignore` e `docs/DECISOES.md`.
- [ ] Criar repositório e primeiro commit.
- [ ] Verificar que abrir e executar uma cena vazia não gera erro.

### 29.2 Primeiro commit esperado

```text
chore: inicializa projeto Godot e documentação base
```

### 29.3 Critérios de aceitação

- Projeto abre no editor local sem mensagens vermelhas.
- Arquivo `project.godot` existe e o projeto tem cena principal mínima.
- Git mostra alterações previstas e ignora arquivos transitórios.
- Agentes encontram a visão completa e regras de escopo nos arquivos de documentação.
- É possível continuar o trabalho em outra máquina clonando o repositório e instalando a versão de Godot registrada.

## 30. Marco M1 — Protótipo da corrida automática (o PRIMEIRO jogo jogável)

**Não fazer cidade, sistema de abertura de pacotes ou 100 carros nesta etapa.**

### 30.1 Objetivo de experiência

Em uma pista cinza e com dois modelos simples, deve ser divertido olhar para a corrida, escolher o momento de um turbo ou míssil e perceber que essa decisão alterou o resultado.

### 30.2 Escopo mínimo fechado

- Uma pista fechada (pode ser um oval com duas curvas).
- Dois carros de teste com estatísticas distintas.
- Uma corrida 1v1 de uma ou duas voltas.
- Câmera 3D inclinada, legível.
- Motor lógico independente de animações.
- Um bot adversário com lógica simples.
- Três cartas **no máximo** para teste: turbo, míssil e congelamento, ou um trio menor se necessário.
- HUD mínima: contador de voltas, posição, cronômetro, botões e estado de carta.
- Reiniciar corrida e repetir sem fechar jogo.

### 30.3 Ordem de implementação

1. Definição de dados de carro e pista.
2. Avanço automático do carro no circuito.
3. Cronometragem, volta e linha de chegada.
4. Segundo carro e classificação.
5. HUD de observação.
6. Comandos de carta do jogador (sem inventário ainda).
7. Bot que também emite comando de carta.
8. Efeitos visuais básicos.
9. Testes de previsibilidade e limites.
10. Refinamento do timing de ativação.

### 30.4 Demonstração de aceite

> Iniciar uma corrida, deixar ambos os carros correrem sem cartas e observar resultados estáveis; reiniciar, ativar um turbo em momento específico e verificar alteração mensurável; reiniciar, disparar míssil uma vez e provar que a segunda tentativa é recusada; ver o bot reagir/usar carta e o resultado ser calculado corretamente.

**Critério de decisão:** se a corrida sem direção e com três cartas não parecer envolvente, **não avançar para a cidade**. Ajustar duração, interface, janelas de uso e regras até encontrar a diversão.

## 31. Marco M2 — Vertical slice: colecionar, escanear, competir

### 31.1 Escopo da primeira experiência completa

- Casa compacta, mesa e computador.
- Scanner de miniaturas com uma apresentação simples.
- Uma pequena rua e uma loja de carrinhos.
- NPC desafiante na esquina, com perfil e loadout.
- Dois ou mais pacotes de teste: miniaturas e cartas.
- Inventário de carros e cartas com quantidades.
- Moeda virtual, compra e recompensa por corrida.
- Três slots de cartas e validação de consumo.
- Uma pista 1v1 do marco anterior.
- Salvar e carregar coleção, dinheiro, quantidade de cartas e scans.

### 31.2 Limites do slice

- **6 a 12 carros** é uma faixa de escopo sugerida; pode começar com 3 para desbloquear o pipeline.
- **3 a 6 cartas**, dependendo dos resultados de M1.
- **Uma loja**, não três.
- **Um rival**, não um bar com dez NPCs.
- **Uma pista**, não uma biblioteca de circuitos.
- **Dois a quatro pedestres**, se a cidade já existir e rodar bem.
- Nada de multiplayer, torneio de oito carros, garagem customizável ou eventos sazonais.

### 31.3 Fluxo de aceite integrado

```text
Novo Jogo
  -> explorar rua
  -> entrar na loja
  -> comprar pacote com moeda inicial
  -> abrir e receber carrinho
  -> voltar para casa
  -> digitalizar miniatura
  -> encontrar rival
  -> ver oponente, classe e cartas
  -> selecionar carro compatível + três cartas
  -> correr automaticamente e usar uma carta
  -> receber resultado/recompensa
  -> voltar à loja
  -> salvar, sair e continuar do mesmo ponto
```

**Este é o primeiro momento em que o produto deve parecer “um jogo”, não apenas um conjunto de sistemas.**

## 32. Marco M3 — Progressão, cidade e identidade visual

Expandir **depois** que um teste externo demonstrar que o loop é compreensível e recompensador.

### 32.1 Evoluções desejadas

- Mais modelos com silhuetas distintas, sem números arbitrários de raridade inflados.
- Classes e restrições com explicações claras.
- Mais NPCs e personalidade dos rivais.
- Pistas com curvas e trechos que favorecem atributos diferentes.
- Layout compacto de cidade com casa, praça, mais fachadas e algumas ruas.
- Lojinhas adicionais **quando tiverem função real** (por exemplo, estoque diferente).
- Álbum de coleção, filtros e apresentação dos ultrarraros.
- Tutorial integrado ao primeiro encontro com o rival.
- Balanceamento de economia e cartas baseado em métricas de jogo.

### 32.2 Critérios de aceite

- Pelo menos duas estratégias de cartas viáveis na mesma classe.
- Pelo menos dois modelos da mesma classe com vantagens diferentes por pista.
- Um novo jogador entende o scanner sem explicação do desenvolvedor.
- Nenhum jogador fica bloqueado definitivamente por ter gastado cartas.
- As várias lojas não são apenas menus duplicados em prédios diferentes.

## 33. Marco M4 — Campeonato com oito carrinhos

### 33.1 Objetivos

- Criar corrida com oito participantes simultâneos em arena específica.
- Mostrar colocação de todos os competidores sem bagunçar HUD.
- Permitir seleção clara do alvo de uma carta ofensiva.
- Permitir regras de classe e premiações especiais.
- Ter bots com comportamento inteligível e sem intervalos mecânicos idênticos.

### 33.2 Problemas a resolver

- Como enquadrar oito carros sem deixá-los pequenos demais.
- Como evitar sobreposição visual e identificar o veículo do jogador.
- Como selecionar alvo de forma rápida e previsível.
- Como equilibrar frequência de ataques em um pelotão grande.
- Como exibir reviravoltas sem tornar o final quase puramente aleatório.
- Como preservar FPS em PCs modestos.

### 33.3 Testes específicos

- Corrida com oito bots completa sem intervenção humana.
- Oito veículos seguem o circuito sem travamentos visuais grotescos.
- Efeitos são aplicados ao alvo correto.
- Classificação acompanha progresso real e voltas.
- Bot adversário não ativa carta depois da chegada.
- Resultado final, premiações e custos persistem corretamente.

## 34. Marco M5 — Beta, acabamento e playtest

### 34.1 Áreas de polimento

- Iluminação e materiais próprios do jogo.
- Design de 3 raridades que realmente se diferenciem.
- Miniaturas e cartas com animações agradáveis de abertura.
- Scanner reconhecível e rápido de usar.
- Sons dos carros sem virar ruído constante; música com identidade.
- Menus, resolução, controle, acessibilidade e notificações.
- Bugs e estabilidade de save.
- Perfil de performance em builds exportadas.

### 34.2 Testes com pessoas

Observar pelo menos algumas sessões em que o testador **não recebe instruções externas**. Perguntas úteis:

- Você entendeu por que precisa escanear um carrinho?
- Conseguiu comprar um pacote e participar de uma corrida?
- Entendeu que suas cartas são consumíveis e limitadas?
- Achou justo ver classe, carro e cartas do rival antes de confirmar?
- Em que momento você ficou entediado ou confuso?
- Você tem vontade de tentar outra corrida para conseguir outro modelo?
- Qual parte parece mais importante: cidade, abertura, coleção, preparação ou corrida?

Não aceitar apenas “ficou bonito” como validação. **O jogador precisa querer fazer outra volta no loop.**

## 35. Marco M6 — Publicação PC

### 35.1 Etapas de distribuição

1. Escolher a primeira plataforma de lançamento, sistema operacional e requisitos mínimos medidos.
2. Criar builds de teste exportadas pela Godot.
3. Testar instalação, iniciar, jogo novo, save, fechar e reabrir em máquinas sem o editor instalado.
4. Preparar ícone, imagens de loja, screenshots reais, descrição honesta e trailer de gameplay.
5. Revisar licenças e origem de modelos, músicas, imagens, fontes e plugins.
6. Revisar textos sobre pacotes aleatórios e eventuais regras aplicáveis.
7. Criar/ajustar página em Steamworks quando houver apresentação e conteúdo suficientes; seguir checklists e prazos vigentes da Valve.
8. Considerar demo no itch.io/Steam para testar interesse antes de preço ou lançamento definitivo.
9. Registrar feedback, bugs, atualizações e política de suporte.
10. Só anunciar funcionalidades que estão implementadas ou claramente sinalizadas como futuras.

### 35.2 Monetização e negócio [ABERTO]

A conversa **não definiu** preço do jogo, demo gratuita, DLC, cosméticos, microtransações ou pacotes pagos com dinheiro real. O documento assume **moeda virtual obtida jogando** para o protótipo. Qualquer decisão comercial posterior precisa de análise de experiência do jogador, políticas de plataforma, tributação, riscos regulatórios de itens aleatórios e transparência.

### 35.3 Precauções

- Steam possui processo de cadastro/revisão e taxa de publicação; conferir valores e espera **diretamente na documentação atual** antes de pagar.
- Atualizar `docs/RELEASE_CHECKLIST.md` na preparação do lançamento.
- Não contar com multiplayer como recurso prometido para data de lançamento sem já ter infra testada.
- Guardar backups de versões e saves para evitar regressões após updates.

## 36. Backlog priorizado e dependências

### 36.1 P0 — Fazer agora

| ID | Entrega | Depende de | Prova de pronto |
|---|---|---|---|
| P0-01 | Godot + Git + documentação | — | Editor abre e repo versionado |
| P0-02 | Cena de corrida greybox | P0-01 | Pista e câmera visíveis |
| P0-03 | Dados de 2 carrinhos | P0-01 | Carros com atributos carregados |
| P0-04 | Simulação de avanço | P0-02, P0-03 | Volta repetível sem cartas |
| P0-05 | Segundo competidor e resultado | P0-04 | Vencedor correto |
| P0-06 | HUD mínima de corrida | P0-05 | Progresso e estado compreensíveis |
| P0-07 | Efeito Turbo | P0-04 | Alteração temporária medida |
| P0-08 | Efeito Míssil | P0-05 | 1 uso válido; segundo bloqueado |
| P0-09 | Bot simples | P0-07/08 | IA consegue ativar carta |
| P0-10 | Testes de simulação | P0-04 a P0-09 | Regras verificadas em execução |
| P0-11 | Revisão de diversão | P0-10 | Decisão: seguir ou redesenhar mecânica |

### 36.2 P1 — Depois de validar o protótipo

| ID | Entrega | Depende de |
|---|---|---|
| P1-01 | Inventário persistente de carros | P0-11 |
| P1-02 | Inventário persistente de cartas | P1-01 |
| P1-03 | Catálogo e sorteio de pacotes | P1-01/02 |
| P1-04 | Moeda e compras | P1-03 |
| P1-05 | Cena da casa/PC | P0-11 |
| P1-06 | Scanner e flags de scan | P1-01, P1-05 |
| P1-07 | Cena da loja | P1-04 |
| P1-08 | Rua com rival | P1-05 |
| P1-09 | Ficha de desafio | P1-08 |
| P1-10 | Seleção de carro + 3 cartas | P1-02, P1-06, P1-09 |
| P1-11 | Consumo real + recompensa | P1-04, P1-10 |
| P1-12 | Save integrado | P1-01 a P1-11 |
| P1-13 | Tutorial e fluxo completo | P1-12 |
| P1-14 | Playtest externo | P1-13 |

### 36.3 P2 — Expansão pós-slice

- [ ] Definir classes, limites e duas ou mais pistas contrastantes.
- [ ] Aumentar coleção sem perder clareza do catálogo.
- [ ] Criar bot com personalidades.
- [ ] Implementar praça e mais rivais.
- [ ] Criar identidade de loja 2 e 3 antes de duplicar prédios.
- [ ] Modelos premium/ultrarraros, efeitos e álbum polido.
- [ ] Testar campeonatos de oito carrinhos.
- [ ] Melhorar ambientação, áudio e otimização.

### 36.4 P3 — Congelado até depois do primeiro produto single-player

- [ ] Multiplayer em rede.
- [ ] MMR e ranqueadas online.
- [ ] Servidores, conta, anti-cheat, temporadas.
- [ ] Mercado/trocas entre jogadores.
- [ ] Versão Roblox.
- [ ] Modo mobile.
- [ ] Cidade gigantesca e tráfego completo.
- [ ] Criador de pistas, editor de carros e sistema profundo de garagem.

## 37. Critérios objetivos de “jogo funcionando”

### 37.1 Definição de pronto por tarefa

Uma tarefa só está concluída quando:

- O código compila/carrega na versão Godot escolhida.
- Há método simples de reproduzir e demonstrar a funcionalidade.
- Erros de console conhecidos foram corrigidos ou registrados.
- A regra ficou documentada e não contradiz `DECISOES.md`.
- Testes pertinentes são executados e seu resultado informado.
- Mudança foi revisada no diff, sem arquivos irrelevantes.
- Se modificou cena, o comportamento foi verificado no editor/execução, não apenas inferido do texto.
- O criador consegue abrir o projeto e entender o que mudou.

### 37.2 Métricas de validação do protótipo [PROPOSTA]

- **Tempo sem ação:** quantos segundos uma corrida parece interessante sem cartas.
- **Participação da habilidade:** diferença de resultado com uso bom/ruim da mesma carta.
- **Clareza:** jogador entende efeitos e limites sem ler uma página de instruções.
- **Variedade:** duas estratégias razoáveis de cartas contra o mesmo rival.
- **Ritmo:** tempo entre começar uma corrida e voltar à próxima decisão.
- **Desejo de repetição:** testadores querem espontaneamente jogar de novo.

Registrar observações antes de adicionar sistemas novos.

---

# PARTE V — AS FERRAMENTAS, UMA POR UMA

## 38. Ferramentas essenciais do início

> **Importante:** “necessário” significa indispensável **para o fluxo proposto**, não que o jogo dependa tecnicamente de todas essas marcas. Não instalar programas redundantes só por estarem nesta lista.

| Ferramenta | Uso exato neste projeto | Endereço oficial | Momento |
|---|---|---|---|
| **Godot Engine 4.x** | Criar cenas 3D, câmeras, interface, motor de corrida, exportar PC | https://godotengine.org/download/ | Imediato |
| **Godot Docs** | Conferir APIs, importação, testes, save e export | https://docs.godotengine.org/en/stable/ | Imediato |
| **Git** | Versionamento de arquivos e commits | https://git-scm.com/downloads | Imediato |
| **GitHub** ou outro repositório Git remoto | Backup, branches e histórico de trabalho dos agentes | https://github.com/ | Imediato |
| **Claude Code** | Agente principal no terminal/editor para estruturar e implementar marcos | https://code.claude.com/docs/en/overview | Imediato |
| **Codex** | Revisar e desenvolver tarefas menores, testes e correções | https://developers.openai.com/codex/ | Imediato |
| **Google Antigravity** | Ambiente de desenvolvimento assistido e revisão complementar | https://antigravity.google/download | Imediato, se adotado |
| **Godot Editor** | Abrir/inspecionar cenas e rodar jogo visualmente | Instalado com Godot | Imediato |
| **Blender** | Criação e otimização dos modelos 3D | https://www.blender.org/download/ | Antes da arte de produção |
| **VS Code** **ou** editor principal do Antigravity | Inspecionar scripts/diffs, editar documentação | https://code.visualstudio.com/ | Imediato (escolher um) |
| **Krita** **ou** **GIMP** | Criar/editar cards, texturas e imagens | https://krita.org/ / https://www.gimp.org/ | Quando houver UI/arte |
| **Planilha** | Custos, chances, raridade, atributos e simulações econômicas | https://www.libreoffice.org/ | Perto do M2 |

### 38.1 Instalação mínima que basta para o M1

Para **começar a programar a primeira corrida**, basta Godot, Git, editor, Claude Code e repositório. Codex e Antigravity entram como auxiliares conforme forem configurados. Blender e artes podem esperar: os primeiros carros serão placeholders.

### 38.2 Evitar custo escondido

- Verificar o plano, uso e limites atuais de Claude Code, Codex e Antigravity no momento de instalar.
- Não pressupor que todas as ferramentas são gratuitas ou que têm acesso ilimitado.
- Monitorar tempo gasto em chamadas de IA versus tempo gasto efetivamente testando o jogo.
- Não usar serviços pagos para backend/analytics antes de necessidade comprovada.

## 39. Ferramentas adicionais recomendadas por fase

| Ferramenta/serviço | Serve para | Obrigatoriedade |
|---|---|---|
| **Git LFS** | Arquivos binários grandes, se o repo exigir | Só se necessário — https://git-lfs.com/ |
| **Audacity** | Editar/normalizar efeitos e vozes | Opcional — https://www.audacityteam.org/ |
| **REAPER** | Produção de trilha e SFX, conforme licença | Opcional — https://www.reaper.fm/ |
| **LMMS** | Composição musical eletrônica | Opcional — https://lmms.io/ |
| **Inkscape** | Ícones vetoriais e ilustrações | Opcional — https://inkscape.org/ |
| **Figma** | Wireframes e protótipos de UI | Opcional — https://www.figma.com/ |
| **Aseprite/LibreSprite** | Ícones/pixel art caso o estilo peça | Opcional |
| **OBS Studio** | Captura de vídeo de gameplay e testes | Recomendado na fase de playtest — https://obsproject.com/ |
| **Godot Profiler/Monitors** | Identificar gargalos reais | Já integrado à engine |
| **Framework de testes GDScript** | Testes automatizados conforme a arquitetura | Escolher depois; conferir manutenção/compatibilidade |
| **Python 3** | Simulação de balanceamento, geração/validação de dados e relatórios | Opcional, mas útil — https://www.python.org/ |
| **Steamworks** | Cadastro, build e publicação na Steam | Fase de release — https://partner.steamgames.com/ |
| **itch.io** | Distribuir protótipos/demo/versão independente | Opcional — https://itch.io/ |
| **GodotSteam / bindings Steamworks** | Conquistas, overlay e serviços Steam | Só se o jogo usar recursos nativos da Steam |
| **SteamCMD** | Upload/automação de builds no processo Steam | Só se fizer sentido no release |
| **GitHub Actions** | Rodar validação e testes de forma automatizada | Opcional após M1/M2 |
| **Ferramenta de gestão simples** | Backlog e tarefas (GitHub Issues, Markdown, Trello etc.) | Escolher uma, sem redundância |

### 39.1 Conteúdo externo e assets

- Pacotes de modelos/texturas podem acelerar protótipos, **se a licença permitir uso comercial e redistribuição no jogo**.
- Preservar origem, autor, licença, data, link e prova de autorização em `docs/ASSET_LICENSES.md`.
- Evitar meshes geradas com imagens que reproduzam designs automotivos alheios de forma quase idêntica.
- Ferramentas de mesh por IA são **opcionais**, e saída deve passar por revisão de topologia, materiais, UVs, polígonos e direitos de uso.

## 40. Pipeline de assets — Blender para Godot

```text
REFERÊNCIAS E SKETCH ORIGINAL
            ↓
      BLOCKOUT NO BLENDER
            ↓
     SILHUETA + PARTES ÚTEIS
            ↓
   UV/MATERIAIS + OTIMIZAÇÃO
            ↓
        EXPORTAR .GLB
            ↓
   IMPORTAR PARA GODOT
            ↓
 CENA PRÓPRIA + AJUSTE DE ESCALA
            ↓
 TESTAR VISUAL NA CÂMERA DE CORRIDA
            ↓
  TESTAR VISUAL NO CARD / SCANNER
            ↓
 COMMIT DO ASSET E DA DEFINIÇÃO
```

**Padronização antes de produzir modelos:** comprimento relativo de um carro, orientação do eixo frontal, escala de rodas, posição do pivot, nomes dos materiais, organização de texturas, existência ou não de rodas separadas.

Não supor que o arquivo `.blend` substitui o `.glb` final. Pode manter **arquivos de origem** em pasta apropriada sob Git LFS e `.glb` de exportação em assets, se o armazenamento permitir.

---

# PARTE VI — TRABALHO COORDENADO COM CLAUDE CODE, CODEX E ANTIGRAVITY

## 41. Papéis sugeridos para as IAs

| Agente | Papel prioritário | Exemplo de tarefa |
|---|---|---|
| **Claude Code — agente principal** | Conduzir marcos, interpretar o GDD, decidir organização do código após aprovação, integrar sistemas | Inicializar M0, motor M1, inventário M2 |
| **Codex — agente de implementação/revisão** | Revisar arquitetura, encontrar bugs, escrever testes, implementar tickets isolados | Testar limites de mísseis, auditar save, corrigir race conditions |
| **Google Antigravity — agente complementar** | Explorar UI, revisar cenas, ajudar a localizar bugs visuais e desenvolver tarefas isoladas | Ajustar HUD, inspecionar fluxo, criar tela de preparação |
| **Criador — diretor do jogo** | Aprovar decisões, testar diversão, julgar arte e ritmo, definir escopo | Aceitar as regras de classe e o feeling do combate de cartas |

Esses são **papéis de trabalho**, não limitações técnicas das ferramentas. Qualquer agente pode executar uma tarefa se tiver contexto e permissões apropriadas.

## 42. Uma única fonte de verdade

Os três agentes devem consultar a mesma estrutura:

1. **`docs/PLANO_MESTRE.md`:** visão completa, histórico das decisões e fases.
2. **`docs/DECISOES.md`:** decisões efetivamente fechadas após brainstorm, cada uma com data e motivo.
3. **`docs/BACKLOG.md`:** próximas tarefas, prioridade, dependências, dono e status.
4. **`AGENTS.md`:** regras compartilhadas de implementação e testes.
5. **`CLAUDE.md`:** instruções específicas de trabalho com Claude Code, sem contrariar `AGENTS.md`.
6. **`README.md`:** como instalar, abrir, executar e testar o projeto.

**Se dois arquivos se contradisserem, sinalizar o conflito e pedir decisão, em vez de escolher arbitrariamente.**

### 42.1 Exemplo inicial para `docs/DECISOES.md`

```markdown
# Decisões do projeto

- 2026-11-27 — Engine inicial: Godot 4.x estável + GDScript.
- 2026-11-27 — Plataforma inicial: PC, single-player offline.
- 2026-11-27 — Roblox: somente possível adaptação posterior.
- 2026-11-27 — Multiplayer: fase futura, não entra no MVP.
- 2026-11-27 — Corrida: automática; sem direção manual do carro.
- 2026-11-27 — Estratégia: cartas selecionadas antes da prova.
- 2026-11-27 — Carga inicialmente desejada: 3 cartas.
- 2026-11-27 — Cartas são consumíveis; uso reduz o estoque.
- 2026-11-27 — Exemplo de limite: 1 míssil por corrida.
- 2026-11-27 — NPC adversário exibe carro/cartas antes da corrida.
- 2026-11-27 — Raridade de miniatura != velocidade/desempenho.
- 2026-11-27 — Provas têm classes que restringem carros e cartas.
- 2026-11-27 — Corrida em 3D com câmera inclinada próxima a 2.5D.
- 2026-11-27 — Primeiro protótipo deve validar corrida + cartas.
```

## 43. Regras práticas para trabalho multiagente

1. **Nunca deixar dois agentes alterarem os mesmos arquivos simultaneamente.**
2. Criar um commit limpo ao concluir um marco/ticket importante.
3. Para tarefas paralelas, usar branches ou worktrees separados; integrar por revisão.
4. Pedir ao agente para informar **arquivos modificados** e como testou.
5. Antes de iniciar trabalho, agente deve ler o plano, decisões e backlog.
6. Uma tarefa = um objetivo verificável; evitar “faz o jogo inteiro”.
7. Nenhum agente pode alterar classes, economia ou design sem registrar proposta e obter aprovação.
8. Não usar assets não licenciados, copiar IP automotiva ou criar credenciais no código.
9. Não aceitar que o agente declare “testado” se apenas leu código; exigir comando, log ou teste visual.
10. Revisar diffs grandes; rejeitar refactors não solicitados durante correções pequenas.
11. Salvar instruções/decisões no repositório para não depender da memória de um chat.
12. Se a ferramenta travar no meio, usar Git para saber exatamente o que foi feito.
13. Rodar a Godot após mudanças em `.tscn`/`.tres`: texto válido não garante cena válida.
14. Não colocar arquivos pesados gerados, builds e caches no Git sem necessidade.

## 44. PROMPT INICIAL — COPIAR PARA O CLAUDE CODE

> **Este é o prompt principal para iniciar o trabalho com o documento dentro da pasta do repositório.** O objetivo da primeira interação é **M0**, não geração automática de centenas de arquivos/sistemas.

```text
Você será o engenheiro principal de um novo jogo indie 3D na Godot.

CONTEXTO
Leia INTEGRALMENTE docs/PLANO_MESTRE.md antes de tomar decisões.
Consulte também docs/DECISOES.md, docs/BACKLOG.md, AGENTS.md e CLAUDE.md,
se existirem. O plano descreve a visão COMPLETA; não significa que todas as
funcionalidades devem ser implementadas agora.

TECNOLOGIA
- Godot 4.x estável (registre a versão detectada).
- GDScript tipado; não usar C# sem autorização.
- PC, single-player offline na primeira versão.
- Renderização 3D com câmera de corrida inclinada, próxima de 2.5D.
- Git como fonte de controle de mudanças.
- Manter arquitetura preparada, mas sem código multiplayer agora.

JOGO
O protagonista vive numa cidade pequena, abre pacotes de miniaturas de
carrinhos, escaneia a coleção em um computador e disputa corridas automáticas
com estratégia baseada em cartas consumíveis. Carros têm classes,
estatísticas e raridades distintas; raridade não é sinônimo de desempenho.
O jogador escolhe três cartas antes da prova; os bots usam cartas também.
O multiplayer e o Roblox são futuros, NÃO partes do MVP.

PRIMEIRA MISSÃO: M0 — INICIALIZAR O PROJETO
1. Faça uma inspeção do diretório e das ferramentas instaladas.
2. Se já houver projeto ou arquivos, PRESERVE o trabalho e relate conflitos.
3. Proponha um plano curto e verificável para M0 antes de mudanças grandes.
4. Crie ou ajuste project.godot e uma cena principal vazia ou mínima.
5. Estruture somente pastas necessárias no momento.
6. Configure um .gitignore correto para a versão atual da Godot.
7. Crie README.md, AGENTS.md, CLAUDE.md, docs/DECISOES.md,
   docs/BACKLOG.md, docs/STACK.md e docs/TESTES.md sem inventar decisões
   que não existem. Preserve docs/PLANO_MESTRE.md.
8. Configure inputs básicos apenas se forem necessários ao M0.
9. Verifique se o projeto abre/importa e roda sem erro; caso não possa
   executar a Godot, explique exatamente o que não pôde verificar.
10. Mostre o diff, os arquivos alterados, testes e próximos passos.

REGRAS DE ESCOPO
- NÃO construir a cidade, scanner, loja, inventário, multiplayer nem
  campeonatos neste primeiro trabalho.
- NÃO importar assets automotivos de terceiros sem licença.
- NÃO instalar bibliotecas extras sem justificar benefício e custo.
- NÃO renomear pastas/arquivos existentes só por preferência estética.
- NÃO supor taxas de raridade, preços ou fórmulas de desempenho finais.
- Quando faltar informação essencial, ofereça uma opção inicial simples,
  marque como PROPOSTA e peça aprovação antes de fixar no design.
- Código legível, organizado, testável e sem abstrações prematuras.

ENTREGA
Liste: (a) o que criou, (b) o que verificou de verdade,
(c) riscos/pontos abertos, (d) o único próximo ticket recomendado.
PARE depois de M0 e aguarde aprovação para iniciar M1.
```

## 45. PROMPT DE INÍCIO DO M1 — DEPOIS DE APROVAR M0

```text
Leia docs/PLANO_MESTRE.md, docs/DECISOES.md e docs/BACKLOG.md.
Implemente APENAS o início do marco M1, o protótipo de corrida automática.

Objetivo: em uma cena 3D greybox, dois carros-placeholder percorrem uma pista
simples, com tempos de volta consistentes quando nenhuma carta é usada.
Não implemente economia, pacotes, cidade, scanner ou save ainda.

Prioridades:
1. Dados mínimos de carro/pista.
2. RaceSimulation independente da cena e da renderização.
3. Presenter que converte progresso lógico em posições 3D.
4. Câmera inclinada legível e HUD mínima.
5. Testes para garantir repetibilidade do tempo-base.

Trabalhe em entregas pequenas e verificáveis.
Antes de inventar fórmulas complexas, proponha a menor matemática que
produza corridas consistentes e permita cartas alterarem o resultado.
Faça commits por etapa, quando apropriado. Informe logs e testes reais.
Pare ao concluir a primeira corrida sem cartas e peça aprovação antes
de implementar efeitos de turbo/míssil.
```

## 46. PROMPT PARA O CODEX — AUDITORIA TÉCNICA E TESTES

```text
Leia docs/PLANO_MESTRE.md e docs/DECISOES.md.
Você vai atuar como revisor independente do ticket atual.

Analise a implementação existente com foco em:
- consistência da simulação de corrida independente do FPS;
- separação entre lógica, apresentação e dados;
- uso correto de APIs da versão Godot instalada;
- regras de cartas (estoque, limite por corrida e consumo uma única vez);
- testes automatizáveis, save e casos extremos quando aplicáveis;
- problemas de escopo e abstrações excessivas.

NÃO refatore o projeto inteiro e NÃO altere design confirmado sem autorização.
Comece reportando problemas por gravidade e proponha testes reproduzíveis.
Implemente apenas o conserto/ticket explicitamente autorizado.
No fim, liste arquivos alterados, testes executados e riscos remanescentes.
```

## 47. PROMPT PARA O ANTIGRAVITY — UX/CENAS SEM REFAZER O CORE

```text
Leia docs/PLANO_MESTRE.md, docs/DECISOES.md e o ticket atribuído.
Seu trabalho é complementar o projeto Godot existente.

Foco: inspeção visual de cenas, legibilidade de câmera, fluxo de HUD,
interação de loja, scanner e seleção de cartas, conforme o marco atual.

RESTRIÇÕES:
- Não reimplementar RaceSimulation, SaveService ou serviços de domínio.
- Não alterar fórmulas de balanceamento sem aprovação.
- Não adicionar sistemas futuros ou assets sem licença.
- Não trabalhar simultaneamente nos mesmos arquivos de outro agente.
- Se precisar de API nova, descreva o contrato mínimo e aguarde decisão.

Entregue screenshots/descrição do resultado quando disponíveis,
logs da execução, arquivos modificados e checklist de verificação manual.
```

## 48. Template de ticket para qualquer agente

```markdown
## Ticket: [ID] — [Título]

**Marco:** M1 / M2 / ...
**Prioridade:** P0 / P1 / P2
**Objetivo:** uma frase testável

### Contexto
Referenciar o trecho do Plano Mestre e as decisões aprovadas.

### Escopo
- O que implementar.
- O que NÃO implementar.

### Critérios de aceite
- [ ] Comportamento observável 1.
- [ ] Comportamento observável 2.
- [ ] Teste/validação executado.
- [ ] Não houve regressão conhecida.

### Arquivos esperados
Listar componentes conhecidos, sem restringir correções necessárias.

### Entrega do agente
- Resumo do diff.
- Logs/comandos de validação.
- Limitações, riscos e próximos passos.
```

## 49. Exemplos de sessões de trabalho

### Sessão A — Claude Code

1. Criador diz “Inicie P0-04 (simulação)”.
2. Claude lê docs, inspeciona projeto e propõe modificação pequena.
3. Implementa a lógica e um teste de consistência.
4. Executa Godot/testes e mostra resultado.
5. Criador joga por alguns minutos.
6. Registra decisão e faz commit aprovado.

### Sessão B — Codex

1. Com código estabilizado, recebe ticket de auditoria do `RaceSimulation`.
2. Cria casos de teste para prova sem cartas, empate e um efeito temporário.
3. Não altera a identidade visual, cenas da cidade nem regras de pacotes.
4. Reporta achados e corrige apenas problemas aprovados.

### Sessão C — Antigravity

1. Recebe ticket para melhorar legibilidade da HUD de corrida.
2. Trabalha em branch/worktree separado se houver outra atividade.
3. Faz modificações somente de apresentação e integra com eventos públicos.
4. Mostra o fluxo visual e valida que os cards continuam operantes.

---

# PARTE VII — RISCOS, DECISÕES PENDENTES E OPERAÇÃO

## 50. Riscos críticos e como mitigá-los

| Risco | Por que pode matar o projeto | Mitigação |
|---|---|---|
| **Escopo infinito** | Muitos carrinhos, cidade, lojas, cartas, modos e multiplayer antes do protótipo | Gates M1/M2 e backlog congelado |
| **Corrida passiva demais** | Jogador apenas assiste, sem decisão interessante | Janelas de carta claras, timing relevante e provas curtas |
| **Carta consumível causa aversão** | Jogador guarda tudo, evita experimentar e deixa de jogar | Reposição acessível, estoque inicial, recompensa justa |
| **O melhor carro sempre ganha** | Raridade vira poder; estratégia desaparece | Classes, pistas distintas, contrajogadas e balanceamento |
| **Excesso de sorte no pacote** | Jogador sente que não progride sem conseguir ultrarraro | Conteúdo viável em todas as raridades; aquisição previsível de recursos |
| **Economia trava após derrotas** | Não há cartas/dinheiro para continuar | Renda básica, rivais simples, caminhos de recuperação |
| **Bots óbvios ou injustos** | Repetição ou sensação de trapaça | Políticas de bot auditáveis e variação controlada |
| **Arte antes de gameplay** | Semanas em modelos 3D antes de testar diversão | Greybox primeiro e pipeline de 2–3 carros |
| **Três agentes brigando** | Arquivos sobrescritos, mudanças conflitantes | Git, tarefas isoladas, branches e controle de integração |
| **Save corrompido ou duplicado** | Perda de progresso e recompensas duplicadas | Save versionado, backup, transações idempotentes e testes |
| **Problemas de IP automotiva** | Reclamação, retirada da loja, retrabalho | Designs próprios e documentação de licenças |
| **Multiplayer cedo** | Rede, anti-cheat e backend viram foco | Congelar até após single-player |
| **Baixa retenção** | Abertura de pacotes não sustenta jogo sozinha | Testes do loop inteiro e motivos claros para voltar |
| **Performance instável** | Cidade/corridas não rodam em máquinas modestas | Profiling com conteúdo real, limitar NPCs, otimizar quando necessário |

## 51. Perguntas ainda sem resposta — priorizadas

**IMPORTANTE:** não transformar perguntas desta seção em funcionalidades por inferência. Algumas decisões podem esperar até os playtests.

### 51.1 Responder antes de começar o M1

1. **Como cada carta altera a corrida?** Exemplo simples de duração, penalidade e tempo de ativação; protótipo pode usar placeholders.
2. **Qual duração aproximada de um duelo?** O exemplo de um minuto por volta foi ilustrativo, não duração final.
3. **Como a câmera acompanha os carros?** Mostra o trajeto inteiro, segue um participante ou alterna? Testar duas alternativas.
4. **Como calcular e exibir ultrapassagem?** Simulação lógica pode manter ordem de chegada independentemente do desvio visual.
5. **Três slots de cartas significam três tipos ou podem repetir?** Propor três tipos distintos inicialmente; confirmar com o criador.

### 51.2 Responder antes do M2

6. Digitalizar uma miniatura desbloqueia o modelo para sempre? Recomendação: sim.
7. Qual o vínculo de desafios da rua com o computador de casa: viagem ao PC ou transição direta para simulador?
8. O protagonista inicia com qual moeda, carrinho e estoque de cartas?
9. Quantos itens por pacote e quais probabilidades? Não fixar antes de balancear.
10. O que duplicatas de miniatura fazem? Inventário, vender ou outra mecânica?
11. Como desbloqueia lojas, NPCs, classes e pistas?
12. Ao perder uma corrida, ganha moeda/recompensa de participação? Em qual escala?
13. O perfil do NPC mostra as três cartas exatas ou categorias/efeitos aproximados?
14. Seleção de carta é consumida apenas quando o efeito realmente aconteceu? Recomendação: sim, inclusive verificando alvo válido.
15. É possível competir com uma miniatura não escaneada? Pelo conceito atual, não.

### 51.3 Responder mais tarde

16. Classes definitivas e se regras aceitam `até classe X` ou `somente classe X`.
17. Relação entre raridade e classe das **cartas**.
18. Quantos graus de raridade de carrinho e quais visuais.
19. A praça hospeda corridas, eventos agendados ou os dois?
20. O bar é apenas agrupamento de rivais ou tem progressão própria?
21. As oito entradas de campeonato são rodada única ou etapa de liga?
22. Há temporadas de NPCs, chefes, rivais recorrentes ou narrativa maior?
23. Há algum progresso de jogador que não dependa de sorte em pacotes?
24. Distribuição comercial: pago, gratuito, demo, preço, idiomas, plataformas.
25. MMR online baseado em resultado, temporadas e divisões futuras.
26. Se haverá troca de miniaturas entre jogadores no multiplayer.
27. Se a versão Roblox priorizará mobilidade, público distinto ou o mesmo design.

## 52. O primeiro experimento de design a realizar

Antes de desenhar a cidade, executar um experimento A/B **manual** com poucos veículos:

**Configuração A:** carros disputam sem cartas. Registrar tempo, ritmo e se a corrida é compreensível.

**Configuração B:** mesmos carros, jogador possui Turbo, Míssil e Congelamento. Bot possui dois efeitos. Jogador escolhe os momentos. Registrar quanto suas escolhas alteram o resultado e se existem decisões reais.

**Pergunta principal:** “Quero repetir para testar uma estratégia diferente?” Se a resposta for “não”, iterar sobre corrida, leitura e tempo de habilidades — sem compensar adicionando 50 carrinhos.

## 53. Política de design e controle de escopo

- Cada ideia nova entra primeiro em `BACKLOG.md`, com `[PROPOSTA]`, benefício esperado e fase possível.
- Uma proposta só vira `[CONFIRMADO]` quando o criador aprova.
- Para colocar novo recurso no marco atual, explicar qual tarefa será retirada para compensar.
- O sistema não precisa ser completo para validar uma hipótese.
- Medir diversão antes de content density.
- Não mudar de motor de jogo ou reescrever arquitetura toda vez que surgir um plugin novo.
- Não gastar semanas preparando “suporte futuro” que não tenha custo de refatoração demonstrado.
- Quando arquitetura e experiência entrarem em conflito, preferir solução testável e simples que respeite decisões do criador.

## 54. Exemplo de rotina semanal [PROPOSTA]

| Momento | Ação | Saída |
|---|---|---|
| Início da semana | Escolher 2–4 tickets pequenos | Backlog fechado da semana |
| Cada sessão | Trabalhar um ticket com um agente principal | Diff e teste reprodutível |
| Após implementação | Rodar jogo e testar pessoalmente | Notas de sensação e bugs |
| Revisão | Codex ou Antigravity audita algo específico | Feedback direcionado |
| Fim da semana | Revisar marcos, commits e pendências | Decisões atualizadas, escopo controlado |

Não é obrigatório usar os três agentes todos os dias. **Menos ferramentas bem coordenadas são melhores do que três agentes produzindo código incompatível.**

## 55. Como saber se é hora de expandir

**É hora de adicionar mais conteúdo** quando:

- A corrida automática funciona e suas cartas fazem diferença.
- A primeira coleção e scanner estão ligados ao jogo de verdade.
- Um testador externo entende como progredir sem explicações.
- A economia não trava e o save é confiável.
- Existe um motivo lúdico para mais carros, cartas, rivais ou pistas.

**Não é hora** quando o jogador só está preso num menu, a corrida não muda com estratégia, o projeto exige constantes consertos para abrir ou a lista de tarefas cresce mais rápido do que os marcos concluídos.

---

# PARTE VIII — APÊNDICES PRÁTICOS

## 56. Guia de início rápido

### 56.1 Passo a passo humano

1. Criar uma pasta `projeto-miniaturas` no computador.
2. Colocar **este Markdown** dentro de `docs/PLANO_MESTRE.md`.
3. Instalar Godot e abrir um projeto 3D novo nessa pasta (a menos que Claude seja encarregado de criar com segurança).
4. Verificar Godot e Git no terminal; adicionar repositório remoto se desejar.
5. Abrir a pasta no editor/terminal usado pelo Claude Code.
6. Enviar **o prompt da Seção 44** e solicitar só M0.
7. Revisar arquivos e abrir o projeto na Godot.
8. Quando tudo estiver limpo, solicitar o **prompt M1 da Seção 45**.
9. Jogar a primeira corrida cinza antes de produzir modelos finais.
10. Após aprovar M1, iniciar o primeiro slice de cidade/loja/scanner.

### 56.2 Comandos ilustrativos (Git)

```bash
# Com Git instalado e já configurado (nome/e-mail):
git init
git status
# Depois de revisar os arquivos e .gitignore:
git add .
git commit -m "chore: inicializa projeto Godot e documentos"
```

### 56.3 Comandos ilustrativos (Godot)

```bash
# A sintaxe supõe que o executável da Godot está no PATH como 'godot'.
# No Windows o nome/localização do executável pode ser diferente.

godot --version

# Validar carregamento/importação do projeto em modo editor sem interface:
godot --headless --path . --editor --quit

# Executar o projeto de forma normal depois de ter uma cena principal:
godot --path .
```

Os comandos devem ser adaptados à plataforma e à versão instalada. Teste **visual** ainda é necessário: `--headless` não prova legibilidade de HUD ou qualidade de câmera.

## 57. Exemplo de estrutura de apresentação de card de miniatura

```text
┌──────────────────────────────────────┐
│            [ RARIDADE ]              │
│                                      │
│            [ CARRO 3D ]              │
│             Sirocco GT               │
│                                      │
│         CLASSE B  ·  RARO            │
│                                      │
│ VELOCIDADE   72                      │
│ ACELERAÇÃO   67                      │
│ CONTROLE     84                      │
│                                      │
│ [INSPECIONAR]      [ESCANEAR]        │
└──────────────────────────────────────┘
```

Apenas diagrama textual para discutir informação. Números e nome não são dados definitivos; a composição visual final será definida após o estilo do jogo.

## 58. Exemplo de ficha de desafio

```text
DESAFIANTE: RIVAL DA ESQUINA

Pista: Circuito de Treino
Modalidade: 1v1
Classe máxima: B (provisório)

CARRINHO DO RIVAL: Sirocco GT  ·  B
CARTAS: Turbo  |  Míssil  |  Congelamento
RECOMPENSA: Moedas (quantidade pendente)

SEU CARRINHO: [SELECIONAR MODELO ESCANEADO]
SUAS CARTAS: [ SLOT 1 ] [ SLOT 2 ] [ SLOT 3 ]

[CONFIRMAR E CORRER]   [CANCELAR]
```

Esse painel implementa diretamente a intenção do criador de conhecer rival/equipamentos antes de montar sua estratégia.

## 59. Exemplo de HUD de corrida 1v1

```text
  VOLTA 1/2         [JOGADOR 1º]          TEMPO 00:34

  ┌──────────────── CÂMERA 3D ────────────────┐
  │                                           │
  │        PISTA COM CARRINHOS EM MOVIMENTO   │
  │          CÂMERA ELEVADA/INCLINADA         │
  │                                           │
  └───────────────────────────────────────────┘

         [ TURBO ×4 ] [ MÍSSIL ×9 ] [ GELO ×2 ]
           estado         USADO       disponível
```

A interface deve adaptar-se ao layout real da tela e às opções de input. **Cartas gastas mudam estoque persistente**; a HUD precisa distinguir estoque total de limite por prova.

## 60. Contratos a exigir dos sistemas (para os agentes)

### 60.1 Inventário

```text
has_car(car_id) -> bool
is_scanned(car_id) -> bool
get_card_count(card_id) -> int
can_spend_card(card_id, amount) -> bool
spend_card(card_id, amount) -> resultado validado
```

### 60.2 Validação pré-corrida

```text
validate_race_loadout(challenge, car_id, [card_ids]) ->
    { ok: bool, reasons: [mensagens] }
```

### 60.3 Comando de carta em corrida

```text
use_card(competitor_id, card_id, target_id, tick) ->
    { accepted: bool, reason, emitted_events }
```

### 60.4 Resultado de corrida

```text
finish_race(race_id) ->
    { standings, times, used_cards, rewards, completion_status }
```

**São contratos conceituais, não assinaturas oficiais da Godot.** Agentes devem adaptá-los ao estilo de dados adotado e manter a documentação em sincronia.

## 61. Checklist de qualidade do primeiro lançamento offline

- [ ] Jogo funciona sem internet.
- [ ] Novo jogo e continuar funcionam.
- [ ] Jogador encontra casa, loja e um rival.
- [ ] Pacotes concedem os itens corretos.
- [ ] Raridades e classes são explicadas visualmente.
- [ ] Scan altera disponibilidade digital do carrinho.
- [ ] Corridas não exigem direção manual.
- [ ] Tempo-base consistente na ausência de cartas.
- [ ] Cada habilidade tem feedback e validação.
- [ ] Três slots funcionam conforme regras aprovadas.
- [ ] Cartas usadas diminuem estoque; não usadas são preservadas.
- [ ] Bots usam cartas.
- [ ] Regras de classe impedem inscrição inválida.
- [ ] Vitória e derrota retornam ao loop sem quebrar save.
- [ ] Duplicatas, dinheiro e compras não se perdem no restart.
- [ ] Resolução, áudio e UI são legíveis.
- [ ] Performance medida com o conteúdo real.
- [ ] Assets e músicas possuem licenças apropriadas.
- [ ] Build independente de Godot Editor foi testada.
- [ ] Descrição comercial não promete multiplayer ainda inexistente.
- [ ] Bugs críticos foram eliminados ou release foi adiado.

## 62. Links oficiais de apoio técnico

As páginas seguintes são referências para verificar APIs e requisitos atualizados. **Ler documentação de versão estável correspondente à engine instalada**.

### Godot

- Site/instalação: https://godotengine.org/download/
- Documentação estável: https://docs.godotengine.org/en/stable/
- `NavigationAgent3D` (pedestres): https://docs.godotengine.org/en/stable/classes/class_navigationagent3d.html
- Guia de navegação 3D: https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_introduction_3d.html
- `Path3D`/`PathFollow3D` (trajetos): https://docs.godotengine.org/en/stable/classes/class_path3d.html e https://docs.godotengine.org/en/stable/classes/class_pathfollow3d.html
- Importação de modelos `.glb`: https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Resources/dados: https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html
- Caminhos de arquivos/save: https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html
- Comandos de terminal: https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
- Exportação para Windows: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_windows.html

### Agentes de programação

- Claude Code: https://code.claude.com/docs/en/overview
- Codex: https://developers.openai.com/codex/
- Google Antigravity: https://antigravity.google/download
- Google Antigravity — primeiros passos: https://antigravity.google/docs/getting-started

### Distribuição

- Steamworks: https://partner.steamgames.com/
- Processo de release Steam: https://partner.steamgames.com/doc/store/releasing
- Taxa Steam Direct: https://partner.steamgames.com/doc/gettingstarted/appfee
- Início de publicação itch.io: https://itch.io/docs/creators/getting-started

## 63. Glossário mínimo

| Termo | Significado neste projeto |
|---|---|
| **Miniatura** | Carrinho físico colecionável obtido por pacote |
| **Carro digital** | Representação habilitada no simulador após scan |
| **Card de carro** | Ficha/arte de coleção do carrinho; não é habilidade |
| **Carta de habilidade** | Consumível de turbo, sabotagem, defesa etc. |
| **Loadout** | Carro escolhido + cartas equipadas para uma corrida |
| **Raridade** | Exclusividade do item na coleção |
| **Classe** | Limite de elegibilidade/competitividade |
| **Stats** | Atributos que afetam avanço do carro |
| **Bot** | Adversário de corrida controlado por regras programadas |
| **RaceSimulation** | Núcleo de regras e cálculo de progresso da corrida |
| **RacePresenter** | Visualização 3D/HUD dos estados da corrida |
| **Vertical slice** | Primeiro ciclo pequeno, completo e jogável |
| **Greybox** | Protótipo funcional usando geometria e arte simples |
| **MVP** | Menor produto testável com valor para o jogador |
| **MMR** | Classificação competitiva de habilidade, destinada ao online futuro |
| **Power Rating** | Estimativa de força do equipamento, diferente de MMR |
| **2.5D** | Linguagem visual de câmera elevada/inclinada com profundidade 3D |

---

# CONCLUSÃO EXECUTIVA

### O jogo que queremos construir

Uma experiência single-player para PC, em Godot, onde uma cidade pequena e habitada dá contexto a um hobby de **colecionar miniaturas de carros**. O jogador compra pacotes, abre miniaturas e modificadores, revela raridades, escaneia seus modelos no computador de casa e os leva a **corridas 3D automáticas, com câmera inclinada**. A estratégia vem de selecionar e gastar **até três cartas consumíveis por corrida**, com limites e contrajogadas, enfrentando NPCs cujos carros e cartas podem ser analisados antes do desafio. Classes de competição mantêm rivais comparáveis; **raridade é distinta de desempenho**. Com o tempo, o mundo ganha novas lojas, um bar de desafiantes, praça com eventos, muitas pistas e campeonatos de oito carrinhos. O multiplayer vem depois; a versão Roblox é uma adaptação ainda mais distante.

### A primeira coisa a construir

**Não é a cidade. Não são os pacotes. Não é a loja. É uma pista com dois carrinhos automáticos e cartas que tornem a corrida interessante.**

Se esse núcleo funcionar, construir a casa, o scanner e a economia em volta dele passa a fazer sentido. O planejamento existe para proteger a ideia — não para transformá-la num projeto impossível de terminar.

### Próximo comando

Criar o repositório Godot, colocar este arquivo em `docs/PLANO_MESTRE.md` e colar no **Claude Code o prompt da Seção 44**. Ao concluir M0 e validar o projeto, avançar para M1, uma tarefa de cada vez.

---

**Fim do Plano Mestre v0.1 — ponto de partida para iteração, não especificação imutável.**
