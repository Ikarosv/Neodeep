"""Pure-stdlib PNG pixel art generator for Neodeep (no Pillow required)."""

import os
import struct
import zlib


def hex_rgba(hex_str: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = hex_str.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def write_png(path: str, width: int, height: int, pixels: list[tuple[int, int, int, int]]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw_rows = bytearray()
    for y in range(height):
        raw_rows.append(0)  # filter type 0
        row_start = y * width
        for x in range(width):
            r, g, b, a = pixels[row_start + x]
            raw_rows.extend((r, g, b, a))

    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), 9)
    png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png_bytes)


class Canvas:
    def __init__(self, width: int, height: int) -> None:
        self.w = width
        self.h = height
        self.buf: list[tuple[int, int, int, int]] = [(0, 0, 0, 0)] * (width * height)

    def px(self, x: int, y: int, col: tuple[int, int, int, int]) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.buf[y * self.w + x] = col

    def rect(self, x0: int, y0: int, w: int, h: int, col: tuple[int, int, int, int]) -> None:
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                self.px(x, y, col)


def hash2(x: int, y: int, seed: int) -> int:
    v = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    v = ((v ^ (v >> 13)) * 1274126177) & 0xFFFFFFFF
    return (v ^ (v >> 16)) & 0xFF


def fill_noisy_tile(c: Canvas, tx: int, ty: int, base, dark, light, seed: int) -> None:
    ox, oy = tx * 16, ty * 16
    for y in range(16):
        for x in range(16):
            n = hash2(x, y, seed)
            col = base
            if n < 45:
                col = dark
            elif n > 215:
                col = light
            c.px(ox + x, oy + y, col)


