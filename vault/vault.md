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
1. **Loja 1 — MiniBox Clássica / Rivals Café (`shop_minibox`):** Fachada amarela vibrante, vitrines acessíveis e **Atendente MiniBox / Rivals Café 3D PBR 2K** (`assets/models/npcs/npc_minibox.glb`, `4,51 MB`, malha esculpida otimizada para 65,4k triângulos, texturas 2K Albedo/ORM/Normal em glTF 2.0 WebP, rig `MiniBox_Rig` com skinning topológico por flood-fill e animações `Idle_A` + `Interact` integradas no balcão). Especializada em pacotes introdutórios de miniaturas (Classes C e B) e cartas de custo acessível.
2. **Loja 2 — Garagem Turbo Pro (`shop_garagem`):** Estética técnica com tons de azul e cinza industrial, **Atendente Turbo Pro 3D PBR 2K** (`assets/models/npcs/npc_garagem.glb`, `4,90 MB`, malha esculpida otimizada para 46,7k triângulos, texturas 2K Albedo/ORM/Normal em glTF 2.0 WebP, rig `TurboPro_Rig` com skinning topológico por flood-fill e animações `Idle_A` + `Interact` integradas no balcão), e foco em pacotes de miniaturas das Classes B e A e cartas de nível avançado.
3. **Loja 3 — Boutique Colecionador (`shop_boutique`):** Decoração luxuosa em roxo e dourado, vitrines aveludadas, **Treinador Rivals 3D PBR 2K** (`assets/models/npcs/npc_boutique.glb`, malha esculpida otimizada para 41,5k triângulos, texturas 2K Albedo/ORM/Normal em glTF 2.0 WebP, rig `Treinador_Rig` com skinning topológico por flood-fill e animações `Idle_A` + `Interact` integradas no balcão) e venda do **Cofre Raro+ Garantido** (miniaturas de qualquer classe).

**Direção de Arte dos NPCs (Prototipagem Low-Poly Facetado Hero — 29/11/2026):**
- A vendedora da **Garagem Turbo Pro** (`assets/models/npcs/npc_garagem.glb`) foi evoluída como protótipo-piloto hero da nova direção de arte **Low-Poly Facetado (`flat shading`)**:
  - **Sombreamento Estilizado Assado (`COLOR_0` + AO BVH):** 20 raios hemisféricos por polígono via `BVHTree` somados a luz-chave 3/4 quente/fria, sombra projetada do queixo no pescoço, blush pêssego nas maçãs do rosto e profundidade nas dobras de roupa e camadas de cabelo — ativado automaticamente na importação da Godot via `scripts/import/npc_vcol_post_import.gd` (`vertex_color_use_as_albedo = true`).
  - **Rosto & Cabelo Hero:** cabeça feminina esculpida de 12 faces, olhos amendoados com pálpebra, delineado contínuo gatinho, íris âmbar em dois tons e brilho duplo, sobrancelhas arqueadas contínuas, sorriso confiante com arco de cupido, óculos cat-eye/hexagonal translúcidos, argolas douradas e cabelo cacheado em 3 camadas de mechas largas em 5 tons (expresso, castanho, cobre-caramelo, mel e dourado).
  - **Uniforme & Acessórios:** textura 1024×1024 da polo Turbo Pro (emblema quadriculado no peito, costuras sutis, faixa creme, painéis vermelhos laterais), gola polo dobrada sem clipping, crachá detalhado com chevron e xadrez, relógio esportivo no pulso esquerdo, braços contínuos, calça cargo com botões metálicos nos bolsos e tênis esportivo em camadas.
- Após aprovação visual em jogo na Loja 2, a mesma linguagem **Low-Poly Facetado Hero** (incluindo o pós-importador `npc_vcol_post_import.gd`) será replicada ao Treinador Rivals (`npc_boutique.glb`), ao vendedor do Rivals Café (`npc_minibox.glb`) e aos demais NPCs da cidade.
- **Treinador Rivals Integrado no Jogo (29/11/2026):** a malha 3D esculpida e texturizada em PBR 2K (`Albedo`, `ORM` nativo glTF 2.0 e `Normal` high-to-low) foi escalada para `1,78 m`, rigada (`Treinador_Rig`) com animações `Idle_A` (loop de 8s) e `Interact` (aceno frontal de boas-vindas) e integrada oficialmente como `assets/models/npcs/npc_boutique.glb` (`3,94 MB`) atrás do balcão da **Loja 3 — Boutique Colecionador**, validada em renderização real Vulkan (Godot `4.7.2` Forward+) e com 32/32 testes de regressão da cidade/HUD aprovados.
- **Atendente Garagem Turbo Pro Integrada no Jogo (29/11/2026):** a malha 3D esculpida (`female racer 3d model.glb`) foi otimizada para `46,7k` triângulos com UV 2K limpa, texturizada em PBR estilizado 2K (cachos em 3 tons cobre-caramelo-mel, óculos champanhe translúcidos com olhos e delineado nítidos, argolas metálicas douradas, polo vermelha/creme/carvão com painéis laterais e crachá com carrinho branco + xadrez, pulseiras, fivela prateada, calça cargo e tênis), escalada para `1,77 m`, rigada (`TurboPro_Rig` com flood-fill simétrico nos braços `L=1277/R=1270` e isolamento dos cachos) com animações `Idle_A` e `Interact` e integrada oficialmente como `assets/models/npcs/npc_garagem.glb` (`4,90 MB`) atrás do balcão da **Loja 2 — Garagem Turbo Pro**, validada ao vivo em Vulkan (Godot `4.7.2` Forward+).
- **Atendente MiniBox / Rivals Café Integrado no Jogo (30/11/2026):** completando o trio oficial dos 3 lojistas em PBR 2K, a malha 3D esculpida (`801720ae-bcde-4c82-b08f-98df9a9c5110.glb`, 233k tris originais) foi otimizada suavemente para `65,4k` triângulos com UV 2K sem sobreposição, texturizada em PBR estilizado 2K (cabelo carvão espetado com a assinatura **mecha branca** frontal, rosto amigável com brilho duplo nos olhos, sobrecamisa color-block amarelo-mostarda e azul-petróleo com gola, punhos, barra vertical amarela e emblema alado MiniBox no peito esquerdo, camiseta creme interna, cordão com crachá exibindo duas mini cartas colecionáveis amarela e roxa, cinto com fivela prateada escovada e chaveiro metálico no passador direito, munhequeira taupe no pulso direito e relógio esportivo no esquerdo, calça cargo oliva-marrom e tênis retrô amarelo/creme/azul-petróleo), escalada para `1,74 m`, rigada (`MiniBox_Rig`, flood-fill simétrico `L=3761/R=3558` com `backface_culling` ativo) com animações `Idle_A` (8s) e `Interact` (1,6s, aceno amigável) e integrada oficialmente como `assets/models/npcs/npc_minibox.glb` (`4,51 MB`, `gltf/embedded_image_handling=1`) atrás do balcão da **Loja 1 — MiniBox Clássica / Rivals Café**, validada ao vivo em Vulkan (Godot `4.7.2` Forward+) e com 32/32 testes de regressão da cidade/HUD aprovados.
- **Prévia em avaliação (29/11/2026), não usada no jogo:** `assets/blender/build_npc_garagem_ref.py` refaz a vendedora da Turbo Pro a partir da prancha de referência do criador (pose em A, cachos em zigue-zague, rig `TurboProRig` com `Idle_A` e `Interact` reajustadas). Saída em `exports/previews/vendedora_ref/` (pasta ignorada pelo Git e pela importação da Godot). Verificada apenas em renders do Blender 5.3; ainda não testada na Godot. `npc_garagem.glb` permanece inalterado.
- **Vendedora a partir de malha Tripo (29/11/2026, em avaliação):** `assets/blender/vendedora_tripo_head.py` aproveita a malha base enviada pelo criador (gerada no Tripo, sem textura nem UV; licença/plano ainda não confirmados) e corrige só a cabeça: rosto novo em alta densidade, óculos e argolas separados e mechas frontais. Saída de teste em `exports/previews/vendedora_ref/cabeca_teste.glb`, com cores provisórias por vértice. Pendentes após aprovação: redução de polígonos, UV, texturas PBR, rig, animações e teste na Godot. Não usada no jogo.
- O PDF `Pack_Shift_Rivals_NPCs.pdf` mantém o registro das pranchas ortográficas anteriores dos três lojistas.
- A prancha `Treinador_Rivals_Novo_Modelo.png` registra o GLB PBR atualmente em uso na Loja 3, com vistas de frente, três quartos, perfil e costas, detalhe do rosto e captura do balcão na Godot 4.7.2 Forward+.
- A prancha `Vendedor_MiniBox_Loja_1.png` registra o modelo `npc_minibox.glb` em quatro ângulos, com detalhe do rosto e captura no balcão da Rivals Café na Godot 4.7.2 Forward+.

