"""PACK SHIFT RIVALS | Plano de vegetação V2 (posições fixas por regra).

Gera data/city/vegetacao_v2.json com cada árvore, canteiro, vaso e flor da cidade.
Regras (aprovadas pelo criador em 30/11/2026):
  - Árvores no meio-fio (0,95 m da borda), espaçamento regular (~11 m), uma espécie por tipo de rua:
    avenida = copa redonda, ruas em volta da praça = copa em coluna, anel externo = pinheirinho;
    4 árvores vermelhas como destaque. Desde 03/12/2026 são árvores finas próprias
    (tools/gerar_arvores_rua.py) no lugar das KayKit/MegaKit, que eram largas demais para a calçada.
  - Nada a menos de 6 m das esquinas (faixas e semáforos), 2,4 m dos postes, 1,6 m do mobiliário,
    3,5 m das portas dos prédios; nada na frente das lojas, da casa, do posto e dos portais da praça.
  - Cada árvore ganha um canteiro de terra com duas samambaias; vasos só em pares nas portas dos prédios;
    sem grama solta na calçada. Praça V4, Bar e Rivals Shop mantêm o paisagismo próprio.
Uso: python tools/gerar_plano_vegetacao.py [veg_runtime.json]
  (o JSON opcional é o levantamento do mobiliário feito na Godot, para desviar de bancos e placas)
"""
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'data' / 'city' / 'vegetacao_v2.json'
CITY_SCRIPT = ROOT / 'assets' / 'blender' / 'gerar_cidade_pack_shift_rivals_v3.py'

GRID = [-104, -40, 40, 104]
XW = {-104: 10., -40: 11., 40: 11., 104: 10.}
YW = {-104: 10., -40: 18.4, 40: 11., 104: 10.}
AV = -40

# Retângulos (Godot x, z, largura, profundidade) onde não entra árvore de rua
EXCLUDE = [
    (-90.8, 61.4, 16.6, 12.6), (-85.8, 49.5, 11.2, 13.5),          # casa e entrada
    (-24.8, 55.6, 17.6, 19.2), (-20.5, 49.5, 9.0, 7.5),            # Loja 1 Rivals Café
    (-71.0, -23.5, 20.5, 23.0), (-51.8, -16.8, 6.2, 9.6),          # Loja 2 Turbo Pro
    (49.5, -22.6, 21.0, 21.2), (44.5, -16.5, 6.0, 9.0),            # Loja 3 Rivals Shop + calçada
    (51.5, -69.0, 38.0, 23.0),                                      # Posto
    (47.0, 49.0, 27.6, 27.6),                                       # Bar Rota 88 V2 + calçada
    (-7.0, 25.0, 14.0, 6.5), (-34.5, -7.8, 4.5, 7.6), (30.0, -7.8, 4.5, 7.6),
    (-17.5, -34.5, 7.0, 4.5), (10.5, -34.5, 7.0, 4.5),             # portais da praça
]


def in_rects(x, z, pad=0.):
    return any(rx - pad <= x <= rx + rw + pad and rz - pad <= z <= rz + rd + pad for rx, rz, rw, rd in EXCLUDE)


def blocks():
    out = {}
    for j in range(3):
        for i in range(3):
            l = GRID[i] + XW[GRID[i]] / 2
            r = GRID[i + 1] - XW[GRID[i + 1]] / 2
            b = GRID[j] + YW[GRID[j]] / 2
            t = GRID[j + 1] - YW[GRID[j + 1]] / 2
            out[(i, j)] = (l, r, b, t)
    return out


def lamps(bl):
    pts = []
    for (l, r, b, t) in bl.values():
        for x in (l + 9, (l + r) / 2, r - 9):
            for y in (b + .75, t - .75):
                pts.append((x, -y))
        for y in (b + 9, t - 9):
            for x in (l + .75, r - .75):
                pts.append((x, -y))
    return pts


