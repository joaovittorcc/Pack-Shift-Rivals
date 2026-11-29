"""Gera todos os assets pixel-art retrô modernos (PNG RGBA 100% originais)
para a HUD de exploração e o Celular de Pack Shift Rivals.

Uso:
  "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" assets/blender/generate_retro_hud_assets.py
"""
from pathlib import Path
import struct
import zlib
import numpy as np

OUT_DIR = Path(__file__).resolve().parent.parent / "ui" / "retro_hud"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a], dtype=np.uint8)


def save_png(path: Path, img: np.ndarray) -> None:
    """Salva array (H, W, 4) uint8 como PNG RGBA sem dependências externas."""
    h, w, c = img.shape
    assert c == 4
    raw = b"".join(b"\x00" + img[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", ihdr)
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    path.write_bytes(png)


def upscale_nearest(img: np.ndarray, scale: int) -> np.ndarray:
    return np.repeat(np.repeat(img, scale, axis=0), scale, axis=1)


def draw_from_grid(rows, palette, scale: int = 3) -> np.ndarray:
    h = len(rows)
    w = len(rows[0])
    img = np.zeros((h, w, 4), dtype=np.uint8)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in palette:
                img[y, x] = palette[ch]
    return upscale_nearest(img, scale)


def add_pixel_outline(img: np.ndarray, outline_col, thickness: int = 1) -> np.ndarray:
    h, w, _ = img.shape
    out = img.copy()
    alpha = img[:, :, 3] > 0
    dilated = alpha.copy()
    for _ in range(thickness):
        d = dilated.copy()
        d[1:, :] |= dilated[:-1, :]
        d[:-1, :] |= dilated[1:, :]
        d[:, 1:] |= dilated[:, :-1]
        d[:, :-1] |= dilated[:, 1:]
        dilated = d
    ring = dilated & (~alpha)
    out[ring] = outline_col
    return out


# Paleta Retrô Moderna Aprovada
C_BLK = hex_rgba("#060A16")
C_NAVY = hex_rgba("#0B132B", 238)
C_NAVY_SOLID = hex_rgba("#0A1228", 255)
C_TILE_BG = hex_rgba("#161D48", 248)
C_TILE_HOVER = hex_rgba("#243072", 255)
C_CYAN = hex_rgba("#2CE8F5")
C_CYAN_DK = hex_rgba("#1295B8")
C_CYAN_LT = hex_rgba("#A6FCFF")
C_PURP = hex_rgba("#9B4DFF")
C_PURP_LT = hex_rgba("#C88BFF")
C_PURP_DK = hex_rgba("#4A268A")
C_GOLD = hex_rgba("#FFD43B")
C_GOLD_DK = hex_rgba("#D18518")
C_GOLD_LT = hex_rgba("#FFF299")
C_WHITE = hex_rgba("#F4F8FF")
C_GRAY = hex_rgba("#9CB0CC")
C_RED = hex_rgba("#F23B3B")
C_RED_DK = hex_rgba("#A81A24")
C_RED_LT = hex_rgba("#FF7B70")
C_GREEN = hex_rgba("#30E858")
C_BROWN = hex_rgba("#D48232")
C_BROWN_DK = hex_rgba("#8A4716")
C_BROWN_LT = hex_rgba("#F4B25E")


def make_stepped_frame(size: int, border_col, highlight_col, fill_col, corner: int = 4, border_px: int = 2, scale: int = 2) -> np.ndarray:
    """Cria moldura NinePatch com cantos chanfrados/pixelados e contorno externo preto."""
    img = np.zeros((size, size, 4), dtype=np.uint8)
    for y in range(size):
        for x in range(size):
            dx = min(x, size - 1 - x)
            dy = min(y, size - 1 - y)
            d_corner = dx + dy
            if d_corner < corner:
                continue
            # Contorno preto externo (1px)
            if dx == 0 or dy == 0 or d_corner == corner:
                img[y, x] = C_BLK
                continue
            # Borda colorida
            if dx <= border_px or dy <= border_px or d_corner <= corner + border_px:
                img[y, x] = highlight_col if (y < size // 3 and dy == 1) else border_col
                continue
            # Linha interna sutil escura (1px)
            if dx == border_px + 1 or dy == border_px + 1 or d_corner == corner + border_px + 1:
                img[y, x] = C_BLK
                continue
            img[y, x] = fill_col
    return upscale_nearest(img, scale)


def generate_frames():
    # Minimapa (borda dourada pixelada, miolo transparente)
    save_png(OUT_DIR / "frame_minimap.png", make_stepped_frame(32, C_GOLD, C_GOLD_LT, hex_rgba("#0A1228", 0), corner=4, border_px=2, scale=2))
    # Pill ciano (Relógio e Moedas)
    save_png(OUT_DIR / "frame_pill_cyan.png", make_stepped_frame(28, C_CYAN, C_CYAN_LT, C_NAVY, corner=4, border_px=2, scale=2))
    # Pill roxa (Aviso de objetivo e prompts)
    save_png(OUT_DIR / "frame_pill_purple.png", make_stepped_frame(28, C_PURP, C_PURP_LT, C_NAVY, corner=4, border_px=2, scale=2))
    # Cartão Agenda (chanfro largo ciano)
    save_png(OUT_DIR / "frame_agenda_cyan.png", make_stepped_frame(36, C_CYAN, C_CYAN_LT, C_NAVY_SOLID, corner=5, border_px=2, scale=2))
    # Tile de App (normal / hover / pressed)
    save_png(OUT_DIR / "frame_app_tile.png", make_stepped_frame(32, C_PURP, C_PURP_LT, C_TILE_BG, corner=4, border_px=2, scale=2))
    save_png(OUT_DIR / "frame_app_tile_hover.png", make_stepped_frame(32, C_CYAN, C_CYAN_LT, C_TILE_HOVER, corner=4, border_px=2, scale=2))
    # Keycap [J] / [Tab]
    save_png(OUT_DIR / "frame_keycap.png", make_stepped_frame(20, C_GOLD, C_GOLD_LT, hex_rgba("#121936", 255), corner=2, border_px=1, scale=2))
    # Painel geral modal/mapa/mochila
    save_png(OUT_DIR / "frame_panel_dark.png", make_stepped_frame(36, C_CYAN_DK, C_CYAN, hex_rgba("#091024", 246), corner=4, border_px=2, scale=2))
    # Badge vermelho de mensagens
    badge = np.zeros((18, 18, 4), dtype=np.uint8)
    for y in range(18):
        for x in range(18):
            r = ((x - 8.5) ** 2 + (y - 8.5) ** 2) ** 0.5
            if r <= 8.4:
                if r >= 7.2:
                    badge[y, x] = C_BLK
                elif r >= 6.2 and y < 8:
                    badge[y, x] = C_RED_LT
                else:
                    badge[y, x] = C_RED
    save_png(OUT_DIR / "badge_red.png", upscale_nearest(badge, 2))


def generate_icons():
    # 1. Moeda dourada (16x16 -> 48x48)
    coin = [
        ".....oooooo.....",
        "...ooLLLLLLoo...",
        "..oLLGGGGGGLLo..",
        ".oLGGDDDDDDGGLo.",
        ".oLGDGGLLGGDGLo.",
        "oLGDGGLDDGGGDGLo",
        "oLGDGGLGGGDGDGLo",
        "oLGDGGLLLLGGDGLo",
        "oLGDGGGGGLDGDGLo",
        "oLGDGGLGGLDGDGLo",
        "oLGDGGLLLLGGDGLo",
        ".oLGDGGDDGGDGLo.",
        ".oLGGDDDDDDGGLo.",
        "..oDDGGGGGGDDo..",
        "...ooDDDDDDoo...",
        ".....oooooo.....",
    ]
    save_png(OUT_DIR / "icon_coin.png", draw_from_grid(coin, {"o": C_BLK, "G": C_GOLD, "L": C_GOLD_LT, "D": C_GOLD_DK}, 3))

    # 2. Relógio ciano/branco (16x16 -> 48x48)
    clock = [
        ".....oooooo.....",
        "...ooCCCCCCoo...",
        "..oCCWWWWWWCCo..",
        ".oCWWooooooWWCo.",
        ".oCWoWWWWWWoWCo.",
        "oCWooWWooWWooWCo",
        "oCWoWWWooWWWoWCo",
        "oCWoWWWooWWWoWCo",
        "oCWoWWWoooooWCo.",
        "oCWoWWWWWWWWoWCo",
        "oCWooWWWWWWooWCo",
        ".oCWoWWWWWWoWCo.",
        ".oCWWooooooWWCo.",
        "..oCCWWWWWWCCo..",
        "...ooCCCCCCoo...",
        ".....oooooo.....",
    ]
    # Fix line 8 width to 16
    clock[8] = "oCWoWWWooooWWCo."
    clock[8] = "oCWoWWWoooooWWCo"
    save_png(OUT_DIR / "icon_clock.png", draw_from_grid(clock, {"o": C_BLK, "C": C_CYAN, "W": C_WHITE}, 3))

    # 3. Alerta ! amarelo (16x16 -> 48x48)
    alert = [
        "...oooooooooo...",
        "..oLLLLLLLLLLo..",
        ".oLGGGGGGGGGGDo.",
        ".oLGGoGGGGGoGDo.",
        ".oLGGooGGGooGDo.",
        ".oLGGooGGGooGDo.",
        ".oLGGooGGGooGDo.",
        ".oLGGooGGGooGDo.",
        ".oLGGGoooooGGDo.",
        ".oLGGGGGGGGGGDo.",
        ".oLGGoooooooGDo.",
        ".oLGGoooooooGDo.",
        ".oLGGGGGGGGGGDo.",
        ".oDDDDDDDDDDDDo.",
        "..oooooooooooo..",
        "................",
    ]
    alert_clean = [
        "...oooooooooo...",
        "..oLLLLLLLLLLo..",
        ".oLGGGGGGGGGGDo.",
        ".oLGGGGooGGGGDo.",
        ".oLGGGooooGGGDo.",
        ".oLGGGooooGGGDo.",
        ".oLGGGooooGGGDo.",
        ".oLGGGGooGGGGDo.",
        ".oLGGGGooGGGGDo.",
        ".oLGGGGGGGGGGDo.",
        ".oLGGGGooGGGGDo.",
        ".oLGGGGooGGGGDo.",
        ".oLGGGGGGGGGGDo.",
        ".oDDDDDDDDDDDDo.",
        "..oooooooooooo..",
        "................",
    ]
    save_png(OUT_DIR / "icon_alert.png", draw_from_grid(alert_clean, {"o": C_BLK, "G": C_GOLD, "L": C_GOLD_LT, "D": C_GOLD_DK}, 3))

    # 4. Mochila pixel art (20x20 -> 60x60)
    backpack = [
        ".......oooooo.......",
        "......oDDDDDDo......",
        ".....oDo....oDo.....",
        "....ooBBBBBBBBoo....",
        "...oBBLLLLLLLLBBo...",
        "..oBLLBBBBBBBBLLBo..",
        "..oBLBBBBBBBBBBDBo..",
        ".oDBBBBBBBBBBBBBDBo.",
        ".oDBBooooooooooBDBo.",
        ".oDBBoLLGGGGLLoBDBo.",
        ".oDBBoBBGooGBBoBDBo.",
        ".oDBBoBBGooGBBoBDBo.",
        ".oDBBoBBBBBBBBoBDBo.",
        ".oDBBooooooooooBDBo.",
        ".oDBBBBBBBBBBBBBDBo.",
        ".oDBBDDDDDDDDDDBDBo.",
        "..oDBDDDDDDDDDDDBo..",
        "..oDDDDDDDDDDDDDDo..",
        "...oooooooooooooo...",
        "....................",
    ]
    save_png(OUT_DIR / "icon_backpack.png", draw_from_grid(backpack, {
        "o": C_BLK, "B": C_BROWN, "L": C_BROWN_LT, "D": C_BROWN_DK, "G": C_GOLD
    }, 3))

    # 5. Agenda / Calendário (20x20 -> 60x60)
    agenda = [
        "....ooo......ooo....",
        "...oWWo......oWWo...",
        ".oooWWooooooooWWooo.",
        "oLLGWWGGGGGGGGWWGLLo",
        "oGGGGGGGGGGGGGGGGGGD",
        "oDDDDDDDDDDDDDDDDDDo",
        "oooooooooooooooooooo",
        "oWWWWWWWWWWWWWWWWWWo",
        "oWWPPPPWWPPPPWWPPWWo",
        "oWWPLPPWWPLPPWWPPWWo",
        "oWWPPPPWWPPPPWWPPWWo",
        "oWWWWWWWWWWWWWWWWWWo",
        "oWWPPPPWWPPPPWWPPWWo",
        "oWWPLPPWWPLPPWWPPWWo",
        "oWWPPPPWWPPPPWWPPWWo",
        "oWWWWWWWWWWWWWWWWWWo",
        "oGGGGGGGGGGGGGGGGGGD",
        ".oooooooooooooooooo.",
        "....................",
        "....................",
    ]
    # Fix line lengths & replace bottom bar with purple shadow
    agenda[4] = "oGGGGGGGGGGGGGGGGGDo"
    agenda[16] = "oRRRRRRRRRRRRRRRRRRo"
    save_png(OUT_DIR / "icon_agenda.png", draw_from_grid(agenda, {
        "o": C_BLK, "G": C_GOLD, "L": C_GOLD_LT, "D": C_GOLD_DK,
        "W": C_WHITE, "P": C_PURP_DK, "R": C_PURP_LT
    }, 3))

    # 6. Contatos (20x20 -> 60x60)
    contacts = [
        "....................",
        "..........ooooo.....",
        ".........oLLGGGo....",
        "....oooo.oLGGGGDo...",
        "...oLLCCooLGGGGDo...",
        "..oLCCCDooDGGGGDo...",
        "..oLCCCoo..oDDDo....",
        "..oCCCCo..ooGGGoo...",
        "...oooo..oLGGGGGDo..",
        "..oooooo.oLGGGGGDo..",
        ".oLLCCCCooGGGGGGDo..",
        "oLLCCCCCCoGGGGGGDo..",
        "oLCCCCCCCooDDDDDDo..",
        "oLCCCCCCCDo.ooooo...",
        "oLCCCCCCCDo.........",
        "oDDDDDDDDDo.........",
        ".ooooooooo..........",
        "....................",
        "....................",
        "....................",
    ]
    save_png(OUT_DIR / "icon_contacts.png", draw_from_grid(contacts, {
        "o": C_BLK, "C": C_CYAN, "L": C_CYAN_LT, "D": C_CYAN_DK, "G": C_GOLD
    }, 3))

    # 7. Configurações / Engrenagem ciano (20x20 -> 60x60)
    gear = np.zeros((20, 20, 4), dtype=np.uint8)
    cx, cy = 9.5, 9.5
    for y in range(20):
        for x in range(20):
            dx, dy = x - cx, y - cy
            r = (dx * dx + dy * dy) ** 0.5
            ang = np.arctan2(dy, dx)
            tooth = np.cos(ang * 8.0) > 0.25
            outer = 8.4 if tooth else 6.6
            if 3.0 <= r <= outer:
                if r <= 3.7:
                    gear[y, x] = C_CYAN_DK
                elif y < 8 and r > outer - 1.5:
                    gear[y, x] = C_CYAN_LT
                else:
                    gear[y, x] = C_CYAN
    gear = add_pixel_outline(gear, C_BLK, 1)
    save_png(OUT_DIR / "icon_settings.png", upscale_nearest(gear, 3))

    # 8. Missões / Bandeira Quadriculada (20x20 -> 60x60)
    flag = np.zeros((20, 20, 4), dtype=np.uint8)
    # Mastro dourado inclinado
    for y in range(3, 18):
        x = int(round(4.5 + (y - 3) * 0.14))
        flag[y, x] = C_GOLD
        if x + 1 < 20:
            flag[y, x + 1] = C_GOLD_DK
    # Pano ondulado quadriculado
    for gy in range(8):
        for gx in range(11):
            wave = int(round(np.sin(gx * 0.65) * 1.1))
            px = 6 + gx
            py = 3 + gy + wave
            if 1 <= px < 19 and 1 <= py < 19:
                checker = ((gx // 2) + (gy // 2)) % 2 == 0
                flag[py, px] = C_WHITE if checker else hex_rgba("#182038")
    flag = add_pixel_outline(flag, C_BLK, 1)
    save_png(OUT_DIR / "icon_missions.png", upscale_nearest(flag, 3))

    # 9. Mensagens / Balão ciano com 3 pontos (20x20 -> 60x60)
    msg = [
        "....................",
        "....................",
        "...oooooooooooooo...",
        "..oLLLLLLLLLLLLLLo..",
        ".oLLCCCCCCCCCCCCCDo.",
        ".oLCCCCCCCCCCCCCCDo.",
        ".oLCCCCCCCCCCCCCCDo.",
        ".oLCCCooCooCooCCCDo.",
        ".oLCCCooCooCooCCCDo.",
        ".oLCCCCCCCCCCCCCCDo.",
        ".oLCCCCCCCCCCCCCCDo.",
        ".oDDDDCCCCCCCCCCCDo.",
        "..ooooDDoooooooooo..",
        ".....oDDo...........",
        "....oDDo............",
        "....ooo.............",
        "....................",
        "....................",
        "....................",
        "....................",
    ]
    save_png(OUT_DIR / "icon_messages.png", draw_from_grid(msg, {
        "o": C_BLK, "C": C_CYAN, "L": C_CYAN_LT, "D": C_CYAN_DK
    }, 3))

    # 10. Banco (templo dourado + colunas + $) (20x20 -> 60x60)
    bank = [
        ".........oo.........",
        ".......ooLLoo.......",
        ".....ooLLGGLLoo.....",
        "...ooLLGGGGGGLLoo...",
        ".ooLLGGGGGGGGGGLLoo.",
        "oDDDDDDDDDDDDDDDDDDo",
        ".oooooooooooooooooo.",
        "..oWWooPPGGPPooWWo..",
        "..oWRooPGGDGPoWRo...",
        "..oWRooPGPPGPooWRo..",
        "..oWRooPPGGPPooWRo..",
        "..oWRooPPPGPPooWRo..",
        "..oWRooPGGDGPoWRo...",
        "..oWWooPPGGPPooWWo..",
        ".oooooooooooooooooo.",
        "oLLGGGGGGGGGGGGGGLLo",
        "oDDDDDDDDDDDDDDDDDDo",
        ".oooooooooooooooooo.",
        "....................",
        "....................",
    ]
    bank[8] = "..oWRooPGDGPPooWRo.."
    bank[12] = "..oWRooPGGPGPooWRo.."
    save_png(OUT_DIR / "icon_bank.png", draw_from_grid(bank, {
        "o": C_BLK, "G": C_GOLD, "L": C_GOLD_LT, "D": C_GOLD_DK,
        "W": C_WHITE, "R": C_PURP_LT, "P": C_PURP_DK
    }, 3))

    # 11. Coleção (card dourado com carrinho vermelho estilizado) (22x20 -> 66x60)
    coll = [
        "......................",
        "..oooooooooooooooooo..",
        ".oLLGGGGGGGGGGGGGGLLo.",
        ".oLGCCCCCCCCCCCCCCGLo.",
        ".oLGCCLLLLLLLLLLCCGLo.",
        ".oLGCCCCCCCCCCCCCCGLo.",
        ".oLGCCCCooooooCCCCGLo.",
        ".oLGCCCoWWCCWWoCCCGLo.",
        ".oLGCooRRRRRRRRooCGLo.",
        ".oLGCoRRRRRRRRRRRoGLo.",
        ".oLGCoRRGGRRRRGGDoGLo.",
        ".oLGCoRoWWoRRoWWoDGLo.",
        ".oLGCCooWWooooWWooGLo.",
        ".oLGDGGGGGGGGGGGGDGLo.",
        ".oDDDDDDDDDDDDDDDDDDo.",
        "..oooooooooooooooooo..",
        "......................",
        "......................",
    ]
    save_png(OUT_DIR / "icon_collection.png", draw_from_grid(coll, {
        "o": C_BLK, "G": C_GOLD, "L": C_GOLD_LT, "D": C_GOLD_DK,
        "C": C_CYAN_DK, "R": C_RED, "W": C_WHITE
    }, 3))

    # 12. Status bar icons (Sinal, Wi-Fi, Bateria, Voltar)
    sig = np.zeros((12, 16, 4), dtype=np.uint8)
    for i, bh in enumerate((3, 5, 8, 11)):
        sig[12 - bh:12, i * 4:i * 4 + 3] = C_WHITE
    save_png(OUT_DIR / "icon_signal.png", upscale_nearest(sig, 2))

    wifi = np.zeros((12, 16, 4), dtype=np.uint8)
    for y in range(12):
        for x in range(16):
            dx, dy = x - 7.5, y - 10.5
            r = (dx * dx + dy * dy) ** 0.5
            if dy < 0 and abs(dx) <= -dy * 1.15:
                if (2.4 <= r <= 3.7) or (5.2 <= r <= 6.5) or (8.0 <= r <= 9.3):
                    wifi[y, x] = C_WHITE
    wifi[9:11, 7:9] = C_WHITE
    save_png(OUT_DIR / "icon_wifi.png", upscale_nearest(wifi, 2))

    bat = np.zeros((12, 22, 4), dtype=np.uint8)
    bat[1:11, 1:19] = C_WHITE
    bat[2:10, 2:18] = C_BLK
    bat[3:9, 3:17] = C_GREEN
    bat[4:8, 19:21] = C_WHITE
    save_png(OUT_DIR / "icon_battery.png", upscale_nearest(bat, 2))

    back = [
        "............",
        "......oo....",
        ".....oWWo...",
        "....oWWo....",
        "...oWWo.....",
        "..oWWo......",
        "...oWWo.....",
        "....oWWo....",
        ".....oWWo...",
        "......oo....",
        "............",
        "............",
    ]
    save_png(OUT_DIR / "icon_back.png", draw_from_grid(back, {"o": C_BLK, "W": C_BLK}, 3))

    # 13. Cursores pixel-art retrô modernos no estilo da HUD (ciano + dourado + contorno preto)
    cursor_arrow = [
        "oo..............",
        "oLo.............",
        "oCLo............",
        "oCCLo...........",
        "oCCCLo..........",
        "oCCCCLo.........",
        "oCCCCCLo........",
        "oCCCCCCLo.......",
        "oCCCCGGCLo......",
        "oCCCGGGCCLo.....",
        "oCCGGoooCCoo....",
        "oCGo.oCDo.oo....",
        "oGo..oCDo.......",
        "oo....oCDo......",
        "......oDDo......",
        ".......oo.......",
    ]
    save_png(OUT_DIR / "cursor_arrow.png", draw_from_grid(cursor_arrow, {
        "o": C_BLK, "C": C_CYAN, "L": C_CYAN_LT, "D": C_CYAN_DK, "G": C_GOLD
    }, 2))

    cursor_pointer = [
        ".....ooo........",
        "....oLLGo.......",
        "....oCGGo.......",
        "....oCGGo.......",
        "....oCGGooo.....",
        "....oCGGooGoo...",
        "..oooCGGooGoGo..",
        ".oLLCGGGGGGGoGo.",
        ".oCCGGGGGGGGGGoo",
        ".oCCGGGGGGGGGGGo",
        "..oCCGGGGGGGGDGo",
        "..oCCCGGGGGGGDGo",
        "...oCCCGGGGGGDo.",
        "...oCCCCGGGGDDo.",
        "....oDDDDDDDDo..",
        ".....oooooooo...",
    ]
    save_png(OUT_DIR / "cursor_pointer.png", draw_from_grid(cursor_pointer, {
        "o": C_BLK, "C": C_CYAN, "L": C_CYAN_LT, "D": C_GOLD_DK, "G": C_GOLD
    }, 2))


def generate_phone_graphics():
    # 1. Skyline pixel art roxo para o cabeçalho do celular (160x48 -> 320x96)
    w, h = 160, 48
    sky = np.zeros((h, w, 4), dtype=np.uint8)
    rng = np.random.default_rng(77)
    # Duas camadas de prédios nos cantos (deixando o centro mais baixo para a logo)
    buildings = [
        (0, 12, 34), (11, 10, 26), (20, 14, 38), (33, 11, 24), (43, 10, 18), (52, 8, 12),
        (100, 10, 12), (109, 11, 19), (119, 13, 27), (131, 12, 36), (142, 10, 28), (150, 10, 34),
    ]
    for bx, bw, bh in buildings:
        y0 = h - bh
        # Camada de fundo
        sky[max(0, y0 - 4):h, max(0, bx - 2):min(w, bx + bw + 2)] = hex_rgba("#2D165E", 190)
    for bx, bw, bh in buildings:
        y0 = h - bh
        sky[y0:h, bx:min(w, bx + bw)] = hex_rgba("#5220A8", 230)
        sky[y0:y0 + 1, bx:min(w, bx + bw)] = C_PURP_LT
        # Janelinhas pixeladas
        for wy in range(y0 + 3, h - 3, 4):
            for wx in range(bx + 2, min(w, bx + bw) - 2, 3):
                if rng.random() > 0.35:
                    col = C_PURP_LT if rng.random() > 0.25 else C_CYAN
                    sky[wy:wy + 2, wx:wx + 2] = col
    save_png(OUT_DIR / "phone_skyline.png", upscale_nearest(sky, 2))

    # 2. Mosaico pixel ciano no rodapé do celular (160x22 -> 320x44)
    mos = np.zeros((22, 160, 4), dtype=np.uint8)
    for side in (0, 1):
        for gx in range(20):
            for gy in range(7):
                dist = gx * 0.12 + (6 - gy) * 0.28
                if rng.random() > dist * 0.45:
                    x0 = gx * 3 if side == 0 else 160 - (gx + 1) * 3
                    y0 = 22 - (gy + 1) * 3
                    if y0 >= 0:
                        col = C_CYAN if rng.random() > 0.55 else C_CYAN_DK
                        mos[y0:y0 + 2, x0:x0 + 2] = col
    save_png(OUT_DIR / "phone_bottom_mosaic.png", upscale_nearest(mos, 2))

    # 3. Wallpaper do PhonePeek (canto inferior direito da HUD: pôr do sol retrô pixelado + skyline)
    pw, ph = 90, 76
    peek = np.zeros((ph, pw, 4), dtype=np.uint8)
    # Fundo gradiente pôr do sol pixelado (roxo -> magenta -> rosa -> laranja suave)
    stops = [
        hex_rgba("#381F78"), hex_rgba("#5B2B9E"), hex_rgba("#8E3BB5"),
        hex_rgba("#C852A8"), hex_rgba("#EE7298"), hex_rgba("#F79B78"),
    ]
    for y in range(ph):
        band = min(len(stops) - 1, int((y / float(ph)) * len(stops)))
        peek[y, :] = stops[band]
    # Nuvens pixeladas rosa/douradas
    clouds = [(14, 34, 24, 5), (54, 26, 28, 6), (34, 45, 30, 5), (66, 40, 22, 5)]
    for cx, cy, cw, ch in clouds:
        peek[cy:cy + ch, cx:min(pw, cx + cw)] = hex_rgba("#FF9EBA")
        peek[cy - 2:cy, cx + 4:min(pw, cx + cw - 5)] = hex_rgba("#FFC0A8")
    # Skyline silhueta azul-marinho na base
    p_blds = [(0, 12, 20), (11, 10, 28), (20, 14, 18), (33, 9, 25), (41, 13, 16), (53, 11, 24), (63, 14, 20), (76, 14, 27)]
    for bx, bw, bh in p_blds:
        peek[ph - bh:ph, bx:min(pw, bx + bw)] = hex_rgba("#18204C")
        for wy in range(ph - bh + 3, ph - 2, 4):
            for wx in range(bx + 2, min(pw, bx + bw) - 2, 3):
                if (wx + wy) % 2 == 0:
                    peek[wy:wy + 2, wx:wx + 1] = hex_rgba("#6070B8")
    save_png(OUT_DIR / "phone_peek_wallpaper.png", upscale_nearest(peek, 2))

    # 4. Corpo/moldura NinePatch do Celular (64x96 -> 128x192, borda roxo metálico + tela escura)
    bw, bh = 64, 96
    bezel = np.zeros((bh, bw, 4), dtype=np.uint8)
    rad = 10.0
    for y in range(bh):
        for x in range(bw):
            # Distância de retângulo arredondado
            cx = min(max(x, rad), bw - 1 - rad)
            cy = min(max(y, rad), bh - 1 - rad)
            dist = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if dist > rad:
                continue
            if dist > rad - 1.2:
                bezel[y, x] = C_BLK
            elif dist > rad - 2.6:
                bezel[y, x] = C_PURP_LT if (x < bw * 0.45 or y < bh * 0.3) else C_PURP
            elif dist > rad - 4.4:
                bezel[y, x] = hex_rgba("#271A54")
            elif dist > rad - 5.4:
                bezel[y, x] = C_BLK
            else:
                bezel[y, x] = hex_rgba("#070D1F")
    save_png(OUT_DIR / "frame_phone_bezel.png", upscale_nearest(bezel, 2))

    # 5. Asas quadriculadas douradas para o banner da logo (24x16 -> 48x32)
    wing = np.zeros((16, 24, 4), dtype=np.uint8)
    for row in range(3):
        for col in range(4):
            if (row + col) % 2 == 0:
                x0 = col * 5 + (2 - row) * 2
                y0 = 2 + row * 4
                wing[y0:y0 + 3, x0:min(23, x0 + 4)] = C_GOLD if row < 2 else C_GOLD_DK
    wing = add_pixel_outline(wing, C_BLK, 1)
    save_png(OUT_DIR / "logo_checker_wing.png", upscale_nearest(wing, 2))


def main():
    generate_frames()
    generate_icons()
    generate_phone_graphics()
    files = sorted(OUT_DIR.glob("*.png"))
    print(f"Gerados {len(files)} assets pixel-art retrô em {OUT_DIR}")


if __name__ == "__main__":
    main()