> **Loja 2 — Garagem Turbo Pro nova (01/12/2026):** refeita a partir das 15 pranchas aprovadas do criador (`exports/previews/loja2_turbo_pro/referencias/Garagem_Turbo_Pro_Referencias_Aprovadas.pdf`). Script `assets/blender/gerar_loja2_turbo_pro.py` (mesma base da Loja 3; roda sobre `PackShiftRivals_Cidade_V3.blend`, salva `PackShiftRivals_Loja2_TurboPro.blend`, exporta `assets/models/city/loja2_turbo_pro.glb`, 10 malhas, ~60 mil triângulos). Prédio 20 × 16 × 10 m no lote antigo (frente para a rua X = -40). Fachada grafite com letreiro inclinado roxo "GARAGEM TURBO PRO", painel alto do logo R, faixas "///" amarelas, coluna inclinada e marquise com LED roxo, janelas quentes com persiana, floreiras e balizadores; lateral norte de serviço (porta de enrolar com R, porta, setas, rack de pneus, armário roxo); lateral sul com faixas e porta xadrez; cobertura com condensadoras e dutos. Interior: pódio redondo com LED amarelo, corda dourada e carro roxo com faixas amarelas; treliça amarela, flâmulas xadrez, neon roxo no teto, pendentes; estantes de pneus, rodas, capacetes e frascos; balcão com R e zigue-zague amarelo, cadeira gamer, neon engrenagem/pistão; área de espera com sofás e mesa com LED; vitrine de peças. Na Godot: `scripts/city/city_v3_turbo_pro.gd` (`CityV3TurboPro`) cuida de materiais, luzes (pendentes, neon roxo, acentos amarelos, destaque do pódio, spots das estantes), sonda de reflexo, SSR só com o jogador dentro e fachada que acende à noite. `city_hub_v3_controller.gd` oculta `Sector_06_TurboPro`, move vendedora e ponto de compra para `NPC_LJ2`/`INTERACT_LJ2`, GPS em `PORTA_LJ2`, e a decoração antiga da Turbo Pro só roda sem o modelo novo. Pendente: carro do pódio é provisório (modelado por script); ainda não testada andando no jogo.

### 3.3 Bar Rota 88
**Pranchas de referência do Bar e da Loja 3.** `Bar_Rota_88.png` e `Boutique_Colecionador_Loja_3.png` trazem as capturas e cotas de cada prédio em arquivos separados. As mesmas vistas estão reunidas em `Bar_Rota_88_e_Boutique_Colecionador.png`, com fachada, vista superior, laterais oblíquas e interiores capturados na Godot 4.7.2 Forward+. Pela geometria do projeto, o corpo do Bar mede 18 × 15 × 6,90 m e o da Boutique mede 20 × 16 × 10,00 m (largura × profundidade × altura). Até o topo da casa de máquinas, as alturas são 8,60 m e 11,70 m, respectivamente.

**Prancha da Loja 2 — Garagem Turbo Pro (30/11/2026).** `Garagem_Turbo_Pro_Loja_2.png` reúne cinco capturas da Cidade V3 na Godot 4.7.2 Forward+ (fachada, topo, três quartos, lateral e interior). O corpo mede 20 × 16 × 10,00 m (largura × profundidade × altura), com 11,70 m até o topo da casa de máquinas. A prancha foi entregue em uma página privada do criador e salva em Downloads.

Ponto de encontro noturno da comunidade de corredores:
- Terraço externo com mesas bistrô sob toldo vermelho e letreiro neon estilizado.
- Salão interno aconchegante com uma mesa ocupada por **3 Rivais Progressivos** (Classe C, B e A), prontos para duelos diretos.

### 3.4 Praça Central & Palco Rivals Cup
O coração cívico e esportivo da cidade:
- Fonte decorativa circular cercada por cerejeiras floridas.
- Pedestal central giratório exibindo o modelo dourado do atual carro campeão.
- Ponto de inscrição para os **2 Campeonatos Oficiais de 8 Competidores** com arquibancadas decorativas e público em festa.

> **Praça V4 — no jogo (29/11/2026, layout aprovado; ver `DECISOES.md`):** gerada por `assets/blender/gerar_praca_v4_maquete.py` (roda sobre `PackShiftRivals_Cidade_V3.blend`, salva `PackShiftRivals_Praca_V4_maquete.blend` e exporta `assets/models/city/praca_v4.glb`, 11 malhas por área, ~63 mil triângulos, marcadores `PONTO_CAMPEONATO_V4`, `NPC_PRACA_V4`, `RIVAL_PRACA_1..3`, `PEDESTAL_RIVAL_PRACA_1..3`). `city_hub_v3_controller.gd` carrega o GLB quando ele existe: oculta `Sector_03_Praca`, recorta o poste da calçada no eixo da entrada sul, aplica colisão trimesh e acabamento leve (ruído fino só em pisos e gramado), move o ponto do campeonato para a frente do palco (norte), coloca Lucas, Marina e Kaio nas 3 bases com o carro de cada um girando no pedestal e ajusta o GPS. A decoração antiga da praça criada por código foi isolada em `_build_legacy_plaza_decor()` (só roda sem a V4) e `CityV3LivingProps.skip_plaza_lot` evita props avulsos dentro do lote. Paleta da praça quente (verdes escuros, creme, terracota). **Luz da cidade mais quente** em `day_night_sky_controller.gd` (ambiente creme em vez de lilás, sol mais dourado, névoa de fim de tarde, contraste 1.0). Pendente: props e postes definitivos, telão com conteúdo, carrinhos animados nas pistas, regras da rotação de rivais.

> **Iluminação cozy da cidade (29/11/2026):** `day_night_sky_controller.gd` ganhou filtro de cor quente (LUT 1D em `adjustment_color_correction`), neblina volumétrica leve (mais densa de manhã e no pôr do sol, feixes de sol entre prédios e árvores) e **raios de sol em tela** (`SunShaftsPost`: pós-processo que lê a profundidade, só aparece quando o jogador olha para o sol, e some quando prédios, copas ou nuvens o cobrem). Sol do céu maior (disco ~5°, coroa quente e halo largo) e mais forte (sol até 1.1; brilho em tela maior). APIs novas: `register_mood_light()` e `register_mood_fog()` (energia/densidade acompanham o anoitecer). A Praça V4 cria 4 refletores no palco (acesos de dia, fortes à noite) com neblina local, e 12 cones de luz nos postes que acendem ao anoitecer (marcadores `LUZ_PALCO_n`, `LUZ_POSTE_nn`, `ALVO_LUZ_PALCO` no GLB). Limitações: à noite os feixes do palco aparecem como brilho difuso, não como cones nítidos; o halo do luar ficou grande; não testado em PC mais fraco (neblina volumétrica pesa).

> **Bar Rota 88 V2 (30/11/2026):** refeito a partir das pranchas do criador (`exports/previews/bar_rota88/referencias/`). Script `assets/blender/gerar_bar_rota88_v2.py` (roda sobre `PackShiftRivals_Cidade_V3.blend`, salva `PackShiftRivals_Bar_Rota88_V2.blend`, exporta `assets/models/city/bar_rota88_v2.glb`, 8 malhas, ~80 mil triângulos). Interior **26 × 22 m** (antes 18 × 15): prédio de x 47,5 a 74,1 (encosta no Hotel Rota e avança 1,2 m sobre a calçada oeste) e frente 4 m mais perto da avenida (z 53,2). Fachada de tijolo com toldos listrados vinho/creme, letreiro neon "BAR ROTA 88" com bandeiras quadriculadas, lanternas, floreiras, hera, varal de luz, mesinhas e bancos na calçada, cavalete "DESAFIOS HOJE", mural lateral. Salão: balcão em L com chope, garrafas e caixa; mesa central de pista com looping e banquetas; 4 mesas estofadas com pistinhas (Classes C e B); mesa da Lenda (Classe A) com vitrine; troféus, lousa de ranking, neon ROTA 88, pendentes vermelhos, vigas e varais. Na Godot (`_build_bar_v2`): oculta `Sector_08_BarRota88`, recorta a árvore da calçada em frente à porta, colisão trimesh, luzes do salão/pendentes/neon e lanternas que acendem à noite; desafiantes nos marcadores `RIVAL_BAR_V2_1..3`, [E] no balcão (`INTERACT_BAR_V2`), GPS em `PORTA_BAR_V2`; decoração antiga do terraço só roda sem o V2; `CityV3LivingProps.skip_rects` evita props avulsos na área do bar. Pendente: carrinhos parados (sem animação), motocicleta da prancha não feita, sem barman.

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
- **Proteção contra Frustração (Bônus de Duplicatas):** Caso o jogador tire um modelo de carrinho que já possui fisicamente, a duplicata é acumulada na coleção (`×2`, `×3`...) e concede um bônus imediato de `+25` moedas (`DUPLICATE_CAR_BONUS_COINS` em `pack_service.gd`).

### 4.2 Catálogo dos 5 Booster Packs Oficiais
Valores conferidos em `data/packs/*.tres` (em caso de divergência, os arquivos de dados são a referência).