def generate_tileset(out_path: str) -> None:
    c = Canvas(128, 64)
    outline = hex_rgba("#141020")
    grass_b, grass_d, grass_l = hex_rgba("#4FA448"), hex_rgba("#2F6E32"), hex_rgba("#80D060")
    dirt_b, dirt_d, dirt_l = hex_rgba("#7A4E32"), hex_rgba("#4E2F1E"), hex_rgba("#A26E4B")
    stone_b, stone_d, stone_l = hex_rgba("#555B6E"), hex_rgba("#353A48"), hex_rgba("#7E869E")
    deep_b, deep_d, deep_l = hex_rgba("#2E3142"), hex_rgba("#1C1E2B"), hex_rgba("#474C66")
    wood_b, wood_d, wood_l = hex_rgba("#6B442A"), hex_rgba("#442817"), hex_rgba("#8F5E3D")
    neo_core, neo_mid, neo_dark = hex_rgba("#80F3FF"), hex_rgba("#00E5FF"), hex_rgba("#2979FF")
    amber_l, amber_b, amber_d = hex_rgba("#FFE57F"), hex_rgba("#FFAB00"), hex_rgba("#FF6D00")
    copper_b, copper_d, copper_l = hex_rgba("#C86D3B"), hex_rgba("#86401E"), hex_rgba("#F09C67")
    iron_b, iron_d, iron_l = hex_rgba("#9AA4B8"), hex_rgba("#5F687A"), hex_rgba("#D4DCEB")

    # (0,0) Grass
    fill_noisy_tile(c, 0, 0, dirt_b, dirt_d, dirt_l, 1)
    for x in range(16):
        h = 3 + (hash2(x, 0, 10) % 2)
        for y in range(h):
            c.px(x, y, grass_l if y == 0 else (grass_b if y < h - 1 else grass_d))

    # (1,0) Dirt
    fill_noisy_tile(c, 1, 0, dirt_b, dirt_d, dirt_l, 2)

    # (2,0) Stone
    fill_noisy_tile(c, 2, 0, stone_b, stone_d, stone_l, 3)
    c.rect(34, 4, 5, 1, stone_d)
    c.rect(38, 10, 6, 1, stone_d)

    # (3,0) Deepstone
    fill_noisy_tile(c, 3, 0, deep_b, deep_d, deep_l, 4)
    c.rect(50, 5, 6, 1, deep_d)
    c.rect(53, 12, 7, 1, deep_d)

    # (4,0) Wood trunk
    for y in range(16):
        for x in range(16):
            if x in (0, 15):
                col = outline
            elif x in (4, 10):
                col = wood_d
            elif x in (6, 7):
                col = wood_l
            else:
                col = wood_b
            c.px(64 + x, y, col)

    # (5,0) Leaves
    for y in range(16):
        for x in range(16):
            if (x in (0, 15) and y in (0, 15)) or hash2(x, y, 5) < 25:
                continue
            n = hash2(x, y, 6)
            col = grass_d if n < 90 else (grass_l if n > 200 else grass_b)
            c.px(80 + x, y, col)

    # (6,0) Torch (amber)
    ox = 6 * 16
    c.rect(ox + 7, 6, 2, 10, wood_b)
    c.rect(ox + 7, 6, 1, 10, wood_l)
    c.rect(ox + 6, 3, 4, 3, amber_b)
    c.rect(ox + 7, 2, 2, 3, amber_l)
    c.px(ox + 7, 5, amber_d)
    c.px(ox + 8, 5, amber_d)

    # (7,0) Neo-Crystal
    fill_noisy_tile(c, 7, 0, deep_b, deep_d, deep_l, 7)
    ox = 7 * 16
    for dx, dy, h in [(3, 4, 8), (7, 2, 11), (11, 5, 7)]:
        for i in range(h):
            c.px(ox + dx, dy + i, neo_core if i < 3 else neo_mid)
            c.px(ox + dx + 1, dy + i, neo_mid if i < h - 2 else neo_dark)

    # (0,1) Copper Ore
    fill_noisy_tile(c, 0, 1, stone_b, stone_d, stone_l, 8)
    for px_x, px_y in [(3, 4), (4, 4), (4, 5), (10, 8), (11, 8), (10, 9), (6, 12)]:
        c.px(px_x, 16 + px_y, copper_b)
        c.px(px_x + 1, 16 + px_y, copper_l)
        c.px(px_x, 16 + px_y + 1, copper_d)

    # (1,1) Iron Ore
    fill_noisy_tile(c, 1, 1, stone_b, stone_d, stone_l, 9)
    for px_x, px_y in [(3, 5), (4, 5), (9, 4), (10, 4), (7, 11), (8, 11)]:
        c.px(16 + px_x, 16 + px_y, iron_b)
        c.px(16 + px_x + 1, 16 + px_y, iron_l)
        c.px(16 + px_x, 16 + px_y + 1, iron_d)

    # (2,1) Wood Planks
    ox, oy = 32, 16
    c.rect(ox, oy, 16, 16, wood_l)
    for py in (0, 4, 8, 12):
        c.rect(ox, oy + py, 16, 1, wood_d)
        c.rect(ox, oy + py + 1, 16, 2, wood_b)
    for px_x, py_y in [(7, 1), (13, 5), (4, 9), (11, 13)]:
        c.rect(ox + px_x, oy + py_y, 1, 3, wood_d)

    # (3,1) Stone Brick
    ox, oy = 48, 16
    c.rect(ox, oy, 16, 16, stone_b)
    for py in (0, 4, 8, 12):
        c.rect(ox, oy + py, 16, 1, stone_d)
        c.rect(ox, oy + py + 1, 16, 1, stone_l)
    for px_x, py_y in [(4, 1), (12, 1), (0, 5), (8, 5), (4, 9), (12, 9), (0, 13), (8, 13)]:
        c.rect(ox + px_x, oy + py_y, 1, 3, stone_d)

    # (4,1) Dirt Wall
    fill_noisy_tile(c, 4, 1, hex_rgba("#3B2416"), hex_rgba("#29170D"), hex_rgba("#4E2F1E"), 11)
    # (5,1) Stone Wall
    fill_noisy_tile(c, 5, 1, hex_rgba("#262A36"), hex_rgba("#1A1D26"), hex_rgba("#353A48"), 12)
    # (6,1) Wood Wall
    ox, oy = 6 * 16, 16
    c.rect(ox, oy, 16, 16, hex_rgba("#442817"))
    for py in (0, 4, 8, 12):
        c.rect(ox, oy + py, 16, 1, hex_rgba("#29170D"))

    # (7,1) Workbench
    ox, oy = 7 * 16, 16
    c.rect(ox + 1, oy + 4, 14, 3, outline)
    c.rect(ox + 2, oy + 5, 12, 2, wood_l)
    c.rect(ox + 2, oy + 6, 12, 1, wood_b)
    c.rect(ox + 3, oy + 7, 2, 9, wood_d)
    c.rect(ox + 11, oy + 7, 2, 9, wood_d)
    c.rect(ox + 5, oy + 9, 6, 2, wood_b)

    # (0,2) Furnace (stone + amber fire)
    ox, oy = 0, 32
    c.rect(ox + 1, oy + 2, 14, 14, outline)
    c.rect(ox + 2, oy + 3, 12, 12, stone_b)
    c.rect(ox + 2, oy + 3, 12, 2, stone_l)
    c.rect(ox + 4, oy + 7, 8, 8, outline)
    c.rect(ox + 5, oy + 8, 6, 6, amber_d)
    c.rect(ox + 6, oy + 10, 4, 4, amber_b)
    c.rect(ox + 7, oy + 11, 2, 3, amber_l)

    # (1,2) Anvil (iron over wood block)
    ox, oy = 16, 32
    c.rect(ox + 3, oy + 11, 10, 5, outline)
    c.rect(ox + 4, oy + 12, 8, 3, wood_b)
    c.rect(ox + 1, oy + 5, 14, 4, outline)
    c.rect(ox + 2, oy + 6, 12, 2, iron_l)
    c.rect(ox + 4, oy + 8, 8, 3, iron_b)
    c.rect(ox + 5, oy + 9, 6, 2, iron_d)

    # (2,2) Neo-Energy Table (deepstone + cyan coil)
    ox, oy = 32, 32
    c.rect(ox + 1, oy + 5, 14, 11, outline)
    c.rect(ox + 2, oy + 6, 12, 3, deep_l)
    c.rect(ox + 3, oy + 9, 2, 6, deep_d)
    c.rect(ox + 11, oy + 9, 2, 6, deep_d)
    c.rect(ox + 6, oy + 2, 4, 4, outline)
    c.rect(ox + 7, oy + 3, 2, 3, neo_mid)
    c.px(ox + 7, oy + 2, neo_core)
    c.rect(ox + 4, oy + 6, 8, 1, neo_mid)

    # (3,2) Wood Chest
    ox, oy = 48, 32
    c.rect(ox + 1, oy + 4, 14, 12, outline)
    c.rect(ox + 2, oy + 5, 12, 3, wood_l)
    c.rect(ox + 2, oy + 8, 12, 7, wood_b)
    c.rect(ox + 2, oy + 8, 12, 1, iron_d)
    c.rect(ox + 7, oy + 7, 2, 3, amber_b)

    # (4,2) Neo-Relay (base beacon for floating drones)
    ox, oy = 64, 32
    c.rect(ox + 4, oy + 11, 8, 5, outline)
    c.rect(ox + 5, oy + 12, 6, 3, deep_b)
    c.rect(ox + 6, oy + 5, 4, 7, iron_d)
    c.rect(ox + 5, oy + 1, 6, 5, outline)
    c.rect(ox + 6, oy + 2, 4, 3, neo_mid)
    c.px(ox + 7, oy + 2, neo_core)

    # (5,2) Crystal Stone (Cavernas de Neo-Cristal)
    cryst_b, cryst_d, cryst_l = hex_rgba("#1E3A5F"), hex_rgba("#12233B"), hex_rgba("#2D588A")
    fill_noisy_tile(c, 5, 2, cryst_b, cryst_d, cryst_l, 15)
    c.rect(5 * 16 + 3, 32 + 4, 2, 5, neo_mid)
    c.px(5 * 16 + 3, 32 + 4, neo_core)
    c.rect(5 * 16 + 11, 32 + 9, 2, 4, neo_mid)

    # (6,2) Abyss Crystal (Abismo Profundo)
    abyss_core, abyss_mid, abyss_dark = hex_rgba("#EA80FC"), hex_rgba("#AA40FF"), hex_rgba("#5C169E")
    fill_noisy_tile(c, 6, 2, deep_b, deep_d, deep_l, 16)
    ox, oy = 6 * 16, 32
    for dx, dy, h in [(3, 5, 7), (7, 2, 11), (11, 4, 8)]:
        for i in range(h):
            c.px(ox + dx, oy + dy + i, abyss_core if i < 3 else abyss_mid)
            c.px(ox + dx + 1, oy + dy + i, abyss_mid if i < h - 2 else abyss_dark)

    # (7,2) Crystal Wall
    fill_noisy_tile(c, 7, 2, hex_rgba("#13263E"), hex_rgba("#0B1726"), hex_rgba("#1C3859"), 17)
    c.px(7 * 16 + 5, 32 + 6, neo_dark)
    c.px(7 * 16 + 11, 32 + 11, neo_dark)

    # (0,3) Abyss Wall
    fill_noisy_tile(c, 0, 3, hex_rgba("#1A1429"), hex_rgba("#100B1C"), hex_rgba("#271D3D"), 18)
    c.px(6, 48 + 5, abyss_dark)
    c.px(11, 48 + 10, abyss_dark)

    # (1,3) Wood Platform (one-way thin deck at top of tile)
    ox, oy = 16, 48
    c.rect(ox, oy, 16, 4, outline)
    c.rect(ox, oy + 1, 16, 2, wood_l)
    c.rect(ox + 2, oy + 3, 2, 3, wood_d)
    c.rect(ox + 12, oy + 3, 2, 3, wood_d)

    # (2,3) Wood Ladder
    ox, oy = 32, 48
    c.rect(ox + 2, oy, 2, 16, wood_d)
    c.rect(ox + 12, oy, 2, 16, wood_d)
    for ry in (2, 6, 10, 14):
        c.rect(ox + 3, oy + ry, 10, 2, wood_l)

    write_png(out_path, 128, 64, c.buf)