def building_doors():
    """Portas de hall dos prédios de fundo (frente local -d/2 girada pelo yaw)."""
    src = CITY_SCRIPT.read_text(encoding='utf-8')
    doors = []
    for m in re.finditer(r"\('([^']+)',(-?[\d.]+),(-?[\d.]+),([\d.]+),([\d.]+),(\d+),'(\w+)','(\w+)',([^)]*?)\)", src):
        name, x, y, w, d = m.group(1), float(m.group(2)), float(m.group(3)), float(m.group(4)), float(m.group(5))
        yaw_s = m.group(9).strip().replace('PI', str(math.pi))
        try:
            yaw = float(eval(yaw_s, {'__builtins__': {}}))
        except Exception:
            continue
        fx, fy = (d / 2 + .1) * math.sin(yaw), -(d / 2 + .1) * math.cos(yaw)
        doors.append((name, x + fx, -(y + fy), yaw))
    return doors


def main():
    runtime = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    props = []
    if runtime and runtime.exists():
        for it in json.loads(runtime.read_text(encoding='utf-8'))['items']:
            s = it['src']
            if s.startswith('veg_MMProp_') and 'manhole' not in s and 'steam' not in s and 'ac_unit' not in s:
                props.append((it['x'], it['z']))
    bl = blocks()
    lamp_pts = lamps(bl)
    doors = building_doors()
    items = []
    trees = []

    def clear(x, z):
        if in_rects(x, z):
            return False
        if any(math.hypot(x - lx, z - lz) < 2.4 for lx, lz in lamp_pts):
            return False
        if any(math.hypot(x - px, z - pz) < 1.6 for px, pz in props):
            return False
        if any(math.hypot(x - dx, z - dz) < 3.5 for _, dx, dz, _ in doors):
            return False
        if any(math.hypot(x - tx, z - tz) < 7.0 for tx, tz, *_ in trees):
            return False
        return True

    def street_kind(road_coord, horizontal):
        if horizontal and road_coord == AV:
            return 'avenida'
        if abs(road_coord) == 104:
            return 'anel'
        return 'praca'

    # 2026-12-03: árvores finas próprias (tools/gerar_arvores_rua.py), copa ~1,7 m, para caber no passeio
    SPECIES = {
        'avenida': [('rua_redonda', .92), ('rua_redonda', 1.0)],
        'praca': [('rua_coluna', 1.0), ('rua_coluna', .92)],
        'anel': [('rua_conica', 1.0), ('rua_conica', .92)],
    }
    SPACING = 11.0
    for (i, j), (l, r, b, t) in bl.items():
        if (i, j) == (1, 1):
            continue  # praça V4 tem paisagismo próprio
        sides = [  # (ponto inicial, ponto final em Blender, rua, horizontal?)
            ((l, b + .95), (r, b + .95), GRID[j], True),
            ((l, t - .95), (r, t - .95), GRID[j + 1], True),
            ((l + .95, b), (l + .95, t), GRID[i], False),
            ((r - .95, b), (r - .95, t), GRID[i + 1], False),
        ]
        for (ax, ay), (bx, by), road, horiz in sides:
            kind = street_kind(road, horiz)
            L = math.hypot(bx - ax, by - ay)
            ux, uy = (bx - ax) / L, (by - ay) / L
            usable = L - 12.0
            n = max(1, int(usable // SPACING) + 1)
            step = usable / max(n - 1, 1)
            for k in range(n):
                base = 6.0 + k * step
                for off in (0, 1.2, -1.2, 2.4, -2.4, 3.6, -3.6):
                    s = base + off
                    if s < 6 or s > L - 6:
                        continue
                    x, z = ax + ux * s, -(ay + uy * s)
                    if clear(x, z):
                        sp, sc = SPECIES[kind][len([1 for tr in trees if tr[3] == kind]) % 2]
                        trees.append((x, z, sp, kind, sc))
                        break
    # Destaques vermelhos: troca a espécie das árvores mais próximas destes pontos
    for tx, tz in [(47.0, -26.5), (47.0, 2.5), (-12.0, 30.5), (12.0, 30.5)]:
        best = min(range(len(trees)), key=lambda q: math.hypot(trees[q][0] - tx, trees[q][1] - tz))
        x, z, _, kind, _ = trees[best]
        trees[best] = (x, z, 'rua_vermelha', kind, 1.0)
    for idx, (x, z, sp, kind, sc) in enumerate(trees):
        yaw = (idx * 2.399) % (2 * math.pi)
        items.append({'m': sp, 'x': round(x, 2), 'z': round(z, 2), 'yaw': round(yaw, 3), 's': sc})
        items.append({'m': 'pit', 'x': round(x, 2), 'z': round(z, 2), 'yaw': 0, 's': 1.0})
        for a in (yaw + .6, yaw + 3.4):
            items.append({'m': 'fern', 'x': round(x + math.cos(a) * .48, 2), 'z': round(z + math.sin(a) * .48, 2), 'yaw': round(a, 3), 's': .7})
    # Vasos em pares nas portas dos prédios de fundo (fora das áreas das lojas)
    for name, dx, dz, yaw in doors:
        if in_rects(dx, dz, 1.0):
            continue
        ox, oz = math.sin(yaw), math.cos(yaw)   # para fora, em Godot (z invertido)
        lx, lz = math.cos(yaw), -math.sin(yaw)  # ao longo da fachada
        for s in (-1, 1):
            x = dx + lx * 1.55 * s + ox * .55
            z = dz + lz * 1.55 * s + oz * .55
            if any(math.hypot(x - lx2, z - lz2) < 1.2 for lx2, lz2 in lamp_pts):
                continue
            items.append({'m': 'pot_flowers', 'x': round(x, 2), 'z': round(z, 2), 'yaw': round(yaw, 3), 's': 1.0})
    # Pátios internos (entre prédios) e jardim da casa: posições fixas desenhadas à mão
    for x, z in [(-30.0, 74.0), (31.0, 74.0), (-70.0, 4.0), (-70.0, 22.0), (72.0, 4.0), (72.0, 22.0),
                 (-72.0, -72.0), (-36.0, -72.0), (0.0, -72.0), (34.0, -72.0)]:
        if in_rects(x, z):
            continue
        items.append({'m': 'tree_round_c', 'x': x, 'z': z, 'yaw': round((x * .37) % 6.28, 3), 's': .8})
        for k, (ox, oz) in enumerate([(2.2, 0), (-2.2, 0), (0, 2.2), (0, -2.2)]):
            items.append({'m': 'bush_flowers' if k % 2 == 0 else 'bush_round', 'x': x + ox, 'z': z + oz, 'yaw': k * 1.3, 's': .7 if k % 2 == 0 else 2.0})
    HOUSE = [
        ('tree_round_b', -93.6, 56.8, 1.1), ('tree_pine_a', -94.2, 64.0, 1.1), ('tree_pine_b', -94.2, 70.0, .9),
        ('tree_pine_a', -94.2, 76.0, 1.1), ('tree_round_b', -70.0, 62.5, 1.1),
        ('flower_pink', -92.0, 59.4, .55), ('flower_yellow', -90.2, 56.2, .5), ('bush_flowers', -87.4, 57.6, .6),
        ('flower_pink', -88.8, 59.5, .5), ('bush_round', -91.4, 57.6, 2.2), ('flower_yellow', -87.2, 55.4, .5),
        ('bush_flowers', -72.2, 56.5, .6), ('bush_round', -71.8, 59.5, 2.2), ('flower_pink', -72.8, 58.0, .5),
        ('flower_yellow', -70.6, 57.2, .5),
    ]
    for k in range(7):
        HOUSE.append(('bush_flowers' if k % 2 == 0 else 'bush_round', -92.5 + k * 3.1, 75.8, .6 if k % 2 == 0 else 2.2))
    for m, x, z, s in HOUSE:
        items.append({'m': m, 'x': x, 'z': z, 'yaw': round((x * z) % 6.28, 3), 's': s})
    for m, x, z in [('pot_flowers', -85.1, 61.1), ('pot_flowers', -81.1, 61.1)]:
        items.append({'m': m, 'x': x, 'z': z, 'yaw': 0, 's': 1.0})
    OUT.write_text(json.dumps({'versao': 2, 'gerado_por': 'tools/gerar_plano_vegetacao.py', 'itens': items}, ensure_ascii=False, indent=0), encoding='utf-8')
    from collections import Counter
    print('ITENS', len(items), dict(Counter(i['m'] for i in items)))


if __name__ == '__main__':
    main()