| ID do Pacote | Nome na Loja | Localização | Custo | Conteúdo | Pesos por Raridade (Comum / Incomum / Raro / Épico / Lendário) |
|---|---|---|---|---|---|
| `pack_cars_basic` | Pacote de Miniaturas Série 1 | MiniBox Clássica | 90 M | 1 Carrinho (Classes C e B) | 50 / 27 / 15 / 8 / — |
| `pack_cards_basic` | Pacote de Cartas Táticas | MiniBox Clássica | 60 M | 3 Cartas Táticas | 52 / 28 / 14 / 6 / — |
| `pack_cars_turbo` | Pacote Garagem Pro (Classes B & A) | Garagem Turbo Pro | 180 M | 1 Carrinho (Classes B e A) | 20 / 30 / 26 / 18 / 6 |
| `pack_cards_pro` | Caixa Tática Avançada (4 Cartas) | Garagem Turbo Pro | 110 M | 4 Cartas Táticas | 25 / 30 / 25 / 20 / — |
| `pack_collector_special` | Cofre do Colecionador (Raro+ Garantido) | Boutique Colecionador | 280 M | 1 Carrinho Raro, Épico ou Lendário (qualquer classe) | — / — / 52 / 32 / 16 |

---

## 5. ROSTER DE CARRINHOS E CARTAS TÁTICAS V1

### 5.1 Os 12 Carrinhos Originais (`data/cars/*.tres`)
O jogo apresenta 12 modelos totalmente autorais, sem qualquer cópia de marcas protegidas, projetados em 5 silhuetas estéticas distintas (*Compact, Rally Hatch, Sport Coupe, Supercar, Hypercar*) divididos em 3 classes de desempenho:

Valores conferidos em `data/cars/*.tres`. Atributos na ordem: velocidade máxima / aceleração / handling.

| ID do Carro | Nome de Exibição | Classe | Silhueta Base | Raridade Visual | Vel. / Acel. / Handling |
|---|---|---|---|---|---|
| `car_breeze_c1` | Breeze C1 | C | Compact | Comum | 64 / 66 / 68 |
| `car_kitsune_kei` | Kitsune Kei Edição Especial | C | Compact | Raro | 63 / 71 / 84 |
| `car_pebble_rally` | Pebble Rally | C | Rally Hatch | Incomum | 61 / 76 / 74 |
| `car_vento_gt` | Vento GT | B | Sport Coupe | Comum | 78 / 64 / 66 |
| `car_kuro_s2` | Kuro Street S2 | B | Sport Coupe | Incomum | 74 / 78 / 74 |
| `car_apex_rs` | Apex RS | B | Rally Hatch | Comum | 70 / 76 / 84 |
| `car_sirocco_gt` | Sirocco GT | B | Supercar | Raro | 73 / 71 / 88 |
| `car_solaris_v8` | Solaris V8 Edição Ouro | B | Supercar | Épico | 81 / 68 / 76 |
| `car_tempesta_strada` | Tempesta Strada | A | Supercar | Incomum | 88 / 78 / 76 |
| `car_valkyrie_aero` | Valkyrie Aero | A | Hypercar | Raro | 84 / 83 / 93 |
| `car_aether_hyper` | Aether Hyper | A | Hypercar | Épico | 91 / 88 / 82 |
| `car_nova_specter` | Nova Specter 01 | A | Hypercar | Lendário | 90 / 86 / 90 |

Um perfil novo começa com `car_vento_gt` e `car_breeze_c1`, ambos aguardando scan (`player_profile.gd`).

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
- **3 Duelos de Rua (1v1), todos com teto Classe B:** Lucas da Esquina (`rival_corner_01`, 120 M), Marina do Porto (`rival_port_02`, 140 M) e Kaio da Praça (`rival_tech_03`, 155 M).
- **3 Rivais do Bar Rota 88 (1v1):** Duda do Bar (`rival_bar_class_c`, Classe C, 95 M), Renan Noturno (`rival_bar_class_b`, Classe B, 165 M) e Valentina Aero (`rival_bar_class_a`, Classe A, 230 M).
- **2 Campeonatos Oficiais (8 carros, 3 voltas):**
  - **Campeonato da Praça** (`championship_plaza_b`, Classe B): prêmio de 320 M e troféu permanente para a estante.
  - **Copa dos Campeões** (`championship_plaza_a`, Classe A): a competição máxima da cidade, com prêmio de 480 M e troféu permanente.

Os valores entre parênteses são o prêmio por vitória (`win_reward` em `data/challenges/*.tres`).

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
- `tests/unit/test_rivals_cafe.gd`: Suíte do Rivals Café (contagem de verificações ainda não documentada).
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

> **Cópia no Obsidian (29/11/2026):** documentos e imagens de referência copiados para o vault `godot` (`Documents/Obsidian/godot/Pack Shift Rivals`). É uma cópia: não sincroniza sozinha. A fonte continua sendo este repositório.

---
*Fim do documento mestre. Pack Shift Rivals — Mantido e versionado com carinho pela equipe e agentes.*

---

## 15. TURNO NOTURNO DE 30/11/2026 (branch `noite/integracao`)

**Bar Rota 88, interior (30/11/2026, entregue, aguardando aprovação do criador):** commits `7bb73dd` a `a48eeb9` em `noite/antigravity` (`city_v3_bar_interior.gd`, `bar_light_cone.gdshader`, texturas em `assets/textures/bar_rota88/`, GLB regerado). Revisão: 12 de 12 suítes sem `SCRIPT ERROR`; cones de luz ainda pouco visíveis nas capturas. Pedido original: o criador pediu iluminação aconchegante com cones de luz, mais detalhes nas paredes, texturas melhores no piso e paredes e tons mais quentes. Briefing em `docs/noite/BRIEF_ANTIGRAVITY_BAR.md` (pasta do Antigravity). Ainda não integrado.

**Prioridade visual (30/11/2026, criador):** primeiro deixar bonito (cozy, sombras suaves, noite e LEDs); otimização em revisão posterior. Rodada 2 do Bar (cones de luz e teto) enviada ao Antigravity.

**Loja 3 — Boutique Rivals Shop (30/11/2026, primeira versão, aguardando aprovação do criador):** novo modelo no mesmo lote da Boutique antiga (20 x 16 m, corpo de 10 m, casa de máquinas até 11,7 m; só o térreo é jogável). Fachada V4: lâmina preta com LED vermelho e painel de bandeiras cruzadas, aletas verticais com LED, marquise em camadas com logo "BOUTIQUE RIVALS SHOP" e silhueta de carro em neon, vitrines com troféus e capacetes, balizadores e floreiras. Interior: porcelanato escuro espelhado, caixão de teto com LED duplo, trilhos de spots, estante de miniaturas na parede esquerda, letreiro "RIVALS SHOP" e armário de 5 seções (RARE, LIMITED, COLLECTOR, RACING, WORLD SERIES) no fundo, balcão com logo R e estante de caixas, neon R, painel PLAY/COLLECT/COMPETE/COMMUNITY, lounge com sofá de couro, torres de vidro, balcão RARITY COLLECTION, porta trancada "PRIVADO" e pódio octogonal com vitrine de vidro. O carro da vitrine é provisório (malha `LJ3_09_CARRO_DESTAQUE_SEMCOL` + marcador `VITRINE_CARRO_DESTAQUE`) até existirem os modelos de carro. Arquivos: `assets/blender/gerar_loja3_rivals_shop.py`, `assets/models/city/loja3_rivals_shop.glb`, `scripts/city/city_v3_rivals_shop.gd` (materiais, 66 luzes, sonda de reflexo e reflexos de tela só com o jogador dentro). Treinador e ponto de compra foram para trás do novo balcão. Ajuste pedido pelo criador: a face interna das vitrines (que era um painel preto) virou prateleira dupla, com caixas, acrílicos e troféus virados para dentro da loja e LED.

**Vegetação V2 (30/11/2026, aprovada pelo criador, aguardando ver no jogo):** o mapa mostrou dois sistemas de árvores sobrepostos (55 árvores antigas do modelo da cidade + 86 do Antigravity, 16 coladas), espécies sorteadas, 59 vasos e 229 tufos de grama soltos. Agora: `tools/gerar_plano_vegetacao.py` gera `data/city/vegetacao_v2.json` (posições fixas por regra: meio-fio, ~11 m, longe de esquinas, postes, mobiliário, portas e fachadas de loja) e `scripts/city/city_v3_vegetation_v2.gd` monta um MultiMesh por modelo com o shader `foliage_wind_tex.gdshader` (textura + vento). Modelos KayKit e MegaKit (CC0) em `assets/models/vegetation/kaykit|megakit/`. As árvores e canteiros antigos da malha do mobiliário são retirados em `_remove_legacy_street_trees()`. O sistema antigo do Antigravity continua no código como reserva, sem uso enquanto o JSON existir. 12 de 12 suítes sem `SCRIPT ERROR`. Mapas e capturas em `exports/previews/vegetacao/` e no Obsidian em `capturas_vegetacao/`. 12 de 12 suítes sem `SCRIPT ERROR`; caminho da porta ao balcão livre. Desempenho não medido (prioridade é a beleza). Referências e capturas em `exports/previews/loja3_rivals_shop/` e no Obsidian em `capturas_loja3/`. Sem commit.

