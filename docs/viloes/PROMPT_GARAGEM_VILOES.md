# Prompt Gemini — Garagem dos Vilões

Casa com garagem clandestina onde os vilões ficam. Por enquanto **só imagem**: iterar até o criador aprovar, depois vira modelo 3D.

## Onde fica no mapa (sugestão)

A cidade é um quadrado de 9 quarteirões (240 × 240 m). A casa do jogador fica no canto **sudoeste**.

- **Recomendado: canto nordeste**, no lote da `Torre Leste` (x 84, z -83), atrás do **Posto Octane**. É o canto oposto à casa do jogador, longe do movimento. Uma garagem baixa ali fica escondida atrás do posto, mas o letreiro e a luz vermelha aparecem por cima dele quando se olha da avenida. A Torre Leste é só prédio de fundo e sairia do lugar.
- Alternativa: canto noroeste, no lote do `Edifício Brisa` (x -84, z -85), prédio baixo de fundo.

## Prompt base (copie inteiro)

```
Concept art for my own original video game (I am the creator; this is not third-party content). A hidden illegal street-racing garage where the villains of the game hang out, on the back corner lot of a small cozy town, behind a gas station. Stylized 3D game art matching a cozy semi-realistic indie simulator look (like Supermarket Simulator or TCG Card Shop Simulator): clean shapes, soft materials, warm and readable, slightly low poly, not gritty. Night scene.

The building: an old two-story brick house with a wide attached garage, roll-up metal door half open with a strong red glow spilling out onto wet concrete. Inside the garage, partially visible: a car on a lift, tool walls, tire stacks, a workbench with a laptop and race trophies. Outside: chain-link fence with a sliding gate, a few beat-up project cars under covers, oil stains, puddles reflecting the lights, a flickering old sign shape with no readable text, graffiti shapes (no words), a single security camera, a sofa and a barrel fire pit where the crew hangs out, string of bare bulbs, a pit bull doghouse (no dog). Mood: mischievous and a little dangerous, but still fits a cozy town. Color accents: deep red, toxic green and orange against dark night blue.

Camera: three-quarter view from the street at eye-level-plus, whole building visible. No people, no readable text, no logos, no real car brands. 16:9.
```

## Variações

Cole o prompt base e acrescente **uma** linha:

| Arquivo | Linha extra |
|---|---|
| garagem_v1_tijolo | `Keep the brick house exactly as described.` |
| garagem_v2_galpao | `Replace the house with a corrugated metal warehouse with rusty patches and a rooftop water tank; the crew lives in a shipping-container office on the side.` |
| garagem_v3_oficina_velha | `Make it a closed old auto repair shop from the 70s, painted-over windows, faded stripes on the facade, a vintage gas pump outside used as decoration.` |
| garagem_v4_neon_roxo | `Swap the red accent for purple and green neon tubes, more underground racing club vibe, smoke drifting out of the garage.` |
| garagem_v5_dia | `Show the same place in late afternoon daylight, quiet and suspicious, garage door closed, only a thin red light under the door.` |
| garagem_v6_visao_aerea | `Show it from high above at an angle, including the gas station in front and the street, so the placement on the corner lot is clear.` |

## Ajustes rápidos (para pedir ao Gemini depois)

- "Mais escondido": `Add tall overgrown hedges and a broken billboard frame partially covering the lot.`
- "Mais visível de longe": `Add a tall old radio antenna with a blinking red light on the roof.`
- "Menos sombrio": `Warmer lighting, more cozy, keep the red glow from the garage.`
- "Mais sombrio": `Colder blue night, heavier shadows, more smoke.`

## Regras

- Sem texto legível, logos ou marcas reais.
- Salvar as imagens em `docs/viloes/ref/<arquivo>.png`.
- Depois da aprovação: gerar também uma vista frontal reta e uma vista de cima da escolhida (para medir o modelo).
