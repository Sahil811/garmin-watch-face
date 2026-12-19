"""Generate MK.VIII 'Apex Monarch Ultimate' HUD bitmap fonts (.fnt + .png) for fr970.

Produces Connect IQ compatible grayscale ('L') BMFont pairs in resources/fonts/:
  - warrior_solid.fnt/.png   : 50x112 tall condensed rounded-athletic digits (solid base mask)
  - warrior_mid.fnt/.png     : 50x112 subtle vertical sheen mask
  - warrior_glass.fnt/.png   : 50x112 top highlight mask
  - warrior_hollow.fnt/.png  : 1.8px crisp rim
  - warrior_core.fnt/.png    : 1.7px sleek outline contour (burn-in-safe AOD wireframe)
  - warrior_halo.fnt/.png    : Soft bloom mask
  - warrior_focus.fnt/.png   : 42px Bahnschrift Bold Condensed (Center Hero Focus metric)
  - warrior_data.fnt/.png    : 30px Bahnschrift Bold Condensed (Flanks, HP, Steps)
  - warrior_sub.fnt/.png     : 26px Bahnschrift Bold Condensed (Rank, Live HR)
  - warrior_micro.fnt/.png   : 18px Bahnschrift SemiBold Condensed (Lv, Batt%, Date, XP, AOD)
  - warrior_tiny.fnt/.png    : 15px Bahnschrift SemiBold Condensed (Labels, Status, Scope, bpm)
"""

from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS_DIR = ROOT / "resources" / "fonts"

SS = 8
GW = 50
GH = 112
COLON_W = 16
ADV_DIGIT = 53
ADV_COLON = 18