**Atualização 30/11/2026:** a pedido do criador, o trabalho desta seção foi enviado para a `main` no GitHub (fast-forward `5578e85` para `e7b55f4`).

Orquestrado pelo Claude Code, com Codex (sistemas) e Antigravity (visual). **Onde esta seção divergir das anteriores, ela é a mais recente.** Verificado por 12 suítes headless e capturas na Godot; **não foi testado jogando**.

### Classes e carros
- Classes C, B, A e S. `CarData.is_plus` marca as variantes "+" (mesmos atributos e provas; pintura especial em `car_mesh_factory.gd`). Entraram carros S e variantes "+" em `data/cars/`.
- Correção: as 6 cartas passaram a Classe C; antes nenhuma podia ser usada em prova C.
- Calibragem sem cartas (soma das 4 pistas): C 183,2 s, B 170,3 s, A 156,6 s, S 146,5 s (`tests/tools/class_balance.gd`).

### Onde se corre
- Lucas (esquina) e Bia (mesa do Rivals Café): Classe C.
- Praça: 3 vagas (B, A, S) com 4 rivais por classe; vencer troca o rival da vaga (`scripts/progression/plaza_roster_service.gd`). Mural na entrada sul (`city_v3_plaza_rivals_signage.gd`).
- Campeonatos B (320), A (480) e S (750).
- Bar Rota 88: três mesas em rodízio com rivais C/B/A/S e escolha entre as pistas de duelo (`bar_roster_service.gd`).

### Economia e progressão `[PROPOSTA]` nos valores
- Pacote de 3 carros (240, Boutique) e misto de 1 carro + 2 cartas (130, MiniBox); `PackKind.MIXED`.
- Venda de duplicata (15/25/45/80/150 por raridade), sempre mantendo 1. O bônus automático de +25 foi removido.
- Tutorial pulável, objetivo "Chegar ao topo da praça", 3 missões diárias (`daily_mission_service.gd`), dormir na cama avança o dia.
- Medição de economia em `docs/noite/ECONOMIA.md`.

### Save versão 2
Novos campos: dia, tutorial, histórico por rival, estado da praça/Bar, missões, extrato e mensagens. Saves da versão 1 são migrados.

### Visual e som
- Acabamento da Praça V4, biblioteca de vegetação própria (`assets/models/vegetation/`) com MultiMesh e vento (`foliage_wind.gdshader`), iluminação em `city_v3_cozy_lighting.gd` e `day_night_sky_controller.gd`.
- Passos e ambiente dia/noite gerados por código; tela de estatísticas no celular.

### Testes
12 suítes em `tests/unit/`, incluindo `test_night_core`, `test_night_content`, `test_night_round_2`, `test_night_round_3` e `test_full_cycle`.

**NPCs, conceito visual (30/11/2026):** `docs/NPCS_20.md` tem 20 NPCs com nome e aparência (streetwear de corrida, low poly) para o criador gerar imagens e modelos 3D.

---

## 16. ELENCO DE 23 PERSONAGENS 3D ANIMADOS (01/12/2026 — branch `feat/npcs-23-animados`)

### 16.1 Pipeline de Rigging e Animação Compartilhada (Blender 5.3 + Godot 4.7.2)
- **Biblioteca de Animações (`assets/animations/ual/`):** `UAL1_Standard.glb` (Quaternius, licença **CC0 1.0 Public Domain**, 43 animações sem root motion) reimportada com `ual_bonemap.tres` (`SkeletonProfileHumanoid`, `GeneralSkeleton`) e extraída para a `AnimationLibrary` compartilhada `assets/animations/ual/ual_humanoid_library.res` via `tools/extract_ual_library.gd`.
- **Pipeline de Rigging (`tools/rig_character_ual.py` e `tools/create_character_assets.py`):** Os 23 modelos estáticos de `NOVOS MODELOS 3D/` foram normalizados com altura humana fiel à ficha (`1,60 m` a `1,85 m`), riggados no Blender 5.3 com 23 ossos compatíveis com `ual_bonemap.tres` + limpeza anatômica anti-bleed (braços/pernas/cintas), e importados na Godot 4.7.2 com `retarget/rest_fixer/fix_silhouette/enable = true` (compensando automaticamente A-pose → T-pose da UAL).
- **Controlador e Fábrica:**
  - `scripts/city/character_ual_animator.gd` (`CharacterUalAnimator`): anexa `ual_humanoid_library.res` em cada cena individual `assets/models/npcs/characters/<id>.tscn`, inicia `Idle` com fase variada e permite alternar entre todas as 43 animações (`Idle`, `Idle_Talking`, `Walk`, `Walk_Formal`, `Jog_Fwd`, `Sitting_Idle`, `Sitting_Talking`, `Interact`, `Dance`, etc.).
  - `scripts/city/npc_character_factory.gd` (`NpcCharacterFactory`): atualizado para carregar automaticamente `assets/models/npcs/characters/<custom_id>.tscn` quando existir, facilitando a alocação futura nos prédios e lojas.
  - `scripts/city/character_roster_catalog.gd` (`CharacterRosterCatalog`): catálogo central dos 23 personagens e seus grupos narrativos.

### 16.2 Classificação Narrativa do Elenco (23 Personagens — Staging Provisório)
- **Vilões (4):** Ethan Graves (`ethan`, chefe), Noah Walker (`noah`), Roxy Blake (`roxy`), Andre Cole (`andre`).
- **Rivais Amigos (8 — com interações futuras na história):** Ayana Brooks (`ayana`, casal c/ Dante), Mika Sakamoto (`mika`), Kiara Vance (`kiara`), Marcus Reed (`marcus_reed`), Haruki Nakamura (`haruki`, casal c/ Yuki), Yuki Tanaka (`yuki`, casal c/ Haruki), Hana Mori (`hana`), Jade Parker (`jade`).
- **Rivais Inimigos (7 — presentes em lojas, bar e campeonatos, sem interação direta de história):** Dante Rocha (`dante`, casal c/ Ayana), Tyler Frost (`tyler`), Ruby Sinclair (`ruby`), Jay Rivera (`jay`), Aisha Karim (`aisha`), Juno Kim (`juno`), Leo Vega (`leo`).
- **Cole (1 — caso especial):** Cole Bennett (`cole_bennett`) — falastrão insuportável que se acha o melhor mas não ganha corridas.
- **Equipe & Lojas (3 — fora da divisão de rivais):** Treinador (`treinador`), Vendedor da Loja 1 (`vendedor_loja_1`), Geisla (`geisla`, Vendedora Loja 2 — papel futuro na história).

### 16.3 Cenas de Staging / Sandbox e Validação
- **Sandbox dedicada (`scenes/sandbox/characters_sandbox.tscn` + `scripts/city/characters_sandbox.gd`):** Exibe os 23 personagens agrupados por facção com câmera livre (`WASD`/`Q`/`E` + botão direito do mouse), troca em tempo real de 10 animações via teclas `1`–`9`/`0` ou botões na HUD, foco individual close-up (`Tab` / botões Anterior/Próximo), turntable 360° (`T`) e 3 presets de iluminação (`L`: Dia Estúdio, Quente Bar/Pôr do Sol e Noite Neon).
- **Plataforma temporária no céu da cidade (`scripts/city/city_sky_characters_staging.gd`):** Acoplada em `city_hub_v3_controller.gd` (`y = 14 m` acima da Praça Central) para visualizar o elenco completo animado dentro da cidade até a alocação definitiva de cada NPC.
- **Auditoria visual e correções de malha (`rig_character_ual.py`):** Todos os 23 personagens foram inspecionados visualmente em Godot Forward+ nas poses `Idle_Talking`, `Walk`, `Sitting_Idle` e `Dance`. Quatro ajustes cirúrgicos foram aplicados e revalidados: simetria de braços em `ruby` e `leo` (`--symmetrize-arms`) e remoção automática de faces-ponte fundidas pela IA entre dedos e alças/mangas em `dante`, `marcus_reed`, `ruby` e `leo` (`--cut-arm-bridges`).
- **Pacote de capturas para revisão:** `exports/previews/characters_23/` contém os 4 lotes finais (`Idle_Talking` e `Walk`), capturas da sandbox (Dia, Noite Neon e close-up) e capturas da plataforma flutuante em `city_hub_v3.tscn`.
- **Testes:** **13/13 suítes headless aprovadas (0 falhas)**, incluindo `tests/unit/test_characters_23_animated.gd` (103 verificações cobrindo catálogo, biblioteca UAL, os 23 `.tscn`, `GeneralSkeleton`, reprodução de animações e carregamento da sandbox).

