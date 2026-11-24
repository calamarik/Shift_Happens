"""Generates the placeholder pixel art for Shift Happens (pure Python, no dependencies).

Run from the project folder:   python3 tools/make_assets.py
Outputs:  assets/textures/*.png  and  assets/animals/*.png
Replace any PNG with your own art later - the game only cares about the file names.
"""
import os
import struct
import zlib

PLUM = (91, 74, 107, 255)


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Img:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.p = [[(0, 0, 0, 0)] * w for _ in range(h)]

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[y][x] = c

    def save(self, path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in self.p)

        def chunk(t, d):
            c = struct.pack(">I", len(d)) + t + d
            return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

        png = (b"\x89PNG\r\n\x1a\n"
               + chunk(b"IHDR", struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(raw))
               + chunk(b"IEND", b""))
        with open(path, "wb") as f:
            f.write(png)


def panel(w, h, top, bottom, outline, r=2, split=False):
    """Rounded 9-patch friendly panel: 1px outline, vertical gradient (or hard split for a glossy look)."""
    im = Img(w, h)

    def inside(x, y):
        if x < 0 or y < 0 or x >= w or y >= h:
            return False
        for cx, cy in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
            if abs(x - cx) + abs(y - cy) < r:
                return False
        return True

    for y in range(h):
        for x in range(w):
            if not inside(x, y):
                continue
            edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
            if edge:
                im.set(x, y, outline)
            elif split:
                im.set(x, y, top if y < h // 2 else bottom)
            else:
                t = y / (h - 1)
                im.set(x, y, tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))
    return im


def bg_tile():
    im = Img(32, 32)
    a, b = hexc("#fff4e0"), hexc("#ffead2")
    for y in range(32):
        for x in range(32):
            im.set(x, y, a if ((x // 16) + (y // 16)) % 2 == 0 else b)
    # little sparkles
    for cx, cy in ((8, 8), (24, 24)):
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            im.set(cx + dx, cy + dy, (255, 255, 255, 255))
    return im


# ------------------------------------------------------------------ animals
BASE = [
    "....oooooooo....",   # 5
    "...obbbbbbbbo...",   # 6
    "..obbbbbbbbbbo..",   # 7
    "..obbebbbbebbo..",   # 8
    "..obbebbbbebbo..",   # 9
    "..obpbbyybbpbo..",   # 10
    "..obbbbllbbbbo..",   # 11
    "..obbbllllbbbo..",   # 12
    "...obbllllbbo...",   # 13
    "....oooooooo....",   # 14
    "....dd....dd....",   # 15
]
EARS = {
    "bunny": ["....ooo..ooo....", "....obo..obo....", "....opo..opo....", "....obo..obo....", "....obo..obo...."],
    "cat": ["................", "................", "...oo......oo...", "...obo....obo...", "...obboooobbo..."],
    "owl": ["................", "................", "...o........o...", "...oo......oo...", "...obboooobbo..."],
    "chick": ["................", "................", "................", ".......oo.......", "......obbo......"],
    "fox": ["................", "................", "...oo......oo...", "...obo....obo...", "...obboooobbo..."],
    "frog": ["................", "................", "...ooo....ooo...", "...oeo....oeo...", "....obbbbbbo...."],
}
OVERRIDES = {  # row index (0-15) -> replacement row
    "owl": {8: "..obwewbbwewbo..", 9: "..obwewbbwewbo.."},
    "frog": {8: "..obbbbbbbbbbo..", 9: "..obbbbbbbbbbo..", 10: "..obpbbddbbpbo.."},
}
PAL = {
    "bunny": {"b": "#fff0f5", "l": "#ffffff", "p": "#ffa6c1", "y": "#ff7fa6"},
    "cat": {"b": "#cdb4ff", "l": "#efe6ff", "p": "#ffa6c1", "y": "#ff7fa6"},
    "owl": {"b": "#b5835a", "l": "#e9d2b5", "p": "#e08f6b", "y": "#ffb703"},
    "chick": {"b": "#ffe066", "l": "#fff4b8", "p": "#ffb36b", "y": "#ff9f1c"},
    "fox": {"b": "#ff9248", "l": "#fff0df", "p": "#ffb199", "y": "#5b4a6b"},
    "frog": {"b": "#7bd88f", "l": "#d8f5c8", "p": "#ff9bb3", "y": "#ffffff"},
}


def animal(name):
    rows = EARS[name] + BASE
    for i, r in OVERRIDES.get(name, {}).items():
        rows[i] = r
    pal = {"o": PLUM, "d": PLUM, "e": hexc("#3b2f4a"), "w": hexc("#ffffff")}
    pal.update({k: hexc(v) for k, v in PAL[name].items()})
    im = Img(16, 16)
    for y, row in enumerate(rows):
        assert len(row) == 16, (name, y, len(row))
        for x, ch in enumerate(row):
            if ch != ".":
                im.set(x, y, pal[ch])
    return im


def main():
    t = "assets/textures/"
    a = "assets/animals/"
    white, grey = (255, 255, 255), (232, 232, 242)
    panel(16, 16, white, grey, PLUM, r=2).save(t + "card_frame.png")
    panel(16, 16, white, (222, 222, 234), PLUM, r=2, split=True).save(t + "header.png")
    panel(16, 16, white, white, PLUM, r=2).save(t + "panel.png")
    edge = hexc("#c9b8e8")
    panel(16, 16, (253, 248, 255), (253, 248, 255), edge, r=1).save(t + "cell_a.png")
    panel(16, 16, (243, 236, 255), (243, 236, 255), edge, r=1).save(t + "cell_b.png")
    bg_tile().save(t + "bg_tile.png")
    for name in EARS:
        animal(name).save(a + name + ".png")

    # contact sheet for a quick visual check (not used by the game)
    sheet = Img(16 * 6 * 7 + 16, 16 * 6 + 16)
    for y in range(sheet.h):
        for x in range(sheet.w):
            sheet.set(x, y, hexc("#fff4e0"))
    for i, name in enumerate(EARS):
        im = animal(name)
        for y in range(16):
            for x in range(16):
                c = im.p[y][x]
                if c[3]:
                    for dy in range(6):
                        for dx in range(6):
                            sheet.set(8 + i * 100 + x * 6 + dx, 8 + y * 6 + dy, c)
    sheet.save("tools/preview.png")
    print("done")


main()
