# Pack Shift Rivals — Resumo Completo do Jogo (Ponta a Ponta)

> **Versão:** V1 Single-Player PC (100% Offline)  
> **Engine & Pipeline:** Godot `4.7.2-stable` (GDScript tipado, Forward+) + Blender `5.3.0`  
> **Plataforma alvo:** Windows 64-bit (`exports/PackShiftRivals.exe` + `exports/PackShiftRivals.pck`)  
> **Última atualização:** 28/11/2026 (branch `codex/casa-principal`)

---

## 1. O que é o Pack Shift Rivals

**Pack Shift Rivals** é um jogo 3D estilizado de **colecionismo de carrinhos em miniatura + corridas táticas automáticas com cartas**, ambientado em uma cidade vibrante e compacta explorada em **primeira pessoa**.

A proposta une o prazer tátil de um simulador indie de coleção (abrir pacotes, organizar prateleiras, escanear miniaturas físicas em casa e caminhar pelo bairro) com corridas rápidas e estratégicas onde você não pilota no volante — você **monta o loadout** (carro da classe certa + até 3 cartas táticas) e decide o **timing exato** de disparar cada carta para virar a prova.

---

## 2. Loop Principal de Gameplay (Ponta a Ponta)

1. **Nascer em Casa (Garagem-Hub):** você começa na sua oficina residencial com moedas iniciais (`150`), 2 miniaturas físicas (`Vento GT` Classe B e `Breeze C1` Classe C) e um estoque inicial das 6 cartas táticas.
2. **Escanear Miniaturas no PC/Scanner (`[E]`):** para correr, a miniatura física precisa passar pela **estação de scan 3D** em casa. O desbloqueio de cada modelo é permanente e todas as miniaturas possuídas aparecem na **estante iluminada de 24 slots** na parede da garagem.
3. **Explorar a Cidade V3 em 1ª Pessoa:** caminhe ou corra livremente pelo bairro (9 quarteirões, 240 × 240 m) com ciclo contínuo de dia e noite, tráfego vivo, NPCs animados e minimapa/mapa interativo (`[M]`).
4. **Comprar Pacotes nas 3 Lojas:** cada loja vende pacotes com foco diferente (miniaturas ou cartas, probabilidades transparentes por raridade) e abre com animação/revelação 3D giratória. Duplicatas viram bônus de moedas automaticamente.
5. **Inspecionar Rivais e Montar Estratégia:** antes de qualquer duelo (1v1 nas ruas ou no Bar Rota 88) ou Campeonato (8 carrinhos na Praça), você vê a pista, o teto de classe, o carro e as cartas do adversário para escolher sua melhor combinação.
6. **Corrida Tática Automática:** os carros correm de forma autônoma em simulação determinística de 60 Hz enquanto você aciona suas cartas (`[1]`, `[2]`, `[3]`), escolhe alvos em campeonatos (`[T]`) e acompanha com câmera dinâmica (`[C]`/`[V]`/scroll). Cartas equipadas que não forem usadas na prova **não são consumidas**.
7. **Recompensas, Troféus e Progressão:** vitórias e pódios rendem moedas, registram notificações no celular, atualizam o extrato bancário da sessão e colocam **taças douradas 3D** permanentes no topo da estante da garagem. Todo o progresso salva localmente de forma automática e atômica.

---

## 3. A Cidade V3 (Mundo 3D e Locais)

A cena principal de exploração ([city_hub_v3.tscn](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scenes/city/city_hub_v3.tscn) + [city_hub_v3_controller.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/city/city_hub_v3_controller.gd)) combina o bairro exportado do Blender (`cidade_v3.glb`, 15 setores otimizados + 58 marcadores em `cidade_v3_manifest.json`) com acabamento dedicado para os prédios-herói:

- **Casa Principal & Garagem-Hub (`casa_v3_acabamento.glb` + `casa_v3_trofeu.glb`):**
  - **Exterior:** fachada de 2 andares com telhas curvas de terracota, portão seccional da garagem e porta frisada de carvalho (ambos animados e com colisão quando fechados), marquise com LED embutido, capacho, jardim com árvore/arbustos/flores/pedras, sacada com floreira e caixa de correio.
  - **Garagem & Oficina:** bancada contínua com PC widescreen + gabinete + teclado + mouse, **Scanner de Miniaturas** iluminado, estante principal de **24 slots reais** + prateleira superior de **5 taças 3D**, 2ª estante lateral completa com gaveteiro e miniaturas, mesa de abertura de pacotes com tapete de corte e banqueta, painel perfurado de ferramentas e carrinho vermelho.
  - **Interiores da Casa:** sala de estar mobiliada (sofá azul, mesa de centro, TV/rack, pôsteres, prateleiras), cozinha aberta (armários, pia, fogão, coifa, geladeira, cafeteira, prateleiras de canecas e mesa de jantar com 4 cadeiras e fruteira), escada reta com colisão em rampa suave (sobe e desce sem travar), quarto no 2º andar (cama, 2 criados-mudos com abajur, guarda-roupa, cortinas e vitrine iluminada) e banheiro completo (box de vidro, ducha, nicho, vaso, pia com gabinete, espelho luminoso, janela alta e prateleira).
- **As 3 Lojas Oficiais (com interiores entráveis e catálogos distintos):**
  1. **Loja 1 — MiniBox Clássica (`shop_minibox`):** voltada para iniciantes, toldo amarelo, ilhas de pacotes, pedestais giratórios e vendedor 3D animado (`npc_minibox.glb`, animações `Idle_A`/`Interact`).
  2. **Loja 2 — Garagem Turbo Pro (`shop_garagem`):** estética técnica azul, pacotes intermediários/táticos Classes B/A e atendente 3D animada.
  3. **Loja 3 — Boutique Colecionador (`shop_boutique`):** ambiente premium roxo/dourado com vitrines e **Cofre Raro+ Garantido**.
- **Bar Rota 88:** terraço externo com mesas de bistrô, toldo vermelho, neon quente e mesa interna com **3 rivais progressivos** (Classes C, B e A).
- **Praça Central & Palco Rivals Cup:** fonte central, cerejeiras rosa, carro campeão girando no pedestal, arco de festival iluminado e inscrição para os **2 Campeonatos de 8 carrinhos**.
- **Ruas, Rivais de Rua & Posto Octane:** 3 desafiantes espalhados pelo bairro (**Lucas da Esquina**, **Marina do Porto** e **Kaio da Praça**) com pedestais giratórios exibindo seus carros, tráfego real circulando em 6 rotas do manifesto (carrinhos originais + caminhonetes CC0) e **Posto Octane**.
- **Rivals Café (`rivals_cafe.tscn`):** cenário/estabelecimento adicional em integração paralela no workspace.
- **Céu Dinâmico & Ciclo Dia/Noite (`day_night_sky_controller.gd`):** shader procedural com céu azul vivo, nuvens brancas em movimento contínuo, pôr do sol dourado, noite estrelada com lua, ciclo completo de 24h (5 min/dia, iniciando às 10:30), acendimento automático de postes/vitrines ao anoitecer e atalho rápido `[N]`.

---

## 4. HUD Retrô Moderna, Celular, Mochila e Mapa

A interface de exploração ([city_hud_overlay.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/ui/city_hud_overlay.gd), [retro_hud_theme.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/ui/retro_hud_theme.gd), [city_minimap_control.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/ui/city_minimap_control.gd)) usa estética **retrô moderna** (bordas pixeladas em 9-patch, paleta azul-marinho/roxo/ciano/amarelo, 31 assets pixel art originais em `assets/ui/retro_hud/`):