---

## 17. NOCLIP DE DEBUG (01/12/2026)
- `city_hub_v3_controller.gd`: tecla **F2** liga/desliga voo atravessando paredes (só em build de desenvolvimento, `OS.is_debug_build()`). WASD voa na direção da câmera, Espaço/E sobe, Ctrl/Q desce, Shift acelera (40 m/s; normal 12 m/s). Desliga a colisão da cápsula do jogador; ao desligar, volta a andar normal. Testes: nenhum erro de script nas suítes rodadas.

---

## 18. ANIMAÇÃO DOS NPCs REFEITA COM RETARGET PRÓPRIO (01/12/2026)
- Problema: o retarget automático da Godot (bone map humanoide + rest fixer) aplicava a UAL (feita em pose T) sobre os nossos rigs em pose A; braços entravam no corpo, iam para trás das costas, ombros caíam. Ajustes manuais de pose (tentativa anterior) não resolviam.
- Solução: `tools/retarget_ual_blender.py` faz o retarget no Blender osso a osso pela DIREÇÃO de cada segmento em espaço de mundo (alvo = fonte(t) · fonte_repouso⁻¹ · C · alvo_repouso, C alinha as direções de repouso), com translação da pelve escalada pela altura do quadril. Gera 19 animações embutidas em cada GLB (Idle, Idle_Talking, Walk, Walk_Formal, Jog_Fwd, Sprint, Sitting_Enter/Idle/Talking/Exit, Interact, PickUp_Table, Dance, Driving, Fixing_Kneeling, Crouch_Idle, Push, Hit_Chest, Jump_Start). Também corta faces-ponte finas entre as pernas (fios de calça da geração por IA).
- Rigs-fonte sem animação movidos para `assets/models/npcs/characters/_rig_src/` (com `.gdignore`); `tools/retarget_todos.sh` regera os 23.
- Import na Godot: mantém o renomeador para `GeneralSkeleton`, desliga o rest fixer e importa as animações do GLB. `CharacterUalAnimator` usa as animações do próprio GLB (biblioteca compartilhada só como reserva) e liga o loop das animações cíclicas.
- Clavículas ficam na pose de repouso (KEEP_REST) para o tronco não deformar; o peso da clavícula nos vértices além do ombro passa para o braço (pele acompanha o braço ao descer).
- Ruby refeita: novo modelo do criador (Tripo, pose A) rigado com `--mirror-arm-from l` (novo flag em `rig_character_ual.py`, espelha os pontos do braço de um lado para o outro quando o cabelo atrapalha a detecção) e textura nova `ruby_04ee18ff-..._basecolor.jpg`.
- Axila (01/12/2026): os modelos em pose A têm braço e tronco fundidos na lateral; a pele esticava de costas e ao mexer o braço. `split_armpit` no retarget divide cada vértice perto do ombro entre braço e tronco pelo plano que corta ao meio o ângulo braço/lateral do tronco (vista de frente), com faixa de transição de ±7°. Some o rasgo de costas e reduz a "teia"; em gesto de braço esticado para frente ainda sobra um pouco de manga pendurada (limite do modelo fundido; resolver de vez exigiria regerar em pose T). Desligável com `--no-axila`. Comparativos: `axila_*.png`, `todos_andar_costas.png`, `todos_gesto_braco.png`.
- Ayana refeita no Tripo (02/12/2026): o criador fez uma imagem dela em pose T e ela foi gerada no MCP do Tripo (HD v3.1, PBR 2K, ~47 mil faces; modelo `01a234a6-0679-7580-82f3-6ce35806e3af` na conta Tripo; 1 geração de crédito). A referência fica em `_rig_src/ayana_referencia_poseT.webp`. O GLB do Tripo vem de frente para X: girar −90° em Z antes do rig. `rig_character_ual.py` agora detecta pose T sozinho (braço medido na horizontal, `detect_arm_side_tpose`). Resultado: braço separado do tronco, sem rasgo de costas nem teia no gesto (`ayana_tripo_poseT_antes_cima_depois_baixo.png`). Caminho para os outros 22: imagem em pose T de cada um + 1 geração no Tripo cada.
- Validação: capturas frente/lado/andando dos 23 em `exports/previews/npc_postura/` (postura humana natural, braços ao lado do corpo); 13/13 suítes de teste aprovadas (0 falhas).
- Pacote de imagens em pose T para o Antigravity (02/12/2026): `docs/tpose_npcs/` (tem `.gdignore`) com `PROMPT_ANTIGRAVITY.md` (contexto, prompt em inglês e regras), `referencias/` (23 imagens + `_MODELO_POSE_T_ayana.png`) e `saida/` (prontas: ayana, aisha, andre, cole_bennett, dante). Faltam 18 imagens. O Gemini no Chrome recusava às vezes e travava os downloads, então o criador passou a geração para o Antigravity, que salva em `saida/<id>_T.png` e faz o PDF `_FOLHA_POSE_T.pdf`. Depois vem Tripo, rig (`tools/tripo_integrar.sh <id> <glb>`) e animações. Já integrados no jogo a partir de pose T (20 de 23): ayana, aisha, andre, cole_bennett, dante, ethan, geisla, hana, haruki, jade, jay, juno, kiara, leo, marcus_reed, mika, noah, ruby, treinador, tyler (Antigravity gerou as imagens, Tripo HD v3.1 os modelos; ~30 créditos cada). Faltam roxy, vendedor_loja_1 e yuki (sem imagem em `saida/` ainda). Texturas antigas `<id>_<uuid>_basecolor/normal/rm` dos 20 foram removidas; as novas (`<id>_Color/NormalGL/ORM_<taskid>`) são extraídas pela Godot. 13/13 suítes passam. Prévias em `exports/previews/npc_poseT/`. `rig_character_ual.py` agora mede a meia-largura do tronco pelo mínimo de 4 fatias abaixo do ombro (jaqueta larga enganava a detecção).

## 2026-12-02 — Corridas 3D (em desenho)

- Pedido do criador: pistas mais bonitas e 3D, preview 3D antes da corrida, tela de corrida nova.
- Criado `docs/pistas_ref/PROMPT_GEMINI.md` (prompt base + 20 temas). Aguardando imagens.
- Nenhum código alterado; abordagem técnica aguardando aprovação.
- NPCs `roxy`, `vendedor_loja_1`, `yuki`: imagens descartadas, ficam com modelo antigo.
- Ideia do criador: pista grande exposta no Bar Rota 88; interagir leva a um "segundo mundo" com a pista 3D completa (inclinações, cenário por bioma). Primeiro bioma: planície. Prompt em `docs/pistas_ref/PROMPT_planicie.md`.
- 2026-12-02: estilo aprovado = diorama low poly em base de madeira (`docs/pistas_ref/referencias/estilo_aprovado.jpg`). 10 pistas descritas curva a curva em `docs/pistas_ref/PROMPT_ANTIGRAVITY_PISTAS.md` (3 de 2 corredores, 4 de 4, 1 de 6, 2 de 8); Antigravity gera uma por vez com aprovação.
- 2026-12-02: 10 pistas ajustadas para um só tema (campo/fazenda).


---

## 19. REDESIGN COMPLETO DA HUD — ESTILO "STREET RIVALS" (02/12/2026)

Toda a interface do jogo foi refeita na direção de arte **Street Rivals** (referência `exports/previews/ui_redesign/referencias/street_rivals_estilo_celular_hud.webp`), substituindo o visual retrô pixelado por acabamento esportivo moderno em preto carbono, vermelho corrida, molduras metálicas prateadas com cantos chanfrados, detalhes quadriculados, riscos de tinta vermelha e realces amarelos/dourados.

### 19.1 Kit de Arte e Tipografia OFL
- **Fontes livres (`assets/fonts/`):** família **Barlow Condensed** (`ExtraBoldItalic`, `BoldItalic`, `SemiBoldItalic`, `Bold`, `SemiBold`, `Medium`) e **Barlow** (`Bold`, `BoldItalic`, `SemiBold`, `SemiBoldItalic`, `Medium`), acompanhadas da licença `assets/fonts/OFL.txt` (**SIL OFL 1.1**, registradas em `docs/ASSET_LICENSES.md`).
- **Assets 2D (`assets/ui/street/`, 58 PNGs em RGBA com alfa real, sem halo, 4× supersampling):**
  - Molduras 9-patch (`btn_normal/hover/pressed/disabled_9patch.png`, `menu_btn_border_9patch.png`, `panel_modal_9patch.png`, `panel_card_9patch.png`, `panel_card_hover_9patch.png`, `panel_agenda_9patch.png`, `panel_hud_plate_9patch.png`, `panel_alert_yellow_9patch.png`, `panel_keycap_9patch.png`).
  - Cartas por raridade (`card_rarity_comum/incomum/raro/epico/lendario_9patch.png`) e barras de atributo listradas (`bar_bg_9patch.png`, `bar_fill_red/cyan/gold/green_9patch.png`).
  - Logo oficial Street Rivals com coroa dourada e tipografia inclinada (`logo_street_rivals.png` e `logo_street_rivals_menu.png`), anel circular do minimapa com bandeira quadriculada, risco vermelho e selo `N` (`minimap_ring.png`), moldura e papel de parede do celular (`frame_phone_bezel.png`, `phone_wallpaper.png`), riscos de tinta (`ink_slash_red.png`), quadriculado inclinado (`checker_strip_angled.png`), cursores (`cursor_arrow.png`, `cursor_pointer.png`), ícones de HUD/celular (moeda `$`, sol, lua, relógio, alerta, mochila, agenda, contatos, configurações, missões, mensagens, banco, coleção, estatísticas, troféu, status bar) e 6 badges circulares de POI do mapa (`poi_*.png`).