def build_digit_mask(ch: str) -> Image.Image:
    """Renders tall condensed Big-Shoulders-Display-inspired numerals (50x112) with smooth curves."""
    w = COLON_W if ch == ":" else GW
    im = Image.new("L", (w * SS, GH * SS), 0)
    d = ImageDraw.Draw(im)

    def sc(v):
        return int(round(v * SS))

    def rrect(x0, y0, x1, y1, r, fill=255):
        d.rounded_rectangle((sc(x0), sc(y0), sc(x1), sc(y1)), radius=sc(r), fill=fill)

    def fill_poly(pts, fill=255):
        d.polygon([(sc(x), sc(y)) for (x, y) in pts], fill=fill)

    # Bold ~11.5px stems & smooth rounded athletic proportions in 50x112 space
    if ch == "0":
        rrect(2, 2, 48, 110, 14, 255)
        rrect(13.5, 13.5, 36.5, 98.5, 6.2, 0)
    elif ch == "1":
        fill_poly([(9, 17), (26.5, 2), (38, 2), (38, 110), (26.5, 110), (26.5, 16.5), (15.5, 25.5), (9, 18.5)])
    elif ch == "2":
        def cubic_bezier(p0, p1, p2, p3, n=48):
            pts = []
            for i in range(n + 1):
                t = i / n
                u = 1.0 - t
                px = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
                py = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
                pts.append((px, py))
            return pts

        def thick_curve(points, half_w, fill=255):
            left, right = [], []
            n = len(points)
            for i, (px, py) in enumerate(points):
                p_prev = points[max(0, i - 1)]
                p_next = points[min(n - 1, i + 1)]
                tx, ty = p_next[0] - p_prev[0], p_next[1] - p_prev[1]
                ln = (tx * tx + ty * ty) ** 0.5 or 1.0
                nx, ny = -ty / ln, tx / ln
                left.append((px + nx * half_w, py + ny * half_w))
                right.append((px - nx * half_w, py - ny * half_w))
            fill_poly(left + right[::-1], fill=fill)

        # Smooth rounded top arch flowing seamlessly down a diagonal into a clean flat base bar (zero notch)
        c1 = cubic_bezier((8.0, 30.0), (8.0, 8.5), (16.0, 7.75), (25.0, 7.75), 32)
        c2 = cubic_bezier((25.0, 7.75), (35.0, 7.75), (42.0, 11.0), (42.0, 27.0), 32)
        c3 = cubic_bezier((42.0, 27.0), (42.0, 44.0), (31.5, 57.5), (10.5, 98.5), 44)
        c4 = [(10.5, 98.5), (8.25, 102.8), (8.25, 106.0)]
        thick_curve(c1[:-1] + c2[:-1] + c3[:-1] + c4, 5.75, 255)
        d.ellipse((sc(2.25), sc(24.25), sc(13.75), sc(35.75)), fill=255)
        fill_poly([(2.5, 98.5), (47.5, 98.5), (47.5, 110), (2.5, 110)])
        d.rectangle((0, sc(110), sc(w), sc(GH)), fill=0)
        d.rectangle((0, 0, sc(w), sc(2)), fill=0)
        d.rectangle((0, 0, sc(2.5), sc(GH)), fill=0)
        d.rectangle((sc(48), 0, sc(w), sc(GH)), fill=0)
    elif ch == "3":
        rrect(2, 2, 48, 59, 13.5, 255)
        rrect(13.5, 13.5, 36.5, 48.5, 5.5, 0)
        rrect(2, 50.5, 48, 110, 13.5, 255)
        rrect(13.5, 60.0, 36.5, 98.5, 5.5, 0)
        d.rectangle((0, sc(24), sc(17.5), sc(88)), fill=0)
        d.rectangle((sc(17.5), sc(48.5), sc(38), sc(60.0)), fill=255)
        d.rectangle((sc(2), sc(24), sc(13.5), sc(32)), fill=255)
        d.rectangle((sc(2), sc(79), sc(13.5), sc(88)), fill=255)
    elif ch == "4":
        fill_poly([(27, 2), (41.5, 2), (41.5, 66.5), (48, 66.5), (48, 78), (41.5, 78), (41.5, 110), (30, 110), (30, 78), (2, 78), (2, 65.5)])
        fill_poly([(30, 21), (13.8, 66.5), (30, 66.5)], fill=0)
    elif ch == "5":
        # Straight seamless left spine merging smoothly into the rounded lower bowl
        d.rectangle((sc(2.5), sc(2), sc(46.5), sc(13.5)), fill=255)
        d.rectangle((sc(2.5), sc(2), sc(14), sc(58)), fill=255)
        im_bowl = Image.new("L", (w * SS, GH * SS), 0)
        db = ImageDraw.Draw(im_bowl)
        db.rounded_rectangle((sc(2.5), sc(42), sc(48), sc(110)), radius=sc(14), fill=255)
        db.rounded_rectangle((sc(14), sc(53.5), sc(36.5), sc(98.5)), radius=sc(5.8), fill=0)
        db.rectangle((0, sc(60), sc(14), sc(86)), fill=0)
        db.rectangle((0, 0, sc(14), sc(58)), fill=0)
        im = ImageChops.lighter(im, im_bowl)
        d = ImageDraw.Draw(im)
        d.rectangle((sc(14), sc(42), sc(24), sc(53.5)), fill=255)
    elif ch == "6":
        # Continuous outer capsule mask guarantees zero dents/seams/spurs on solid and wireframe core
        rrect(2, 2, 48, 110, 14, 255)
        rrect(13.5, 56, 36.5, 98.5, 5.8, 0)
        rrect(13.5, 13.5, 36.5, 44.5, 5.8, 0)
        # Cleanly open upper-right mouth above y=44.5 (flush with inner x=36.5)
        d.rectangle((sc(36.5), sc(24), sc(50), sc(44.5)), fill=0)
        # Clear outer corner above lower loop shoulder so outer wall curves smoothly without a horn
        d.rectangle((sc(34), sc(44.5), sc(50), sc(58.5)), fill=0)
        d.pieslice((sc(20), sc(44.5), sc(48), sc(72.5)), 270, 360, fill=255)
        # Clear upper-right pocket above the rounded shoulder arc strictly
        d.rectangle((sc(36.5), sc(40), sc(50), sc(44.5)), fill=0)
        d.pieslice((sc(22), sc(56), sc(36.5), sc(70.5)), 270, 360, fill=0)
        # Trim tiny tangent tip right at (30.7..36.5, 44.5) where inner cutout meets shoulder arc
        d.rectangle((sc(30.7), sc(24), sc(36.5), sc(44.5)), fill=0)
        d.rectangle((sc(13.5), sc(44.5), sc(34), sc(56)), fill=255)
        d.rectangle((sc(36.5), sc(58.5), sc(48), sc(96)), fill=255)
        outer = Image.new("L", (w * SS, GH * SS), 0)
        ImageDraw.Draw(outer).rounded_rectangle((sc(2), sc(2), sc(48), sc(110)), radius=sc(14), fill=255)
        im = ImageChops.multiply(im, outer)
    elif ch == "7":
        fill_poly([(2, 2), (48, 2), (48, 14.5), (25.5, 110), (13.5, 110), (35.5, 13.5), (13.5, 13.5), (13.5, 22), (2, 22)])
    elif ch == "8":
        rrect(2.5, 2, 47.5, 58.5, 13.5, 255)
        rrect(14, 13.5, 36, 48.5, 5.5, 0)
        rrect(2, 49.5, 48, 110, 14, 255)
        rrect(13.5, 59.5, 36.5, 98.5, 5.8, 0)
        d.rectangle((sc(13.5), sc(48.5), sc(36.5), sc(59.5)), fill=255)
    elif ch == "9":
        return build_digit_mask("6").rotate(180)
    elif ch == ":":
        cx = COLON_W / 2.0
        for cy in (36.0, 76.0):
            r = 4.8
            d.polygon(
                [(sc(cx), sc(cy - r)), (sc(cx + r), sc(cy)), (sc(cx), sc(cy + r)), (sc(cx - r), sc(cy))],
                fill=255,
            )

    return im


