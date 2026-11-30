# Pack Shift Rivals — Resumo do Jogo e Status Atual

**Última atualização:** 29/11/2026  
**Engine:** Godot `4.7.2-stable` (GDScript tipado) + Blender `5.3`  
**Alvo V1:** PC (Windows 64-bit), single-player, **100% offline**  
**Último commit de jogo:** `072048c` (branch `codex/casa-principal`)

---

## 1. Resumo do Jogo

**Pack Shift Rivals** é um jogo 3D estilizado de **colecionismo de carrinhos em miniatura + corridas táticas automáticas com cartas**, ambientado em uma cidadezinha compacta com estética **"Simulador Indie da Steam+"** (na linha de *Supermarket Simulator* e *TCG Card Shop Simulator*, com um toque extra de detalhe).

### Como funciona o loop principal
1. **Explorar a cidade em 3D (Primeira Pessoa):** andar livremente (`WASD`, `Shift` para correr, mouse para olhar, `E` para interagir) pela rua, praça, sua casa, lojas e bar.
2. **Comprar pacotes nas 3 lojas:** adquirir pacotes de **miniaturas colecionáveis** e pacotes de **cartas táticas consumíveis** com probabilidades transparentes.
3. **Escanear em casa:** exibir as miniaturas físicas na estante 3D do quarto e passá-las no **scanner do PC** para desbloqueá-las permanentemente nas corridas.
4. **Inspecionar rivais e montar estratégia:** antes de aceitar um desafio (1v1 ou Campeonato com 8 carros), ver o carro, a classe e as 3 cartas do adversário para escolher a melhor miniatura escaneada + até 3 cartas táticas (respeitando o teto de classe da prova).
5. **Assistir e virar a corrida (Câmera Isométrica Dinâmica):** os carrinhos correm automaticamente (sem direção manual), e você decide o momento exato de disparar suas cartas (`1`, `2`, `3`) — com troca automática/manual de câmeras (`C` trava perto, `V` alterna ângulo, scroll dá zoom).
6. **Evoluir na cidade:** ganhar moedas, desbloquear troféus nos Campeonatos da Praça, enfrentar rivais mais fortes no **Bar Rota 88** e completar o álbum de 12 miniaturas.

---

## 2. Tudo o que já fizemos até agora

### Base Técnica e Arquitetura (M0 + M1)
- [x] Projeto configurado na **Godot `4.7.2-stable`** com Git, documentação completa (`docs/`) e regras claras.
- [x] **Simulação de corrida determinística** (`RaceSimulation` a 60 Hz fixos), 100% desacoplada do FPS de renderização (validada em 30 / 60 / 144 FPS).
- [x] **Câmera 3D dinâmica estilo transmissão**, com trava próxima no carro do jogador (`C`), troca de ângulos (`V`) e zoom no scroll.
- [x] **IA de bots determinística** com 4 personalidades diferentes (agressivo, defensivo, oportunista e equilibrado).

### Conteúdo Jogável da V1 (M2 a M5)
- [x] **12 carrinhos originais** (Classes C, B e A), distribuídos em **5 silhuetas 3D** e **5 raridades** (Comum a Lendário — raridade muda o visual/acabamento, sem quebrar o balanceamento da classe).
- [x] **6 cartas táticas consumíveis** com regras auditáveis e limite por corrida:
  - `Turbo`, `Míssil` (máx. 1x por corrida), `Gelo`, `Escudo`, `Recuperação` e `Impulso Final` (só ativa na última volta).
- [x] **4 pistas 3D contrastantes:**
  - *Circuito Oval Greybox* (equilibrada)
  - *Avenida do Porto* (retas longas — favorece velocidade máxima)
  - *Circuito Técnico da Praça* (curvas travadas — favorece `handling`/aceleração)
  - *Arena dos Campeonatos* (pista larga de 13,5m para 8 carrinhos simultâneos)
- [x] **Cidade 3D em Primeira Pessoa com interiores entráveis:**
  - **Sua Casa:** mesa com PC, teclado, mouse, scanner iluminado, estante 3D com suas miniaturas reais, prateleira de troféus e pôsteres.
  - **3 Lojas com catálogos próprios:** *Loja MiniBox* (iniciante), *Garagem Turbo Pro* (pacotes táticos/intermediários) e *Boutique Colecionador* (inclui Cofre com Raro+ garantido), todas com vitrine de vidro, gôndolas, balcão e atendente.
  - **Bar Rota 88:** ambiente interno com balcão, luz quente e 3 rivais progressivos (Classes C, B e A).
  - **Rua & Praça de Campeonatos:** 3 rivais de rua (*Lucas*, *Marina*, *Kaio*), tráfego de carrinhos, pedestres e **2 Campeonatos oficiais de 8 carros** (com seleção de alvo `[T]`, anel 3D no alvo e troféus no pódio).