### 19.2 Sistemas de Interface Atualizados
- **Tema central:** `scripts/ui/street_rivals_theme.gd`, `scripts/ui/street_stylebox.gd`, `scripts/ui/retro_hud_theme.gd` e `scripts/ui/ui_theme_factory.gd` (sem cache estático de `Texture2D` para evitar leaks no encerramento).
- **HUD de Exploração, Minimapa Redondo e Celular (`scripts/ui/city_hud_overlay.gd`, `scripts/ui/city_minimap_control.gd`):**
  - Minimapa **redondo** com máscara circular (`CLIP_CHILDREN_ONLY`), anel metálico/vermelho, ícones circulares de POI (mantidos em cache por instância `_poi_textures`) e seta direcional vermelho/branco.
  - Placa de relógio/data ao lado do minimapa com alternância automática entre ícone de **Sol** (dia) e **Lua com estrelas** (noite).
  - Card de alerta com faixa amarela `"Novo objetivo!"` + descrição ativa + keycap `[J]`.
  - Placa `MOEDAS:` com medalhão dourado `$` sobreposto à esquerda.
  - Celular moderno com barra de status (`PSR`, Wi-Fi, relógio, `100%` + bateria verde), logo sobre skyline/risco vermelho/quadriculado, card de Agenda com data vertical, grade 3×2 de apps com badge de mensagens e barra inferior de Estatísticas; Mochila `[Tab]` e Mapa ampliado `[M]` no mesmo padrão.
- **Modais da Cidade & Correção da Prévia 3D (`scripts/ui/city_ui_controller.gd`, `scripts/race/car_mesh_factory.gd`):**
  - Todas as telas (3 lojas, abertura/revelação de pacotes, scanner, álbum, inspeção 3D, Bar Rota 88, campeonatos, desafio de rival/loadout, dormir, pausa e opções) reestilizadas com painéis 9-patch, barras de atributo e hierarquia Street Rivals.
  - **Bug corrigido:** em `CarMeshFactory.create_preview_viewport()`, `cam.look_at()` era chamado antes da cena entrar na `SceneTree`, deixando a câmera apontando para fora do carrinho; corrigido via `Transform3D(Basis.looking_at(...), cam_pos)` + `vp.world_3d = World3D.new()` + pedestal fosco, restaurando as prévias 3D rotativas nos modais de revelação de pacote, scanner e inspeção 3D.
- **Menu Principal (`scripts/ui/main_menu_controller.gd`, `scripts/ui/menu/*`, shaders em `assets/shaders/menu/`):**
  - Painel lateral carbono/vermelho/prata, logo Street Rivals, `RivalsButton` com moldura metálica chanfrada + `BarlowCondensed-ExtraBoldItalic` preservando `HoverFlag` exclusivo de hover e `CheckeredWipe` exclusivo de confirmação, modais (Configurações, Créditos, Confirmações), transição quadriculada e tela de carregamento no novo tema.
- **HUD de Corrida (`scripts/race/race_presenter.gd`, `scripts/ui/race_minimap.gd`):**
  - Barra superior de telemetria (bandeira, volta, posição dourada, cronômetro), classificação ao vivo, painel de cartas do rival/alvo, minimapa de pista estilizado com marcador dourado do jogador, contagem regressiva `3-2-1-VAI` gigante, deck de 3 cartas táticas chanfradas, barra de câmera e modais de Pausa e Resultado.

### 19.3 Validação e Capturas
- Capturas completas geradas em `exports/previews/ui_redesign/novo/` (`menu/`, `cidade/` e `corrida/` em `1280×720`, além de verificação em `1920×1080`).
- **13/13 suítes de testes em `tests/unit/` aprovadas (0 falhas)**, incluindo `test_hud_and_phone.gd` (32/32), `test_main_menu.gd` (18139/18139), `test_race_simulation.gd` (13/13) e todas as rodadas noturnas.

## 2026-12-03 — Cidade: luz e vilões (fork)

- Medição antes (1280x720, sem vsync, noite): avenida 8.5 ms (118 fps), praça 5.5 ms, casa 4.1 ms, aérea 8.0 ms. Capturas em `exports/previews/cidade_luz/`.
- Já existe: névoa comum + volumétrica, SSAO, glow, ACES, sombras suaves do sol. Falta vinheta, névoa de distância, reflexos.
- Criado `docs/viloes/PROMPT_GARAGEM_VILOES.md` (prompt base + 6 variações). Local sugerido: canto nordeste, lote da Torre Leste, atrás do Posto Octane.
- **Luz da cidade (aprovado e feito):**
  - Vinheta suave (CanvasLayer -1, abaixo do HUD), mais forte à noite.
  - Névoa de distância em modo profundidade (início 55–70 m, fim 300 m): o fundo da cidade some na cor do céu; perto fica limpo.
  - Asfalto molhado à noite: rugosidade cai e liga SSR (24 passos) só à noite. Flag `wet_road_ssr` no `DayNightSkyController`.
  - Postes com cone de luz: agora cobrem o anel externo (±116 m) e até 52 (antes 28).
  - Arquivos: `scripts/city/day_night_sky_controller.gd`, `scripts/city/city_hub_v3_controller.gd` (registra asfalto), `scripts/city/city_v3_cozy_lighting.gd`.
  - FPS depois (mesma medição): avenida noite 8.70 ms (antes 8.51), praça 5.49 (5.53), casa 4.46 (4.14), aérea 8.08 (7.97). Diferença dentro do ruído, ~2%.
  - Testes: 13/13 passaram. Comparativo: `exports/previews/cidade_luz/antes_depois.png`.
  - Pendente: casinha extra (escolher lote) e garagem dos vilões (aguardando imagens).
- **Rua, calçada e árvores (aprovado e feito, 2026-12-03):**
  - Asfalto liso: sem granulado, cinza-grafite uniforme (`scripts/core/pbr_material_factory.gd`).
  - Calçada: materiais próprios só no setor `Sector_02_Calcadas` (passeio em placas de 1,2 m, lote em pavers de 0,6 m, meio-fio claro), via `PBRMaterialFactory.get_sidewalk_material` e `_sidewalk_material_for` no `city_hub_v3_controller.gd`.
  - Árvores de calçada: 4 modelos próprios finos em `assets/models/vegetation/street/` (gerador `tools/gerar_arvores_rua.py`). `data/city/vegetacao_v2.json` trocou 146 árvores mantendo as posições; gerador do plano atualizado; canteiro de 1,45 para 1,2 m. Modelos KayKit/MegaKit de árvore continuam no projeto, sem uso nas ruas.
  - Pacote `free-modular-road-cozyseries.zip` avaliado: sem licença, não usado.
  - FPS: avenida noite 7,76 ms (129 fps; antes 8,70), praça 4,29 ms, casa 2,85 ms. Ficou mais leve.
  - Testes 13/13. Comparativo: `exports/previews/cidade_luz/rua_antes_depois.png`.
- **Esquinas desentulhadas (2026-12-03):**
  - Havia semáforo de caixa da malha (`Sector_11_Mobiliario`) na entrada da faixa, placa de pare colada nele e semáforo Kenney em cima do piso tátil.
  - Agora: semáforos da malha removidos (`_remove_glb_traffic_signals` no `city_hub_v3_controller.gd`); 8 semáforos Kenney, 2 por cruzamento na diagonal, a 0,45 m do meio-fio e 3,7 m depois da faixa (`city_v3_living_props.gd`). Placas de pare saíram (cruzamento já tem semáforo). Piso tátil fica sozinho.
  - `_strip_mesh_triangles_in_box` agora descarta superfície que fica vazia (antes dava erro de malha).
  - Props não têm colisão; o bloqueio era visual. Capturas: `exports/previews/cidade_luz/esquinas/`. Testes 13/13.
