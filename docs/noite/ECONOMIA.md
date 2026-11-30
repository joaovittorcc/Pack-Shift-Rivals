# Economia [PROPOSTA] — medição de 30/11/2026

Ferramenta: `tests/tools/economy_report.gd`. Premissas: 55% de vitórias, 2 cartas gastas por corrida, carta a 20 moedas. São premissas, não dados de jogador.

| Classe | Ganho médio por corrida | Líquido (descontando cartas) |
|---|---|---|
| C (antes da rodada 2: só o Bar) | 66 | 26 |
| B | 99 | 59 |
| A | 154 | 114 |
| S | 243 | 203 |

- Pacote de 1 carro (90): cerca de 3,5 corridas na C, 1,5 na B.
- Cofre do Colecionador (280): cerca de 11 corridas na C, 1,4 na S.
- Nenhum pacote se paga só revendendo (teto de revenda supondo tudo duplicado).

## Ajustes feitos
- Rivais da praça receberam prêmio de participação por classe (B 45, A 60, S 90); antes herdavam 35.
- Preços de pacotes e prêmios de vitória não mudaram.

## Para o criador testar
A classe C é a parte apertada. Se o começo parecer lento, o ajuste mais simples é subir a participação nas provas C.

## Classes (soma do tempo nas 4 pistas, sem cartas)
C 183,2 s · B 170,3 s (7,0% mais rápida) · A 156,6 s (8,0%) · S 146,5 s (6,5%). A velocidade máxima da S está no teto (100).
