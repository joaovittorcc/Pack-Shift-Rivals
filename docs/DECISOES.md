# Decisões do Projeto

Registro oficial das decisões **confirmadas** pelo criador. Em caso de conflito com sugestões de `docs/PLANO_MESTRE.md`, prevalece a entrada mais recente deste arquivo.

## 2026-11-27 — Concepção inicial (do Plano Mestre v0.1)

- **Engine inicial:** Godot 4.x estável + GDScript tipado (sem .NET/C#).
- **Plataforma inicial:** PC, single-player e jogável offline.
- **Distribuição desejada:** Steam e possivelmente outras lojas (ex.: itch.io).
- **Multiplayer:** fase futura (M7), fora do MVP.
- **Roblox:** possível adaptação posterior como projeto separado (M8), fora do MVP.
- **Corrida:** automática, sem direção manual do carrinho; tempo-base consistente na ausência de cartas.
- **Câmera de corrida:** 3D com visão elevada e inclinada (estética próxima de 2.5D).
- **Estratégia:** jogador escolhe cartas de habilidade antes da corrida (carga inicial desejada: 3 cartas).
- **Consumo de cartas:** cartas de habilidade são consumíveis (uso reduz estoque no inventário) e possuem limite de ativação por corrida (ex.: 1 míssil por corrida).
- **Oponentes (bots/NPCs):** também usam cartas ativamente; antes do desafio, o jogador vê quem é o NPC, qual carrinho traz e quais cartas equipou.
- **Raridade vs. Desempenho:** raridade da miniatura **não** é sinônimo de velocidade/desempenho.
- **Classes:** provas possuem classes que restringem carros e cartas permitidos.
- **Primeiro protótipo (M1):** validar corrida automática + cartas antes de construir cidade, lojas, scanner ou pacotes.

## 2026-11-28 — Setup M0

- **Versão exata da engine travada para o início:** Godot `4.7.2-stable` (Windows 64-bit, GDScript).
- **Pasta do projeto:** `Pack Shift Rivals`.
- **Resolução inicial de viewport (provisória para testes):** `1280×720` (16:9). *(Ajustável conforme testes de câmera/UI.)*

## 2026-11-28 — Aprovação M1 e Parâmetros Iniciais M2

- **M1 aprovado pelo criador:** corrida automática 1v1 + câmera dinâmica com troca automática de ângulos (`C` trava de perto no carro, `V` alterna ângulo, scroll faz zoom) + cartas Turbo, Míssil (máx. 1x) e Gelo + bot rival determinístico.
- **Diretrizes M2 adotadas para o Vertical Slice (`[PROPOSTA M2]` — ajustáveis após playtest):**
  - **Scan permanente:** digitalizar uma miniatura no computador de casa desbloqueia o carro permanentemente para corridas.
  - **Transição para corrida:** desafiar o rival na esquina abre a ficha + loadout e entra direto na pista 3D usando o carro escaneado.
  - **Estado inicial de Novo Jogo:** `150` moedas, 1 miniatura inicial (`Vento GT`, aguardando scan) e cartas iniciais (`Turbo ×3`, `Míssil ×2`, `Gelo ×2`).
  - **Pacotes da Loja MiniBox:** Pacote de Miniaturas Série 1 (`90` moedas, 1 carro; pesos Comum 50% / Incomum 27% / Raro 15% / Épico 8%) e Pacote de Cartas Táticas (`60` moedas, 3 cartas).
  - **Duplicatas de miniatura:** acumulam contagem na coleção (`×2`, `×3`...) e concedem bônus de `+25` moedas por duplicata.
  - **Recompensas do Rival Lucas (Classe B):** `+120` moedas por vitória e `+35` moedas por participação (evita travamento da economia).
  - **Save offline:** `user://save_v1.json` com `schema_version = 1`, escrita atômica via `.tmp` e backup automático `.bak`.

## 2026-11-28 — Câmera em Primeira Pessoa na Cidade + Início do Marco M3

- **Exploração da cidade / casa / loja:** **3D em Primeira Pessoa** (`WASD` + `Shift` correr + mouse para olhar + `E` interagir), confirmado explicitamente pelo criador.
- **Corridas:** mantêm a visão **3D isométrica/inclinada dinâmica** com troca automática de ângulos (`C` trava de perto no carro, `V` pula ângulo, scroll faz zoom).
- **M3 (`P2-01` e `P2-02`) `[PROPOSTA]`:**
  - 3 pistas contrastantes: `Circuito Oval Greybox`, `Avenida do Porto` (velocidade) e `Circuito Técnico da Praça` (curvas).
  - 5 cartas consumíveis: `Turbo`, `Míssil`, `Gelo`, `Escudo` (bloqueia 1 ataque por `4.5s`) e `Recuperação` (limpa debuff ativo + `+15%` por `1.2s`; recusa sem debuff ativo).
  - 3 rivais Classe B no bairro (`Lucas da Esquina`, `Marina do Porto`, `Kaio da Praça`), um para cada pista.

## 2026-11-28 — Conclusão M3, M4 e M5 (Pré-aprovação do criador para V1 Offline)

- **Escopo V1 implementado integralmente (sem P3 congelado):**
  - **12 carrinhos originais** em 3 classes (`C`, `B`, `A`), 5 raridades (`Comum`, `Incomum`, `Raro`, `Épico`, `Lendário`) e 5 silhuetas 3D procedurais distintas (`CarMeshFactory`) — raridade permanece independente de desempenho.
  - **6 cartas consumíveis:** `Turbo`, `Míssil`, `Gelo`, `Escudo`, `Recuperação` e `Impulso Final` (só ativa na última volta).
  - **3 Lojas distintas:** `MiniBox Clássica`, `Garagem Turbo Pro` e `Boutique Colecionador` (Cofre Raro+ garantido).
  - **Bar Rota 88:** 3 desafiantes (`Classes C, B e A`) com 4 personalidades de bot (`Equilibrado`, `Agressivo`, `Defensivo`, `Oportunista`).
  - **Praça de Campeonatos (M4):** 2 eventos de **8 carrinhos simultâneos** (`Classe B` e `Classe A`) na `Arena do Campeonato` (3 voltas, pista larga `13.5m`), seleção de alvo `[T]` com mira 3D, prêmios de pódio (1º/2º/3º) e **Troféus dourados** exibidos em casa.
  - **Polimento PC (M5):** `AudioManager` 100% procedural (zero risco de copyright), `SettingsService` persistente (`user://settings_v1.json`), contagem regressiva `3-2-1-VAI`, Pausa segura na corrida (`Esc`) que impede consumo de cartas, Preview 3D giratório no Scanner/Reveal e filtros no Álbum.

## 2026-11-28 — Referência Visual Confirmada (Estilo Simulador Indie da Steam)

- **Direção artística da cidade, casa, lojas e NPCs:** visual **3D estilizado semi-realista na pegada de jogos simuladores da Steam** (ex.: *Supermarket Simulator*, *TCG Card Shop Simulator*), com um pouco mais de detalhe em materiais, iluminação e acabamento — mantendo leveza e boa performance no PC.
- **Pipeline de arte:** combinar assets base gratuitos com licença comercial verificada (`CC0` / `CC-BY` / Mixamo) editados no **Blender 5.3** + materiais PBR (`Poly Haven` / `AmbientCG`) e modelos próprios para as miniaturas de carrinhos (sempre 100% originais, sem IP automotiva real). Registrar todas as origens/licenças em `docs/ASSET_LICENSES.md`.

## 2026-11-29 — Praça Central V4 aprovada (layout) e direção "cozy"

- **Layout aprovado pelo criador** a partir da imagem de referência escolhida e da maquete no Blender: portal sul aberto pela avenida; arena central com pista de miniaturas em mesa (altura da cintura) e arquibancada em ferradura aberta para o sul; palco **Rivals Cup** ao norte (telão, pódio, troféu); pista em oito elevada no sudoeste; **3 bases de rivais** (vagas da futura rotação); fonte a leste; pergolado a nordeste; terraço de miniaturas a noroeste. **Skate removido.**
- **Direção visual pedida pelo criador:** jogo **relaxante e aconchegante** — cores quentes, verdes mais escuros, luz de fim de tarde, sem texturas "sujas" ou manchadas. Polimento, props e postes ficam para etapas seguintes.
- **Em aberto (`[ABERTO]`):** regras da rotação de rivais (frequência, elenco, dificuldade, prêmios).

## 2026-11-30 — Bar Rota 88 V2 (tamanho e visual)

- **Criador aprovou ampliar o bar** para ficar igual à prancha de referência: interior **26 × 22 m** (o antigo tinha 18 × 15). Para caber, o prédio encosta no Hotel Rota e avança 1,2 m sobre a calçada oeste; a frente ficou 4 m mais perto da avenida.
- **Visual:** fachada de tijolo com toldos listrados e neon "BAR ROTA 88"; salão com pista central com looping, mesas estofadas vermelhas com pistinhas (Classes C e B) e mesa da Lenda (Classe A).

## 2026-11-30 — Classes, rivais, pacotes e progressão

Confirmado pelo criador:

- **Classes de desempenho:** C, B, A e S. **C+, B+, A+, S+** são carros raros com pintura especial ("+" é raridade/visual, não classe acima).
- **Classe C** é o começo do jogo: rival da esquina e desafio na Loja 1; o Bar Rota 88 também tem desafios C.
- **Praça:** rivais e campeonatos das classes B, A e S. Rival derrotado sai e outro entra no lugar.
- **Bar Rota 88:** todos os tipos de desafio, de C a S, em rodízio. Escolha da pista da mesa; novas pistas entram com o tempo.
- **Economia:** rebalancear; mais variedade de pacotes (1 carro, 3 carros, misto); vender carro duplicado.
- **Progressão:** objetivo principal, tutorial e missões diárias.

Aprovado em bloco junto com o plano noturno (`docs/PLANO_NOTURNO_2026-11-30.md`) e **sujeito a ajuste após playtest `[PROPOSTA]`:** preços, prêmios, preços de venda, remoção do bônus de +25 por duplicata, perder não troca o rival, vagas fixas B/A/S, dormir na cama avança o dia e objetivo "Chegar ao topo da praça".

## 2026-11-30 — Visual cozy: beleza antes de otimização

Confirmado pelo criador:

- **Visual desejado:** confortável, cozy e relaxante, com sombras suaves e iluminação muito bem feita, principalmente à noite (LEDs).
- **Prioridade atual:** deixar bonito. **A otimização fica para uma revisão posterior.**
- O estilo Low-Poly continua em teste.

## 2026-11-30 — Vegetação V2

Aprovado pelo criador:

- Trocar as árvores da cidade pelos pacotes **KayKit Forest Nature** e **Stylized Nature MegaKit** (CC0).
- Posições fixas por regra, sem sorteio: árvores no meio-fio com espaçamento regular e uma espécie por tipo de rua (avenida: copa redonda; ruas da praça: copa quadrada; anel externo: pinheiro), 4 árvores vermelhas de destaque, canteiro com samambaias em cada árvore, vasos só em pares nas portas, sem grama solta. Praça, Bar e Rivals Shop mantêm o paisagismo próprio.

## 2026-12-01 — Loja 2 Garagem Turbo Pro (visual novo)

- **Criador aprovou as 15 pranchas** da Garagem Turbo Pro (fachada versão 4 e interior simplificado) e pediu o modelo igual à referência. Identidade da loja muda de azul/ciano para **grafite, roxo e amarelo** com o logo "R". Prédio 20 × 16 × 10 m no mesmo lote.

## 2026-12-02 — Pistas

- Estilo das pistas: **low poly em diorama** (imagem de referência em `docs/pistas_ref/referencias/`).
- 10 pistas iniciais: 3 para 2 corredores, 4 para 4, 3 entre 6 e 8; máximo de 8 corredores por pista.
- As 10 pistas iniciais seguem **um único tema**: campo/fazenda no estilo da referência. Outras artes ficam para depois.


## 2026-12-02 — Redesign Completo da HUD ("Street Rivals")

- **Direção visual aprovada para toda a interface:** estilo **Street Rivals** (referência `exports/previews/ui_redesign/referencias/street_rivals_estilo_celular_hud.webp`) em preto carbono, vermelho corrida, molduras metálicas prateadas com cantos chanfrados, detalhes quadriculados, riscos de tinta vermelha e realces amarelos/dourados — substituindo o visual retrô pixelado na HUD de exploração, celular, mochila, mapa, modais da cidade, menu principal e HUD de corrida.
- **Tipografia oficial da HUD:** família **Barlow Condensed** (títulos/HUD/botões em itálico esportivo) e **Barlow** (textos de leitura), licença **SIL OFL 1.1** em `assets/fonts/`.
- **Kit de arte próprio (`assets/ui/street/`):** 58 PNGs em RGBA (alfa real, sem halo) cobrindo 9-patches, botões, modais, cartas por raridade, barras de atributo, anel circular do minimapa com selo `N`, moldura/wallpaper do celular, logo com coroa e skyline, ícones da HUD/celular, badges de POI e cursores.
- **Prévia 3D corrigida:** `CarMeshFactory.create_preview_viewport()` passou a orientar a câmera com `Basis.looking_at` antes de entrar na árvore, corrigindo a prévia 3D vazia na revelação de pacotes e inspeção de carros.

## 2026-12-03 — Cidade: luz e vilões

- Criador aprovou o pacote de luz da cidade: vinheta suave, névoa de distância, asfalto molhado com reflexo à noite e mais postes acesos. Sem perda relevante de FPS (~2%).
- Casa dos vilões: garagem clandestina num canto meio escondido do mapa, visível de longe. Primeiro só imagens (Gemini) até aprovação. Local sugerido: canto nordeste, atrás do Posto Octane `[PROPOSTA]`.
- Esquinas: no máximo um semáforo por esquina, junto ao meio-fio e depois da faixa de pedestres; nada em cima do piso tátil nem na linha de caminhada. Cruzamento com semáforo não leva placa de pare.
- Direção visual da cidade: "fosco candy". Mais escuro e com mais sombra; materiais foscos (sem brilho plástico) e cores vivas tipo bala, com o vermelho candy de destaque. Asfalto molhado só bem leve, sem reflexo de espelho. Altera o asfalto molhado com SSR aprovado antes no mesmo dia.
- Horizonte: a cidade fica cercada por morros com dois túneis nas pontas da avenida (o tráfego entra neles), uma cidade vizinha de fundo ao norte e uma serra pintada no céu. Nada disso é jogável; o limite do jogador continua o mesmo.
- Paisagem em volta da cidade: mar ao sul (praia, píer, farol, veleiros), rio ao oeste (cachoeira e ponte), floresta ao leste (trilha e cabana) e cidade vizinha maior com bairro de casinhas ao norte.

- Cidade (2026-12-04): **menos prédio, mais vida de bairro** perto dos caminhos do jogador (casas, lojinhas, lanchonete); prédio alto só no fundo. Mudanças visuais em **lotes** aprovados um por vez (`docs/CIDADE_LOTES.md`). O **lote vazio ao lado da casa** fica reservado para o futuro editor de pista do jogador. Turbo Pro fica como está.
- Cidade (2026-12-04): Lotes 1, 2 e 3 aprovados pelo criador. Ele liberou seguir sozinho nos lotes seguintes (4, 6 e 7 feitos, aguardando aprovação). **Praça (Lote 5) só depois de conversar com o criador.**

## 2026-12-03 — Coleção Oficial de 26 Cartas Colecionáveis + Integração na UI

- **Identidade visual das cartas (`assets/ui/cards/`):** todas as **26 cartas** (6 táticas + 20 carrinhos) seguem formato vertical **5:7 (`1000×1400` RGBA)** com alfa real nos cantos chanfrados, tipografia OFL **Barlow Condensed / Barlow** em português e zero marcas reais.
- **Hierarquia por tipo e raridade:** molduras distintas para **Miniaturas** vs **Cartas Táticas** nas 5 raridades (`Comum`, `Incomum`, `Raro`, `Épico` holográfico, `Lendário` ouro campeão), acabamento especial iridescente com selo `EDIÇÃO +` nas 4 variantes `+` e verso oficial com o logo **PACK SHIFT RIVALS**.
- **Componente único + shader vivo:** `CollectibleCard` (`scripts/ui/collectible_card.gd`) + `card_holo_foil.gdshader` (`assets/shaders/ui/`) integrados nas 7 telas do jogo (revelação de pacotes com flip, álbum, mochila, inspeção 3D lado a lado, lojas, celular > coleção e HUD de corrida).
- **Chão e árvores da cidade (aprovado):** asfalto liso sem granulado; calçada em placas de concreto de 1,2 m, lote em pavers de 0,6 m e meio-fio claro. Árvores de calçada trocadas por modelos próprios finos (copa ~1,7 m, ~4,5 m de altura), mesmas posições e regra de uma espécie por tipo de rua. **Altera a Vegetação V2 de 2026-11-30** só na escolha dos modelos de árvore de rua. O pacote de ruas do zip não foi usado (sem licença).

## 2026-12-03 — NPCs

- NPCs ficam com os **modelos originais**; a correção do braço é na animação (parada calma), não regerando modelo. Os modelos em pose T foram reprovados.

## 2026-12-04 — Garagem dos vilões

- Local decidido pelo criador: **local 1**, canto nordeste, atrás do Posto Octane, no lote da `Torre Leste` (x 84, z -83). Mapa em `docs/viloes/mapa_local_garagem.png`. Visual ainda depende das imagens.

## 2026-12-04 - Exterior da casa e da garagem dos vilões

- Direção visual aceita para seguir com as referências: casa cinza de dois andares com fachada simples, oficina lateral com neon vermelho e quintal de convívio à direita, no lote da Torre Leste. A ideia de acrescentar grafites à casa foi descartada. O Posto Octane recebe marcas leves de vandalismo.
- O interior da oficina fica para uma etapa própria. Planta externa em `docs/viloes/ref/garagem_viloes_planta_cotada.png`, com dimensões propostas para conferir na blocagem.
