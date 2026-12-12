"""Generate MK.IV 'Sovereign Monarch' HUD bitmap fonts (.fnt + .png) for fr970.

Produces Connect IQ compatible grayscale ('L') BMFont pairs in resources/fonts/:
  - warrior_solid.fnt/.png   : 46x98 tall condensed chamfered digits (vertical titanium sheen + base fill for Minutes)
  - warrior_glass.fnt/.png   : 46x98 vertical ice-core gradient mask (drawn in pal.core over WarriorSolid in pal.primary!)
  - warrior_hollow.fnt/.png  : 1.8px crisp luminous neon rim (optional edge pop)
  - warrior_core.fnt/.png    : 1.6px sleek outline contour (burn-in-safe AOD wireframe)
  - warrior_halo.fnt/.png    : Soft neon bloom halo mask (Minutes outer glow)
  - warrior_data.fnt/.png    : 27px Bahnschrift Bold Condensed (REC/SLP/VO2/WK, HP)
  - warrior_sub.fnt/.png     : 22px Bahnschrift Bold Condensed (Rank, LV, HR, Steps, Sec)
  - warrior_micro.fnt/.png   : 15px Bahnschrift SemiBold tracked uppercase (Date, XP, Battery)
  - warrior_tiny.fnt/.png    : 12px Bahnschrift Bold tracked uppercase (Labels, BPM, SEC, Scope)
"""

from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS_DIR = ROOT / "resources" / "fonts"

SS = 8
BASE_W = 46
BASE_H = 98
GW = 46
GH = 98
COLON_W = 16
ADV_DIGIT = 51
ADV_COLON = 18