- **Visual fosco candy (aprovado e feito, 2026-12-03):** mais escuro, mais sombra, tudo fosco com cor viva.
  - Luz (`day_night_sky_controller.gd`): exposição 0,82/0,70 (antes 0,92/0,79), luz ambiente 0,21–0,23 (antes 0,30–0,35), sol de dia 1,22, sombra do sol mais firme (blur 1,7), SSAO mais forte (raio 1,35, intensidade 2,1), saturação 1,22 e contraste 1,10.
  - Fosco: novo `scripts/city/city_v3_candy_matte.gd`, aplicado no fim do `_ready` do hub sobre `_city_root`. Aspereza mínima 0,86, especular 0,28, metálico até 0,15; cores já coloridas ganham +28% de saturação, cinzas ficam neutros. Pula asfalto, vidro, água, emissivos, transparentes e personagens (malha com skin).
  - Asfalto molhado bem leve: SSR desligado (`wet_road_ssr = false`); à noite a aspereza só desce para 0,66.
  - FPS (antes, depois): avenida noite 8,14 para 7,89 ms; praça 4,56 para 4,31; casa 3,77 para 3,25. Ficou mais leve.
  - Testes 13/13. Comparativos: `exports/previews/cidade_fosco/comparativo_*.png`.
  - Depois: dia um pouco mais escuro (exposição de dia 0,64); gramado da cidade menos neon (no passe fosco).
- **Horizonte com profundidade (aprovado e feito, 2026-12-03):** novo `scripts/city/city_v3_horizon.gd` (chamado no `_ready` do hub).
  - Camada 1: anel de morros low poly de 119 a 300 m (malha única gerada no código, sem sombra), ~520 árvores de rua em MultiMesh, guard-rail com colisão no anel viário (110,6 m).
  - Avenida segue pelas pontas até dois túneis (leste e oeste, boca em 133 m): corte com muro de arrimo em rampa, boca de concreto com faixa zebrada vermelho candy e branco, interior escuro com luminárias âmbar. O tráfego da avenida vai até 160 m e some dentro do túnel.
  - Camada 2: cidade vizinha ao norte (70 blocos num MultiMesh, janelas acesas à noite por shader) + antena com luz vermelha. Morros do norte são baixos para ela aparecer.
  - Camada 3: serra em duas camadas pintada no shader do céu (`day_night_sky_controller.gd`), muda de cor com o horário.
  - Câmera do jogador: alcance de 360 para 900 m.
  - FPS: avenida noite 7,73 ms, praça 4,00, casa 2,72 (sem custo perceptível). Testes 13/13. Capturas: `exports/previews/cidade_horizonte/` (`grid.png` = dia e noite).
- **Paisagem em volta (aprovado e feito, 2026-12-03):** tudo em `scripts/city/city_v3_horizon.gd`.
  - Sul: morros descem até praia de areia e mar (nível -4,5 m, shader com ondas, espuma na orla, turquesa candy). Píer de madeira com lampiões, 14 guarda-sóis, 7 veleiros balançando, farol listrado vermelho e branco sobre pedras com facho girando à noite. Céu sem serra para o lado do mar.
  - Oeste: rio desce do morro noroeste, cachoeira em z -90/-80, ponte de pedra em z -30, chega ao mar no sudoeste. Leito cavado no relevo, pedras na margem, água com correnteza.
  - Leste: floresta fechada de pinheiros, trilha de terra e cabana de tronco com janela acesa à noite.
  - Norte: cidade vizinha com ~200 prédios (alguns de 95–125 m), caixas-d'água nos telhados; bairro de casinhas coloridas nas encostas (190 casas, janelas acesas à noite).
  - Total ~1500 árvores de morro. FPS: avenida noite 8,46 ms (antes 7,73), praça 4,55, casa 3,53. Custo ~0,7 ms. Testes 13/13. Capturas: `exports/previews/cidade_paisagem/`.
- **Polimento do horizonte (2026-12-03, pedido do criador):**
  - Emenda cidade/fundo: o gramado de fundo agora começa colado no anel viário (cobre a faixa verde-neon da cidade), com a mesma cor do gramado da cidade nos primeiros 25 m; os morros só sobem depois de ~126 m.
  - Túnel refeito: corte com chão plano entre dois muros de pedra que acompanham exatamente o morro (sem frestas), boca em x = 135 em pedra clara com base, pilares salientes com luminárias, moldura escura, faixa fina vermelho candy e creme e cornija. Sem "telhado" verde solto: o próprio morro cobre o túnel.
  - Pista do túnel usa o mesmo material de asfalto e a mesma pintura da avenida (dupla amarela, tracejado em ±3,2 m, linha branca em ±6,4 m) e meio-fio da calçada da cidade.
  - Casinhas novas: base de pedra, paredes com janelas, porta com degrau, telhado com beiral e chaminé; 130 casas, mínimo 16 m entre elas, só em terreno pouco inclinado e a partir de 145 m.
  - FPS: avenida noite 8,29 ms, praça 4,19, casa 3,39. Testes 13/13. Capturas: `exports/previews/cidade_polimento/`.


- **Lote 1 da cidade: vizinhança da casa (2026-12-04, após volta guiada do criador):**
  - Plano de lotes em `docs/CIDADE_LOTES.md` (7 lotes + o que manter + futuro). Um lote por vez, com aprovação.
  - Novo kit `scripts/city/city_v3_neighborhood.gd`: casas cozy procedurais (parede pastel, telhado candy com beiral, janelas com veneziana e floreira, porta com marquise e luminária, jardim com cerca, caixa de correio, arbustos e árvore) e lanchonete (toldo listrado, vitrine, deck com mesas e guarda-sóis, hambúrguer gigante no telhado). Uma malha por material; colisão em caixa; janelas acendem à noite.
  - Trocados: Torre Oeste -> lanchonete; Residencial Alameda -> 2 sobrados; Residencial Pinheiros (atrás da casa) -> sobrado lilás; Edifício Horizonte -> 2 casas baixas. Os prédios saem da malha `Sector_10_Edificios`; o colisor e os ACs saem do manifesto (`NEIGHBORHOOD.filter_colliders`).
  - Bug corrigido: 4 postes de energia soltos na calçada removidos; cantinho de obra da frente dos sobrados removido (`city_v3_living_props.gd`).
  - Lote vazio ao lado da casa fica livre: reservado para o editor de pista do jogador.
  - FPS noite: avenida 9,18 ms (antes 8,46), praça 5,55, casa 4,17. Testes 13/13. Capturas: `exports/previews/cidade_lote1/`.
- **Lote 2 da cidade: caminho da Loja 1 e o mar (2026-12-04):** Lote 1 aprovado pelo criador.
  - Orla em `city_v3_horizon.gd` (`_build_orla`, `_build_boardwalk`): mirante caminhável no fim da rua x = -40 (z 111–119, guard-rail aberto ali, colisão no deck, guarda-corpo e portão), pórtico alto listrado com luzinhas, quiosque de coco, bancos, lunetas, bandeirolas, 2 OmniLight só à noite (`register_mood_light`). Passarela visual até a praia seguindo o morro, com lampiões e pórtico com pranchas. Corredor `in_orla` sem árvores, casas e guarda-sóis. Caixas da orla juntadas numa malha (`_merge_boxes`).
  - Quarteirão do café em `city_v3_neighborhood.gd` (`build_cafe_block`): sorveteria com casquinha gigante e jardinzinho a leste; banca de flores e bicicletário a oeste.
  - Kit: primitivas (cilindro/esfera) agora entram na malha única da construção; vitrine quase sem brilho de dia.
  - FPS noite: avenida ~9,4–9,8 ms (Lote 1: 9,2), praça 5,6, casa 4,3. Testes 13/13. Capturas: `exports/previews/cidade_lote2/`.
- **Lote 3 da cidade: em volta do Bar Rota 88 (2026-12-04):** Lote 2 aprovado pelo criador.
  - `REPLACED` ganhou Hotel Rota e Galeria Central (saem da malha, do colisor e dos ACs). `build_bar_block`: sobrado + garagem aberta no lote do Hotel Rota; oficina de tunagem no lote da Galeria Central (box do meio oco e aberto com carro no elevador, OmniLight só à noite, pneu gigante, bandeira quadriculada, neon teal, pátio, pneus e tambores).
  - Otimização do kit: todas as cores numa superfície com cor por vértice (`kit_vizinhanca_cores`, `vertex_color_is_srgb`, saturação candy aplicada em `_m`), primitivas embutidas na mesma malha, plantas em MultiMesh por modelo. Draw calls da avenida: 3159 para 2901.
  - FPS noite (máquina mais lenta hoje; A/B no mesmo momento): avenida 9,1–9,5 ms sem os lotes, 9,7–10,0 com os 3 lotes (custo real ~0,5 ms); praça 5,6; casa 4,5. Testes 13/13. Capturas: `exports/previews/cidade_lote3/`.