- **HUD Minimalista (centro livre):**
  - **Superior esquerdo:** minimapa quadrado ao vivo da Cidade V3 (com selo `N` e seta amarela rotativa), relógio dinâmico (`HH:MM`) logo abaixo e aviso curto `"Novo objetivo — aperte [J]"` quando há missão nova não lida.
  - **Superior direito:** saldo real de moedas (`MOEDAS: <valor>`).
  - **Inferior direito:** atalho da **Mochila (`[Tab]`)** ao lado do topo inclinado do **Celular (`PhonePeek`)** com wallpaper pixel art.
  - **Inferior central:** prompt contextual `[E]` visível **somente** perto de um ponto interativo.
- **Celular Funcional (`[P]` ou clique no `PhonePeek`, `[J]` direto em Missões):**
  - Animação fluida de puxada de baixo para cima desinclinando com mola, barra de status (`PSR`, sinal, Wi-Fi, relógio real, `100%`), cabeçalho com skyline pixel art + logo `PACK SHIFT RIVALS`, **Cartão horizontal de Agenda em destaque** (com data do jogo e abas `Campeonatos` / `Rivais & Bar`) e **grade 3×2**:
    1. **Contatos** (NPCs reais da cidade + botão `"Ver no Mapa"`)
    2. **Configurações** (volumes, sensibilidade do mouse, tela cheia e pular animações — salvo em tempo real)
    3. **Missões** (múltiplos objetivos simultâneos derivados do progresso real)
    4. **Mensagens** (notificações reais de vitórias/troféus com badge vermelho dinâmico — oculto quando 0)
    5. **Banco** (saldo real, estatísticas da carreira e extrato da sessão)
    6. **Coleção** (álbum com filtros por descobertos/classe/raridade e botão `"Inspecionar 3D"`)
  - *Nota:* o Mapa não fica dentro do celular — é uma tela independente aberta por `[M]`.
- **Mochila Ilimitada (`[Tab]`):** inventário sem limite artificial de peso ou slots, com categorias (`Todos`, `Carrinhos`, `Cartas`, `Pacotes Fechados`), busca por texto e inspeção 3D.
- **Mapa Ampliado Independente (`[M]` ou `[G]`):** planta real da Cidade V3 com zoom (`+`/`-`/scroll), arraste, lista de locais coloridos e viagem rápida.
- **Polimento Visual & Qualidade de Vida:**
  - Vinheta radial suave nas bordas da tela (intensifica sutilmente ao correr).
  - Animação de caminhada em 1ª pessoa (head-bob em figura-8, leve balanço lateral, roll em curvas/strafe, respiração parado, impacto de aterrissagem e FOV dinâmico na corrida).
  - Transições fluidas ao abrir/voltar aplicativos, cascata nos cards e feedback elástico de hover/clique em todos os botões.
  - Cursor pixel art personalizado no estilo da HUD (`cursor_arrow.png` e `cursor_pointer.png`).

---

## 5. Conteúdo: Carrinhos, Cartas, Pacotes, Pistas e Desafios

### 12 Carrinhos Originais (`data/cars/*.tres`)
Distribuídos nas **Classes C, B e A**, em **5 silhuetas 3D** modeladas no Blender 5.3 (`car_style_compact`, `rally_hatch`, `sport_coupe`, `supercar`, `hypercar`) e **5 raridades** (*Comum, Incomum, Raro, Épico, Lendário* — raridade eleva acabamento visual sem quebrar o teto da classe):
- **Classe C:** `car_breeze_c1`, `car_kitsune_kei`, `car_pebble_rally`
- **Classe B:** `car_vento_gt`, `car_kuro_s2`, `car_apex_rs`, `car_sirocco_gt`, `car_solaris_v8`
- **Classe A:** `car_tempesta_strada`, `car_valkyrie_aero`, `car_aether_hyper`, `car_nova_specter`

