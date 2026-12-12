"""Generate the 65x65 Ultimate Warrior launcher icon for Garmin fr970."""

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "resources" / "images" / "launcher_icon.png"

SIZE = 65
SS = 8


def main():
    s = SIZE * SS
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Pure OLED rounded square badge
    d.rounded_rectangle((0, 0, s - 1, s - 1), radius=12 * SS, fill=(0, 0, 0, 255))

    c = s / 2.0
    # Outer segmented power-cell arcs (left & right cyan neon)
    r = 24.0 * SS
    for halo_w, col in [
        (round(8.0 * SS), (0, 52, 74, 255)),
        (round(4.2 * SS), (0, 229, 255, 255)),
        (round(1.6 * SS), (230, 252, 255, 255)),
    ]:
        hw = halo_w / 2.0
        for seg_start, seg_end in [
            (130, 172), (188, 230),
            (310, 352), (8, 50),
        ]:
            d.arc((c - r - hw, c - r - hw, c + r + hw, c + r + hw), seg_start, seg_end, fill=col, width=halo_w)

    # Central chamfered diamond rank crest
    cr = 13.5 * SS
    crest = [(c, c - cr), (c + cr, c), (c, c + cr), (c - cr, c)]
    d.polygon(crest, fill=(10, 22, 32, 255), outline=(0, 229, 255, 255))
    d.line(crest + [crest[0]], fill=(0, 229, 255, 255), width=round(2.4 * SS))
    d.line([(c - 8 * SS, c + 8 * SS), (c + 8 * SS, c - 8 * SS)], fill=(230, 252, 255, 255), width=round(1.8 * SS))

    out = im.resize((SIZE, SIZE), Image.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT)
    print(f"wrote {OUT} ({out.size[0]}x{out.size[1]})")


if __name__ == "__main__":
    main()