def _draw_diag_pickaxe(c: Canvas, tx: int, ty: int, head_b, head_l, head_d) -> None:
    ox, oy = tx * 16, ty * 16
    outline = hex_rgba("#141020")
    handle = hex_rgba("#6B442A")
    handle_d = hex_rgba("#442817")
    for i in range(4, 13):
        c.px(ox + i, oy + 16 - i, outline)
        c.px(ox + i, oy + 15 - i, handle)
        c.px(ox + i - 1, oy + 16 - i, handle_d)
    for px_x, px_y in [(7, 2), (8, 2), (9, 2), (10, 3), (11, 3), (12, 4), (12, 5), (13, 6), (13, 7)]:
        c.px(ox + px_x, oy + px_y, head_b)
        c.px(ox + px_x, oy + px_y - 1, head_l)
        c.px(ox + px_x - 1, oy + px_y + 1, head_d)


def _draw_diag_sword(c: Canvas, tx: int, ty: int, blade_b, blade_l, blade_d, core=None, wide: bool = False) -> None:
    ox, oy = tx * 16, ty * 16
    outline = hex_rgba("#141020")
    hilt = hex_rgba("#6B442A")
    guard = hex_rgba("#5F687A")
    for i in range(2, 5):
        c.px(ox + i, oy + 15 - i, hilt)
    c.rect(ox + 4, oy + 9, 4, 2, guard)
    c.px(ox + 5, oy + 11, outline)
    for i in range(5, 14):
        x = ox + i
        y = oy + 15 - i
        c.px(x, y, core if (core is not None and 7 <= i <= 11) else blade_b)
        c.px(x - 1, y, blade_l)
        c.px(x, y + 1, blade_d)
        if wide:
            c.px(x - 1, y - 1, blade_l)
            c.px(x + 1, y + 1, blade_d)


