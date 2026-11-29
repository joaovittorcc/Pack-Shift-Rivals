# VAULT — A BÍBLIA CENTRAL DO PACK SHIFT RIVALS

> **Status:** Documento Vivo Oficial e Enciclopédia Definitiva  
> **Versão Alvo:** V1 Single-Player PC (100% Offline)  
> **Engine & Stack:** Godot `4.7.2-stable` (GDScript tipado, Forward+) + Blender `5.3.0`  
> **Plataforma:** Windows 64-bit (`exports/PackShiftRivals.exe` + `exports/PackShiftRivals.pck`)  
> **Regra Mandatória:** Este documento (`vault/vault.md`) deve ser atualizado obrigatoriamente ao término de cada tarefa por qualquer agente ou desenvolvedor que atue no repositório.

---

## SUMÁRIO GERAL

1. [Visão Geral, Identidade e Fantasia do Jogo](#1-visão-geral-identidade-e-fantasia-do-jogo)
2. [O Ciclo Central de Jogo (Core Gameplay Loop)](#2-o-ciclo-central-de-jogo-core-gameplay-loop)
3. [Mundo do Jogo: Cidade V3 e Locais](#3-mundo-do-jogo-cidade-v3-e-locais)
4. [Sistema de Colecionismo, Booster Packs e Economia](#4-sistema-de-colecionismo-booster-packs-e-economia)
5. [Roster de Carrinhos e Cartas Táticas V1](#5-roster-de-carrinhos-e-cartas-táticas-v1)
6. [Sistema de Corridas (Lógica e Apresentação)](#6-sistema-de-corridas-lógica-e-apresentação)
7. [Interface de Usuário, Celular, Mochila e Mapa](#7-interface-de-usuário-celular-mochila-e-mapa)
8. [Menu Principal Definitivo](#8-menu-principal-definitivo)
9. [Arquitetura Técnica, Persistência e Áudio](#9-arquitetura-técnica-persistência-e-áudio)
10. [Controles do Jogo](#10-controles-do-jogo)
11. [Registro Histórico de Decisões Aprovadas](#11-registro-histórico-de-decisões-aprovadas)
12. [Qualidade, Suíte de Testes e Executável](#12-qualidade-suíte-de-testes-e-executável)
13. [Escopo Congelado (Fora da V1) e Próximos Passos](#13-escopo-congelado-fora-da-v1-e-próximos-passos)
14. [Protocolo do Vault para Agentes de IA](#14-protocolo-do-vault-para-agentes-de-ia)

---

## 1. VISÃO GERAL, IDENTIDADE E FANTASIA DO JOGO

### 1.1 O que é o Pack Shift Rivals?
**Pack Shift Rivals** é um jogo 3D estilizado que funde duas paixões complementares:
1. **O prazer tátil e aconchegante de colecionar miniaturas físicas:** caminhar em primeira pessoa por um bairro vibrante, entrar em lojas especializadas, rasgar pacotes de cartas e carrinhos (booster packs) com revelação 3D, levar os modelos para casa e escaneá-los em uma estação 3D dedicada para exibi-los em uma estante iluminada na parede da sua oficina.
2. **Corridas táticas automáticas com cartas:** você não pilota no volante. Você atua como o estrategista de pista: escolhe a miniatura correta respeitando o teto de classe da prova, monta um deck de até 3 cartas consumíveis e aciona as cartas no segundo exato da corrida para contra-atacar rivais, recuperar-se de armadilhas e cruzar a linha de chegada em primeiro.

### 1.2 Pilares Fundamentais da Experiência
- **Zero Aporrinhação / 100% Offline:** Sem conexões obrigatórias, sem login, sem telemetria invasiva, sem passes de batalha pagos, sem microtransações com dinheiro real. O jogo é uma experiência completa de PC vendida ou distribuída como jogo fechado.
- **Identidade Estética Coesa:** Uma combinação carismática de exploração 3D estilizada (modelos low-poly/mid-poly com iluminação viva no Blender 5.3) e interfaces com alma retrô moderna (pixel art requintada, molduras chanfradas douradas, paleta marrom escura e vermelho automobilístico de alto contraste).
- **Separação Rígida entre Lógica e Apresentação:** A física e a simulação das corridas rodam em um motor determinístico de 60 Hz desacoplado dos frames de tela. Um jogador em 30 FPS ou 144 FPS experimenta o mesmo resultado matemático rigoroso.

---

## 2. O CICLO CENTRAL DE JOGO (CORE GAMEPLAY LOOP)

O loop de gameplay de ponta a ponta conecta todas as atividades em uma progressão contínua e recompensadora:

```
                  ┌────────────────────────────────────────┐
                  │ 1. CASA / GARAGEM-HUB                  │
                  │ - Despertar na oficina                 │
                  │ - Estante de 24 slots + 5 troféus      │
                  │ - Bancada com Scanner 3D               │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 2. ESCANEAMENTO DIGITAL ([E])          │
                  │ - Miniatura física -> Modelo digital   │
                  │ - Efeito de luz UV + Laser             │
                  │ - Desbloqueio permanente para corrida  │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 3. EXPLORAÇÃO DA CIDADE V3 (1ª PESSOA) │
                  │ - 9 quarteirões vivos (240x240m)       │
                  │ - Tráfego e pedestres animados         │
                  │ - Ciclo Dia/Noite dinâmico             │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 4. LOJAS & BOOSTER PACKS               │
                  │ - MiniBox / Garagem Turbo / Boutique   │
                  │ - Abertura 3D giratória                │
                  │ - Duplicatas viram cashback em moedas  │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 5. INSPEÇÃO E ESTRATÉGIA               │
                  │ - Inspecionar rival, pista e teto (C/B/A)│
                  │ - Equipar carro compatível             │
                  │ - Equipar até 3 cartas táticas         │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 6. CORRIDA TÁTICA ISOMÉTRICA           │
                  │ - Simulação determinística de 60 Hz    │
                  │ - Timing de cartas ([1], [2], [3])     │
                  │ - Alvos em campeonatos de 8 carros ([T])│
                  │ - Cartas não usadas são preservadas    │
                  └───────────────────┬────────────────────┘
                                      │
                                      ▼
                  ┌────────────────────────────────────────┐
                  │ 7. RECOMPENSAS & PROGRESSÃO            │
                  │ - Ganho de moedas e notificações       │
                  │ - Taças 3D permanentes na estante      │
                  │ - Salvamento atômico em user://save_v1 │
                  └───────────────────┬────────────────────┘
                                      │
                                      └────── Retorna ao Hub (Passo 1 ou 3)
```

---

## 3. MUNDO DO JOGO: CIDADE V3 E LOCAIS

A exploração ocorre no cenário integrado `scenes/city/city_hub_v3.tscn`, regido por `city_hub_v3_controller.gd`. O ambiente une a malha base urbana de 15 setores com interiores e prédios-herói totalmente modelados:

### 3.1 Casa Principal & Garagem-Hub (`casa_v3_acabamento.glb` + `casa_v3_trofeu.glb`)
A base de operações do jogador é um sobrado completo e aconchegante:
- **Exterior:** Fachada em dois níveis com telhado em terracota, portão de garagem e porta social de carvalho (ambos interativos com abertura e fechamento físico), marquise iluminada por LEDs, jardim lateral com vegetação e flores, caixa de correio e sacada no piso superior.
- **Garagem & Oficina:**
  - **Bancada Técnica:** Mesa principal com PC widescreen, teclado, mouse e a **Estação de Escaneamento 3D**.
  - **Estante Principal de Miniaturas:** 24 nichos tridimensionais iluminados para abrigar a coleção completa de carrinhos físicos possuídos pelo jogador.
  - **Prateleira de Troféus:** Topo da estante com suporte para até 5 Taças 3D douradas conquistadas em campeonatos oficiais.
  - **Área de Desembalagem:** Mesa de corte com banqueta, ferramentas suspensas em painel perfurado e carrinho de suporte mecânico.
- **Interiores da Residência:**
  - **Sala de Estar:** Sofá azul contemporâneo, mesa de centro, rack com televisor, pôsteres e iluminação quente.
  - **Cozinha Aberta:** Armários planejados, fogão com coifa, pia, geladeira, cafeteira, prateleira de canecas e mesa de jantar para 4 pessoas com fruteira.
  - **Escada de Acesso:** Degraus retos com rampa de colisão suave, garantindo navegação contínua sem travamentos ou degraus truncados.
  - **Piso Superior (Quarto & Banheiro):** Cama de casal, criados-mudos com abajur funcional, guarda-roupa, vitrine de troféus secundária e banheiro completo (box de vidro, ducha, bancada com espelho iluminado e sanitário).

### 3.2 As 3 Lojas Oficiais de Pacotes
Cada loja possui fachada própria, iluminação personalizada e catálogo segmentado:
1. **Loja 1 — MiniBox Clássica (`shop_minibox`):** Fachada amarela vibrante, vitrines acessíveis e atendente 3D com animações de interação (`npc_minibox.glb`). Especializada em pacotes introdutórios de miniaturas e cartas de custo acessível (Classe C).
2. **Loja 2 — Garagem Turbo Pro (`shop_garagem`):** Estética técnica com tons de azul e cinza industrial, atendente técnica 3D em **estilo Low-Poly Facetado (`flat shading`)** (`npc_garagem.glb`, gerado por `assets/blender/build_npc_garagem_lowpoly.py` com rig `TurboProRig` e animações `Idle_A` e `Interact`), e foco em pacotes de Classe B e cartas de nível avançado.
3. **Loja 3 — Boutique Colecionador (`shop_boutique`):** Decoração luxuosa em roxo e dourado, vitrines aveludadas, Treinador Rivals 3D modular (`npc_boutique.glb`, gerado por `assets/blender/build_npc_boutique.py` com rig `TrainerRig` e animações `Idle_A` e `Interact`) e venda do **Cofre Raro+ Garantido** para entusiastas da Classe A.

**Direção de Arte dos NPCs (Prototipagem Low-Poly Facetado Hero — 29/11/2026):**
- A vendedora da **Garagem Turbo Pro** (`assets/models/npcs/npc_garagem.glb`) foi evoluída como protótipo-piloto hero da nova direção de arte **Low-Poly Facetado (`flat shading`)**:
  - **Sombreamento Estilizado Assado (`COLOR_0` + AO BVH):** 20 raios hemisféricos por polígono via `BVHTree` somados a luz-chave 3/4 quente/fria, sombra projetada do queixo no pescoço, blush pêssego nas maçãs do rosto e profundidade nas dobras de roupa e camadas de cabelo — ativado automaticamente na importação da Godot via `scripts/import/npc_vcol_post_import.gd` (`vertex_color_use_as_albedo = true`).
  - **Rosto & Cabelo Hero:** cabeça feminina esculpida de 12 faces, olhos amendoados com pálpebra, delineado contínuo gatinho, íris âmbar em dois tons e brilho duplo, sobrancelhas arqueadas contínuas, sorriso confiante com arco de cupido, óculos cat-eye/hexagonal translúcidos, argolas douradas e cabelo cacheado em 3 camadas de mechas largas em 5 tons (expresso, castanho, cobre-caramelo, mel e dourado).
  - **Uniforme & Acessórios:** textura 1024×1024 da polo Turbo Pro (emblema quadriculado no peito, costuras sutis, faixa creme, painéis vermelhos laterais), gola polo dobrada sem clipping, crachá detalhado com chevron e xadrez, relógio esportivo no pulso esquerdo, braços contínuos, calça cargo com botões metálicos nos bolsos e tênis esportivo em camadas.
- Após aprovação visual em jogo na Loja 2, a mesma linguagem **Low-Poly Facetado Hero** (incluindo o pós-importador `npc_vcol_post_import.gd`) será replicada ao Treinador Rivals (`npc_boutique.glb`), ao vendedor do Rivals Café (`npc_minibox.glb`) e aos demais NPCs da cidade.
- O PDF `Pack_Shift_Rivals_NPCs.pdf` mantém o registro das pranchas ortográficas anteriores dos três lojistas.

### 3.3 Bar Rota 88
Ponto de encontro noturno da comunidade de corredores:
- Terraço externo com mesas bistrô sob toldo vermelho e letreiro neon estilizado.
- Salão interno aconchegante com uma mesa ocupada por **3 Rivais Progressivos** (Classe C, B e A), prontos para duelos diretos.

### 3.4 Praça Central & Palco Rivals Cup
O coração cívico e esportivo da cidade:
- Fonte decorativa circular cercada por cerejeiras floridas.
- Pedestal central giratório exibindo o modelo dourado do atual carro campeão.
- Ponto de inscrição para os **2 Campeonatos Oficiais de 8 Competidores** com arquibancadas decorativas e público em festa.

### 3.5 Rivais de Rua & Posto Octane
- Três pilotos espalhados pelos bairros da cidade: **Lucas da Esquina**, **Marina do Porto** e **Kaio da Praça**. Cada um possui um pedestal rotativo com seu próprio carro ao lado.
- Tráfego vivo e dinâmico com 6 rotas pré-programadas baseadas no manifesto urbano (`cidade_v3_manifest.json`), com veículos autônomos circulando e respeitando pedestres.
- **Posto Octane:** Posto de combustível clássico servindo como marco de navegação visual.

### 3.6 Rivals Café (`rivals_cafe.tscn`)
- Café bistrô temático de corrida, abrigando uma réplica de pista oval de miniaturas embutida no piso/balcão, que serviu como cenário estético de base para o Menu Principal definitivo do jogo.

### 3.7 Ciclo Dia/Noite Procedural (`day_night_sky_controller.gd`)
- Shader de domo celeste contínuo: transita suavemente entre o azul matinal, sol brilhante, pôr do sol alaranjado e noite estrelada com luar.
- Duração padrão de ciclo: 5 minutos em tempo real representam 24 horas no jogo (inicia às 10:30 da manhã).
- Automação urbana: postes de luz e vitrines acendem automaticamente ao cair da noite.
- Atalho `[N]` permite ao jogador alternar manualmente a fase do dia a qualquer momento.

---

## 4. SISTEMA DE COLECIONISMO, BOOSTER PACKS E ECONOMIA

### 4.1 Abertura de Pacotes (Booster Packs)
A aquisição de novos veículos e cartas segue o ritual emocionante dos card games e caixas colecionáveis:
- **Animação 3D:** Ao comprar um pacote, o invólucro surge no centro da tela, sofre uma animação de corte/abertura e os itens contidos realizam um giro 3D com iluminação por raridade antes de serem adicionados ao inventário.
- **Transparência de Probabilidades:** As chances de obtenção por raridade são visíveis antes da compra.
- **Proteção contra Frustração (Cashback de Duplicatas):** Caso o jogador tire um modelo de carrinho que já possui fisicamente, o sistema converte automaticamente a duplicata em um bônus imediato de moedas, reinvestíveis na economia do jogo.

### 4.2 Catálogo dos 5 Booster Packs Oficiais
| ID do Pacote | Nome na Loja | Localização | Custo | Conteúdo Típico |
|---|---|---|---|---|
| `pack_cars_basic` | Pacote Básico de Miniaturas | MiniBox Clássica | 80 M | 1 Carrinho (Classe C ou B com chance rara) |
| `pack_cards_basic` | Pacote Básico de Cartas | MiniBox Clássica | 40 M | 3 Cartas Táticas (Foco em Turbo, Escudo e Recuperação) |
| `pack_cars_turbo` | Pacote Turbo de Miniaturas | Garagem Turbo Pro | 180 M | 1 Carrinho (Foco em Classe B com chance de Classe A) |
| `pack_cards_pro` | Pacote Tático Pro | Garagem Turbo Pro | 90 M | 3 Cartas Táticas (Inclui Míssil e Gelo) |
| `pack_collector_special` | Cofre do Colecionador | Boutique Colecionador | 350 M | 1 Carrinho Garantido Raro, Épico ou Lendário (Classe B ou A) |

---

## 5. ROSTER DE CARRINHOS E CARTAS TÁTICAS V1

### 5.1 Os 12 Carrinhos Originais (`data/cars/*.tres`)
O jogo apresenta 12 modelos totalmente autorais, sem qualquer cópia de marcas protegidas, projetados em 5 silhuetas estéticas distintas (*Compact, Rally Hatch, Sport Coupe, Supercar, Hypercar*) divididos em 3 classes de desempenho:

| ID do Carro | Nome de Exibição | Classe | Silhueta Base | Raridade Visual | Foco de Desempenho |
|---|---|---|---|---|---|
| `car_breeze_c1` | Breeze C1 | C | Compact | Comum | Carro inicial equilibrado, ágil em curvas |
| `car_kitsune_kei` | Kitsune Kei | C | Compact | Incomum | Ultraleve, aceleração rápida em trechos curtos |
| `car_pebble_rally` | Pebble Rally | C | Rally Hatch | Incomum | Alta estabilidade e excelente aderência em terra/asfalto |
| `car_kuro_s2` | Kuro S2 | C | Sport Coupe | Raro | Maior velocidade final da Classe C |
| `car_vento_gt` | Vento GT | B | Sport Coupe | Incomum | Carro inicial balanceado para competições intermediárias |
| `car_sirocco_gt` | Sirocco GT | B | Sport Coupe | Raro | Potência em retas com boa tração |
| `car_solaris_v8` | Solaris V8 | B | Supercar | Raro | Motor forte, favorece circuitos de velocidade média-alta |
| `car_tempesta_strada` | Tempesta Strada | B | Rally Hatch | Épico | Equilíbrio perfeito entre handling cirúrgico e retomada |
| `car_apex_rs` | Apex RS | A | Supercar | Raro | Carro de entrada na categoria de elite |
| `car_valkyrie_aero` | Valkyrie Aero | A | Supercar | Épico | Aerodinâmica ativa e altíssima estabilidade |
| `car_nova_specter` | Nova Specter | A | Hypercar | Épico | Aceleração brutal de saída de curva |
| `car_aether_hyper` | Aether Hyper | A | Hypercar | Lendário | O ápice do colecionismo: acabamento dourado e máxima performance |

*Regra de Equilíbrio:* A raridade do carrinho enriquece o acabamento estético (efeitos de reflexo, pinturas especiais e prestígio), mas nunca quebra o teto rígido de desempenho da sua classe respectiva.

### 5.2 As 6 Cartas Táticas Consumíveis (`data/cards/*.tres`)
O jogador pode equipar até 3 cartas por prova. As cartas são consumíveis de mão única, acionadas nos slots `[1]`, `[2]` e `[3]`. **Regra anti-desperdício:** Cartas equipadas que não forem disparadas durante a corrida não são deduzidas do inventário.

| ID da Carta | Nome da Carta | Efeito Tático | Regras e Limites de Uso |
|---|---|---|---|
| `card_turbo` | Turbo | Concede aumento imediato e significativo de velocidade por alguns segundos. | Pode ser ativado em qualquer reta para ultrapassagens ou retas finais. |
| `card_missile` | Míssil | Dispara um projétil teleguiado no líder ou no rival à frente, desacelerando-o com impacto. | Limitado rigorosamente a 1 uso por corrida para evitar desbalanceamento. |
| `card_freeze` | Gelo | Lança uma onda criogênica que congela as rodas do rival, reduzindo drasticamente sua aceleração. | Eficaz logo antes de trechos de ultrapassagem. Pode ser anulado por Escudo ou Recuperação. |
| `card_shield` | Escudo | Cria uma cúpula protetora temporária ao redor do carro do jogador. | Bloqueia 100% de qualquer ataque entrante de Míssil ou Gelo durante a vigência. |
| `card_recovery` | Recuperação | Remove instantaneamente qualquer penalidade de lentidão ou congelamento ativa no veículo. | É recusada pelo sistema se o carro não estiver sob efeito de debuff, prevenindo consumo acidental. |
| `card_final_surge` | Impulso Final | Aplica uma aceleração massiva contínua que ultrapassa o limite padrão de velocidade. | Bloqueada durante a corrida e liberada exclusivamente durante a **última volta** da prova. |

---

## 6. SISTEMA DE CORRIDAS (LÓGICA E APRESENTAÇÃO)

### 6.1 Separação Rígida entre Simulação e Renderização
- **Motor Lógico (`race_simulation.gd`):** Processamento matemático a 60 Hz invariável (`fixed_delta = 1.0 / 60.0`). Calcula posições, atrito dos pneus, aceleração linear, consumo de boosts e aplicação de debuffs. É 100% determinístico e independente da taxa de atualização do monitor.
- **Apresentador Gráfico (`race_presenter.gd`):** Conecta a simulação ao mundo visual tridimensional. Gerencia curvas de câmera suave, balanço de chassi em curvas, queima de pneus, trilhas de poeira e fumaça, projéteis visuais e o HUD da prova.

### 6.2 Inteligência Artificial dos Bots (`race_bot_controller.gd`)
Os corredores controlados pela máquina operam sob quatro arquétipos estratégicos com tomada de decisão determinística:
1. **Agressivo:** Prioriza o uso ofensivo imediato de Mísseis e Gelo assim que identifica o jogador em seu raio de alcance.
2. **Defensivo:** Guarda cartas de Escudo e Recuperação como prioridade máxima, reagindo a ameaças com rapidez.
3. **Oportunista:** Aguarda momentos de vulnerabilidade do pelotão (como após colisões ou no início da reta) para desferir seus ataques.
4. **Equilibrado:** Mede o ritmo de prova de forma cadenciada, buscando consistência volta a volta.

### 6.3 As 4 Pistas Contrastantes V1
1. **Circuito Oval (`track_oval_greybox`):** Traçado simples e clássico com duas retas e duas curvas longas. Excelente para testar arrancada e vácuo.
2. **Avenida do Porto (`track_port_highway`):** Traçado longo à beira-mar com retas extensas, favorecendo veículos com alta velocidade máxima e uso estratégico de Turbos.
3. **Circuito Técnico da Praça (`track_plaza_technical`):** Circuito sinuoso entre monumentos e calçadas com chicanes e curvas de 90 graus, exigindo alto índice de *handling* e aceleração rápida.
4. **Arena dos Campeonatos (`track_championship_arena`):** Pista larga com múltiplas linhas de ultrapassagem, projetada especificamente para acomodar o grid de 8 carrinhos disputando as Copas Oficiais.

### 6.4 Os 8 Desafios Oficiais V1
- **3 Duelos de Rua (1v1):** Lucas da Esquina (Classe C), Marina do Porto (Classe B) e Kaio da Praça (Classe A).
- **3 Mestres do Bar Rota 88 (1v1):** Veterano da C (`rival_bar_class_c`), Campeão da B (`rival_bar_class_b`) e Lenda da A (`rival_bar_class_a`).
- **2 Campeonatos Oficiais (8 carros, 3 voltas eliminatórias):**
  - **Copa da Praça (Classe B):** Concede prêmio elevado em moedas e o Troféu Dourado da Praça para a estante.
  - **Copa dos Campeões (Classe A):** A competição máxima da cidade, coroando o melhor colecionador e estrategista com o Troféu Supremo de Campeão.

---

## 7. INTERFACE DE USUÁRIO, CELULAR, MOCHILA E MAPA

A interface durante o modo de exploração é regida por uma estética retrô moderna com arte pixelizada em 9-patch e tons quentes contrastados com tecnologia digital:

### 7.1 HUD Minimalista de Exploração
- **Canto Superior Esquerdo:** Minimapa circular/quadrado mostrando o quarteirão atual, seta do jogador, orientação para o Norte e relógio digital (`HH:MM`).
- **Canto Superior Direito:** Painel com o saldo de moedas em tempo real.
- **Centro da Tela:** Visor completamente desimpedido para imersão total em primeira pessoa.
- **Centro Inferior Contextual:** Prompt inteligente `[E] Interagir` que surge apenas quando o jogador se aproxima de um ponto de interesse (portas, lojas, NPCs, scanner, PCs).
- **Canto Inferior Direito:** Visualização rápida do topo do celular com atalhos de acesso à Mochila (`[Tab]`) e ao Celular (`[P]`).

### 7.2 Celular Inteligente do Protagonista (`[P]` ou `[J]`)
Uma interface de smartphone diegética que se eleva com animação de mola fluida:
- **Barra de Notificação Superior:** Rede "PSR", sinal Wi-Fi, relógio e bateria em 100%.
- **Cartão de Agenda em Destaque:** Exibe a próxima corrida ou evento programado na cidade.
- **Grade de 6 Aplicativos Oficiais:**
  1. **Contatos:** Lista de NPCs, amigos e rivais conhecidos com opção de marcar no mapa.
  2. **Configurações:** Ajuste em tempo real de áudio, sensibilidade de mira, tela cheia e opções de renderização.
  3. **Missões (`[J]`):** Registro das metas ativas da carreira e objetivos secundários de coleção.
  4. **Mensagens:** Caixa de entrada com notícias das vitórias e badge numérico dinâmico que some quando lido.
  5. **Banco:** Extrato financeiro da sessão, histórico de gastos em pacotes e ganhos em corridas.
  6. **Coleção:** Álbum digital com status de desbloqueio de todos os 12 carros e 6 cartas com botão para inspeção 3D interativa.

### 7.3 Mochila Ilimitada (`[Tab]`)
Inventário limpo e sem limitações artificiais de peso. Organizado por abas temáticas (*Todos, Carrinhos Físicos, Cartas Táticas, Pacotes Fechados*), permitindo busca textual por nome e abertura direta de pacotes estocados.

### 7.4 Mapa da Cidade Ampliado (`[M]` ou `[G]`)
Tela cartográfica independente da planta urbana V3 com zoom contínuo, deslocamento livre por arraste do mouse e visualização de todos os ícones de pontos de interesse e rivais.

---

## 8. MENU PRINCIPAL DEFINITIVO

Implementado no marco final com padrão comercial completo em `scenes/ui/main_menu.tscn` e scripts auxiliares modulares:

### 8.1 Direção de Arte e Layout
- **Composição Lateral Esquerda:** Logo oficial oficializado do *Pack Shift Rivals* no topo esquerdo, seguido pela coluna vertical de 5 botões principais, deixando o lado direito livre para a visualização do cenário.
- **Paleta Automobilística Retrô:** Tons de marrom escuro com bordas douradas pixeladas, realces vermelhos para confirmações de ação e textura clássica quadriculada.

### 8.2 Arquitetura Híbrida 2.5D / 3D
- **Fundo em Vídeo Contínuo (`assets/video/main_menu_bg.ogv`):** Loop contínuo e silencioso do Rivals Café animando iluminação ambiente e detalhes visuais via `VideoStreamPlayer` nativo da Godot, com fallback automático em imagem de alta resolução limpa (`track_clean_plate.jpg`).
- **Corrida Miniatura 3D em Tempo Real (`miniature_race_3d.tscn` / `miniature_race_controller.gd`):**
  - Trajetória em circuito oval simples e contínuo, sem pontes ou bifurcações.
  - Dois veículos em cena: **Carro Vermelho** e **Carro Azul**, circulando na mesma direção.
  - Sequência de ultrapassagem totalmente determinística controlada por física da Godot:
    1. Carro azul lidera na tangência ideal da pista.
    2. Carro vermelho aproxima-se pelo vácuo na reta.
    3. Carro vermelho aciona a habilidade de congelamento (debuff de gelo).
    4. Carro azul sofre perda imediata de velocidade.
    5. Carro vermelho ativa seu nitro (partículas e aumento de torque).
    6. Carro vermelho ultrapassa o azul de forma fluida e assume a liderança.
    7. Carro azul descongela, recupera tração e o ciclo de disputa recomeça continuamente.

### 8.3 O Componente `RivalsButton` (`scenes/ui/rivals_button.tscn`)
Botão inteligente e altamente responsivo com estados visuais e sonoros independentes:
- **Normal:** Fundo marrom escuro estilizado, bordas douradas e texto creme acolhedor.
- **Hover (Passar o Mouse / Foco por Teclado):**
  - Uma bandeirinha quadriculada (`HoverFlag`) desliza suavemente da esquerda para a direita (120-180 ms) e posiciona-se ao lado do botão com leve ondulação.
  - O botão recebe um aumento sutil de luminosidade.
  - Reproduz um clique mecânico suave e satisfatório (`sfx_button_hover`).
  - Não executa transição nem altera a cor base do botão.
- **Confirmação (Clique / Enter / Espaço):**
  - Executa uma transição de bandeira quadriculada animada (`CheckeredWipe`) via shader canvas dedicado, percorrendo o botão da esquerda para a direita (280-380 ms).
  - A passagem da bandeira revela o estado vermelho vibrante de confirmação sob a moldura.
  - O botão aplica uma microcontração elástica de escala (`0.96x`) seguida de recuperação suave (`1.0x`).
  - Reproduz o som de confirmação com timbre de engate de marcha automobilística (`sfx_button_confirm`).
  - Bloqueia cliques múltiplos simultâneos e cancela corretamente quaisquer animações de botões vizinhos.

### 8.4 Painéis Integrados e Funcionalidades
1. **Continuar:** Carrega o save ativo em `user://save_v1.json`. Permanece desabilitado visualmente com tooltip caso não haja arquivo de progresso salvo.
2. **Novo Jogo:** Inicia nova jornada. Caso já exista um save salvo, abre uma janela modal elegante (`confirmation_modal.tscn`) pedindo confirmação para não sobrescrever o progresso anterior acidentalmente.
3. **Configurações (`settings_menu.tscn`):**
   - **Áudio:** Sliders independentes com persistência imediata para *Geral*, *Música*, *Efeitos (SFX)* e *Ambiente*.
   - **Vídeo / Exibição:** Seleção de modo de janela (*Tela Cheia Exclusiva*, *Janela Sem Bordas*, *Modo Janela*).
   - **Resolução de Tela:** Presets de 720p (1280×720), 1080p (1920×1080), 1440p (2560×1440) até 4K (3840×2160) com redimensionamento de viewport em tempo real.
   - **Controles:** Visualização e mapeamento completo das teclas da Cidade e da Corrida.
4. **Créditos (`credits_menu.tscn`):** Painel rolante ou paginado com tipografia retrô reverenciando a equipe de criação, motores (Godot, Blender) e os pacotes de áudio/assets livres auditados.
5. **Sair:** Modal de confirmação seguro antes de encerrar o processo no Windows.

### 8.5 Transições de Tela (`MenuTransitionOverlay`)
Após a confirmação de qualquer botão que direcione para outra tela, uma faixa quadriculada estilizada cruza a tela em movimento cinemático acelerado, mascarando o carregamento dos recursos sem interrupções abruptas.

---

## 9. ARQUITETURA TÉCNICA, PERSISTÊNCIA E ÁUDIO

### 9.1 Padrões de Código e Diretrizes
- **Linguagem:** 100% GDScript estritamente tipado (`:=`, `: Type`, `-> ReturnType`). Proibido o uso de variantes não tipadas em sistemas centrais.
- **Nomenclatura:** Arquivos em `snake_case.gd`, classes em `PascalCase`, constantes em `UPPER_SNAKE_CASE` e nós na árvore de cenas em `PascalCase`.
- **Prevenção de Abstrações Prematuras:** Módulos e pastas são criados estritamente sob demanda dos marcos de entrega.

### 9.2 Autoloads Globais do Projeto
- `GameState` (`scripts/core/game_state.gd`): Ponto único de estado do perfil, inventário, moedas, lista de carros escaneados, histórico de campeonatos e orquestração de transição entre cenas.
- `AudioManager` (`scripts/core/audio_manager.gd`): Roteamento de áudios em 4 barramentos principais (`Master`, `Music`, `SFX`, `Ambience`). Suporta pitch dinâmico de motores (`engine.ogg`), derrapagens e efeitos sintetizados procedurais.
- `SettingsService` (`scripts/core/settings_service.gd`): Persistência de preferências de hardware do usuário em `user://settings_v1.json`.
- `SaveService` (`scripts/core/save_service.gd`): Motor de persistência do progresso do jogador.

### 9.3 Sistema de Salvamento Atômico e Blindado
Para garantir que travamentos ou desligamentos repentinos do PC nunca corrompam o save do jogador:
1. Os dados são serializados em formato JSON estruturado.
2. A escrita é feita inicialmente em um arquivo temporário `user://save_v1.json.tmp`.
3. O arquivo anterior consolidado é renomeado para `user://save_v1.json.bak`.
4. O arquivo `.tmp` é promovido atomicamente para `user://save_v1.json`.
5. Em caso de falha de leitura, o sistema restaura o `.bak` automaticamente de forma transparente.
6. As transações financeiras e corridas concluídas utilizam IDs únicos idempotentes (`completed_race_ids`), impedindo clonagem ou perda de recompensas.

---

## 10. CONTROLES DO JOGO

### 10.1 Modo Exploração da Cidade (1ª Pessoa)
| Entrada (Teclado / Mouse) | Ação Realizada |
|---|---|
| `W`, `A`, `S`, `D` / Setas | Movimentação do personagem |
| `Shift Esquerdo` | Corrida (ativa FOV estendido e vinheta cinética) |
| `Espaço` | Pulo com impacto suave de aterrissagem |
| `Movimento do Mouse` | Rotação da câmera / controle do olhar |
| `E` | Interagir com objetos, portas, lojas, PCs e personagens |
| `P` ou clique no rodapé do celular | Abrir / fechar o Celular (Home) |
| `J` | Abrir diretamente a tela de Missões no celular |
| `Tab` ou `I` | Abrir / fechar a Mochila (Inventário) |
| `M` ou `G` | Abrir / fechar o Mapa ampliado da cidade |
| `N` | Avançar manualmente a fase do ciclo Dia/Noite |
| `Esc` | Voltar um nível na interface -> Fechar tela -> Abrir Pausa |

### 10.2 Modo Corrida (Câmera Isométrica / Dinâmica de Transmissão)
| Entrada (Teclado / Mouse) | Ação Realizada |
|---|---|
| `1` / `2` / `3` | Acionar a Carta Tática do respectivo slot equipado |
| `T` | Alternar alvo tático no grid dos Campeonatos de 8 carros |
| `C` | Travar / destravar foco da câmera no seu veículo |
| `V` | Alternar ângulos de câmera (Isométrica, Aérea, Pára-choque) |
| `Roda do Mouse (Scroll)` | Zoom de aproximação e afastamento da pista |
| `Esc` | Pausar a corrida (congela a física determinística e impede perda de cartas) |

---

## 11. REGISTRO HISTÓRICO DE DECISÕES APROVADAS

Consolidação oficial de todas as decisões homologadas pelo criador do projeto (conforme registrado formalmente em `docs/DECISOES.md`):

1. **Plataforma e Modelo de Distribuição:** Jogo voltado exclusivamente para PC, single-player e 100% offline. Zero suporte a multiplayer online, microtransações ou dependências de nuvem na V1.
2. **Propriedade Intelectual e Design:** Proibição irrestrita de uso de nomes, emblemas, marcas ou linhas protegidas de montadoras reais. Todos os veículos possuem identidade fictícia original em 5 silhuetas autorais.
3. **Escaneamento Físico-Digital Obrigatório:** Um carrinho obtido em pacote só pode competir após ser colocado fisicamente na mesa do scanner 3D da garagem e digitalizado pelo PC.
4. **Proteção de Cartas não Utilizadas:** Cartas equipadas que não forem disparadas na prova retornam automaticamente ao inventário ao fim da corrida.
5. **Simulação Determinística Desacoplada:** O motor de corrida roda estritamente a 60 Hz lógicos em ponto fixo, garantindo justiça absoluta independente da máquina do jogador.
6. **Fidelidade da Interface Retrô:** Adoção de elementos visuais inspirados no automobilismo clássico (pixel art, marrom escuro, molduras douradas e destaque vermelho de confirmação), recusando estéticas minimalistas genéricas ou futuristas frias.
7. **Vídeo de Fundo do Menu sem Áudio Integrado:** O vídeo de fundo deve ser reproduzido sem trilha incorporada, deixando o controle sonoro inteiramente sob a batuta do `AudioManager` da Godot.

---

## 12. QUALIDADE, SUÍTE DE TESTES E EXECUTÁVEL

### 12.1 Suíte de Testes Automatizados Headless
Todas as suítes rodam diretamente pela CLI da Godot (`godot --headless --path . -s <script>`) e cobrem os requisitos sem falsos positivos:
- `tests/unit/test_race_simulation.gd`: 13 testes cobrindo determinismo matemático em 30, 60 e 144 FPS, aplicação de cartas, limites de pista e física de colisão.
- `tests/unit/test_m2_systems.gd`: 6 testes validando catálogo, obrigatoriedade de scanner, regras de duplicata em pacotes e consistência do save.
- `tests/unit/test_m4_m5_championship_and_polish.gd`: 6 testes cobrindo chaveamento de 8 competidores, mecânica do Impulso Final, pausa segura e catálogos das lojas.
- `tests/unit/test_casa_principal.gd`: Validação física de materiais, detecção de colisões na escada, estante de 24 slots e iluminação.
- `tests/unit/test_hud_and_phone.gd`: 32 testes unitários garantindo comportamento de teclas de atalho, persistência de dados no celular e isolamento de controles.
- `tests/unit/test_main_menu.gd`: Mais de 18.000 verificações de estado garantindo o ciclo de vida completo do menu principal (estados de botão, vídeo em loop, miniatura 3D, áudio e transições).

### 12.2 Build Comercial Standalone (Windows 64-bit)
- Localização: `exports/PackShiftRivals.exe` acompanhado de `exports/PackShiftRivals.pck`.
- Compilado com perfil de exportação validado sob Godot 4.7.2 Forward+, testado e aprovado em resolução nativa Full HD e 4K em placas dedicadas.

---

## 13. ESCOPO CONGELADO (FORA DA V1) E PRÓXIMOS PASSOS

### 13.1 Funcionalidades Fora do Escopo V1 (P3 Congelado)
As seguintes características estão explicitamente **vetadas** da V1 para manter o foco e a excelência da entrega:
- Modo multiplayer online ou cooperativo local em tela dividida.
- Ranking online, tabelas de líderes remotas e pareamento de MMR.
- Troca de carrinhos ou cartas entre jogadores (trading).
- Versões para plataformas móveis (Android/iOS) ou adaptação para o ambiente Roblox.
- Cidades gigantescas em mundo aberto ou sistemas de trânsito procedurais infinitos.

### 13.2 Próximos Passos Prioritários
1. **Refinamento do Rivals Café:** Conclusão da integração estética de interiores entre a cena isolada `rivals_cafe.tscn` e o restante do mundo da cidade.
2. **Animações de NPCs Adicionais:** Expandir os ciclos de animação dos personagens do Bar Rota 88 e dos três rivais de calçada.
3. **Merge de Branch e Polish de Lançamento:** Unificar a branch ativa de desenvolvimento na `main`, realizar baterias de playtest com jogadores externos e preparar o pacote para publicação nas lojas de PC (Steam / itch.io).

---

## 14. PROTOCOLO DO VAULT PARA AGENTES DE IA

> [!IMPORTANT]
> **REGRA DE OURO PARA AGENTES (CLAUDE CODE, CODEX, ANTIGRAVITY E OUTROS):**
> Toda vez que uma tarefa, ticket ou alteração estrutural for concluída neste repositório:
> 1. O agente deve revisar este arquivo `vault/vault.md`.
> 2. Qualquer novo sistema implementado, nova cena criada, novo teste aprovado ou nova decisão validada pelo criador DEVE ser incorporada nas seções pertinentes deste documento.
> 3. O cabeçalho, status e data de atualização devem ser refletidos com precisão.
> 4. Nunca deixe `vault/vault.md` defasado em relação ao código real da engine.

---
*Fim do documento mestre. Pack Shift Rivals — Mantido e versionado com carinho pela equipe e agentes.*
