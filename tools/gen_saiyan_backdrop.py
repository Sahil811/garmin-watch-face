"""Generate 5 mode-specific 454x454 circular OLED Goku transformation backdrops for fr970.

Mode Mapping:
  - SYSTEM_DEFAULT : Super Saiyan Blue (Electric Cyan)     -> resources/images/goku_bg_ssb.png
  - AWAKENED       : Ultra Instinct Sign (Royal Violet)    -> resources/images/goku_bg_ui_sign.png
  - PEAK_COMBAT    : Super Saiyan (Sovereign Gold)         -> resources/images/goku_bg_ssj.png
  - ULTRA_INSTINCT : Mastered UI (Silver + Dual-Aura Ring) -> resources/images/goku_bg_mui.png
  - RECOVERY_FOCUS : Super Saiyan God (Crimson God Flame)  -> resources/images/goku_bg_ssg.png

Also writes design/goku_backdrop_data.js for CORS-safe file:// preview.html.
"""

import base64
import io
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
FORMS_DIR = ROOT / "design" / "forms"
RING_PATH = ROOT / "design" / "goku_aura_raw.jpg"
RES_IMG_DIR = ROOT / "resources" / "images"
OUT_DESIGN_JS = ROOT / "design" / "goku_backdrop_data.js"

SIZE = 454
CX = 227.0
CY = 227.0


def hex_rgb(h: int) -> np.ndarray:
    return np.array([(h >> 16) & 0xFF, (h >> 8) & 0xFF, h & 0xFF], dtype=np.float32)


def recolor_ring(ring_only: np.ndarray, ramp_hex: tuple) -> np.ndarray:
    """Maps outer fire/lightning ring luminance onto a 3-stop energy palette (deep -> vivid -> hot core)."""
    c_deep = hex_rgb(ramp_hex[0])
    c_mid = hex_rgb(ramp_hex[1])
    c_core = hex_rgb(ramp_hex[2])

    v = np.clip((0.65 * ring_only.max(axis=2) + 0.35 * ring_only.mean(axis=2)) / 255.0, 0.0, 1.0)
    out = np.zeros_like(ring_only)

    # 0.00 -> 0.25: Black to Deep Tint
    m0 = v < 0.25
    u0 = (v[m0] / 0.25)[:, None]
    out[m0] = c_deep * u0

    # 0.25 -> 0.65: Deep Tint to Vivid Primary
    m1 = (v >= 0.25) & (v < 0.65)
    u1 = ((v[m1] - 0.25) / 0.40)[:, None]
    out[m1] = c_deep * (1.0 - u1) + c_mid * u1

    # 0.65 -> 1.00: Vivid Primary to Hot White Core
    m2 = v >= 0.65
    u2 = ((v[m2] - 0.65) / 0.35)[:, None]
    out[m2] = c_mid * (1.0 - u2) + c_core * u2

    return np.clip(out, 0.0, 255.0)


def load_hero_over_black(path: Path) -> Image.Image:
    """Loads RGB or transparent RGBA Goku image cleanly over #000000 and strips bottom-right watermark."""
    im = Image.open(path)
    if im.mode == "RGBA":
        arr = np.array(im, dtype=np.float32)
        alpha = arr[:, :, 3:4] / 255.0
        rgb = arr[:, :, :3] * alpha
    else:
        rgb = np.array(im.convert("RGB"), dtype=np.float32)

    # Strip bottom-right corner star watermark
    rgb[-120:, -120:, :] = 0.0
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def render_ring_base() -> tuple:
    if not RING_PATH.exists():
        raise FileNotFoundError(f"Missing ring artwork: {RING_PATH}")

    ring_src = Image.open(RING_PATH).convert("RGB")
    crop_cx, crop_cy, half = 510, 512, 496
    ring_crop = ring_src.crop((crop_cx - half, crop_cy - half, crop_cx + half, crop_cy + half))
    ring_crop = ring_crop.resize((SIZE, SIZE), Image.LANCZOS)
    ring_arr = np.array(ring_crop, dtype=np.float32)

    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    dx = xx - CX
    dy = yy - CY
    dist = np.sqrt(dx * dx + dy * dy)

    outer_clip = np.clip((226.5 - dist) / 2.5, 0.0, 1.0)
    ring_inner_fade = np.clip((dist - 168.0) / 24.0, 0.0, 1.0)

    crown_x = np.clip(1.0 - np.abs(xx - CX) / 112.0, 0.0, 1.0)
    crown_y = np.clip(1.0 - np.abs(yy - 58.0) / 22.0, 0.0, 1.0)
    crown_dim = 1.0 - 0.56 * crown_x * crown_y

    ring_only = ring_arr * (ring_inner_fade * outer_clip * crown_dim)[:, :, None]
    return ring_only, xx, yy, outer_clip


