"""Generate tactile, desaturated 2D textures and sprites for LOOM.

Follows the exact palette and anti-slop rules:
- No neon, glow, pulse, gradients, or perfectly rounded shapes.
- 1024x1024 4% alpha grain overlay.
- 512x12 thread sprites with 3-4 faint parallel fiber lines.
- Walnut frame with baked wood grain lines.
- Pegs including one dark "used more" peg and one slightly irregular peg.
"""

import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "loom" / "assets"
EXPORT_ANDROID = ROOT / "loom" / "export" / "android"

PALETTE = {
    "linen": (0xF2, 0xED, 0xE4),
    "walnut": (0x5C, 0x40, 0x33),
    "walnut_dark": (0x4A, 0x32, 0x27),
    "peg": (0x4A, 0x33, 0x2A),
    "peg_dark": (0x34, 0x22, 0x1C),
    "peg_locked": (0x2B, 0x24, 0x21),
    "stitch": (0xA0, 0x52, 0x4D),
}

THREAD_COLORS = {
    1: (0xA0, 0x52, 0x4D),  # Madder red
    2: (0x3B, 0x4C, 0x6B),  # Indigo
    3: (0xC4, 0xA9, 0x6A),  # Oat / undyed
    4: (0x5B, 0x70, 0x53),  # Moss green
    5: (0x6B, 0x3A, 0x2F),  # Burnt umber
    6: (0x3A, 0x38, 0x36),  # Charcoal
}


def clamp(v: int) -> int:
    return max(0, min(255, v))


def make_threads():
    out = ASSETS / "threads"
    out.mkdir(parents=True, exist_ok=True)
    rng = random.Random(101)

    for idx, base in THREAD_COLORS.items():
        w, h = 512, 12
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px = img.load()
        fiber_rows = {2, 5, 7, 9}

        for x in range(w):
            # Subtle organic hand-spun edge wobble
            top_edge = 1 if (x % 17 != 0) else 2
            bot_edge = h - 2 if (x % 23 != 0) else h - 3
            for y in range(top_edge, bot_edge + 1):
                jitter = rng.randint(-5, 5)
                if y in fiber_rows:
                    # Faint parallel fiber lines
                    delta = -14 if (y % 2 == 0) else 10
                else:
                    delta = 0
                r = clamp(base[0] + delta + jitter)
                g = clamp(base[1] + delta + jitter)
                b = clamp(base[2] + delta + jitter)
                alpha = 242 if (y == top_edge or y == bot_edge) else 255
                px[x, y] = (r, g, b, alpha)

        img.save(out / f"thread_{idx}.png", optimize=True)


def make_grain_overlay():
    out = ASSETS / "frame"
    out.mkdir(parents=True, exist_ok=True)
    rng = random.Random(202)
    size = 1024
    # 4% alpha static grain overlay (~10/255 alpha)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            if rng.random() < 0.45:
                v = rng.randint(25, 95)
                a = rng.randint(6, 13)  # ~4% alpha
                px[x, y] = (v, int(v * 0.92), int(v * 0.85), a)
    img.save(out / "grain_overlay.png", optimize=True)


def make_frame_and_pegs():
    out = ASSETS / "frame"
    out.mkdir(parents=True, exist_ok=True)
    rng = random.Random(303)

    # 256x256 walnut frame tile/9-patchable border with 3 subtle wood grain lines
    fw, fh = 256, 256
    frame = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(frame)
    walnut = PALETTE["walnut"]
    dark = PALETTE["walnut_dark"]

    # Outer border thickness 20 px
    draw.rectangle([0, 0, fw - 1, fh - 1], outline=walnut, width=20)
    # Inner recessed lip
    draw.rectangle([18, 18, fw - 19, fh - 19], outline=dark, width=2)
    # 3 subtle darker wood grain lines baked into frame
    for offset in (5, 10, 14):
        draw.line([(offset, offset), (fw - 1 - offset, offset)], fill=dark, width=1)
        draw.line([(offset, fh - 1 - offset), (fw - 1 - offset, fh - 1 - offset)], fill=dark, width=1)
        draw.line([(offset, offset), (offset, fh - 1 - offset)], fill=dark, width=1)
        draw.line([(fw - 1 - offset, offset), (fw - 1 - offset, fh - 1 - offset)], fill=dark, width=1)
    frame.save(out / "loom_frame.png", optimize=True)

    # Pegs (32x32): standard, dark ("used more"), irregular (slightly off-round), locked
    def draw_peg(path: Path, color: tuple[int, int, int], irregular: bool = False, locked: bool = False):
        s = 32
        p = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        d = ImageDraw.Draw(p)
        if irregular:
            # Slightly hand-carved asymmetric polygon
            pts = [
                (10, 5), (21, 6), (26, 11), (25, 21),
                (20, 26), (11, 25), (6, 20), (7, 10),
            ]
            d.polygon(pts, fill=color)
        else:
            d.ellipse([6, 6, 25, 25], fill=color)
        # Subtle inner wood notch (no glow, no gradient)
        notch = (clamp(color[0] - 14), clamp(color[1] - 12), clamp(color[2] - 10), 255)
        d.line([(12, 12), (19, 14)], fill=notch, width=2)
        if locked:
            # Brass/iron pin cross mark on locked peg
            pin = (0x8A, 0x7A, 0x6A, 255)
            d.line([(11, 11), (20, 20)], fill=pin, width=2)
            d.line([(20, 11), (11, 20)], fill=pin, width=2)
        p.save(path, optimize=True)

    draw_peg(out / "peg.png", PALETTE["peg"])
    draw_peg(out / "peg_dark.png", PALETTE["peg_dark"])
    draw_peg(out / "peg_irregular.png", PALETTE["peg"], irregular=True)
    draw_peg(out / "peg_locked.png", PALETTE["peg_locked"], locked=True)


