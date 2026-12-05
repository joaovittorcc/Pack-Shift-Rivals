# Tarefa para o Antigravity: 10 pistas (imagens de referência)

## Contexto

Jogo **original** meu (Pack Shift Rivals): corrida automática de carrinhos em miniatura. Preciso de uma imagem de referência por pista. A pista 3D será construída depois no Godot a partir dessas imagens. Sua tarefa é **só gerar imagens**.

## Fluxo obrigatório (uma pista por vez)

1. Gere **somente** a pista da vez (comece pela P01).
2. Mostre a imagem e **pare**. Espere minha resposta.
3. Se eu pedir mudança ("não gostei", "muda isso"), edite a última imagem mudando **só o que pedi** e mostre de novo.
4. Quando eu disser **"aprovado"**:
   - salve a imagem em `docs/pistas_ref/aprovadas/Pxx_nome.png`;
   - gere a **vista de cima** (instrução no fim deste arquivo) e salve em `docs/pistas_ref/aprovadas/Pxx_nome_topo.png`;
   - confira com a seção da pista se o traçado bate curva por curva.
5. Só passe para a próxima quando eu mandar.

Não mexa em mais nada do repositório. Não toque na pasta `NOVOS MODELOS 3D/`. Sem commit, sem push.

## Estilo (igual para todas)

**Um único estilo e um único tema nas 10 pistas:** o da imagem de referência. Campo e fazenda: grama verde, árvores low poly, barrancos de terra, cercas de madeira, lagoas, pedras, flores, luz quente de fim de tarde. **Proibido:** neon, cidade, noite, neve, deserto, praia. Outros temas virão depois.

Referência: `docs/pistas_ref/referencias/estilo_aprovado.jpg`. Anexe essa imagem em toda geração.

Prompt base (em inglês), seguido da descrição da pista da vez traduzida fielmente:

```
Concept art for my own original game about miniature toy car racing. Match the style of the attached reference image: clean stylized LOW POLY 3D diorama, faceted shapes, the whole track built on a thick square base with a polished dark wood border, plain dark charcoal background, warm soft late-afternoon lighting with long soft shadows. Countryside and farm theme only: green grass, low poly trees, earth banks, wooden fences, ponds, rocks, flowers. No neon, no city, no night, no snow, no desert, no beach. High isometric 3/4 camera, the ENTIRE circuit visible with nothing cropped. The road is wide dark asphalt with white edge lines and red and white curbs on corners. The track is the main subject; scenery never hides the road. No cars, no people, no text, no logos, no UI. Square 1:1, highest resolution.
```

## Regras de traçado (valem para todas)

- Circuito **fechado** e contínuo, uma única estrada, sem bifurcação e sem beco sem saída.
- Onde a pista cruza com ela mesma, um trecho passa **por ponte** e o outro **por baixo**. Nunca cruzamento no mesmo nível.
- Loop vertical: sempre no meio de uma reta, com rampa de entrada suave, saída deslocada para o lado (a estrada não bate nela mesma) e suportes visíveis.
- Largura conforme o número de corredores, com **vagas de largada pintadas no chão** na mesma quantidade:

| Corredores | Largura (em carros lado a lado) | Vagas na largada |
|---|---|---|
| 2 | 3 | 2 |
| 4 | 5 | 4 |
| 6 | 7 | 6 |
| 8 | 9 | 8 |

- Bússola usada abaixo: **norte = fundo do diorama**, sul = perto da câmera, oeste = esquerda, leste = direita.

---

# Pistas de 2 corredores

## P01 — Campo Quadrado · 2 corredores · fácil

**Ideia:** a mais simples, quase igual à referência. Base média. Altura: plana.

**Cenário:** grama em tons suaves, barranco baixo no norte, grupos de árvores redondas, cercas de madeira, 3 lagoas pequenas, pedras, flores, miolo gramado aberto.

**Traçado (anti-horário):**
1. **Largada:** reta sul, sob um portal de madeira, indo para leste.
2. **C1:** curva de 90°, raio médio, sudeste.
3. **Reta leste:** subindo para o norte.
4. **C2:** curva de 90°, nordeste.
5. **Reta norte:** indo para oeste, ao pé do barranco.
6. **C3:** curva de 90°, noroeste.
7. **Reta oeste:** descendo para o sul.
8. **C4:** curva de 90°, sudoeste, voltando à largada.

## P02 — Anel do Lago · 2 corredores · fácil

**Ideia:** formato de feijão em volta de um lago, uma ponte. Base média. Altura: suave.

**Cenário:** lago grande no centro com ilhota e salgueiro, deque de madeira, juncos, patos, bancos de madeira, cercas, árvores redondas.