def draw_curved_overlay(
    left_label: str,
    right_label: str,
    left_col: tuple,
    right_col: tuple,
    left_line: tuple,
    right_line: tuple,
) -> Image.Image:
    ss = 4
    w_ss = SIZE * ss
    ov = Image.new("RGBA", (w_ss, w_ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)

    font = ImageFont.truetype(r"C:\Windows\Fonts\bahnschrift.ttf", int(9.5 * ss))
    try:
        font.set_variation_by_axes([650, 75])
    except Exception:
        pass

    cx_ss = cy_ss = CX * ss
    r_txt = 188.5 * ss

    def arc_line(r_px: float, a0_deg: float, a1_deg: float, col: tuple):
        pts = []
        steps = max(8, int(abs(a1_deg - a0_deg)))
        for i in range(steps + 1):
            deg = a0_deg + (a1_deg - a0_deg) * (i / steps)
            rad = math.radians(deg - 90.0)
            pts.append((cx_ss + r_px * math.cos(rad), cy_ss + r_px * math.sin(rad)))
        d.line(pts, fill=col, width=max(1, int(1.1 * ss)))

    def draw_curved(text: str, center_deg: float, radius: float, fill_rgba: tuple) -> float:
        widths = [font.getlength(c) for c in text]
        track = 1.5 * ss
        total_px = sum(widths) + track * max(0, len(text) - 1)
        total_rad = total_px / radius
        cur = math.radians(center_deg - 90.0) - total_rad / 2.0
        for ch, w in zip(text, widths):
            mid = cur + (w / 2.0) / radius
            px = cx_ss + radius * math.cos(mid)
            py = cy_ss + radius * math.sin(mid)
            gs = 28 * ss
            gi = Image.new("RGBA", (gs, gs), (0, 0, 0, 0))
            ImageDraw.Draw(gi).text((gs / 2.0, gs / 2.0), ch, font=font, fill=fill_rgba, anchor="mm")
            rot_deg = -(math.degrees(mid) + 90.0)
            gir = gi.rotate(rot_deg, resample=Image.BICUBIC, expand=True)
            ov.alpha_composite(
                gir,
                (int(round(px - gir.width / 2.0)), int(round(py - gir.height / 2.0))),
            )
            cur += (w + track) / radius
        return math.degrees(total_rad)

    span_l = draw_curved(left_label, 296.0, r_txt, left_col)
    span_r = draw_curved(right_label, 64.0, r_txt, right_col)

    arc_line(r_txt, 276.0, 296.0 - span_l / 2.0 - 2.5, left_line)
    arc_line(r_txt, 296.0 + span_l / 2.0 + 2.5, 317.0, left_line)
    arc_line(r_txt, 43.0, 64.0 - span_r / 2.0 - 2.5, right_line)
    arc_line(r_txt, 64.0 + span_r / 2.0 + 2.5, 84.0, right_line)

    return ov.resize((SIZE, SIZE), Image.LANCZOS)


MODES = [
    {
        "mode": "SYSTEM_DEFAULT",
        "src": FORMS_DIR / "goku_ssb.jpg",
        "out": RES_IMG_DIR / "goku_bg_ssb.png",
        "ring_ramp": (0x004488, 0x00D8FF, 0xE6FBFF),
        "lbl_left": "SUPER SAIYAN \u00B7 BLUE",
        "lbl_right": "KI SYSTEM \u00B7 ONLINE",
        "col_left": (178, 236, 255, 200),
        "col_right": (178, 236, 255, 200),
        "line_left": (56, 198, 255, 120),
        "line_right": (56, 198, 255, 120),
    },
    {
        "mode": "AWAKENED",
        "src": FORMS_DIR / "goku_ui_sign.jpg",
        "out": RES_IMG_DIR / "goku_bg_ui_sign.png",
        "ring_ramp": (0x4C1D95, 0xC084FC, 0xF5EBFF),
        "lbl_left": "ULTRA INSTINCT \u00B7 SIGN",
        "lbl_right": "QUEST \u00B7 AWAKENED",
        "col_left": (232, 204, 255, 200),
        "col_right": (214, 224, 255, 200),
        "line_left": (192, 132, 252, 120),
        "line_right": (168, 140, 255, 120),
    },
    {
        "mode": "PEAK_COMBAT",
        "src": FORMS_DIR / "goku_ssj.jpg",
        "out": RES_IMG_DIR / "goku_bg_ssj.png",
        "ring_ramp": (0x853A00, 0xFFC933, 0xFFF7D6),
        "lbl_left": "SUPER SAIYAN \u00B7 GOLD",
        "lbl_right": "COMBAT \u00B7 READY",
        "col_left": (255, 234, 168, 200),
        "col_right": (255, 234, 168, 200),
        "line_left": (255, 196, 51, 120),
        "line_right": (255, 196, 51, 120),
    },
    {
        "mode": "ULTRA_INSTINCT",
        "src": FORMS_DIR / "goku_mui.jpg",
        "out": RES_IMG_DIR / "goku_bg_mui.png",
        "ring_ramp": None,  # Keep iconic Fire (left) + Lightning (right) dual-aura ring
        "lbl_left": "SUPER SAIYAN \u00B7 GOD",
        "lbl_right": "ULTRA INSTINCT \u00B7 MUI",
        "col_left": (255, 210, 174, 200),
        "col_right": (182, 238, 255, 200),
        "line_left": (255, 118, 66, 120),
        "line_right": (72, 214, 255, 120),
    },
    {
        "mode": "RECOVERY_FOCUS",
        "src": FORMS_DIR / "goku_ssg.png",
        "out": RES_IMG_DIR / "goku_bg_ssg.png",
        "ring_ramp": (0x7A091B, 0xFF453A, 0xFFE3DC),
        "lbl_left": "SUPER SAIYAN \u00B7 GOD",
        "lbl_right": "RECOVERY \u00B7 FOCUS",
        "col_left": (255, 204, 192, 200),
        "col_right": (255, 204, 192, 200),
        "line_left": (255, 86, 68, 120),
        "line_right": (255, 86, 68, 120),
    },
]


def main():
    RES_IMG_DIR.mkdir(parents=True, exist_ok=True)
    ring_only_raw, xx, yy, outer_clip = render_ring_base()

    side_digits_x = np.clip((np.abs(xx - CX) - 24.0) / 30.0, 0.0, 1.0)
    side_digits_y = np.clip(1.0 - np.abs(yy - 185.0) / 68.0, 0.0, 1.0)
    digit_dim = 1.0 - 0.28 * side_digits_x * side_digits_y
    lower_dim = 1.0 - 0.30 * np.clip(1.0 - np.abs(yy - 305.0) / 72.0, 0.0, 1.0)
    hero_attenuation = (digit_dim * lower_dim * outer_clip)[:, :, None]

    js_entries = []
    for cfg in MODES:
        hero_clean = load_hero_over_black(cfg["src"])
        scale = 0.28
        hw = int(round(hero_clean.width * scale))
        hh = int(round(hero_clean.height * scale))
        hero_resized = hero_clean.resize((hw, hh), Image.LANCZOS)

        hero_canvas = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
        paste_x = int(round(CX - hw / 2.0))
        hero_canvas.paste(hero_resized, (paste_x, 85))
        hero_arr = np.array(hero_canvas, dtype=np.float32) * hero_attenuation

        ring_rgb = ring_only_raw if cfg["ring_ramp"] is None else recolor_ring(ring_only_raw, cfg["ring_ramp"])

        a = hero_arr / 255.0
        b = ring_rgb / 255.0
        comp = (1.0 - (1.0 - a) * (1.0 - b)) * 255.0
        base = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), "RGB").convert("RGBA")

        ov = draw_curved_overlay(
            cfg["lbl_left"],
            cfg["lbl_right"],
            cfg["col_left"],
            cfg["col_right"],
            cfg["line_left"],
            cfg["line_right"],
        )
        final_img = Image.alpha_composite(base, ov).convert("RGB")
        final_img.save(cfg["out"], optimize=True)

        buf = io.BytesIO()
        final_img.save(buf, format="JPEG", quality=90, optimize=True)
        b64 = base64.b64encode(buf.getvalue()).decode("ascii")
        js_entries.append(f'  "{cfg["mode"]}": "data:image/jpeg;base64,{b64}"')
        print(f'wrote {cfg["out"]} ({cfg["out"].stat().st_size} bytes)')

    js_text = (
        "// Auto-generated by tools/gen_saiyan_backdrop.py\n"
        "window.GOKU_BACKDROPS = {\n"
        + ",\n".join(js_entries)
        + "\n};\n"
    )
    OUT_DESIGN_JS.write_text(js_text, encoding="utf-8")
    print(f"wrote {OUT_DESIGN_JS} ({OUT_DESIGN_JS.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
