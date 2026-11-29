# Release Checklist — V1 PC Single-Player Offline (M6)

Baseado na Seção 35 e Seção 61 de `docs/PLANO_MESTRE.md`.

## Qualidade Técnica (Pronto / Validado)

- [x] Jogo 100% jogável offline, sem dependência de internet ou conta externa.
- [x] Menu Principal com `Continuar`, `Novo Jogo`, `Opções` e `Sair`.
- [x] Save/Load offline versionado (`user://save_v1.json`) com gravação atômica e recuperação automática de `.bak`.
- [x] 3 lojas distintas (`MiniBox`, `Garagem Turbo`, `Boutique Colecionador`), Bar Rota 88, Praça de Campeonatos e Sua Casa com estante 3D + troféus.
- [x] 12 carros originais (Classes C, B, A; 5 raridades independentes de desempenho), 6 cartas consumíveis, 4 pistas 3D, duelos 1v1 e Campeonatos de 8 carrinhos.
- [x] Simulação determinística independente de FPS, pausa segura sem gastar cartas e 25 testes automatizados passando.
- [x] Áudio 100% procedural/original (zero risco de copyright) com controles independentes de volume.

## Etapas Humanas para Publicação (M6 — Dependem do Criador)

- [x] Instalar **Godot 4.7.2 Export Templates** (`%APPDATA%\Godot\export_templates\4.7.2.stable`, instalado e verificado em 2026-11-28).
- [x] Exportar build Windows 64-bit (`exports/PackShiftRivals.exe` + `.pck`, fora do Git) e validar execução standalone fora do editor (`exit code 0`, 2026-11-28).
- [ ] Playtest completo com amigos/testadores externos sem dar instruções prévias (avaliar ritmo, economia e legibilidade).
- [ ] Substituir placeholders 3D prioritários por modelos polidos `.glb` feitos no Blender (opcional antes da demo; recomendado antes da Steam).
- [ ] Criar arte da loja (capsule, ícone, screenshots reais e trailer gravado com OBS Studio).
- [ ] Publicar demo no **itch.io** e/ou configurar página oficial no **Steamworks** (conferir taxa Steam Direct e prazos vigentes da Valve).
