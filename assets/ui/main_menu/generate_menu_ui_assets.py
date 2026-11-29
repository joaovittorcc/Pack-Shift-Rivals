"""Gera os assets pixel-art 100% originais do Menu Principal de Pack Shift Rivals:
- Molduras 9-patch limpas (sem texto) baseadas na paleta e borda dourada da referencia aprovada
- Bandeira quadriculada decorativa de canto e faixas laterais
- Fonte pixel-art bitmap original (BMFont .fnt + .png) com acentuacao PT-BR completa

Uso:
  python assets/ui/main_menu/generate_menu_ui_assets.py
"""

from pathlib import Path
from PIL import Image, ImageDraw
import math

OUT_DIR = Path(__file__).resolve().parent


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# Paleta oficial extraida de menu_aprovado.png
C_OUTLINE = hex_rgba("#120A0E")
C_GOLD_HI = hex_rgba("#FFE488")
C_GOLD = hex_rgba("#EAB243")
C_GOLD_MID = hex_rgba("#CE8D24")
C_GOLD_DK = hex_rgba("#8C5314")
C_INNER_TRIM = hex_rgba("#1F1114")

C_BROWN_TOP = hex_rgba("#4A2E2B")
C_BROWN_MID = hex_rgba("#3B2322")
C_BROWN_BOT = hex_rgba("#2D1919")

C_RED_TOP = hex_rgba("#DE382B")
C_RED_MID = hex_rgba("#C2261E")
C_RED_BOT = hex_rgba("#991914")

C_DIS_TOP = hex_rgba("#2F2729")
C_DIS_MID = hex_rgba("#251F21")
C_DIS_BOT = hex_rgba("#1C1719")
C_DIS_GOLD_HI = hex_rgba("#9D8B74")
C_DIS_GOLD = hex_rgba("#7A6957")
C_DIS_GOLD_DK = hex_rgba("#4E4237")

C_PANEL_TOP = hex_rgba("#26181F", 248)
C_PANEL_MID = hex_rgba("#1D1218", 248)
C_PANEL_BOT = hex_rgba("#150D12", 248)


