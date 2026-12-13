"""Generate 5 balanced luxury-OLED 454x454 Goku transformation backdrops for fr970.

Golden-Mean Balance:
  - Keeps full-body Goku (head to boots) at moody cinematic contrast (~42-48% lower torso/legs,
    ~85% crisp face/hair) so metrics pop cleanly without chopping off Goku's silhouette.
  - Keeps a sleek, refined ~16px outer energy rim (r = 204..226, 0.56 intensity) right at the
    watch bezel instead of a chunky 42px toy ring, leaving r <= 198 spacious for r=197 rails.
"""

import base64
import io
from pathlib import Path
from PIL import Image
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
    c_deep = hex_rgb(ramp_hex[0])
    c_mid = hex_rgb(ramp_hex[1])
    c_core = hex_rgb(ramp_hex[2])

    v = np.clip((0.65 * ring_only.max(axis=2) + 0.35 * ring_only.mean(axis=2)) / 255.0, 0.0, 1.0)
    out = np.zeros_like(ring_only)

    m0 = v < 0.25
    out[m0] = c_deep * (v[m0] / 0.25)[:, None]

    m1 = (v >= 0.25) & (v < 0.65)
    u1 = ((v[m1] - 0.25) / 0.40)[:, None]
    out[m1] = c_deep * (1.0 - u1) + c_mid * u1

    m2 = v >= 0.65
    u2 = ((v[m2] - 0.65) / 0.35)[:, None]
    out[m2] = c_mid * (1.0 - u2) + c_core * u2

    return np.clip(out, 0.0, 255.0)


def load_hero_over_black(path: Path) -> Image.Image:
    im = Image.open(path)
    if im.mode == "RGBA":
        arr = np.array(im, dtype=np.float32)
        alpha = arr[:, :, 3:4] / 255.0
        rgb = arr[:, :, :3] * alpha
    else:
        rgb = np.array(im.convert("RGB"), dtype=np.float32)
    rgb[-120:, -120:, :] = 0.0
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


def render_slim_rim_ring() -> tuple:
    if not RING_PATH.exists():
        raise FileNotFoundError(f"Missing ring artwork: {RING_PATH}")

    ring_src = Image.open(RING_PATH).convert("RGB")
    # Crop tighter (half=468) so the aura ring pushes outward to r=207..222 right at the bezel rim
    crop_cx, crop_cy, half = 510, 512, 468
    ring_crop = ring_src.crop((crop_cx - half, crop_cy - half, crop_cx + half, crop_cy + half))
    ring_crop = ring_crop.resize((SIZE, SIZE), Image.LANCZOS)
    ring_arr = np.array(ring_crop, dtype=np.float32)

    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    dx = xx - CX
    dy = yy - CY
    dist = np.sqrt(dx * dx + dy * dy)

    # Slim 18px outer rim band (r = 202..226.5) leaving r <= 200 completely clear for rails & HUD
    outer_clip = np.clip((226.5 - dist) / 2.5, 0.0, 1.0)
    inner_fade = np.clip((dist - 199.0) / 14.0, 0.0, 1.0)

    # Subtle top-center attenuation around 12 o'clock split chevron
    top_notch = 1.0 - 0.35 * np.clip(1.0 - np.abs(dx) / 36.0, 0.0, 1.0) * np.clip((35.0 - yy) / 25.0, 0.0, 1.0)

    # Refined 0.56 rim intensity so it frames the dial cleanly without overpowering text
    ring_only = ring_arr * (inner_fade * outer_clip * top_notch * 0.56)[:, :, None]
    return ring_only, xx, yy, outer_clip


MODES = [
    {
        "mode": "SYSTEM_DEFAULT",
        "src": FORMS_DIR / "goku_ssb.jpg",
        "out": RES_IMG_DIR / "goku_bg_ssb.png",
        "ring_ramp": (0x004488, 0x00D8FF, 0xE6FBFF),
    },
    {
        "mode": "AWAKENED",
        "src": FORMS_DIR / "goku_ui_sign.jpg",
        "out": RES_IMG_DIR / "goku_bg_ui_sign.png",
        "ring_ramp": (0x4C1D95, 0xC084FC, 0xF5EBFF),
    },
    {
        "mode": "PEAK_COMBAT",
        "src": FORMS_DIR / "goku_ssj.jpg",
        "out": RES_IMG_DIR / "goku_bg_ssj.png",
        "ring_ramp": (0x853A00, 0xFFC933, 0xFFF7D6),
    },
    {
        "mode": "ULTRA_INSTINCT",
        "src": FORMS_DIR / "goku_mui.jpg",
        "out": RES_IMG_DIR / "goku_bg_mui.png",
        "ring_ramp": None,  # Dual Fire (left) + Lightning (right)
    },
    {
        "mode": "RECOVERY_FOCUS",
        "src": FORMS_DIR / "goku_ssg.png",
        "out": RES_IMG_DIR / "goku_bg_ssg.png",
        "ring_ramp": (0x7A091B, 0xFF453A, 0xFFE3DC),
    },
]


def main():
    RES_IMG_DIR.mkdir(parents=True, exist_ok=True)
    ring_only_raw, xx, yy, outer_clip = render_slim_rim_ring()
    dx = xx - CX

    # Center face/hair spotlight (~0.86), side fists under HH/MM softened (~0.40),
    # lower body & boots preserved full-length at moody ~0.44-0.48 contrast so VO2/Goal/Stress stay crisp
    center_face = np.clip(1.0 - np.sqrt((dx / 34.0) ** 2 + ((yy - 134.0) / 46.0) ** 2), 0.0, 1.0)
    side_x = np.clip((np.abs(dx) - 20.0) / 26.0, 0.0, 1.0)
    digit_band_y = np.clip(1.0 - np.abs(yy - 180.0) / 62.0, 0.0, 1.0)
    arm_dim = 1.0 - 0.56 * side_x * digit_band_y * (1.0 - 0.7 * center_face)

    lower_ramp = np.clip((yy - 220.0) / 42.0, 0.0, 1.0)
    lower_dim = 1.0 - 0.52 * lower_ramp
    # Extra gentle pocket behind Stress wave (y=316..356)
    stress_pocket = 1.0 - 0.20 * np.clip(1.0 - np.abs(yy - 335.0) / 26.0, 0.0, 1.0) * np.clip(1.0 - np.abs(dx) / 68.0, 0.0, 1.0)

    hero_attenuation = (0.86 * arm_dim * lower_dim * stress_pocket * outer_clip)[:, :, None]

    js_entries = []
    for cfg in MODES:
        hero_clean = load_hero_over_black(cfg["src"])
        scale = 0.28
        hw = int(round(hero_clean.width * scale))
        hh = int(round(hero_clean.height * scale))
        hero_resized = hero_clean.resize((hw, hh), Image.LANCZOS)

        hero_canvas = Image.new("RGB", (SIZE, SIZE), (0, 0, 0))
        paste_x = int(round(CX - hw / 2.0))
        hero_canvas.paste(hero_resized, (paste_x, 86))
        hero_arr = np.array(hero_canvas, dtype=np.float32) * hero_attenuation

        ring_rgb = ring_only_raw if cfg["ring_ramp"] is None else recolor_ring(ring_only_raw, cfg["ring_ramp"])

        a = hero_arr / 255.0
        b = ring_rgb / 255.0
        comp = (1.0 - (1.0 - a) * (1.0 - b)) * 255.0

        final_img = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), "RGB")
        final_img.save(cfg["out"], optimize=True)

        buf = io.BytesIO()
        final_img.save(buf, format="JPEG", quality=92, optimize=True)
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
