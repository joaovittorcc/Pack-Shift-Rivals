# Relatório do turno noturno — 30/11/2026

Tudo está na branch **`noite/integracao`** (é a que está aberta na pasta do projeto). Tua branch `codex/casa-principal` não mudou. **Sem push e sem merge na `main`.**

## Pronto

| Área | O que entrou | Feito por |
|---|---|---|
| Bug | Nenhuma carta podia ser usada em prova classe C. Reproduzido e corrigido | Claude |
| Classes | C, B, A, S e variantes "+"; carros S; calibragem da S | Codex e Claude |
| Save | Versão 2, que migra o save antigo | Claude |
| Praça | 3 vagas (B, A, S), rival derrotado é substituído, campeonato S | Codex |
| Bar e classe C | Rodízio C a S, escolha de pista, Lucas e Bia na C | Codex |
| Economia | Pacotes de 3 e misto, venda de duplicata, medição | Codex e Claude |
| Progressão | Tutorial pulável, objetivo, 3 missões por dia, dormir | Codex |
| Extras | Estatísticas, sons de passos e ambiente, textos coerentes | Codex |
| Visual | Acabamento da praça, vegetação própria na cidade, vento, luz de dia e noite, mural, pintura "+" | Antigravity |

## Verificação

- **12 de 12 suítes** passaram na versão final, sem `SCRIPT ERROR`, com pasta de usuário isolada.
- **Build de teste:** `exports/noite_2026-11-30/PackShiftRivals_noite.exe`. Abriu em modo sem janela sem erro de script. Tua build antiga em `exports/` não foi sobrescrita.
- **Save:** copiado antes em `C:\Users\Evojota\psr_backups\2026-11-30_0110\`.

### Desempenho (1280×720, RX 6650 XT, com outros programas abertos; há ruído)

| Vista | FPS antes | FPS final |
|---|---|---|
| Mapa de cima | 147 | 139 |
| Praça aérea | 354 | 302 |
| Entrada sul | 353 | 290 |
| Palco | 149 | 145 |
| Praça norte | 148 | 134 |
| Avenida | 153 | 131 |

Em PC mais fraco o resultado será menor; não foi testado.

## Não testado

- **Ninguém jogou.** Telas novas (venda, pacotes, missões, tutorial, cama, mesas do Bar, escolha de pista, estatísticas) foram verificadas por teste automático, não por olho.
- Sons e movimento das folhas.
- Pintura dos carros "+": não conferi visualmente.
- Visual das telas novas (item G7 do plano) não foi polido.

## Pontos para teu olhar

1. As cerejeiras escureceram para um tom salmão.
2. O texto do mural da praça não se lê de longe.
3. A classe C é a parte apertada da economia: cerca de 3,5 corridas para o primeiro pacote de carro (`ECONOMIA.md`).
4. O texto do `vault.md` anterior à seção 15 não foi todo reescrito; a seção 15 vale onde houver diferença.

## Decisões marcadas como proposta

Preços, prêmios, valores de venda, fim do bônus de +25 por duplicata, perder não troca o rival, vagas fixas B/A/S, dormir avança o dia e o objetivo do jogo.

## Roteiro de teste (20 a 30 minutos)

1. **Novo jogo** (apaga o save atual; há cópia no caminho acima). Seguir o tutorial: escanear, vencer ou correr contra Lucas usando cartas, comprar um pacote, ir à praça.
2. Na praça: ver o mural, vencer um rival B e voltar para conferir se entrou outro.
3. No Bar: escolher a pista e conferir o rodízio.
4. Vender uma duplicata no álbum e olhar o extrato no celular.
5. Conferir missões, dormir na cama e ver o dia mudar.
6. Andar de manhã, no fim de tarde e à noite, ouvindo passos e ambiente.
7. Depois, abrir teu save antigo (restaurando a cópia) e ver se carrega.

## Para aprovar

Se gostar, o próximo passo é juntar `noite/integracao` na branch de trabalho. As pastas `PSR-noite-codex` e `PSR-noite-antigravity` podem ser removidas depois; não apaguei nada.
