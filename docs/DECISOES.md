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
