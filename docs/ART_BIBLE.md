# Art Bible & Pipeline de Assets (M3–M5)

## Direção Visual Confirmada

- **Exploração Urbana (Cidade, Casa, Lojas, Bar, Praça):** 3D estilizado em **Primeira Pessoa** (`FOV 72°`, iluminação solar limpa, fachadas coloridas reconhecíveis, tráfego e pedestres leves).
- **Corridas (1v1 e Campeonatos 8 Carros):** 3D em **câmera isométrica/inclinada dinâmica** com troca automática entre 4 enquadramentos (Diagonal Direita, Vista de Cima, Diagonal Esquerda, Foco no Pelotão), trava próxima no carro (`C`), avanço de ângulo (`V`) e zoom no scroll.
- **Identidade das Miniaturas:** 5 silhuetas originais (`COMPACT`, `SPORT_COUPE`, `RALLY_HATCH`, `SUPERCAR`, `HYPERCAR`), diferenciadas por forma, acabamento metálico/brilho e cores próprias — **nunca copiar marcas, logotipos ou designs reais**.

## Pipeline Blender → Godot (`.glb`)

1. Modelar no **Blender 5.3** com frente apontando para `-Z`, pivô no chão (`Y = 0`) centralizado em `X/Z`.
2. Comprimento padrão aproximado: `2.4m–3.1m` na escala da pista (ou ajustar escala uniforme na cena da miniatura).
3. Exportar em **glTF 2.0 (`.glb`)** dentro de `assets/models/cars/`.
4. Conferir importação na Godot 4.7.2, testar na câmera de corrida, no preview 3D do Scanner e na Estante da Casa.
5. Registrar autoria/licença de qualquer asset externo em `docs/ASSET_LICENSES.md` (atualmente 100% dos meshes e áudios são procedurais/originais).