def _draw_bow(c: Canvas, tx: int, ty: int, limb_b, limb_l, string_col) -> None:
    ox, oy = tx * 16, ty * 16
    for y in range(2, 14):
        c.px(ox + 5, oy + y, string_col)
    for px_x, px_y in [(6, 2), (8, 3), (9, 4), (10, 6), (10, 7), (10, 8), (10, 9), (9, 11), (8, 12), (6, 13)]:
        c.px(ox + px_x, oy + px_y, limb_b)
        c.px(ox + px_x + 1, oy + px_y, limb_l)


def _draw_bar(c: Canvas, tx: int, ty: int, col_b, col_l, col_d) -> None:
    ox, oy = tx * 16, ty * 16
    outline = hex_rgba("#141020")
    c.rect(ox + 2, oy + 5, 12, 7, outline)
    c.rect(ox + 3, oy + 6, 10, 5, col_b)
    c.rect(ox + 4, oy + 6, 8, 2, col_l)
    c.rect(ox + 3, oy + 10, 10, 1, col_d)


def generate_items(out_path: str) -> None:
    c = Canvas(128, 96)
    outline = hex_rgba("#141020")
    wood_b, wood_l, wood_d = hex_rgba("#6B442A"), hex_rgba("#8F5E3D"), hex_rgba("#442817")
    copper_b, copper_l, copper_d = hex_rgba("#C86D3B"), hex_rgba("#F09C67"), hex_rgba("#86401E")
    iron_b, iron_l, iron_d = hex_rgba("#9AA4B8"), hex_rgba("#D4DCEB"), hex_rgba("#5F687A")
    neo_core, neo_mid = hex_rgba("#80F3FF"), hex_rgba("#00E5FF")
    crimson = hex_rgba("#FF3B5C")
    amber_b = hex_rgba("#FFAB00")
    green_b = hex_rgba("#00E676")
    abyss_core, abyss_mid = hex_rgba("#EA80FC"), hex_rgba("#AA40FF")

    # Row 0: tools & weapons
    _draw_diag_pickaxe(c, 0, 0, wood_b, wood_l, wood_d)      # wood_pickaxe
    _draw_diag_pickaxe(c, 1, 0, copper_b, copper_l, copper_d) # copper_pickaxe
    _draw_diag_pickaxe(c, 2, 0, iron_b, iron_l, iron_d)       # iron_pickaxe
    _draw_diag_sword(c, 3, 0, wood_b, wood_l, wood_d)         # wood_sword
    _draw_diag_sword(c, 4, 0, copper_b, copper_l, copper_d)   # copper_sword
    _draw_diag_sword(c, 5, 0, iron_b, iron_l, iron_d, wide=True) # iron_greatsword
    _draw_bow(c, 6, 0, copper_b, copper_l, neo_core)          # copper_bow
    _draw_diag_sword(c, 7, 0, iron_b, iron_l, iron_d, core=neo_mid) # neo_blade

    # Row 1: bars & remaining weapons
    _draw_bar(c, 0, 1, copper_b, copper_l, copper_d)          # copper_bar
    _draw_bar(c, 1, 1, iron_b, iron_l, iron_d)                # iron_bar
    _draw_bow(c, 2, 1, wood_b, wood_l, hex_rgba("#D4DCEB"))   # hunter_bow

    # (3,1) spark_staff
    ox, oy = 3 * 16, 16
    for i in range(2, 11):
        c.px(ox + i, oy + 15 - i, hex_rgba("#2E3142"))
        c.px(ox + i + 1, oy + 15 - i, iron_d)
    c.rect(ox + 10, oy + 2, 4, 4, outline)
    c.rect(ox + 11, oy + 3, 2, 2, neo_mid)
    c.px(ox + 11, oy + 3, neo_core)

    # (4,1) shadow_dagger
    _draw_diag_sword(c, 4, 1, hex_rgba("#2B2D42"), iron_b, outline, core=crimson)

    # (5,1) healing_chime
    ox, oy = 5 * 16, 16
    c.rect(ox + 7, oy + 5, 2, 9, amber_b)
    c.rect(ox + 5, oy + 2, 6, 4, outline)
    c.rect(ox + 6, oy + 3, 4, 2, green_b)

    # (6,1) minor_hp_potion
    ox, oy = 6 * 16, 16
    c.rect(ox + 6, oy + 2, 4, 2, wood_b)
    c.rect(ox + 4, oy + 5, 8, 8, outline)
    c.rect(ox + 5, oy + 6, 6, 6, crimson)
    c.rect(ox + 6, oy + 7, 2, 2, hex_rgba("#FF8A9B"))

    # (7,1) energy_elixir
    ox, oy = 7 * 16, 16
    c.rect(ox + 6, oy + 2, 4, 2, iron_b)
    c.rect(ox + 4, oy + 5, 8, 8, outline)
    c.rect(ox + 5, oy + 6, 6, 6, neo_mid)
    c.rect(ox + 6, oy + 7, 2, 2, neo_core)

    # (0,2) ironroot_seal
    ox, oy = 0, 32
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, wood_b)
    c.rect(ox + 6, oy + 6, 4, 4, amber_b)
    c.rect(ox + 7, oy + 7, 2, 2, hex_rgba("#FFE57F"))

    # (1,2) ironroot_core
    ox, oy = 16, 32
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, amber_b)
    c.rect(ox + 5, oy + 5, 4, 4, hex_rgba("#FFE57F"))
    c.rect(ox + 3, oy + 7, 2, 2, wood_d)
    c.rect(ox + 11, oy + 7, 2, 2, wood_d)

    # (2,2) ironroot_greatsword
    _draw_diag_sword(c, 2, 2, iron_d, iron_b, outline, core=amber_b, wide=True)

    # Armor sets: Iron (3,2..5,2) & Neo-Scholar (6,2..0,3)
    indigo_b, indigo_l = hex_rgba("#283593"), hex_rgba("#3F51B5")
    for idx, col_b, col_l in [(3, iron_b, iron_l), (6, indigo_b, neo_mid)]:
        ox, oy = idx * 16, 32
        c.rect(ox + 4, oy + 3, 8, 9, outline)
        c.rect(ox + 5, oy + 4, 6, 7, col_b)
        c.rect(ox + 6, oy + 5, 4, 2, col_l)
        c.rect(ox + 5, oy + 8, 4, 2, outline)

    for idx, col_b, col_l in [(4, iron_b, iron_l), (7, indigo_b, neo_mid)]:
        ox, oy = idx * 16, 32
        c.rect(ox + 3, oy + 3, 10, 10, outline)
        c.rect(ox + 4, oy + 4, 8, 8, col_b)
        c.rect(ox + 6, oy + 5, 4, 4, col_l)

    ox, oy = 5 * 16, 32
    c.rect(ox + 4, oy + 3, 3, 10, outline)
    c.rect(ox + 9, oy + 3, 3, 10, outline)
    c.rect(ox + 5, oy + 4, 2, 8, iron_b)
    c.rect(ox + 9, oy + 4, 2, 8, iron_b)

    ox, oy = 0, 48
    c.rect(ox + 3, oy + 6, 4, 7, outline)
    c.rect(ox + 9, oy + 6, 4, 7, outline)
    c.rect(ox + 4, oy + 7, 2, 5, indigo_b)
    c.rect(ox + 10, oy + 7, 2, 5, indigo_b)
    c.rect(ox + 4, oy + 10, 3, 2, neo_core)
    c.rect(ox + 9, oy + 10, 3, 2, neo_core)

    # (1,3) voltaic_seal
    ox, oy = 16, 48
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, hex_rgba("#1D2E4F"))
    c.rect(ox + 6, oy + 6, 4, 4, neo_mid)
    c.rect(ox + 7, oy + 7, 2, 2, neo_core)

    # (2,3) voltaic_core
    ox, oy = 32, 48
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, neo_mid)
    c.rect(ox + 6, oy + 6, 4, 4, neo_core)

    # (3,3) voltaic_hammer
    ox, oy = 48, 48
    c.rect(ox + 7, oy + 6, 2, 8, wood_b)
    c.rect(ox + 3, oy + 2, 10, 5, outline)
    c.rect(ox + 4, oy + 3, 8, 3, iron_b)
    c.rect(ox + 6, oy + 3, 4, 3, neo_mid)

    # (4,3) abyssal_seal
    ox, oy = 64, 48
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, hex_rgba("#2B1740"))
    c.rect(ox + 6, oy + 6, 4, 4, abyss_mid)
    c.rect(ox + 7, oy + 7, 2, 2, abyss_core)

    # (5,3) abyssal_core
    ox, oy = 80, 48
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, abyss_mid)
    c.rect(ox + 6, oy + 6, 4, 4, abyss_core)

    # (6,3) abyssal_scythe
    _draw_diag_sword(c, 6, 3, hex_rgba("#3B2459"), abyss_core, outline, core=abyss_mid, wide=True)

    # (7,3) wisp_tome
    ox, oy = 112, 48
    c.rect(ox + 3, oy + 2, 10, 12, outline)
    c.rect(ox + 4, oy + 3, 8, 10, indigo_b)
    c.rect(ox + 6, oy + 5, 4, 4, neo_core)

    # (0,4) voltaic_guitar
    ox, oy = 0, 64
    c.rect(ox + 2, oy + 7, 7, 7, outline)
    c.rect(ox + 3, oy + 8, 5, 5, crimson)
    for i in range(6, 13):
        c.px(ox + i, oy + 14 - i, amber_b)

    # (1,4) arc_turret_kit
    ox, oy = 16, 64
    c.rect(ox + 3, oy + 10, 10, 4, outline)
    c.rect(ox + 4, oy + 11, 8, 2, iron_b)
    c.rect(ox + 5, oy + 5, 6, 5, outline)
    c.rect(ox + 6, oy + 6, 4, 3, copper_b)
    c.rect(ox + 10, oy + 6, 4, 2, neo_core)

    # (2,4) acid_flask
    ox, oy = 32, 64
    c.rect(ox + 6, oy + 2, 4, 2, wood_b)
    c.rect(ox + 4, oy + 5, 8, 8, outline)
    c.rect(ox + 5, oy + 6, 6, 6, green_b)
    c.rect(ox + 6, oy + 7, 2, 2, hex_rgba("#B9F6CA"))

    # (3,4) wood_hammer (Martelo de Paredes)
    ox, oy = 48, 64
    for i in range(4, 12):
        c.px(ox + i, oy + 16 - i, outline)
        c.px(ox + i, oy + 15 - i, wood_b)
    c.rect(ox + 7, oy + 2, 7, 5, outline)
    c.rect(ox + 8, oy + 3, 5, 3, wood_l)

    # (4,4) wood_axe (Machado de Carvalho)
    ox, oy = 64, 64
    for i in range(3, 13):
        c.px(ox + i, oy + 15 - i, outline)
        c.px(ox + i, oy + 14 - i, wood_b)
    c.rect(ox + 8, oy + 2, 5, 6, outline)
    c.rect(ox + 9, oy + 3, 3, 4, iron_b)
    c.rect(ox + 11, oy + 3, 1, 4, iron_l)

    # (5,4) sovereign_seal
    ox, oy = 80, 64
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, abyss_mid)
    c.rect(ox + 6, oy + 6, 4, 4, neo_core)

    # (6,4) sovereign_core
    ox, oy = 96, 64
    c.rect(ox + 2, oy + 2, 12, 12, outline)
    c.rect(ox + 3, oy + 3, 10, 10, neo_mid)
    c.rect(ox + 5, oy + 5, 6, 6, abyss_core)

    # (7,4) core_tear (Lágrima do Núcleo - Respec)
    ox, oy = 112, 64
    c.rect(ox + 6, oy + 2, 4, 4, outline)
    c.rect(ox + 5, oy + 6, 6, 7, outline)
    c.rect(ox + 7, oy + 3, 2, 4, neo_core)
    c.rect(ox + 6, oy + 7, 4, 5, neo_mid)
    c.px(ox + 7, oy + 9, hex_rgba("#FFFFFF"))

    # Row 5: Accessories
    # (0,5) swift_anklet
    ox, oy = 0, 80
    c.rect(ox + 4, oy + 5, 8, 6, outline)
    c.rect(ox + 5, oy + 6, 6, 4, hex_rgba("#00E676"))
    c.rect(ox + 6, oy + 7, 4, 2, neo_core)

    # (1,5) iron_ring
    ox, oy = 16, 80
    c.rect(ox + 4, oy + 4, 8, 8, outline)
    c.rect(ox + 5, oy + 5, 6, 6, iron_b)
    c.rect(ox + 6, oy + 6, 4, 4, outline)
    c.px(ox + 7, oy + 4, iron_l)

    # (2,5) neo_charm
    ox, oy = 32, 80
    c.rect(ox + 5, oy + 3, 6, 10, outline)
    c.rect(ox + 6, oy + 4, 4, 8, indigo_b)
    c.rect(ox + 7, oy + 6, 2, 4, neo_core)

    # (3,5) neo_watch
    ox, oy = 48, 80
    c.rect(ox + 6, oy + 2, 4, 2, outline)
    c.rect(ox + 7, oy + 2, 2, 2, amber_b)
    c.rect(ox + 4, oy + 4, 8, 9, outline)
    c.rect(ox + 5, oy + 5, 6, 7, amber_b)
    c.rect(ox + 6, oy + 6, 4, 5, hex_rgba("#182438"))
    c.px(ox + 8, oy + 7, neo_core)
    c.px(ox + 8, oy + 8, neo_core)
    c.px(ox + 9, oy + 8, hex_rgba("#FFFFFF"))

    # (4,5) depth_compass
    ox, oy = 64, 80
    c.rect(ox + 3, oy + 3, 10, 10, outline)
    c.rect(ox + 4, oy + 4, 8, 8, iron_b)
    c.rect(ox + 5, oy + 5, 6, 6, hex_rgba("#182438"))
    c.px(ox + 8, oy + 6, crimson)
    c.px(ox + 8, oy + 7, hex_rgba("#FFFFFF"))
    c.px(ox + 8, oy + 9, neo_core)
    c.px(ox + 7, oy + 4, iron_l)

    write_png(out_path, 128, 96, c.buf)


