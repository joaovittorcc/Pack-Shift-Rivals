# Cidade — lotes de atualização

Lista viva das mudanças visuais da cidade, montada a partir da volta guiada do criador (04/12/2026).
Trabalhamos **um lote por vez**: implementar, capturar dia e noite, o criador joga e aprova, só depois o próximo.

## Padrão (vale para todos os lotes)

- **Menos prédio, mais vida de bairro.** Prédio alto só no fundo e nos cantos. Perto dos caminhos do jogador: casas, lojinhas, lanchonetes, oficinas.
- **Kit procedural** em `scripts/city/city_v3_neighborhood.gd`. Cada lote vira uma malha só: as cores do kit vão como cor por vértice num material único (sRGB, saturação candy aplicada no kit). Vidro, janela, lâmpada e neon ficam em superfícies próprias. Plantas e árvores viram MultiMesh por modelo. Ela também ganha colisão em caixa. O prédio antigo sai da malha `Sector_10_Edificios`, e o colisor e os ACs dele saem do manifesto.
- **Casa cozy:**
  - parede pastel e telhado candy de duas águas com beiral
  - cantoneiras e frisos brancos
  - janelas com moldura, venezianas e floreira
  - porta com marquise e luminária
  - jardim com grama, caminho de pedras, cerca de estacas, caixa de correio, arbustos e árvore de rua
- **À noite:** cerca de 70% das janelas acendem, as luminárias de porta acendem e as vitrines brilham sem estourar.
- **Sem texto legível nem marcas.** Letreiro é cor e forma (por exemplo: o hambúrguer gigante da lanchonete).
- **Custo:** medir a avenida à noite a cada lote. Hoje o limite é ficar perto de 9 ms.

## Lote 1 — Vizinhança da casa (aprovado)

- [x] Bug: postes de energia soltos no meio da calçada (4 postes Kenney sem fiação) removidos.
- [x] Vista da porta de casa: Torre Oeste virou **lanchonete** (toldo listrado, deck com mesas e guarda-sóis, hambúrguer gigante no telhado). Residencial Alameda virou **dois sobrados**.
- [x] Prédio atrás da casa (Residencial Pinheiros) virou **sobrado lilás**.
- [x] Vista da direita (Edifício Horizonte) virou **duas casas baixas**.
- [x] Cantinho de obra (cones e barreiras) na calçada dos sobrados removido.
- Lote vazio ao lado da casa: **não mexer**. Ali entra a pista do jogador (ver Futuro).

## Lote 2 — Caminho da Loja 1 e o mar (aprovado)

- [x] **Mirante da orla** no fim da rua x = -40, colado ao anel viário (o guard-rail abre ali). É caminhável e tem colisão:
  - deck de madeira com guarda-corpo
  - pórtico alto listrado com luzinhas (dá pra ver do fim da rua)
  - quiosque de coco com teto listrado
  - bancos virados pro mar e 2 lunetas
  - varal de bandeirolas, postes e mastros com flâmulas
  - 2 luzes quentes que só acendem à noite
- [x] **Passarela de madeira** do mirante até a praia: desce acompanhando o morro, com corrimão de corda e lampiões. Na areia tem um pórtico com pranchas de surfe. É só visual (portãozinho fechado), porque o morro não tem colisão.
- [x] Lado direito do Rivals Café: **sorveteria** pastel com toldo, mesinhas, guarda-sóis e casquinha gigante no telhado. Atrás dela, **jardinzinho** com bancos, árvores e flores.
- [x] Lado esquerdo do Rivals Café: **banca de flores** com toldo listrado e baldes. Atrás dela, **bicicletário** com bicicletas, banco e canteiro.

## Lote 3 — Bar Rota 88 (aprovado)

- [x] Prédio ao lado do bar (Hotel Rota) virou **sobrado** creme com telhado teal. Ao lado dele, uma **garagem aberta** com carrinho amarelo e floreira.
- [x] Vista da frente do bar: a Galeria Central, do outro lado da avenida, virou uma **oficina de tunagem**:
  - 3 boxes com portão de enrolar; o do meio fica aberto, com carro no elevador, ferramentas e luz quente à noite
  - pneu gigante e bandeira quadriculada no telhado
  - faixa de neon teal
  - pátio com vagas pintadas e um carro tunado
  - pilhas de pneus e tambores
- Bar em si: sem mudança (o criador vai refazer). Movimentação dentro do bar: depois.

## Lote 4 — Rivals Shop (feito, aguardando aprovação)

- [x] Lado esquerdo vazio virou **estacionamento**:
  - vagas pintadas com carrinhos
  - cerca viva, canteiros e poste
  - carregadores
  - mural candy na parede norte da loja
- Gancho de história no Rivals Shop: **aguardar o criador contar.**

## Lote 5 — Praça (não mexido, aguardando o criador)

- Polimento completo; o criador não gosta do estado atual.
- Antes de mexer: pedir ao criador o que mais incomoda e o que ele quer ali (palco, feira, fonte, área dos rivais).
- Proposta para conversar:
  - fonte central menor
  - anel de bancos com pergolado e luzinhas
  - canto de feirinha com 3 barracas listradas
  - palquinho baixo virado para a avenida
  - mais árvores na borda para fechar a praça

## Lote 6 — Posto Octane (feito, aguardando aprovação)

- [x] **Chão liso** creme no lugar do piso texturizado, com faixas pintadas. Nas áreas de ladrilho, o ladrilho fica.
- [x] Loja de conveniência: toldo e deck, máquina de venda com LED, expositor de óleo e pneus, floreiras.
- [x] Calibrador.
- [x] **Lava-rápido** com arco, escovas, carrinho rosa e 2 luzes quentes à noite.
- Placas de preço sem texto: ainda não.

## Lote 7 — Prédios restantes e entorno (primeira parte feita, aguardando aprovação)

- [x] Residencial Cedro (atrás da casa ao lado do bar) virou **duas casas** viradas para o anel.
- [x] **Térreo comercial** automático nos prédios que ficaram, só nas faces a até 7 m de uma rua:
  - vitrines com produtos e brilho baixo à noite
  - porta, toldo listrado e placa sem texto
  - floreiras
- [x] ACs dos prédios começam no 2º andar (antes batiam no toldo).
- Falta: varandas e fachadas variadas nos andares de cima; entorno do anel externo.
- **Não mexer no lote da Torre Leste** (x 84, z -83): reservado para a garagem dos vilões (local decidido pelo criador; mapa em `docs/viloes/mapa_local_garagem.png`).

## Manter como está

- **Turbo Pro**: o criador gostou muito. No máximo, detalhes em volta.
- Vista ao sair da Turbo Pro olhando para a esquerda (prédios no fundo, principalmente à noite): referência do que agrada.
- Rota até o Bar 88: agrada; no máximo remodelar os prédios.

## Futuro (fora dos lotes visuais)

- **Editor de pista no lote vazio ao lado da casa:** o jogador monta a própria pista com peças e testa nela.
- **Refazer o Bar Rota 88** (o criador vai refazer).
- **Garagem dos vilões** no lote da Torre Leste (ver `docs/viloes/`).
