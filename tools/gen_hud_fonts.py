"""Generate custom chamfered mecha HUD bitmap fonts (.fnt + .png) for fr970 MK.II.

Produces Connect IQ compatible grayscale ('L') BMFont pairs in resources/fonts/:
  - warrior_solid.fnt/.png   : 62x98 bold chamfered digits (Hours, ice white)
  - warrior_halo.fnt/.png    : Soft neon halo mask (Minutes glow)
  - warrior_hollow.fnt/.png  : 3.6px crisp neon shell (Minutes)
  - warrior_core.fnt/.png    : 1.5px razor hot core wire (Minutes + AOD wireframe)
  - warrior_data.fnt/.png    : 32px DIN Bold Condensed (REC/SLP/VO2/WK values)
  - warrior_sub.fnt/.png     : 23px DIN Bold Condensed (HR, Rank, Level, HP, Steps)
  - warrior_micro.fnt/.png   : 17px bold uppercase/numeric labels & status tags
"""

from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS_DIR = ROOT / "resources" / "fonts"

SS = 8
GW = 62
GH = 98
COLON_W = 22
ADV_DIGIT = 66
ADV_COLON = 24


def poly_pts(pts, s=SS):
    return [(x * s, y * s) for (x, y) in pts]


def rect_cut_mask(img, boxes):
    d = ImageDraw.Draw(img)
    for poly in boxes:
        d.polygon(poly_pts(poly), fill=0)


def draw_chamfer_loop(d, x0, y0, x1, y1, c_out, thick, c_in):
    outer = [
        (x0 + c_out, y0), (x1 - c_out, y0),
        (x1, y0 + c_out), (x1, y1 - c_out),
        (x1 - c_out, y1), (x0 + c_out, y1),
        (x0, y1 - c_out), (x0, y0 + c_out),
    ]
    d.polygon(poly_pts(outer), fill=255)
    ix0, iy0, ix1, iy1 = x0 + thick, y0 + thick, x1 - thick, y1 - thick
    inner = [
        (ix0 + c_in, iy0), (ix1 - c_in, iy0),
        (ix1, iy0 + c_in), (ix1, iy1 - c_in),
        (ix1 - c_in, iy1), (ix0 + c_in, iy1),
        (ix0, iy1 - c_in), (ix0, iy0 + c_in),
    ]
    d.polygon(poly_pts(inner), fill=0)


def build_digit_mask(ch: str) -> Image.Image:
    # Base geometry defined in 58x88 coordinates, scaled cleanly to 62x98.
    sx = GW / 58.0
    sy = GH / 88.0

    def sp(pts):
        return [(x * sx * SS, y * sy * SS) for (x, y) in pts]

    def s_loop(d, x0, y0, x1, y1, co, t, ci):
        outer = [
            (x0 + co, y0), (x1 - co, y0), (x1, y0 + co), (x1, y1 - co),
            (x1 - co, y1), (x0 + co, y1), (x0, y1 - co), (x0, y0 + co),
        ]
        d.polygon(sp(outer), fill=255)
        ix0, iy0, ix1, iy1 = x0 + t, y0 + t, x1 - t, y1 - t
        inner = [
            (ix0 + ci, iy0), (ix1 - ci, iy0), (ix1, iy0 + ci), (ix1, iy1 - ci),
            (ix1 - ci, iy1), (ix0 + ci, iy1), (ix0, iy1 - ci), (ix0, iy0 + ci),
        ]
        d.polygon(sp(inner), fill=0)

    w = COLON_W if ch == ":" else GW
    im = Image.new("L", (w * SS, GH * SS), 0)
    d = ImageDraw.Draw(im)
    t = 12.6
    co = 12.0
    ci = 5.0

    if ch == "0":
        s_loop(d, 2, 2, 56, 86, co, t, ci)
        d.polygon(sp([(23, 52), (35, 36), (35, 44), (23, 60)]), fill=255)
    elif ch == "1":
        pts = [
            (13, 19), (30, 2), (43, 2), (43, 75),
            (50, 75), (50, 86), (11, 86), (11, 75),
            (30, 75), (30, 19), (20, 29), (13, 22),
        ]
        d.polygon(sp(pts), fill=255)
    elif ch == "2":
        pts = [
            (4, 14), (16, 2), (44, 2), (56, 14),
            (56, 36), (45, 47), (16, 65), (16, 74),
            (56, 74), (56, 86), (2, 86), (2, 60),
            (14, 49), (43, 32), (43, 15), (40, 14),
            (17, 14), (15, 16), (15, 25), (4, 25),
        ]
        d.polygon(sp(pts), fill=255)
    elif ch == "3":
        pts = [
            (4, 12), (14, 2), (44, 2), (56, 14),
            (56, 34), (47, 43), (56, 52), (56, 74),
            (44, 86), (14, 86), (4, 76), (4, 65),
            (16, 65), (16, 74), (43, 74), (43, 52),
            (38, 49), (20, 49), (20, 38), (38, 38),
            (43, 34), (43, 14), (16, 14), (16, 23), (4, 23),
        ]
        d.polygon(sp(pts), fill=255)
    elif ch == "4":
        pts = [
            (29, 2), (50, 2), (50, 46), (56, 46),
            (56, 58), (50, 58), (50, 86), (37, 86),
            (37, 58), (2, 58), (2, 46),
        ]
        d.polygon(sp(pts), fill=255)
        d.polygon(sp([(37, 15), (17, 46), (37, 46)]), fill=0)
    elif ch == "5":
        pts = [
            (4, 2), (55, 2), (55, 14), (16, 14),
            (16, 35), (45, 35), (56, 46), (56, 74),
            (44, 86), (14, 86), (3, 75), (3, 64),
            (16, 64), (16, 74), (43, 74), (43, 47),
            (11, 47), (4, 40),
        ]
        d.polygon(sp(pts), fill=255)
    elif ch == "6":
        s_loop(d, 2, 2, 56, 86, co, t, ci)
        d.polygon(sp([(36, 14), (58, 14), (58, 38), (36, 38)]), fill=0)
        d.polygon(sp([(14, 38), (46, 38), (56, 48), (56, 52), (14, 52)]), fill=255)
    elif ch == "7":
        pts = [
            (3, 2), (56, 2), (56, 16), (30, 86),
            (16, 86), (42, 15), (14, 15), (14, 25), (3, 25),
        ]
        d.polygon(sp(pts), fill=255)
    elif ch == "8":
        s_loop(d, 4, 2, 54, 49, 10.0, 12.0, 4.0)
        s_loop(d, 2, 39, 56, 86, 10.0, 12.0, 4.0)
        d.polygon(sp([(0, 39), (7, 44), (0, 49)]), fill=0)
        d.polygon(sp([(58, 39), (51, 44), (58, 49)]), fill=0)
    elif ch == "9":
        s_loop(d, 2, 2, 56, 86, co, t, ci)
        d.polygon(sp([(0, 50), (22, 50), (22, 74), (0, 74)]), fill=0)
        d.polygon(sp([(2, 36), (44, 36), (44, 50), (12, 50), (2, 40)]), fill=255)
    elif ch == ":":
        cx = COLON_W / 2.0
        for cy in (30.0, 66.0):
            r = 6.8
            d.polygon(poly_pts([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)]), fill=255)

    return im