### 6 Cartas Táticas Consumíveis (`data/cards/*.tres`)
- **Turbo** (`card_turbo`): aceleração temporária de velocidade.
- **Míssil** (`card_missile`): reduz velocidade do alvo (máx. 1 uso por corrida).
- **Gelo** (`card_freeze`): congela/desacelera o alvo temporariamente.
- **Escudo** (`card_shield`): bloqueia ataques recebidos (Míssil/Gelo).
- **Recuperação** (`card_recovery`): limpa debuffs ativos imediatamente (recusada sem debuff, evitando desperdício).
- **Impulso Final** (`card_final_surge`): boost forte liberado exclusivamente na última volta.

### 5 Pacotes nas 3 Lojas (`data/packs/*.tres`)
- `pack_cars_basic` · `pack_cards_basic` (MiniBox)
- `pack_cars_turbo` · `pack_cards_pro` (Garagem Turbo Pro)
- `pack_collector_special` (Boutique Colecionador — Cofre com Raro+ garantido)

### 4 Pistas Contrastantes (`data/tracks/*.tres`)
- **Circuito Oval** (`track_oval_greybox`): equilibrada.
- **Avenida do Porto** (`track_port_highway`): retas longas, favorece velocidade máxima.
- **Circuito Técnico da Praça** (`track_plaza_technical`): curvas fechadas, favorece `handling`/aceleração.
- **Arena dos Campeonatos** (`track_championship_arena`): pista larga para 8 carros simultâneos.

### 8 Desafios Oficiais (`data/challenges/*.tres`)
- **3 Rivais de Rua (1v1, teto Classe B):** Lucas (`rival_corner_01`), Marina (`rival_port_02`), Kaio (`rival_tech_03`).
- **3 Rivais do Bar Rota 88 (1v1):** Classes C (`rival_bar_class_c`), B (`rival_bar_class_b`) e A (`rival_bar_class_a`).
- **2 Campeonatos (8 carrinhos, 3 voltas, troféu permanente):** Campeonato da Praça Classe B (`championship_plaza_b`) e Copa dos Campeões Classe A (`championship_plaza_a`).

---

## 6. Arquitetura Técnica, Simulação, Áudio e Save

- **Separação rígida Simulação × Apresentação:**
  - [race_simulation.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/race/race_simulation.gd) roda em passo fixo de 60 Hz e é **100% determinística** (independente de 30, 60 ou 144 FPS).
  - [race_bot_controller.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/ai/race_bot_controller.gd) implementa 4 personalidades determinísticas de IA (*agressiva, defensiva, oportunista, equilibrada*).
  - [race_presenter.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/race/race_presenter.gd) cuida da pista 3D, projéteis em arco, fumaça de pneu, inclinação de carroceria, tendas/árvores CC0, minimapa ao vivo (`race_minimap.gd`), contagem `3-2-1` e câmera de transmissão.
- **Autoloads centrais:**
  - [game_state.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/core/game_state.gd): catálogo, perfil, configurações, transições de cena, extrato da sessão, objetivos dinâmicos e mensagens.
  - [audio_manager.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/core/audio_manager.gd): motor dinâmico por pitch (`engine.ogg`), derrapagem (`skid.ogg`), impacto (`impact.ogg`) + efeitos/trilhas procedurais 100% originais.
- **Persistência Blindada (100% Offline):**
  - [save_service.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/core/save_service.gd): salva em `user://save_v1.json` via escrita atômica (`.tmp`) com recuperação automática de backup (`.bak`). Transações de corrida são idempotentes (`completed_race_ids`).
  - [settings_service.gd](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/scripts/core/settings_service.gd): persiste volumes, tela cheia, sensibilidade do mouse e pulo de animações em `user://settings_v1.json`.
- **Licenças e IP:** 100% sem marcas reais; todos os modelos, texturas, áudios e animações externas (Kenney Starter Kit Racing **CC0 1.0** e KayKit Character Animations **CC0 1.0**) estão auditados em [docs/ASSET_LICENSES.md](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/docs/ASSET_LICENSES.md).