def generate_equipped_items(out_path: str) -> None:
    """Generates dedicated 32x32 hand-held sprites (256x160 = 8x5) separate from 16x16 UI icons."""
    c = Canvas(256, 160)
    outline = hex_rgba("#141020")
    wood_b, wood_l, wood_d = hex_rgba("#6B442A"), hex_rgba("#8F5E3D"), hex_rgba("#442817")
    copper_b, copper_l, copper_d = hex_rgba("#C86D3B"), hex_rgba("#F09C67"), hex_rgba("#86401E")
    iron_b, iron_l, iron_d = hex_rgba("#9AA4B8"), hex_rgba("#D4DCEB"), hex_rgba("#5F687A")
    neo_core, neo_mid = hex_rgba("#80F3FF"), hex_rgba("#00E5FF")
    crimson = hex_rgba("#FF3B5C")
    amber_b = hex_rgba("#FFAB00")
    green_b = hex_rgba("#00E676")
    abyss_core, abyss_mid = hex_rgba("#EA80FC"), hex_rgba("#AA40FF")

    def eq_pick(tx, ty, hb, hl, hd):
        ox, oy = tx * 32, ty * 32
        for i in range(4, 24):
            c.rect(ox + i, oy + 28 - i, 2, 2, wood_b)
            c.px(ox + i, oy + 27 - i, wood_l)
        c.rect(ox + 15, oy + 4, 9, 4, outline)
        c.rect(ox + 16, oy + 5, 7, 2, hl)
        c.rect(ox + 22, oy + 7, 4, 9, outline)
        c.rect(ox + 23, oy + 8, 2, 7, hb)
        c.px(ox + 24, oy + 14, hd)

    def eq_sword(tx, ty, bb, bl, bd, core=None, wide=False):
        ox, oy = tx * 32, ty * 32
        for i in range(3, 8):
            c.rect(ox + i, oy + 29 - i, 2, 2, wood_b)
        c.rect(ox + 6, oy + 19, 7, 3, iron_d)
        span = 26 if wide else 23
        for i in range(8, span):
            x, y = ox + i, oy + 29 - i
            c.rect(x - 1, y - 1, 3, 3, bd)
            c.rect(x, y - 1, 2, 2, core if (core is not None and 11 <= i <= span - 3) else bb)
            c.px(x - 1, y - 1, bl)

    def eq_bow(tx, ty, lb, ll, st):
        ox, oy = tx * 32, ty * 32
        c.rect(ox + 11, oy + 4, 1, 24, st)
        for py in range(4, 28):
            bend = int(6.0 * (1.0 - abs(py - 16) / 12.0))
            c.rect(ox + 11 + bend, oy + py, 2, 1, lb)
            c.px(ox + 12 + bend, oy + py, ll)

    # Row 0
    eq_pick(0, 0, wood_b, wood_l, wood_d)
    eq_pick(1, 0, copper_b, copper_l, copper_d)
    eq_pick(2, 0, iron_b, iron_l, iron_d)
    eq_sword(3, 0, wood_b, wood_l, wood_d)
    eq_sword(4, 0, copper_b, copper_l, copper_d)
    eq_sword(5, 0, iron_b, iron_l, iron_d, wide=True)
    eq_bow(6, 0, copper_b, copper_l, neo_core)
    eq_sword(7, 0, iron_b, iron_l, iron_d, core=neo_mid)

    # Row 1
    eq_bow(2, 1, wood_b, wood_l, iron_l)
    # (3,1) spark_staff
    ox, oy = 3 * 32, 32
    for i in range(4, 23):
        c.rect(ox + i, oy + 28 - i, 2, 2, hex_rgba("#2E3142"))
    c.rect(ox + 20, oy + 3, 8, 8, outline)
    c.rect(ox + 21, oy + 4, 6, 6, neo_mid)
    c.rect(ox + 22, oy + 5, 3, 3, neo_core)
    # (4,1) shadow_dagger
    ox, oy = 4 * 32, 32
    for i in range(5, 17):
        c.rect(ox + i, oy + 26 - i, 2, 2, crimson if i > 10 else iron_d)
        c.px(ox + i - 1, oy + 25 - i, iron_l)
    # (5,1) healing_chime
    ox, oy = 5 * 32, 32
    c.rect(ox + 15, oy + 10, 2, 18, amber_b)
    c.rect(ox + 11, oy + 4, 10, 7, outline)
    c.rect(ox + 12, oy + 5, 8, 5, green_b)

    # Row 2 & 3
    eq_sword(2, 2, iron_d, iron_b, outline, core=amber_b, wide=True)  # ironroot_greatsword
    # (3,3) voltaic_hammer
    ox, oy = 3 * 32, 3 * 32
    c.rect(ox + 14, oy + 11, 3, 18, wood_b)
    c.rect(ox + 7, oy + 4, 17, 9, outline)
    c.rect(ox + 8, oy + 5, 15, 7, iron_b)
    c.rect(ox + 12, oy + 5, 7, 7, neo_mid)
    # (6,3) abyssal_scythe
    ox, oy = 6 * 32, 3 * 32
    for i in range(4, 24):
        c.rect(ox + i, oy + 28 - i, 2, 2, hex_rgba("#2B1740"))
    c.rect(ox + 16, oy + 3, 11, 5, abyss_mid)
    c.rect(ox + 22, oy + 8, 5, 8, abyss_core)
    # (7,3) wisp_tome
    ox, oy = 7 * 32, 3 * 32
    c.rect(ox + 8, oy + 6, 16, 20, outline)
    c.rect(ox + 9, oy + 7, 14, 18, hex_rgba("#283593"))
    c.rect(ox + 12, oy + 11, 8, 8, neo_core)

    # Row 4
    # (0,4) voltaic_guitar
    ox, oy = 0, 4 * 32
    c.rect(ox + 5, oy + 14, 12, 12, outline)
    c.rect(ox + 6, oy + 15, 10, 10, crimson)
    for i in range(13, 27):
        c.rect(ox + i, oy + 27 - i, 2, 2, amber_b)
    # (1,4) arc_turret_kit
    ox, oy = 32, 4 * 32
    c.rect(ox + 8, oy + 10, 16, 14, outline)
    c.rect(ox + 9, oy + 11, 14, 12, copper_b)
    c.rect(ox + 14, oy + 14, 6, 6, neo_core)
    # (2,4) acid_flask
    ox, oy = 64, 4 * 32
    c.rect(ox + 12, oy + 5, 8, 4, wood_b)
    c.rect(ox + 9, oy + 10, 14, 14, outline)
    c.rect(ox + 10, oy + 11, 12, 12, green_b)
    # (3,4) wood_hammer
    ox, oy = 96, 4 * 32
    for i in range(5, 22):
        c.rect(ox + i, oy + 27 - i, 2, 2, wood_b)
    c.rect(ox + 15, oy + 4, 11, 8, outline)
    c.rect(ox + 16, oy + 5, 9, 6, wood_l)
    # (4,4) wood_axe
    ox, oy = 128, 4 * 32
    for i in range(5, 22):
        c.rect(ox + i, oy + 27 - i, 2, 2, wood_b)
    c.rect(ox + 16, oy + 4, 9, 10, outline)
    c.rect(ox + 17, oy + 5, 7, 8, iron_b)
    c.rect(ox + 22, oy + 5, 2, 8, iron_l)

    write_png(out_path, 256, 160, c.buf)