def make_ui_sprites():
    out = ASSETS / "ui"
    out.mkdir(parents=True, exist_ok=True)

    # 8x12 fiber stub sprite for wrong-pull fray
    stub = Image.new("RGBA", (8, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(stub)
    c = PALETTE["stitch"]
    d.line([(4, 1), (3, 10)], fill=c, width=2)
    d.line([(5, 3), (6, 9)], fill=(clamp(c[0] - 15), clamp(c[1] - 10), clamp(c[2] - 10)), width=1)
    stub.save(out / "fray_stub.png", optimize=True)

    # 24x24 fabric care tag icon
    tag = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(tag)
    d.rectangle([4, 2, 19, 21], fill=PALETTE["linen"], outline=PALETTE["walnut"], width=2)
    d.ellipse([10, 5, 13, 8], outline=PALETTE["walnut"], width=1)
    d.line([(7, 12), (16, 12)], fill=PALETTE["walnut"], width=1)
    d.line([(7, 16), (14, 16)], fill=PALETTE["walnut"], width=1)
    tag.save(out / "care_tag.png", optimize=True)

    # 24x24 stitch mark (X)
    stitch = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(stitch)
    d.line([(5, 5), (18, 18)], fill=PALETTE["stitch"], width=3)
    d.line([(18, 6), (5, 19)], fill=PALETTE["stitch"], width=3)
    stitch.save(out / "stitch_mark.png", optimize=True)

    # 128x128 swatch card background
    sw = Image.new("RGBA", (128, 128), PALETTE["linen"] + (255,))
    d = ImageDraw.Draw(sw)
    d.rectangle([0, 0, 127, 127], outline=PALETTE["walnut"], width=2)
    # Dashed stitch border inside
    for i in range(6, 122, 8):
        d.line([(i, 5), (i + 4, 5)], fill=PALETTE["walnut_dark"], width=1)
        d.line([(i, 122), (i + 4, 122)], fill=PALETTE["walnut_dark"], width=1)
    sw.save(out / "swatch_bg.png", optimize=True)


def make_android_export_art():
    EXPORT_ANDROID.mkdir(parents=True, exist_ok=True)
    # 192x192 icon: linen square, walnut border, 3x3 woven cross
    icon = Image.new("RGBA", (192, 192), PALETTE["linen"] + (255,))
    d = ImageDraw.Draw(icon)
    d.rectangle([8, 8, 183, 183], outline=PALETTE["walnut"], width=10)
    # 3 horizontal woven bands
    d.rectangle([36, 48, 156, 66], fill=THREAD_COLORS[1])
    d.rectangle([36, 87, 156, 105], fill=THREAD_COLORS[2])
    d.rectangle([36, 126, 156, 144], fill=THREAD_COLORS[3])
    icon.save(EXPORT_ANDROID / "icon.png", optimize=True)

    # 720x1280 minimal unbleached linen splash with small walnut mark
    splash = Image.new("RGBA", (720, 1280), PALETTE["linen"] + (255,))
    d = ImageDraw.Draw(splash)
    d.rectangle([320, 600, 400, 680], outline=PALETTE["walnut"], width=4)
    d.line([(334, 620), (386, 620)], fill=THREAD_COLORS[1], width=6)
    d.line([(334, 640), (386, 640)], fill=THREAD_COLORS[2], width=6)
    d.line([(334, 660), (386, 660)], fill=THREAD_COLORS[4], width=6)
    splash.save(EXPORT_ANDROID / "splash.png", optimize=True)


def main():
    make_threads()
    make_grain_overlay()
    make_frame_and_pegs()
    make_ui_sprites()
    make_android_export_art()
    total_kb = sum(
        p.stat().st_size
        for p in ASSETS.rglob("*.png")
    ) / 1024.0
    print(f"Generated all visual assets. Total PNG size: {total_kb:.1f} KB")


if __name__ == "__main__":
    main()