**Traçado (horário):**
1. **Largada:** reta oeste, indo para o norte, portal de troncos.
2. **C1:** curva longa e aberta no noroeste, virando para leste.
3. **Reta norte curta:** entre árvores.
4. **C2:** ondulação para dentro (o "umbigo" do feijão): curva suave para o sul em direção ao lago.
5. **C3:** volta suave para leste-norte, completando a ondulação.
6. **C4:** curva grande de 180° no lado leste, descendo.
7. **Ponte:** reta sul atravessando um braço do lago numa ponte de madeira em arco (sobe e desce).
8. **C5:** curva média no sudoeste, subindo para a largada.

## P03 — Vila Rural · 2 corredores · médio

**Ideia:** curvas em ângulo reto, formato de "L", com chicane. Base média. Altura: plana com uma lombada.

**Cenário:** vilazinha de fazenda: casas de madeira com telhado vermelho, poço, feirinha de frutas, hortas, carroça, cercas, árvores redondas.

**Traçado (anti-horário):**
1. **Largada:** reta sul longa, para leste, portal de madeira.
2. **C1:** 90° fechado no sudeste, virando para o norte.
3. **Reta leste curta:** até o meio da base.
4. **C2:** 90° à esquerda, virando para oeste (canto interno do "L").
5. **Reta do meio:** para oeste até o centro.
6. **C3:** 90° à direita, subindo para o norte.
7. **Reta com lombada:** pequena subida e descida.
8. **C4:** 90° no norte, virando para oeste.
9. **C5–C6 (chicane):** esquerda e direita rápidas entre fardos de feno e cercas.
10. **C7:** 90° no noroeste, virando para o sul.
11. **Reta oeste longa:** descendo.
12. **C8:** 90° no sudoeste, voltando à largada.

---

# Pistas de 4 corredores

## P04 — Oito da Fazenda · 4 corredores · médio

**Ideia:** formato em **8** com ponte. Base grande. Altura: um viaduto.

**Cenário:** celeiro vermelho, moinho de vento, plantação de trigo, fardos de feno, trator, cerca, espantalho, pomar.

**Traçado:**
1. **Largada:** reta sudoeste, indo em diagonal para nordeste.
2. **Subida:** rampa suave rumo ao centro.
3. **Ponte:** viaduto de madeira no centro, passando **por cima** do outro trecho.
4. **Descida:** do outro lado, rumo ao nordeste.
5. **C1:** curva grande de 270° no lobo leste, no sentido horário, contornando o moinho, saindo no sudeste em diagonal para noroeste.
6. **Passagem inferior:** cruza o centro **por baixo** da ponte.
7. **C2:** curva grande de 270° no lobo oeste, no sentido anti-horário, contornando o celeiro, voltando à largada.

## P05 — Subida do Morro Verde · 4 corredores · médio

**Ideia:** sobe a montanha, atravessa túnel, desce em zigue-zague. Base grande. Altura: **alta**.

**Cenário:** morro gramado alto no norte, árvores e pinheiros verdes, cabanas de madeira, riacho, ovelhas, cercas.

**Traçado (anti-horário):**
1. **Largada:** reta sul no vale, para leste.
2. **C1:** curva aberta no sudeste, começando a subir.
3. **Reta leste inclinada:** subida constante para o norte.
4. **C2:** curva inclinada (banked) no nordeste.
5. **Túnel:** reta para oeste atravessando o topo do morro, boca de entrada e de saída bem visíveis.
6. **Mirante:** saída do túnel em platô no noroeste, com guarda-corpo.
7. **C3:** grampo de 180° à esquerda, descendo, voltando para leste.
8. **C4:** grampo de 180° à direita, descendo, voltando para oeste.
9. **C5:** curva de 90° no oeste, descida final para o sul.
10. **C6:** curva média no sudoeste, entrando na reta de largada.

## P06 — Vale das Pontes · 4 corredores · difícil

**Ideia:** um vale corta a base e a pista o atravessa duas vezes. Base grande. Altura: platôs altos e fundo do vale.

**Cenário:** um vale verde com rio corta a base e barrancos de terra nos dois lados, arco natural de pedra coberto de grama, árvores, flores, rochas, roda d'água.
O vale corre de **norte a sul** pelo meio da base.

**Traçado (horário):**
1. **Largada:** reta oeste sobre o platô esquerdo, indo para o norte.
2. **C1:** curva no noroeste, virando para leste.
3. **Ponte 1:** ponte suspensa de cordas e madeira cruzando o vale no norte.
4. **C2:** curva no nordeste, descendo para o sul.
5. **Arco:** reta passando sob o arco natural.
6. **C3–C4:** S suave (direita e esquerda) entre rochas, descendo de altura.
7. **C5:** curva no sudeste, virando para oeste.
8. **Ponte 2:** ponte de pedra em arco cruzando o vale no sul.
9. **Rampa:** subida de volta ao platô esquerdo.
10. **C6:** curva no sudoeste, entrando na reta de largada.