---

## 7. Controles do Jogo

### Na Cidade (1ª Pessoa)
| Tecla / Ação | Função |
|---|---|
| `WASD` / Setas | Andar |
| `Shift` | Correr (aumenta FOV e vinheta) |
| `Espaço` | Pular |
| `Mouse` | Olhar ao redor |
| `E` | Interagir (portas, portão, scanner, PC, lojas, bar, rivais, palco) |
| `P` (ou clique no celular) | Abrir / fechar Celular (Home) |
| `J` | Abrir Missões diretamente no Celular |
| `Tab` (ou `I`) | Abrir / fechar Mochila ilimitada |
| `M` (ou `G`) | Abrir / fechar Mapa ampliado da cidade |
| `N` | Avançar fase do dia (Dia / Pôr do Sol / Noite / Manhã) |
| `Esc` | Voltar 1 página no celular → fechar overlay → abrir Menu de Pausa |

### Na Corrida (Visão Isométrica Dinâmica)
| Tecla / Ação | Função |
|---|---|
| `1` / `2` / `3` | Acionar carta tática dos slots 1, 2 ou 3 |
| `T` | Alternar alvo nos Campeonatos de 8 carros |
| `C` | Travar / destravar câmera próxima no seu carro |
| `V` | Alternar ângulo de câmera |
| `Scroll` | Zoom da câmera |
| `Esc` | Pausar corrida (congela simulação e bloqueia consumo de cartas) |

---

## 8. Qualidade, Testes e Executável

- **Suítes automatizadas (Godot `--headless`, todas passando):**
  - `tests/unit/test_race_simulation.gd` — **13/13** (determinismo 30/60/144 FPS, cartas, limites, pistas contrastantes).
  - `tests/unit/test_m2_systems.gd` — **6/6** (catálogo, scanner obrigatório, pacotes, teto de classe, consumo de cartas, save/backup recovery).
  - `tests/unit/test_m4_m5_championship_and_polish.gd` — **6/6** (campeonato 8 carros, alvo `[T]`, Impulso Final, pausa segura, 3 lojas, troféus e configurações).
  - `tests/unit/test_casa_principal.gd` — **Passou** (materiais, 24 slots + 5 troféus, colisão, entrada, cozinha, subida/descida da escada, banheiro, portas e scanner).
  - `tests/unit/test_hud_and_phone.gd` — **32/32** (saldo real/grande, relógio, grade 3×2 sem app Mapa, 0/múltiplos objetivos, `J`/`Esc`/`Tab`/`M`/`P`, badge dinâmico de mensagens, zero vazamento de movimento).
- **Build Windows standalone:** [exports/PackShiftRivals.exe](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/exports/PackShiftRivals.exe) + [exports/PackShiftRivals.pck](file:///c:/Users/Evojota/dev/Godot/Pack%20Shift%20Rivals/exports/PackShiftRivals.pck) validados com boot real e capturas em Vulkan (AMD RX 6650 XT, 720p e 1080p).

---

## 9. Fora de Escopo na V1 (P3 Congelado) e Próximos Passos

**Congelado para pós-V1 (P3):** multiplayer online, MMR/ranqueadas, backend/nuvem, trocas entre jogadores, versão Roblox, mobile e cidade gigante.

**Próximos passos recomendados:**
1. Concluir a integração paralela do **Rivals Café** (`rivals_cafe.tscn`) e dos demais **NPCs animados** (Boutique, Bar Rota 88 e 3 rivais de rua).
2. Fazer o merge da branch `codex/casa-principal` na `main` após validação em playtest no `.exe`.
3. Refinar o interior das demais lojas/Bar no mesmo patamar da Casa e MiniBox, fazer playtest externo de economia/balanceamento e preparar materiais da página (itch.io / Steam).