def lerp_rgba(c1, c2, t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return tuple(int(round(c1[i] + (c2[i] - c1[i]) * t)) for i in range(4))


def make_stepped_9patch(
    w: int,
    h: int,
    fill_top,
    fill_mid,
    fill_bot,
    gold_hi=C_GOLD_HI,
    gold_main=C_GOLD,
    gold_dk=C_GOLD_DK,
    scale: int = 3,
    corner_cut: int = 4,
    fill_alpha_override: int | None = None,
) -> Image.Image:
    """Cria uma textura 9-patch pixel-art com cantos chanfrados em degrau (igual a referencia)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()

    for y in range(h):
        for x in range(w):
            dx = min(x, w - 1 - x)
            dy = min(y, h - 1 - y)
            # Degrau pixelado de canto estilo arcade/retro
            # Corta o canto externo (2x2 e 1px diagonal)
            if (dx == 0 and dy < corner_cut) or (dy == 0 and dx < corner_cut) or (dx + dy < corner_cut):
                continue

            # Contorno externo escuro (1px)
            is_outer = (
                dx == 0
                or dy == 0
                or (dx == 1 and dy < corner_cut)
                or (dy == 1 and dx < corner_cut)
                or (dx + dy == corner_cut)
            )
            if is_outer:
                px[x, y] = C_OUTLINE
                continue

            # Borda dourada de 2px com destaque superior e sombra inferior
            is_gold_outer = (
                dx == 1
                or dy == 1
                or (dx == 2 and dy < corner_cut)
                or (dy == 2 and dx < corner_cut)
                or (dx + dy == corner_cut + 1)
            )
            is_gold_inner = (
                dx == 2
                or dy == 2
                or (dx == 3 and dy < corner_cut)
                or (dy == 3 and dx < corner_cut)
                or (dx + dy == corner_cut + 2)
            )
            if is_gold_outer or is_gold_inner:
                if y <= 3:
                    px[x, y] = gold_hi if is_gold_outer else gold_main
                elif y >= h - 4:
                    px[x, y] = gold_dk if is_gold_outer else gold_main
                else:
                    px[x, y] = gold_hi if (is_gold_outer and x < w // 2 and y < h // 2) else (gold_main if is_gold_outer else gold_dk)
                continue

            # Linha interna escura (1px)
            is_trim = (
                dx == 3
                or dy == 3
                or (dx == 4 and dy < corner_cut)
                or (dy == 4 and dx < corner_cut)
                or (dx + dy == corner_cut + 3)
            )
            if is_trim:
                px[x, y] = C_INNER_TRIM
                continue

            # Interior com degrade sutil + leve chanfro interno no topo/base
            if fill_alpha_override == 0:
                px[x, y] = (0, 0, 0, 0)
            else:
                t = (y - 4) / max(1.0, float(h - 9))
                if t < 0.5:
                    col = lerp_rgba(fill_top, fill_mid, t * 2.0)
                else:
                    col = lerp_rgba(fill_mid, fill_bot, (t - 0.5) * 2.0)
                if y == 4:
                    col = lerp_rgba(col, (255, 235, 200, col[3]), 0.14)
                elif y == h - 5:
                    col = lerp_rgba(col, (10, 4, 4, col[3]), 0.25)
                if fill_alpha_override is not None:
                    col = (col[0], col[1], col[2], fill_alpha_override)
                px[x, y] = col

    return im.resize((w * scale, h * scale), Image.Resampling.NEAREST)


def make_chevron_icon(scale: int = 3) -> Image.Image:
    """Seta/chevron pixel-art dourada para foco acessivel nos botoes."""
    grid = [
        "..XX.....",
        "..XXX....",
        "..XXXX...",
        "..XXXXX..",
        "..XXXXXX.",
        "..XXXXX..",
        "..XXXX...",
        "..XXX....",
        "..XX.....",
    ]
    h, w = len(grid), len(grid[0])
    im = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    px = im.load()
    # Outline first
    for y in range(h):
        for x in range(w):
            if grid[y][x] == "X":
                for ox in (-1, 0, 1):
                    for oy in (-1, 0, 1):
                        nx, ny = x + 1 + ox, y + 1 + oy
                        if 0 <= nx < w + 2 and 0 <= ny < h + 2:
                            if px[nx, ny][3] == 0:
                                px[nx, ny] = C_OUTLINE
    for y in range(h):
        for x in range(w):
            if grid[y][x] == "X":
                px[x + 1, y + 1] = C_GOLD_HI if y <= 3 else (C_GOLD if y <= 6 else C_GOLD_MID)
    return im.resize(((w + 2) * scale, (h + 2) * scale), Image.Resampling.NEAREST)


def make_checker_corner(w: int, h: int, top: bool = False) -> Image.Image:
    """Cria o ornamento de bandeira quadriculada dourada/escura dos cantos do painel esquerdo."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    cell = 16
    for y in range(h):
        for x in range(w):
            # Inclinacao estilizada pixelada tipo bandeira de chegada
            if top:
                # Canto superior esquerdo descendo suavemente
                diag = x * 0.42 + y * 1.15
                if diag > h * 0.92:
                    continue
                wave = int(round(math.sin(x * 0.045) * 4.0))
                cx = (x + int(y * 0.32)) // cell
                cy = (y + wave) // cell
                if (cx + cy) % 2 == 0:
                    px[x, y] = lerp_rgba(C_GOLD, C_GOLD_HI, max(0.0, 1.0 - x / max(1, w)))
                else:
                    px[x, y] = C_OUTLINE
            else:
                # Canto inferior esquerdo/direito subindo em cunha (como na referencia)
                diag = (w - x) * 0.55 + (h - y) * 1.15
                if diag > h * 1.05:
                    continue
                wave = int(round(math.sin((w - x) * 0.035) * 5.0))
                cx = (x - int(y * 0.25)) // cell
                cy = (y + wave) // cell
                if (cx + cy) % 2 == 0:
                    px[x, y] = lerp_rgba(C_GOLD_MID, C_GOLD_HI, min(1.0, (x / max(1, w)) * 0.8 + 0.2))
                else:
                    px[x, y] = C_OUTLINE
    return im


# -------------------------------------------------------------------------
# FONTE PIXEL-ART 100% ORIGINAL (BMFont .fnt + .png) COM PT-BR COMPLETO
# -------------------------------------------------------------------------
# Glifos desenhados em grade 7x9 (largura 5-7, altura 9; linha de base em y=8; acentos em y=0..2)
# Assim todas as maiusculas ficam 6x7 (y=2..8) com 2px livres acima para acentos nitidos!
RAW_GLYPHS: dict[str, list[str]] = {
    "A": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "B": [
        ".......",
        ".......",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXX..",
    ],
    "C": [
        ".......",
        ".......",
        ".XXXXX.",
        "XX...XX",
        "XX.....",
        "XX.....",
        "XX.....",
        "XX...XX",
        ".XXXXX.",
    ],
    "D": [
        ".......",
        ".......",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XXXXX..",
    ],
    "E": [
        ".......",
        ".......",
        "XXXXXX.",
        "XX.....",
        "XX.....",
        "XXXXX..",
        "XX.....",
        "XX.....",
        "XXXXXX.",
    ],
    "F": [
        ".......",
        ".......",
        "XXXXXX.",
        "XX.....",
        "XX.....",
        "XXXXX..",
        "XX.....",
        "XX.....",
        "XX.....",
    ],
    "G": [
        ".......",
        ".......",
        ".XXXXX.",
        "XX...XX",
        "XX.....",
        "XX..XXX",
        "XX...XX",
        "XX...XX",
        ".XXXXX.",
    ],
    "H": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "I": [
        ".....",
        ".....",
        "XXXX.",
        ".XX..",
        ".XX..",
        ".XX..",
        ".XX..",
        ".XX..",
        "XXXX.",
    ],
    "J": [
        ".......",
        ".......",
        "..XXXX.",
        "....XX.",
        "....XX.",
        "....XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "K": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        "XX.XX..",
        "XXXX...",
        "XX.XX..",
        "XX..XX.",
        "XX..XX.",
    ],
    "L": [
        ".......",
        ".......",
        "XX.....",
        "XX.....",
        "XX.....",
        "XX.....",
        "XX.....",
        "XX.....",
        "XXXXXX.",
    ],
    "M": [
        "........",
        "........",
        "XX...XX.",
        "XXX.XXX.",
        "XXXXXXX.",
        "XX.X.XX.",
        "XX...XX.",
        "XX...XX.",
        "XX...XX.",
    ],
    "N": [
        ".......",
        ".......",
        "XX..XX.",
        "XXX.XX.",
        "XXXXXX.",
        "XX.XXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "O": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "P": [
        ".......",
        ".......",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXX..",
        "XX.....",
        "XX.....",
        "XX.....",
    ],
    "Q": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX.XXX.",
        "XX..XX.",
        ".XXX.XX",
    ],
    "R": [
        ".......",
        ".......",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXX..",
        "XX.XX..",
        "XX..XX.",
        "XX..XX.",
    ],
    "S": [
        ".......",
        ".......",
        ".XXXXX.",
        "XX.....",
        "XX.....",
        ".XXXX..",
        "....XX.",
        "....XX.",
        "XXXXX..",
    ],
    "T": [
        ".......",
        ".......",
        "XXXXXX.",
        "..XX...",
        "..XX...",
        "..XX...",
        "..XX...",
        "..XX...",
        "..XX...",
    ],
    "U": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "V": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
        ".XXXX..",
        "..XX...",
    ],
    "W": [
        "........",
        "........",
        "XX...XX.",
        "XX...XX.",
        "XX...XX.",
        "XX.X.XX.",
        "XXXXXXX.",
        "XXX.XXX.",
        "XX...XX.",
    ],
    "X": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
        "..XX...",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
    ],
    "Y": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
        "..XX...",
        "..XX...",
        "..XX...",
        "..XX...",
    ],
    "Z": [
        ".......",
        ".......",
        "XXXXXX.",
        "....XX.",
        "...XX..",
        "..XX...",
        ".XX....",
        "XX.....",
        "XXXXXX.",
    ],
    # Acentuadas PT-BR maiusculas (nitidas!)
    "Á": [
        "...XX..",
        "..XX...",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "À": [
        ".XX....",
        "..XX...",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "Â": [
        "..XX...",
        ".X..X..",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "Ã": [
        ".XX.X..",
        "..X.XX.",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
    ],
    "É": [
        "...XX..",
        "..XX...",
        "XXXXXX.",
        "XX.....",
        "XX.....",
        "XXXXX..",
        "XX.....",
        "XX.....",
        "XXXXXX.",
    ],
    "Ê": [
        "..XX...",
        ".X..X..",
        "XXXXXX.",
        "XX.....",
        "XX.....",
        "XXXXX..",
        "XX.....",
        "XX.....",
        "XXXXXX.",
    ],
    "Í": [
        "..XX.",
        ".XX..",
        "XXXX.",
        ".XX..",
        ".XX..",
        ".XX..",
        ".XX..",
        ".XX..",
        "XXXX.",
    ],
    "Ó": [
        "...XX..",
        "..XX...",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "Ô": [
        "..XX...",
        ".X..X..",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "Õ": [
        ".XX.X..",
        "..X.XX.",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "Ú": [
        "...XX..",
        "..XX...",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "Ç": [
        ".......",
        ".......",
        ".XXXXX.",
        "XX...XX",
        "XX.....",
        "XX.....",
        "XX.....",
        "XX...XX",
        ".XXXXX.",
        "...XX..",
        "..XX...",
    ],
    # Numeros e simbolos
    "0": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX.XXX.",
        "XXXXXX.",
        "XXX.XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "1": [
        ".....",
        ".....",
        "..XX.",
        ".XXX.",
        "..XX.",
        "..XX.",
        "..XX.",
        "..XX.",
        "XXXX.",
    ],
    "2": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "....XX.",
        "..XXX..",
        ".XX....",
        "XX.....",
        "XXXXXX.",
    ],
    "3": [
        ".......",
        ".......",
        "XXXXX..",
        "....XX.",
        "....XX.",
        "..XXX..",
        "....XX.",
        "....XX.",
        "XXXXX..",
    ],
    "4": [
        ".......",
        ".......",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        "XXXXXX.",
        "....XX.",
        "....XX.",
        "....XX.",
    ],
    "5": [
        ".......",
        ".......",
        "XXXXXX.",
        "XX.....",
        "XXXXX..",
        "....XX.",
        "....XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "6": [
        ".......",
        ".......",
        ".XXXX..",
        "XX.....",
        "XXXXX..",
        "XX..XX.",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "7": [
        ".......",
        ".......",
        "XXXXXX.",
        "....XX.",
        "...XX..",
        "..XX...",
        "..XX...",
        "..XX...",
        "..XX...",
    ],
    "8": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        ".XXXX..",
    ],
    "9": [
        ".......",
        ".......",
        ".XXXX..",
        "XX..XX.",
        "XX..XX.",
        ".XXXXX.",
        "....XX.",
        "....XX.",
        ".XXXX..",
    ],
    ":": ["...", "...", "...", ".XX", ".XX", "...", ".XX", ".XX", "..."],
    ".": ["...", "...", "...", "...", "...", "...", "...", ".XX", ".XX"],
    ",": ["...", "...", "...", "...", "...", "...", "...", ".XX", ".XX", "XX."],
    "!": ["...", "...", ".XX", ".XX", ".XX", ".XX", ".XX", "...", ".XX"],
    "?": [
        "......",
        "......",
        ".XXXX.",
        "XX..XX",
        "...XX.",
        "..XX..",
        "..XX..",
        "......",
        "..XX..",
    ],
    "-": ["......", "......", "......", "......", "......", "XXXXX.", "......", "......", "......"],
    "+": ["......", "......", "......", "..XX..", "..XX..", "XXXXXX", "..XX..", "..XX..", "......"],
    "/": ["......", "......", "....XX", "...XX.", "...XX.", "..XX..", ".XX...", ".XX...", "XX...."],
    "%": [".......", ".......", "XX..XX.", "XX..XX.", "...XX..", "..XX...", ".XX....", "XX..XX.", "XX..XX."],
    "(": ["....", "....", "..XX", ".XX.", ".XX.", ".XX.", ".XX.", ".XX.", "..XX"],
    ")": ["....", "....", "XX..", ".XX.", ".XX.", ".XX.", ".XX.", ".XX.", "XX.."],
    "[": ["....", "....", "XXX.", "XX..", "XX..", "XX..", "XX..", "XX..", "XXX."],
    "]": ["....", "....", "XXX.", "..XX", "..XX", "..XX", "..XX", "..XX", "XXX."],
    "·": ["...", "...", "...", "...", "...", ".XX", ".XX", "...", "..."],
    " ": ["....", "....", "....", "....", "....", "....", "....", "....", "...."],
}

# Mapear minusculas para maiusculas limpas (estilo retro arcade coerente com botoes e titulos)
LOWER_MAP = {
    "a": "A", "b": "B", "c": "C", "d": "D", "e": "E", "f": "F", "g": "G", "h": "H",
    "i": "I", "j": "J", "k": "K", "l": "L", "m": "M", "n": "N", "o": "O", "p": "P",
    "q": "Q", "r": "R", "s": "S", "t": "T", "u": "U", "v": "V", "w": "W", "x": "X",
    "y": "Y", "z": "Z",
    "á": "Á", "à": "À", "â": "Â", "ã": "Ã", "é": "É", "ê": "Ê", "í": "Í",
    "ó": "Ó", "ô": "Ô", "õ": "Õ", "ú": "Ú", "ç": "Ç",
}


def generate_bmfont(out_dir: Path, pixel_scale: int = 3) -> None:
    """Gera fonte BMFont (.fnt + .png) 100% original com sombra pixelada embutida sutil."""
    atlas_w = 512
    atlas_h = 512
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    px = atlas.load()

    all_chars: list[tuple[str, list[str]]] = list(RAW_GLYPHS.items())
    for lo, up in LOWER_MAP.items():
        all_chars.append((lo, RAW_GLYPHS[up]))

    pad = 4
    cur_x = pad
    cur_y = pad
    row_h = 0
    glyph_records: list[dict] = []

    line_height = 11 * pixel_scale
    base_line = 9 * pixel_scale

    for ch, grid in all_chars:
        gh_raw = len(grid)
        gw_raw = max(len(r) for r in grid)
        gw = gw_raw * pixel_scale
        gh = gh_raw * pixel_scale

        if cur_x + gw + pad > atlas_w:
            cur_x = pad
            cur_y += row_h + pad
            row_h = 0

        # Desenha glifo branco puro (permite tingimento livre na Godot via font_color!)
        for gy, row in enumerate(grid):
            for gx, c in enumerate(row):
                if c == "X":
                    for sy in range(pixel_scale):
                        for sx in range(pixel_scale):
                            px[cur_x + gx * pixel_scale + sx, cur_y + gy * pixel_scale + sy] = (255, 255, 255, 255)

        xadvance = gw + (pixel_scale if ch != " " else 0)
        glyph_records.append({
            "id": ord(ch),
            "x": cur_x,
            "y": cur_y,
            "width": gw,
            "height": gh,
            "xoffset": 0,
            "yoffset": 0,
            "xadvance": xadvance,
        })

        cur_x += gw + pad
        row_h = max(row_h, gh)

    png_name = "rivals_pixel_font.png"
    fnt_name = "rivals_pixel_font.fnt"
    atlas.save(out_dir / png_name)

    lines = [
        f'info face="RivalsPixel" size={line_height} bold=1 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f'common lineHeight={line_height} base={base_line} scaleW={atlas_w} scaleH={atlas_h} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4',
        f'page id=0 file="{png_name}"',
        f'chars count={len(glyph_records)}',
    ]
    for g in glyph_records:
        lines.append(
            f'char id={g["id"]} x={g["x"]} y={g["y"]} width={g["width"]} height={g["height"]} '
            f'xoffset={g["xoffset"]} yoffset={g["yoffset"]} xadvance={g["xadvance"]} page=0 chnl=15'
        )
    (out_dir / fnt_name).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Generated BMFont: {fnt_name} ({len(glyph_records)} glyphs) + {png_name}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Molduras 9-patch limpas dos botoes e paineis
    # Tamanho base 36x24 * scale 3 = 108x72 (margens 9-patch = 24px em cada lado)
    btn_normal = make_stepped_9patch(36, 24, C_BROWN_TOP, C_BROWN_MID, C_BROWN_BOT, scale=3)
    btn_normal.save(OUT_DIR / "btn_normal_9patch.png")

    btn_active = make_stepped_9patch(36, 24, C_RED_TOP, C_RED_MID, C_RED_BOT, scale=3)
    btn_active.save(OUT_DIR / "btn_active_9patch.png")

    btn_disabled = make_stepped_9patch(
        36, 24, C_DIS_TOP, C_DIS_MID, C_DIS_BOT,
        gold_hi=C_DIS_GOLD_HI, gold_main=C_DIS_GOLD, gold_dk=C_DIS_GOLD_DK,
        scale=3,
    )
    btn_disabled.save(OUT_DIR / "btn_disabled_9patch.png")

    # Somente a borda dourada vazada (para sobrepor o efeito de bandeira quadriculada com clip limpo!)
    btn_border_only = make_stepped_9patch(
        36, 24, C_BROWN_TOP, C_BROWN_MID, C_BROWN_BOT,
        scale=3, fill_alpha_override=0,
    )
    btn_border_only.save(OUT_DIR / "btn_border_only_9patch.png")

    # Moldura da Logo (canto chanfrado, fundo escuro profundo)
    logo_frame = make_stepped_9patch(44, 36, C_PANEL_TOP, C_PANEL_MID, C_PANEL_BOT, scale=3, corner_cut=5)
    logo_frame.save(OUT_DIR / "logo_frame_9patch.png")

    # Moldura de Overlays / Modais (Configuracoes, Creditos, Confirmacoes, Loading)
    modal_frame = make_stepped_9patch(48, 48, C_PANEL_TOP, C_PANEL_MID, C_PANEL_BOT, scale=3, corner_cut=5)
    modal_frame.save(OUT_DIR / "modal_panel_9patch.png")

    # Chevron de foco
    make_chevron_icon(scale=3).save(OUT_DIR / "icon_focus_chevron.png")

    # Cantos quadriculados dourados do painel esquerdo
    make_checker_corner(180, 110, top=True).save(OUT_DIR / "sidebar_checker_top.png")
    make_checker_corner(240, 150, top=False).save(OUT_DIR / "sidebar_checker_bottom.png")

    # Fonte pixel-art BMFont original
    generate_bmfont(OUT_DIR, pixel_scale=3)
    print("All menu UI pixel-art assets generated in:", OUT_DIR)


if __name__ == "__main__":
    main()