def build_digit_mask(ch: str) -> Image.Image:
    """Renders tall condensed 2.1:1 athletic-mecha numerals (46x98) with crisp 45-deg chamfers."""
    w = COLON_W if ch == ":" else GW
    im = Image.new("L", (w * SS, GH * SS), 0)
    d = ImageDraw.Draw(im)

    def sp(pts):
        return [(x * SS, y * SS) for (x, y) in pts]

    def fill_poly(pts):
        d.polygon(sp(pts), fill=255)

    def cut_poly(pts):
        d.polygon(sp(pts), fill=0)

    # Uniform ~10px stem & bar thickness in 46x98 space
    if ch == "0":
        fill_poly([(10, 2), (36, 2), (44, 10), (44, 88), (36, 96), (10, 96), (2, 88), (2, 10)])
        cut_poly([(14, 12.5), (32, 12.5), (33.5, 14), (33.5, 84), (32, 85.5), (14, 85.5), (12.5, 84), (12.5, 14)])
    elif ch == "1":
        fill_poly([(11, 16), (25, 2), (35, 2), (35, 96), (24.5, 96), (24.5, 16), (16.5, 23.5), (11, 18)])
    elif ch == "2":
        fill_poly([
            (3, 10), (11, 2), (36, 2), (44, 10), (44, 41), (36, 49),
            (13, 71), (13, 85.5), (44, 85.5), (44, 96), (2.5, 96), (2.5, 67),
            (10.5, 59), (33.5, 37.5), (33.5, 14), (32, 12.5), (14, 12.5),
            (12.5, 14), (12.5, 23), (3, 23),
        ])
    elif ch == "3":
        fill_poly([
            (3, 10), (11, 2), (36, 2), (44, 10), (44, 40), (38, 46.5),
            (44, 53), (44, 88), (36, 96), (11, 96), (3, 88), (3, 76),
            (12.5, 76), (12.5, 84), (14, 85.5), (32, 85.5), (33.5, 84),
            (33.5, 54), (31, 51.5), (17, 51.5), (17, 41.5), (31, 41.5),
            (33.5, 39), (33.5, 14), (32, 12.5), (14, 12.5), (12.5, 14), (12.5, 21), (3, 21),
        ])
    elif ch == "4":
        fill_poly([
            (25, 2), (39, 2), (39, 55), (45, 55), (45, 65.5), (39, 65.5),
            (39, 96), (28.5, 96), (28.5, 65.5), (2, 65.5), (2, 54),
        ])
        cut_poly([(28.5, 17), (13, 55), (28.5, 55)])
    elif ch == "5":
        fill_poly([
            (3, 2), (43, 2), (43, 12.5), (13, 12.5), (13, 41), (36, 41),
            (44, 49), (44, 88), (36, 96), (11, 96), (3, 88), (3, 76),
            (12.5, 76), (12.5, 84), (14, 85.5), (32, 85.5), (33.5, 84),
            (33.5, 53), (32, 51.5), (8, 51.5), (3, 46.5),
        ])
    elif ch == "6":
        fill_poly([
            (10, 2), (41, 2), (41, 12.5), (14, 12.5), (12.5, 14),
            (12.5, 42.5), (36, 42.5), (44, 50.5), (44, 88), (36, 96),
            (10, 96), (2, 88), (2, 10),
        ])
        cut_poly([(14, 53), (32, 53), (33.5, 54.5), (33.5, 84), (32, 85.5), (14, 85.5), (12.5, 84), (12.5, 54.5)])
    elif ch == "7":
        fill_poly([(2.5, 2), (44, 2), (44, 14), (25, 96), (14, 96), (33, 12.5), (12.5, 12.5), (12.5, 22), (2.5, 22)])
    elif ch == "8":
        fill_poly([
            (10, 2), (36, 2), (43.5, 9.5), (43.5, 41), (38.5, 46),
            (44, 51.5), (44, 88), (36, 96), (10, 96), (2, 88),
            (2, 51.5), (7.5, 46), (2.5, 41), (2.5, 9.5),
        ])
        cut_poly([(14.5, 12.5), (31.5, 12.5), (33, 14), (33, 39.5), (31.5, 41), (14.5, 41), (13, 39.5), (13, 14)])
        cut_poly([(14, 51.5), (32, 51.5), (33.5, 53), (33.5, 84), (32, 85.5), (14, 85.5), (12.5, 84), (12.5, 53)])
    elif ch == "9":
        fill_poly([
            (10, 2), (36, 2), (44, 10), (44, 88), (36, 96),
            (5, 96), (5, 85.5), (32, 85.5), (33.5, 84), (33.5, 55.5),
            (10, 55.5), (2, 47.5), (2, 10),
        ])
        cut_poly([(14, 12.5), (32, 12.5), (33.5, 14), (33.5, 43.5), (32, 45), (14, 45), (12.5, 43.5), (12.5, 14)])
    elif ch == ":":
        cx = COLON_W / 2.0
        for cy in (32.0, 66.0):
            r = 4.8
            d.polygon(
                [(cx * SS, (cy - r) * SS), ((cx + r) * SS, cy * SS), (cx * SS, (cy + r) * SS), ((cx - r) * SS, cy * SS)],
                fill=255,
            )

    return im


def apply_vertical_gradient(mask_1x: Image.Image, top_alpha: float, mid_alpha: float, bot_alpha: float) -> Image.Image:
    """Applies a 3-stop smooth vertical alpha ramp onto a 1x grayscale glyph mask."""
    w, h = mask_1x.size
    out = mask_1x.copy()
    px = out.load()
    for y in range(h):
        t = y / max(1, h - 1)
        if t < 0.5:
            u = t / 0.5
            scale = top_alpha + (mid_alpha - top_alpha) * u
        else:
            u = (t - 0.5) / 0.5
            scale = mid_alpha + (bot_alpha - mid_alpha) * u
        for x in range(w):
            v = px[x, y]
            if v > 0:
                px[x, y] = min(255, max(0, int(round(v * scale))))
    return out


