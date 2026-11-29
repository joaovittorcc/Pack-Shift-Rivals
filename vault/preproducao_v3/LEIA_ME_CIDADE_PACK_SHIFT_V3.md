# Pack Shift Rivals — Cidade V3

## Conteúdo
- `gerar_cidade_pack_shift_rivals_v3.py`: gerador completo independente da V2; Python para Blender.
- `LEIA_ME_CIDADE_PACK_SHIFT_V3.md`: este guia, incluindo integração Godot.
- `referencias/`: artes conceituais escolhidas nesta conversa, para orientar o refinamento. Não são renderizações do script.

## Executar no Blender
1. Faça backup do seu trabalho. Abra **um arquivo Blender novo e vazio**: o gerador remove objetos da cena atual e reconstrói o mapa da V2 com o mesmo layout.
2. Em Scripting, abra o `.py` e pressione Run Script. Não execute no Python comum; ele usa `bpy`.
3. Aguarde o fim. Por padrão, salva `PackShiftRivals_Cidade_V3.blend` e `PackShiftRivals_Cidade_V3.json` na pasta de usuário (`C:\Users\SEU_USUARIO` no Windows). Também tenta exportar o `.glb` no mesmo diretório. Se a exportação falhar, confira o console: o BLEND e JSON são salvos antes dela.
4. Use Material Preview ou Rendered para ver os materiais. Selecione a câmera 06 para fachada da casa, 07 para garagem, 08 para sala, 09 para quarto. Numpad 0 alterna a câmera ativa.
5. Para prévia noturna, altere `NIGHT_PREVIEW = True` no topo do script e execute **em outra cena vazia**, usando outro `OUTPUT_BLEND` para preservar a versão diurna. Os objetos de luz de rua estão numa coleção separada. Não é um ciclo animado de dia/noite.
6. `EXPORT_GLB = False` permite gerar só o BLEND e JSON. `USE_CYCLES_PREVIEW = True` é opcional para render de inspeção mais pesado. O padrão tenta Eevee.

## O que foi alterado
Mantém a implantação da V2: 240 × 240 m, 9 quarteirões, avenida de quatro faixas + estacionamento, três lojas, bar, posto, praça e skatepark. A casa do protagonista foi substituída por um sobrado creme e azul, com telhados terracota, garagem com portão independente, jardim, sala/cozinha, escada, quarto e banheiro. A garagem contém bancada PC/scanner, mesa de pacotes, prateleiras de coleção vazias e espaço de expansão. A cena tem materiais procedurais de prévia, luzes reais nos postes e ambientes, novas câmeras e marcadores. A geometria continua estilizada e modular; as referências mais detalhadas são uma meta artística, não uma promessa de reprodução exata.

## Integração Godot (Claude Code / Codex / Antigravity)
- Importar o GLB como arte, preferencialmente numa cena de teste isolada. Não sobrescrever a cena de gameplay existente. Preservar a escala de 1 unidade = 1 metro. O JSON converte coordenadas Blender (X,Y,Z) para Godot (X,Z,-Y); não repetir a conversão.
- Se necessário, exportar manualmente por quarteirão ou coleção. O GLB automático reúne o mapa inteiro; não foi particionado por setor. Agrupar malhas estáticas por setor/material após medir draw calls; preservar objetos interativos independentes. Usar LOD/MultiMesh para repetidos quando adequado.
- Criar StaticBody3D/CollisionShape3D simplificados para chão, paredes, degraus, calçadas e objetos relevantes. Validar passagem nas portas, escada e circulação. O portão está aberto na prévia e precisa de animação e colisão sincronizadas no jogo.
- Usar `INTERACT_PC`, `INTERACT_SCANNER`, `INTERACT_PACK_OPEN`, `SPAWN_JOGADOR`, `COLLECTION_SLOT_01..24`, `TROPHY_SLOT_01..05`, `GARAGE_UPGRADE_ANCHOR`, `INTERACT_GARAGE_DOOR`, marcadores de lojas e NPCs. Conectar aos sistemas existentes, sem recriar a economia ou saves. As prateleiras começam vazias e devem receber as miniaturas realmente possuídas. A altura dos slots deve ser conferida visualmente conforme os modelos reais. Manter módulos de upgrade substituíveis.
- Recriar `TRAFFIC_*` como Path3D a partir do JSON; as curvas são trajetos de exemplo, não IA funcional. Criar NavigationRegion3D e NavigationMesh para pedestres, validando a topologia. Corrigir caminhos onde necessário.
- As texturas por nós procedurais e o AgX/tonemapping do Blender não são transferidos automaticamente. O GLB usa os valores básicos de materiais PBR. Recriar texturas em Godot ou fazer bake de mapas tileáveis (512–1024 px como ponto de partida). Vidro, emissão e exposição podem exigir ajustes. Configurar WorldEnvironment, DirectionalLight3D e luzes locais via JSON. Ativar sombras apenas em pontos relevantes, limitar distância e quantidade de luzes simultâneas e usar iluminação baked onde fizer sentido.
- Não confundir watts de prévia Blender com unidades Godot. O JSON inclui energia indicativa, cor, direção e alcance sugerido. Ajustar visualmente. Não instanciar centenas de luzes com sombras habilitadas ao mesmo tempo.
- Validar em PC alvo com profiler, teste de caminhada e loop completo. Objetivo 60 FPS, não desempenho garantido. Comparar screenshot ao conceito aprovado e iterar o acabamento antes da publicação.

## Limitações da entrega
A V3 foi reconstruída nesta sessão a partir do código V2, não recuperada de um ZIP anterior. A sintaxe Python e integridade do ZIP foram verificadas; o Blender não está instalado neste ambiente, então a execução bpy, GLB, renderização, colisões e performance não foram verificadas. Não inclui um `.blend` pré-renderizado: ele será gerado no seu PC. Não depende de assets externos. A organização por coleções e as malhas compartilhadas permitem editar a cena, mas ainda há trabalho de direção de arte, texturização e otimização. 