def make_variant_masks(solid_ss: Image.Image):
    eroded_hollow = solid_ss.filter(ImageFilter.MinFilter(size=59))
    hollow_ss = ImageChops.subtract(solid_ss, eroded_hollow)

    outer_core = solid_ss.filter(ImageFilter.MinFilter(size=15))
    inner_core = solid_ss.filter(ImageFilter.MinFilter(size=41))
    core_ss = ImageChops.subtract(outer_core, inner_core)

    w1, h1 = solid_ss.width // SS, solid_ss.height // SS
    solid_1x = solid_ss.resize((w1, h1), Image.LANCZOS)
    hollow_1x = hollow_ss.resize((w1, h1), Image.LANCZOS)
    core_1x = core_ss.resize((w1, h1), Image.LANCZOS)

    halo_base = hollow_ss.filter(ImageFilter.MaxFilter(size=21)).resize((w1, h1), Image.LANCZOS)
    halo_1x = halo_base.filter(ImageFilter.GaussianBlur(radius=2.3)).point(lambda p: min(255, int(p * 1.35)))

    return {"solid": solid_1x, "hollow": hollow_1x, "core": core_1x, "halo": halo_1x}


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

    chars_meta.append({"id": 32, "x": 0, "y": 0, "w": 0, "h": atlas_h, "xoff": 0, "yoff": 0, "xadv": 22})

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


def write_ttf_font_pair(name: str, ttf_path: str, px_size: int, charset: str, variation_axes=None):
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
            adv = max(4, int(round(font.getlength(" "))))
            glyphs.append((ch, None, 0, 0, adv))
            continue
        bbox = font.getbbox(ch)
        adv = max(1, int(round(font.getlength(ch))))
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
    buckets = {"solid": [], "hollow": [], "core": [], "halo": []}
    for ch in chars:
        variants = make_variant_masks(build_digit_mask(ch))
        for k, im in variants.items():
            buckets[k].append((ch, im))

    write_font_pair("warrior_solid", buckets["solid"], padding_x=1)
    write_font_pair("warrior_hollow", buckets["hollow"], padding_x=1)
    write_font_pair("warrior_core", buckets["core"], padding_x=1)
    write_font_pair("warrior_halo", buckets["halo"], padding_x=4)

    # Compact, lean glyph sets tuned for maximum 1.4-inch wrist legibility
    micro_chars = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.:,|/%+-[]^=vx"
    data_chars = " 0123456789+-.,%:|/hm^=vABCDEFGHIJKLMNOPQRSTUVWXYZ"

    write_ttf_font_pair("warrior_micro", r"C:\Windows\Fonts\bahnschrift.ttf", 17, micro_chars, variation_axes=[650, 90])
    write_ttf_font_pair("warrior_sub", r"C:\Windows\Fonts\bahnschrift.ttf", 23, data_chars, variation_axes=[700, 90])
    write_ttf_font_pair("warrior_data", r"C:\Windows\Fonts\bahnschrift.ttf", 32, data_chars, variation_axes=[700, 88])

    fonts_xml = (
        '<fonts>\n'
        '    <font id="WarriorSolid" filename="warrior_solid.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHollow" filename="warrior_hollow.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorCore" filename="warrior_core.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorHalo" filename="warrior_halo.fnt" antialias="true" filter=" 0123456789:" />\n'
        '    <font id="WarriorMicro" filename="warrior_micro.fnt" antialias="true" />\n'
        '    <font id="WarriorSub" filename="warrior_sub.fnt" antialias="true" />\n'
        '    <font id="WarriorData" filename="warrior_data.fnt" antialias="true" />\n'
        '</fonts>\n'
    )
    (FONTS_DIR / "fonts.xml").write_text(fonts_xml, encoding="utf-8")
    print("wrote resources/fonts/fonts.xml")


if __name__ == "__main__":
    main()