def make_variant_masks(solid_ss: Image.Image):
    """Produces Solid (brushed metallic / solid base), Glass (ice-core vertical gradient overlay),
    Hollow (1.8px rim), Core (1.6px AOD outline), and Halo (soft outer bloom).
    """
    # 1.8px sharp rim
    eroded_rim = solid_ss.filter(ImageFilter.MinFilter(size=29))
    hollow_ss = ImageChops.subtract(solid_ss, eroded_rim)

    # 1.6px burn-in-safe AOD wireframe outline
    eroded_aod = solid_ss.filter(ImageFilter.MinFilter(size=25))
    core_ss = ImageChops.subtract(solid_ss, eroded_aod)

    w1, h1 = solid_ss.width // SS, solid_ss.height // SS
    solid_raw = solid_ss.resize((w1, h1), Image.LANCZOS)
    solid_sheen = apply_vertical_gradient(solid_raw, 1.00, 0.88, 0.72)
    # Ice-core top-to-bottom overlay: drawn in pal.core over solid pal.primary for true vertical color gradient!
    glass_grad = apply_vertical_gradient(solid_raw, 0.96, 0.42, 0.00)
    hollow_1x = hollow_ss.resize((w1, h1), Image.LANCZOS)
    core_1x = core_ss.resize((w1, h1), Image.LANCZOS)

    halo_base = solid_ss.filter(ImageFilter.MaxFilter(size=23)).resize((w1, h1), Image.LANCZOS)
    halo_1x = halo_base.filter(ImageFilter.GaussianBlur(radius=3.2)).point(lambda p: min(255, int(p * 1.15)))

    return {
        "solid": solid_sheen,
        "glass": glass_grad,
        "hollow": hollow_1x,
        "core": core_1x,
        "halo": halo_1x,
    }


def write_font_pair(name: str, glyphs: list, padding_x: int = 1):
    FONTS_DIR.mkdir(parents=True, exist_ok=True)
    pad_y = 4
    atlas_h = GH + pad_y * 2
    total_w = sum(im.width + padding_x * 2 + 2 for _, im in glyphs)
    atlas = Image.new("L", (total_w, atlas_h), 0)

    chars_meta = []
    cur_x = 0
    for ch, im in glyphs:
        cell_w = im.width + padding_x * 2
        atlas.paste(im, (cur_x + padding_x, pad_y))
        xadv = ADV_COLON if ch == ":" else ADV_DIGIT
        chars_meta.append({
            "id": ord(ch), "x": cur_x, "y": 0, "w": cell_w, "h": atlas_h,
            "xoff": -padding_x, "yoff": -pad_y, "xadv": xadv,
        })
        cur_x += cell_w + 2

    chars_meta.append({"id": 32, "x": 0, "y": 0, "w": 0, "h": atlas_h, "xoff": 0, "yoff": 0, "xadv": 18})

    png_name = f"{name}.png"
    fnt_name = f"{name}.fnt"
    atlas.save(FONTS_DIR / png_name)

    lines = [
        f'info face="{name}" size={GH} bold=0 italic=0 smooth=1 spacing=2,2',
        f'common lineHeight={atlas_h} base={GH} scaleW={total_w} scaleH={atlas_h} pages=1',
        f'page id=0 file="{png_name}"',
        f'chars count={len(chars_meta)}',
    ]
    for m in chars_meta:
        lines.append(
            f'char id={m["id"]} x={m["x"]} y={m["y"]} width={m["w"]} height={m["h"]} '
            f'xoffset={m["xoff"]} yoffset={m["yoff"]} xadvance={m["xadv"]} page=0'
        )
    (FONTS_DIR / fnt_name).write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {fnt_name} & {png_name} ({total_w}x{atlas_h})")