def apply_vertical_gradient(mask_1x: Image.Image, stops: list) -> Image.Image:
    w, h = mask_1x.size
    out = mask_1x.copy()
    px = out.load()
    for y in range(h):
        t = y / max(1, h - 1)
        scale = stops[-1][1]
        for (t0, a0), (t1, a1) in zip(stops, stops[1:]):
            if t <= t1:
                u = (t - t0) / max(1e-6, t1 - t0)
                scale = a0 + (a1 - a0) * u
                break
        for x in range(w):
            v = px[x, y]
            if v > 0:
                px[x, y] = min(255, max(0, int(round(v * scale))))
    return out


def make_variant_masks(solid_ss: Image.Image):
    eroded_rim = solid_ss.filter(ImageFilter.MinFilter(size=29))
    hollow_ss = ImageChops.subtract(solid_ss, eroded_rim)

    eroded_aod = solid_ss.filter(ImageFilter.MinFilter(size=25))
    core_ss = ImageChops.subtract(solid_ss, eroded_aod)

    w1, h1 = solid_ss.width // SS, solid_ss.height // SS
    solid_raw = solid_ss.resize((w1, h1), Image.LANCZOS)
    mid_grad = apply_vertical_gradient(solid_raw, [(0.0, 1.00), (0.48, 0.90), (0.85, 0.25), (1.0, 0.00)])
    glass_grad = apply_vertical_gradient(solid_raw, [(0.0, 1.00), (0.32, 0.48), (0.62, 0.00), (1.0, 0.00)])

    hollow_1x = hollow_ss.resize((w1, h1), Image.LANCZOS)
    core_1x = core_ss.resize((w1, h1), Image.LANCZOS)

    halo_base = solid_ss.filter(ImageFilter.MaxFilter(size=25)).resize((w1, h1), Image.LANCZOS)
    halo_1x = halo_base.filter(ImageFilter.GaussianBlur(radius=3.5)).point(lambda p: min(255, int(p * 1.15)))

    return {
        "solid": solid_raw,
        "mid": mid_grad,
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
    buckets = {"solid": [], "mid": [], "glass": [], "hollow": [], "core": [], "halo": []}
    for ch in chars:
        variants = make_variant_masks(build_digit_mask(ch))
        for k, im in variants.items():
            buckets[k].append((ch, im))

    write_font_pair("warrior_solid", buckets["solid"], padding_x=1)
    write_font_pair("warrior_mid", buckets["mid"], padding_x=1)
    write_font_pair("warrior_glass", buckets["glass"], padding_x=1)
    write_font_pair("warrior_hollow", buckets["hollow"], padding_x=1)
    write_font_pair("warrior_core", buckets["core"], padding_x=1)
    write_font_pair("warrior_halo", buckets["halo"], padding_x=5)

    full_chars = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz.:,|/%+-[]^=\u00B7"
    num_chars = " 0123456789+-.,%:|/hmKM^=vABCDEFGHIJKLMNOPQRSTUVWXYZ"

    # Bahnschrift width=75 (Condensed) tuned for Google-grade legibility on 454x454 AMOLED
    write_ttf_font_pair("warrior_tiny", r"C:\Windows\Fonts\bahnschrift.ttf", 15, full_chars, variation_axes=[620, 75])
    write_ttf_font_pair("warrior_micro", r"C:\Windows\Fonts\bahnschrift.ttf", 18, full_chars, variation_axes=[650, 75])
    write_ttf_font_pair("warrior_sub", r"C:\Windows\Fonts\bahnschrift.ttf", 26, num_chars, variation_axes=[700, 75])
    write_ttf_font_pair("warrior_data", r"C:\Windows\Fonts\bahnschrift.ttf", 30, num_chars, variation_axes=[700, 75])
    write_ttf_font_pair("warrior_focus", r"C:\Windows\Fonts\bahnschrift.ttf", 42, num_chars, variation_axes=[700, 75])

    fonts_xml = (
        '<fonts>\n'
        '    <font id="WarriorSolid" filename="warrior_solid.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorMid" filename="warrior_mid.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorGlass" filename="warrior_glass.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHollow" filename="warrior_hollow.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorCore" filename="warrior_core.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHalo" filename="warrior_halo.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorTiny" filename="warrior_tiny.fnt" antialias="true" />\n'
        '    <font id="WarriorMicro" filename="warrior_micro.fnt" antialias="true" />\n'
        '    <font id="WarriorSub" filename="warrior_sub.fnt" antialias="true" />\n'
        '    <font id="WarriorData" filename="warrior_data.fnt" antialias="true" />\n'
        '    <font id="WarriorFocus" filename="warrior_focus.fnt" antialias="true" />\n'
        '</fonts>\n'
    )
    (FONTS_DIR / "fonts.xml").write_text(fonts_xml, encoding="utf-8")
    print("wrote resources/fonts/fonts.xml")


if __name__ == "__main__":
    main()