## P07 — Loop do Girassol · 4 corredores · difícil · **primeiro loop**

**Ideia:** reta no meio dos girassóis com **1 loop vertical** grande. Base grande. Altura: média.

**Cenário:** campos de girassol, celeiro no leste, moinho de vento, lago no sul, pomar, fardos de feno, morro baixo no norte.

**Traçado (anti-horário):**
1. **Largada:** reta sul entre girassóis, para leste.
2. **Loop:** no meio da reta sul, um loop vertical vermelho com suportes brancos, saída deslocada para o lado.
3. **C1:** curva inclinada no sudeste, contornando o celeiro.
4. **Subida:** reta leste subindo o morro.
5. **C2:** curva no nordeste, no alto.
6. **C3–C5:** três curvas em S na crista do morro, indo para oeste.
7. **C6:** curva no noroeste, descendo.
8. **Passarela do lago:** reta oeste sobre uma passarela de madeira avançando no lago.
9. **C7:** curva no sudoeste, de volta à largada.

---

# Pistas de 6 e 8 corredores

## P08 — Bosque Suspenso · 6 corredores · difícil

**Ideia:** circuito longo em dois níveis, com saca-rolha. Base **muito grande**. Altura: dois andares.

**Cenário:** bosque verde denso, árvore gigante no centro, rio com cachoeira, cogumelos, casas na árvore.

**Traçado (anti-horário):**
1. **Largada:** reta sul larga, para leste.
2. **C1:** curva aberta no sudeste.
3. **C2–C3:** S ao longo do rio, rumo ao norte.
4. **Saca-rolha subindo:** hélice de uma volta e meia em torno de um rochedo no nordeste, com pilares.
5. **Passarela alta:** reta elevada para oeste sobre pilares de madeira, passando ao lado da copa da árvore gigante.
6. **C4:** curva larga elevada no noroeste.
7. **Salto da cachoeira:** ponte curva passando em frente à cachoeira.
8. **Descida:** rampa longa para o sul.
9. **C5:** grampo no oeste.
10. **C6:** curva final no sudoeste, de volta à largada.

## P09 — Grande Fazenda Looping · 8 corredores · muito difícil

**Ideia:** fazenda gigante, **2 loops** e viaduto. Base **muito grande**.

**Cenário:** fazenda enorme: celeiros, silos, moinhos, plantações em faixas, trator, pomar, rio, vacas e ovelhas (sem esconder a pista).

**Traçado (horário):**
1. **Largada:** reta sul muito larga, para **oeste**, portal de madeira e arquibancada.
2. **C1:** curva inclinada no sudoeste, subindo para o norte.
3. **Loop 1:** no meio da reta oeste, loop vertical com borda azul.
4. **C2:** curva no noroeste, virando para leste e começando a subir.
5. **Viaduto:** reta norte elevada sobre os celeiros.
6. **C3:** curva no nordeste, elevada.
7. **C4:** curva de 90° à direita no leste, indo em direção ao centro (oeste), ainda no alto.
8. **C5:** curva de 90° à esquerda, descendo para o sul.
9. **Loop 2:** no trecho que desce pelo miolo, loop vertical com borda vermelha.
10. **C6:** curva de 90° à esquerda, voltando para leste ao nível do chão.
11. **C7:** curva no sudeste, entrando na reta de largada.

## P10 — Festival do Campeão · 8 corredores · final

**Ideia:** a maior de todas, junta tudo: loop, saca-rolha, ponte sobre a própria pista, túnel e curvas inclinadas. Base **gigante**.

**Cenário:** festa do campo ao entardecer: arquibancadas de madeira vazias, tendas listradas, bandeirinhas, balões, pódio no centro com taça dourada gigante, grandes árvores, túnel de pedra e grama.

**Traçado (anti-horário):**
1. **Largada:** reta sul principal, para leste, com 8 vagas e portal dourado.
2. **C1:** curva muito inclinada (parede) no sudeste.
3. **Loop:** loop vertical dourado na reta leste, indo para o norte.
4. **C2:** curva no nordeste, virando para oeste.
5. **Túnel:** reta norte passando sob a arquibancada.
6. **C3:** curva no noroeste, virando para o sul.
7. **Saca-rolha subindo:** hélice de uma volta no oeste.
8. **Grande ponte:** reta elevada atravessando o miolo para leste, por cima do pódio.
9. **C4:** grampo de 180° à direita no alto, perto do lado leste (por dentro do loop), voltando para oeste.
10. **Descida:** rampa longa até o chão.
11. **C5–C6:** chicane rápida no sudoeste.
12. **C7:** curva final, de volta à reta de largada.

---

## Vista de cima (só depois do "aprovado")

Anexe a imagem aprovada e use:

```
Show this exact same track from directly above, top-down orthographic view, keeping the identical road layout, bridges, loops, tunnels and start grid. North at the top. Whole circuit visible, no text.
```
