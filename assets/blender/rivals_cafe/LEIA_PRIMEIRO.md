# RIVALS — Café & Coleções | reconstrução 3D modular, v0.1

Este pacote é uma reconstrução geométrica procedural, não uma réplica pixel a pixel da arte conceitual. A referência de fachada e dois interiores está incluída. Dimensões assumidas: interior de aproximadamente 12 × 15 m e pé-direito de 4 m; conferir com a cena real. A frente é o lado da entrada (GLB: +Z). Escala em metros. A fachada é um módulo térreo; o pavimento superior da construção atual deve ser preservado/adaptado na Godot, se necessário.

## Arquivos
- `Rivals_Cafe.glb`: modelo com materiais e texturas embutidas; 387 malhas, 87.964 triângulos.
- `abrir_no_blender.py`: script para Blender 4.x que importa o GLB, organiza coleções, adiciona iluminação e três câmeras, marcadores e salva um .blend. Não foi executado neste ambiente (Blender indisponível).
- `gerar_modelo.py`: fonte procedural para reconstruir a geometria; depende de numpy, trimesh e Pillow e das fontes DejaVu indicadas no script.
- `Referencia_aprovada.png`: arte original fornecida pelo usuário.
- `Previa_geometria.png`: visualização ortográfica simplificada do GLB (sem luzes realistas, texturas de pôsteres ou transparência).

## Godot 4
1. Copie o GLB para `res://assets/loja/`, deixe o importador terminar e instancie-o em uma cena de teste. Ajuste posição e escala contra o protótipo atual.
2. Crie uma cena wrapper para colisões, iluminação, navegação e interações; não edite a cena importada diretamente. O GLB não inclui colisões, NPCs nem lógica. Adicione StaticBody3D e BoxShape3D para paredes, balcão e móveis necessários; não use colisão detalhada em todos os pequenos objetos.
3. Preserve a entrada livre. Coloque o NPC vendedor atrás do balcão, pontos de compra junto às estantes e NPCs desafiáveis nas mesas. Posicione luzes OmniLight3D/SpotLight3D quentes sob pendentes; os materiais emissivos do GLB por si só não iluminam o ambiente em tempo real.
4. Confira os materiais transparentes em Godot. Para gameplay top-down, teste ocultar a coleção Teto_REMOVIVEL, vigas e paredes que bloqueiam a câmera. Calçada é opcional. As malhas com prefixo igual fazem parte de um mesmo módulo.
5. Ajuste a fachada térrea ao prédio atual, mantendo a estrutura superior da cidade e sem alterar sistemas existentes desnecessariamente.

## Blender
Abra o GLB em File > Import > glTF 2.0. Para a versão com coleções, câmeras e luzes, abra `abrir_no_blender.py` na área Scripting, com o GLB na mesma pasta, e execute Run Script. O script limpa a cena atual: use um arquivo novo. Salve o projeto. Confira os três ângulos antes de aprovar.

## Pendências de fidelidade
O layout foi inferido das imagens, que não contêm medidas nem plantas. Miniaturas, folhagem, mobiliário, letreiro e grafismos são aproximações estilizadas; a entrada está aberta por opção de gameplay e a referência tem porta envidraçada. O prédio superior, cidade e iluminação final não foram reconstruídos. O GLB foi reaberto e sua estrutura validada programaticamente; não houve renderização no Blender nem teste real na Godot. Esta versão deve passar por revisão visual no motor, ajustes de proporções, materiais, arredondamentos, detalhamento e comparação com a referência antes de substituir a cena final.