- [x] **Álbum, Scanner e Menus completos:** Menu Principal, Álbum com filtros de classe/raridade e inspeção 3D giratória (*"Ver 3D"*), tela de Opções (`settings_v1.json`), contagem `3-2-1`, pausa segura (`Esc`) e minimapa 2D ao vivo na corrida.
- [x] **Save/Load offline blindado:** `user://save_v1.json` com escrita atômica (`.tmp`) e recuperação automática por backup (`.bak`).
- [x] **Áudio 100% procedural e original:** `AudioManager` com efeitos de UI, compra/abertura de pacote, scanner, contagem, motor, cartas e pódio (sem dependências externas com direitos autorais).

### Polimento Visual "Steam Simulator+" & Build Windows (M5.5 + M6 inicial)
- [x] **5 modelos `.glb` originais modelados no Blender 5.3** (`assets/models/cars/car_style_*.glb`) com chanfro, sombreamento suave, faróis, lanternas, spoilers e rodas metálicas — já importados na Godot e aplicados nas corridas, prateleiras, estandes e tráfego.
- [x] **Materiais PBR procedurais** (`pbr_material_factory.gd`): asfalto, concreto, madeira, reboco, piso quadriculado de loja, grama e vidro de vitrine, somados a **SSAO**, **Glow sutil** e **Tonemapping Filmic**.
- [x] **VFX 3D e UI própria:** projéteis em arco 3D para Míssil/Gelo, explosões de impacto, *micro-shake* de câmera, tema escuro arredondado (`UIThemeFactory`), pórtico quadriculado e zebras vermelhas/brancas nas pistas.
- [x] **Qualidade e Build Standalone:**
  - **25/25 testes automatizados passando** (simulação, cartas, economia, save/load, campeonatos de 8 carros, pausa e configurações).
  - **Validação visual real em Vulkan** (RX 6650 XT) das cenas da cidade, interiores e corridas.
  - **Executável Windows 64-bit pronto e testado:** `exports/PackShiftRivals.exe` + `exports/PackShiftRivals.pck`.

---

## 3. Onde estamos agora (Momento Atual)

```text
[M0 Prep] ──> [M1 Corrida] ──> [M2 Vertical Slice] ──> [M3-M5 V1 Completa] ──> [M5.5 Visual Simulador] ──> [M6 Polimento & Publicação]
   OK              OK                  OK                      OK                         OK                        ▲ ESTAMOS AQUI
```

**Resumo do momento atual:**
- **Toda a V1 single-player offline já está 100% jogável de ponta a ponta** e empacotada em `.exe` standalone para Windows.
- **Saímos da fase de protótipo/greybox** e já entramos no **M6 (Polimento, Playtest Humano, Refino de Arte e Preparação de Publicação)**.
- **Escopo P3 (online, multiplayer, MMR, Roblox, mobile)** segue corretamente congelado para depois do lançamento single-player PC.

---

## 4. Próximos Passos Recomendados

1. **Playtest humano completo (agora em casa):** abrir `exports/PackShiftRivals.exe` (ou `F5` na Godot) e jogar o ciclo inteiro — andar pelas lojas, comprar pacotes, escanear, enfrentar o Bar Rota 88 e correr Campeonatos de 8 carros.
2. **Ajuste fino com base no playtest:** calibrar preços, recompensas, ritmo das corridas, sensibilidade do mouse e volume do áudio conforme a sensação jogando.
3. **Evolução visual opcional (nível Steam):**
   - Trocar os NPCs simples por personagens 3D estilizados (CC0/Quaternius/Mixamo com animações de *idle*/conversa) e adicionar mais props detalhados nas prateleiras e ruas.
   - Customizar os modelos `.glb` dos carros no Blender 5.3 se quiser variações ainda mais únicas.
4. **Backup e Publicação:**
   - Repositório já vinculado ao GitHub (`origin`); enviar os commits locais pendentes e integrar a branch de trabalho na `main`.
   - Preparar screenshots, trailer (OBS Studio) e página na **itch.io** ou **Steamworks** seguindo [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md).