def draw_player_frame(c: Canvas, frame_idx: int, leg_offset: int, dodge: bool) -> None:
    ox = frame_idx * 16
    outline = hex_rgba("#141020")
    skin = hex_rgba("#F2C4A2")
    hair = hex_rgba("#3B2820")
    tunic = hex_rgba("#2E4A7D") if not dodge else hex_rgba("#00E5FF")
    tunic_d = hex_rgba("#1D2E4F") if not dodge else hex_rgba("#2979FF")
    accent = hex_rgba("#00E5FF") if not dodge else hex_rgba("#80F3FF")
    pants = hex_rgba("#2E3142")
    boots = hex_rgba("#6B442A")

    if dodge:
        # Compact glowing roll silhouette
        c.rect(ox + 3, 8, 10, 11, outline)
        c.rect(ox + 4, 9, 8, 9, tunic)
        c.rect(ox + 5, 10, 6, 5, accent)
        c.rect(ox + 6, 11, 3, 3, hex_rgba("#FFFFFF"))
        return

    # Head outline & fill (16x24)
    c.rect(ox + 4, 1, 8, 8, outline)
    c.rect(ox + 5, 2, 6, 6, skin)
    c.rect(ox + 5, 2, 6, 2, hair)
    c.px(ox + 9, 5, accent)  # glowing eye/visor facing right

    # Torso
    c.rect(ox + 4, 9, 8, 8, outline)
    c.rect(ox + 5, 10, 6, 6, tunic)
    c.rect(ox + 5, 10, 2, 6, tunic_d)
    c.rect(ox + 7, 11, 2, 3, accent)  # Neo-Energy chest core

    # Legs
    left_y = 17 + (1 if leg_offset < 0 else 0)
    right_y = 17 + (1 if leg_offset > 0 else 0)
    c.rect(ox + 4, 17, 3, 5, outline)
    c.rect(ox + 9, 17, 3, 5, outline)
    c.rect(ox + 5, left_y, 2, 3, pants)
    c.rect(ox + 9, right_y, 2, 3, pants)
    c.rect(ox + 5, 21, 2, 2, boots)
    c.rect(ox + 9, 21, 2, 2, boots)


def generate_player(out_path: str) -> None:
    c = Canvas(64, 24)
    draw_player_frame(c, 0, 0, False)
    draw_player_frame(c, 1, -1, False)
    draw_player_frame(c, 2, 1, False)
    draw_player_frame(c, 3, 0, True)
    write_png(out_path, 64, 24, c.buf)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    tileset_path = os.path.join(root, "assets", "tileset.png")
    player_path = os.path.join(root, "assets", "player.png")
    items_path = os.path.join(root, "assets", "items.png")
    equipped_path = os.path.join(root, "assets", "equipped_items.png")
    generate_tileset(tileset_path)
    generate_player(player_path)
    generate_items(items_path)
    generate_equipped_items(equipped_path)
    print(f"Generated {tileset_path} (128x64), {player_path} (64x24), {items_path} (128x96), and {equipped_path} (256x160)")