- **Lotes 4, 6 e 7 da cidade (2026-12-04, noite autônoma):** Lote 3 aprovado; o criador liberou seguir sozinho.
  - Lote 4 (`build_shop_and_posto`, `_shop_parking`): estacionamento ao lado esquerdo do Rivals Shop (x 46,6–72,8, z -31 a -22,5) com vagas pintadas, carrinhos, cerca viva, carregadores, poste e mural candy na parede norte da loja.
  - Lote 6 (`_posto_upgrade`, `_car_wash`): chão liso creme no `Sector_09_Posto` (superfície 0, `piso_posto_liso`), faixas pintadas, toldo e deck da conveniência, máquina de venda com LED, calibrador, expositor de óleo e pneus, floreiras; lava-rápido em (53, -66) com 2 OmniLight noturnas.
  - Lote 7 (`build_storefronts`): Residencial Cedro saiu e virou duas casas. Térreo comercial automático nos prédios restantes, nas faces a até 7 m de rua: vitrines (`vidro_vitrine`, brilho 0,45 à noite), produtos, porta, toldo listrado, placa sem texto, floreiras. Torre Leste excluída (`NO_STOREFRONT`, garagem dos vilões). ACs dos prédios agora começam no 2º andar.
  - FPS noite: avenida 9,7 ms (103 fps), draws 2972; praça 5,6; casa 4,2. Testes 13/13. Capturas: `exports/previews/cidade_lote4_6/` e `cidade_lote7/`.

## 20. Coleção Oficial de Cartas Colecionáveis (26 Cartas + Verso + Integração Total) — 2026-12-03

### 20.1 Arte, Molduras e Verso (`assets/ui/cards/`)
- **Formato oficial:** cartas verticais **5:7 (`1000×1400` RGBA)** com alfa real nos cantos chanfrados, sem marcas/logotipos reais e todo o texto em português composto com as fontes OFL do projeto (`BarlowCondensed-*` e `Barlow-*`).
- **Molduras por raridade e tipo (`assets/ui/cards/molduras/`):**
  - 5 raridades visualmente inconfundíveis à distância: **Comum** (aço escovado/vermelho), **Incomum** (esmeralda metálico), **Raro** (cobalto/ciano elétrico), **Épico** (foil prismático ametista/magenta/ciano) e **Lendário** (ouro solar campeão com coroa no topo e detalhes carmesim).
  - Layouts distintos entre **Cartas de Miniaturas** (`frame_car_*.png`, chanfros assimétricos de corrida + faixa inclinada + telemetria de 3 barras) e **Cartas Táticas** (`frame_tactic_*.png`, silhueta octogonal com conduítes de energia laterais + módulo de efeito + pílulas de Duração e Máx./Corrida).
  - **Variantes `+` (`frame_car_plus_overlay.png`):** selo `EDIÇÃO +`, emblema `C+`/`B+`/`A+`/`S+` dourado, faixa prismática iridescente no canto da arte e acabamento visual exclusivo diferenciado dos modelos base.
  - **Verso (`card_back.png`)** com fibra de carbono, faixas Street Rivals, quadriculado e logo **PACK SHIFT RIVALS**; **Silhueta não descoberta (`card_undiscovered.png`)** para slots ainda bloqueados no álbum.
- **26 artes exclusivas (`assets/ui/cards/arte/`) e 26 cartas finais (`assets/ui/cards/finais/`):**
  - **6 Cartas Táticas (Classe C):** `card_turbo`, `card_recovery`, `card_missile`, `card_shield`, `card_freeze`, `card_final_surge` — ilustrações exclusivas em estilo cel-shaded/quadrinhos Street Rivals.
  - **20 Miniaturas (Classes C, B, A, S + 4 variantes `+`):** todas com dados reais de `data/cars/*.tres` (`max_speed`, `acceleration`, `handling`, classe e raridade); 7 com ilustração 2D dedicada e 13 (após cota 429 da geração de imagens) com render 3D cel-shaded + contorno de nanquim preto dos modelos reais do jogo compostos sobre cenários estilizados exclusivos.
- **Folha de contato completa:** `exports/previews/ui_redesign/cartas/folha_cartas.png` (26 cartas + verso).

### 20.2 Componente Reutilizável e Shader Holográfico
- **`scripts/ui/collectible_card.gd` (`CollectibleCard`):** componente único reutilizável para carros e cartas táticas, com proporção 5:7 travada, badges de quantidade (`×N`) e status escaneado (`✓` no canto superior esquerdo sem obstruir barras), estado verso/não descoberto, hover com elevação e `play_flip_reveal()` (animação de virada na abertura de pacotes).
- **`assets/shaders/ui/card_holo_foil.gdshader`:** shader 2D leve de brilho diagonal holográfico/dourado/prismático aplicado automaticamente em cartas **Épicas**, **Lendárias** e **Edições `+`** respeitando a máscara alfa.

### 20.3 Integração nas 7 Telas do Jogo
1. **Abertura / Revelação de Pacotes (`scripts/ui/city_ui_controller.gd` -> `_show_pack_reveal`):** exibe `CollectibleCard` com virada animada (`play_flip_reveal`), selo `★ NOVO!`, shader holo/dourado e prévia 3D + atributos ao lado.
2. **Álbum de Coleção (`scripts/ui/city_ui_controller.gd` -> `open_album`):** galeria visual em grade (`HFlowContainer`) com cartas descobertas clicáveis (abre inspeção 3D), botão `Vender 1 (+N)` em duplicatas, silhuetas `?` para não descobertos e seção visual das 6 cartas táticas.
3. **Inspeção 3D (`scripts/ui/city_ui_controller.gd` -> `open_car_inspect_3d`):** vitrine lado a lado com a carta em destaque à esquerda e a miniatura 3D giratória + atributos à direita.
4. **Lojas (`scripts/ui/city_ui_controller.gd` -> `open_shop`):** faixa de prévia com 2–3 miniaturas de `CollectibleCard` compatíveis com o pool de cada pacote.
5. **Mochila (`scripts/ui/city_hud_overlay.gd` -> `_rebuild_backpack_view`):** miniatura de `CollectibleCard` clicável à esquerda de cada carro e carta tática no inventário.
6. **Celular > Coleção (`scripts/ui/city_hud_overlay.gd` -> `_populate_page_collection`):** miniaturas de `CollectibleCard` (descobertas e silhuetas `?`) integradas aos cards do smartphone.
7. **HUD de Corrida (`scripts/race/race_presenter.gd` -> `_build_hud` / `_update_hud`):** os 3 botões inferiores de cartas táticas exibem a arte real da carta ao lado da tecla `[1]/[2]/[3]`, estoque `×N` e status ao vivo (`PRONTO` / `RECARGA` / `SÓ NA ÚLT. VOLTA` / `SEM ESTOQUE`).

### 20.4 Validação e Capturas
- Capturas reais em `1280×720` salvas em `exports/previews/ui_redesign/cartas/` (folha de contato + todas as 7 telas do jogo), com save do usuário preservado/restaurado.
- **13/13 suítes de testes em `tests/unit/` aprovadas (0 falhas).**
- 2026-12-03: NPCs pose T reavaliados pelo criador (textura e ombros ruins). Geisla voltou ao modelo antigo (novo guardado em `exports/previews/npc_backup/`). `retarget_ual_blender.py` não aplica mais os ajustes de axila/clavícula em pose T; 19 reanimados. André e Cole estavam trocados e foram corrigidos. Defeitos restantes em vários; falta o criador escolher antigo ou novo (`exports/previews/npc_comparativo/`). Nada commitado.
- 2026-12-03: criador reprovou os NPCs pose T; todos os originais restaurados (novos em `exports/previews/npc_backup/`). Causa vista: o `Idle` da UAL abre as pernas e puxa os braços para dentro; o modelo original parado é bom. Teste de Idle calmo na Geisla (fora do projeto) aguarda aprovação; Walk ainda não testado.
- 2026-12-03: `tools/npc_calm_idle.py` aplicado aos 23 NPCs originais (novo `Idle` e `Idle_Talking` calmos; malha e textura iguais). 13 suítes passaram. `Walk` conferido só na Geisla (postura um pouco curvada, não alterado; o jogo só o usa no sandbox). Falta o criador ver no jogo. Nada commitado.
- 2026-12-03: criador aprovou os NPCs originais com a nova pose parada ("Ficaram bons").
- 2026-12-04: mapa visto de cima com o local sugerido da garagem dos vilões em `docs/viloes/mapa_local_garagem.png` (1 = nordeste, Torre Leste; 2 = noroeste). Criador vai gerar a imagem; local ainda não decidido.
- 2026-12-04: local da garagem dos vilões decidido (local 1, lote da Torre Leste). Aguardando imagens do criador.

- 2026-12-04: direção aceita para o exterior da Garagem dos Vilões no lote 1. Casa cinza de dois andares com fachada simples, oficina anexa com neon vermelho e quintal de convívio à direita. Vandalismo leve previsto para o Posto Octane. Interior da oficina pendente. Estudo cotado em `docs/viloes/ref/garagem_viloes_planta_cotada.png`, baseado na malha `cidade_v3.glb`. A casa e a oficina ainda são referências conceituais.
- 2026-12-04: 17 referências externas da Garagem dos Vilões reunidas na pasta `garagem vilões/` na raiz do projeto: nove versões conceituais, seis vistas externas, mapa e planta cotada. A pasta tem `.gdignore` para manter as imagens fora da importação pelo Godot.
