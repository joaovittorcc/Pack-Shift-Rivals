# Prompt Gemini — Pista 01: Planície (grama, árvores e morros)

Inspiração: bioma de planícies (campo aberto, grama, árvores, morrinhos). Visual original, sem copiar o Minecraft.

## Prompt base

```
Concept art for my own original game about miniature toy car racing. One single large racing circuit built as a realistic 3D scale model on a thick square diorama base, seen from a high isometric 3/4 camera so the ENTIRE closed loop is visible. Theme: open grassy plains with rounded green hills, clusters of leafy trees, dirt cliffs on the edges of the hills, small ponds, wooden fences, flowers and a few rocks. The road is a wide, clearly readable dark asphalt track with red and white curbs, smooth curves, a start/finish arch, and real elevation: climbs, descents, banked corners and one bridge. The track is the main subject and stays fully visible; scenery is light detail around it. Stylized, cozy, polished 3D game art, soft shadows, warm late afternoon light. No cars, no people, no text, no logos, no UI. Square 1:1 image, plain dark background around the base.
```

## Versões

Gere cada uma colando o prompt base e acrescentando a linha no final.

| Arquivo | Linha para acrescentar |
|---|---|
| planicie_v1 | `Layout: wide oval with two gentle hills.` |
| planicie_v2 | `Layout: figure-eight where one section crosses over the other on a wooden bridge.` |
| planicie_v3 | `Layout: long winding circuit with S-curves around a central lake.` |
| planicie_v4 | `Layout: mountain climb to a high plateau and a fast downhill, with one short tunnel.` |
| planicie_v5 | `Style: blocky voxel-inspired terrain with stepped grass blocks, original design.` |
| planicie_v6 | `Style: smooth low-poly terrain, very clean shapes, sunset colors.` |

## Vista de cima (só da versão escolhida)

Anexe a imagem escolhida e mande:

```
Show this exact same track from directly above, top-down orthographic view, keeping the identical road layout, bridge and start line. Whole circuit visible, no text.
```

Essa imagem serve para copiar o traçado com precisão.

## Regras

- Salvar em `docs/pistas_ref/<arquivo>.png`.
- Volta inteira visível, sem cortes. Traçado confuso ou cortado: gerar de novo.
