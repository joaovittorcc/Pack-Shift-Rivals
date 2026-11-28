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