def write_ttf_font_pair(
    name: str,
    ttf_path: str,
    px_size: int,
    charset: str,
    variation_axes=None,
    extra_tracking: int = 0,
):
    font = ImageFont.truetype(ttf_path, px_size)
    if variation_axes:
        try:
            font.set_variation_by_axes(variation_axes)
        except Exception:
            pass

    ascent, descent = font.getmetrics()
    line_h = ascent + descent + 2
    pad = 1

    glyphs = []
    for ch in charset:
        if ch == " ":
            adv = max(4, int(round(font.getlength(" "))) + extra_tracking)
            glyphs.append((ch, None, 0, 0, adv))
            continue
        bbox = font.getbbox(ch)
        adv = max(1, int(round(font.getlength(ch))) + extra_tracking)
        if bbox is None:
            glyphs.append((ch, None, 0, 0, adv))
            continue
        l, t, r, b = bbox
        gw, gh = max(1, r - l), max(1, b - t)
        cell = Image.new("L", (gw + pad * 2, gh + pad * 2), 0)
        ImageDraw.Draw(cell).text((-l + pad, -t + pad), ch, font=font, fill=255)
        glyphs.append((ch, cell, l - pad, t - pad, adv))

    total_w = sum((im.width + 2) for _, im, _, _, _ in glyphs if im is not None)
    max_h = max((im.height for _, im, _, _, _ in glyphs if im is not None), default=line_h)
    atlas = Image.new("L", (max(1, total_w), max_h), 0)

    lines = [
        f'info face="{name}" size={px_size} bold=1 italic=0 smooth=1 spacing=1,1',
        f'common lineHeight={line_h} base={ascent} scaleW={max(1, total_w)} scaleH={max_h} pages=1',
        f'page id=0 file="{name}.png"',
        f'chars count={len(glyphs)}',
    ]

    cur_x = 0
    for ch, im, xoff, yoff, adv in glyphs:
        if im is None:
            lines.append(f'char id={ord(ch)} x=0 y=0 width=0 height={line_h} xoffset=0 yoffset=0 xadvance={adv} page=0')
            continue
        atlas.paste(im, (cur_x, 0))
        lines.append(
            f'char id={ord(ch)} x={cur_x} y=0 width={im.width} height={im.height} '
            f'xoffset={xoff} yoffset={yoff} xadvance={adv} page=0'
        )
        cur_x += im.width + 2

    atlas.save(FONTS_DIR / f"{name}.png")
    (FONTS_DIR / f"{name}.fnt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {name}.fnt & {name}.png ({total_w}x{max_h})")


def main():
    chars = list("0123456789:")
    buckets = {"solid": [], "glass": [], "hollow": [], "core": [], "halo": []}
    for ch in chars:
        variants = make_variant_masks(build_digit_mask(ch))
        for k, im in variants.items():
            buckets[k].append((ch, im))

    write_font_pair("warrior_solid", buckets["solid"], padding_x=1)
    write_font_pair("warrior_glass", buckets["glass"], padding_x=1)
    write_font_pair("warrior_hollow", buckets["hollow"], padding_x=1)
    write_font_pair("warrior_core", buckets["core"], padding_x=1)
    write_font_pair("warrior_halo", buckets["halo"], padding_x=5)

    micro_chars = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.:,|/%+-[]^=vx\u00B7"
    data_chars = " 0123456789+-.,%:|/hm^=vABCDEFGHIJKLMNOPQRSTUVWXYZ"

    write_ttf_font_pair("warrior_tiny", r"C:\Windows\Fonts\bahnschrift.ttf", 12, micro_chars, variation_axes=[650, 90], extra_tracking=1)
    write_ttf_font_pair("warrior_micro", r"C:\Windows\Fonts\bahnschrift.ttf", 15, micro_chars, variation_axes=[650, 90], extra_tracking=1)
    write_ttf_font_pair("warrior_sub", r"C:\Windows\Fonts\bahnschrift.ttf", 22, data_chars, variation_axes=[700, 88])
    write_ttf_font_pair("warrior_data", r"C:\Windows\Fonts\bahnschrift.ttf", 27, data_chars, variation_axes=[700, 86])

    fonts_xml = (
        '<fonts>\n'
        '    <font id="WarriorSolid" filename="warrior_solid.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorGlass" filename="warrior_glass.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHollow" filename="warrior_hollow.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorCore" filename="warrior_core.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHalo" filename="warrior_halo.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorTiny" filename="warrior_tiny.fnt" antialias="true" />\n'
        '    <font id="WarriorMicro" filename="warrior_micro.fnt" antialias="true" />\n'
        '    <font id="WarriorSub" filename="warrior_sub.fnt" antialias="true" />\n'
        '    <font id="WarriorData" filename="warrior_data.fnt" antialias="true" />\n'
        '</fonts>\n'
    )
    (FONTS_DIR / "fonts.xml").write_text(fonts_xml, encoding="utf-8")
    print("wrote resources/fonts/fonts.xml")


if __name__ == "__main__":
    main()
