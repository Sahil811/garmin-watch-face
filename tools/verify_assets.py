"""Static verification of manifest, XML resources, BMFont atlases, and geometry bounds."""

import math
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


def main() -> int:
    # 1. Validate XML files
    xml_files = [
        "manifest.xml",
        "resources/strings/strings.xml",
        "resources/drawables/drawables.xml",
        "resources/fonts/fonts.xml",
    ]
    for rel in xml_files:
        ET.parse(ROOT / rel)
        print(f"XML OK: {rel}")

    # 2. Verify fr970 product lock & launcher icon size
    m = ET.parse(ROOT / "manifest.xml").getroot()
    ns = {"iq": "http://www.garmin.com/xml/connectiq"}
    prods = [p.attrib["id"] for p in m.findall(".//iq:product", ns)]
    assert prods == ["fr970"], f"Expected exclusively ['fr970'], got {prods}"
    app = m.find(".//iq:application", ns)
    assert app is not None and app.attrib["entry"] == "WarriorWatchFaceApp"
    perms = sorted(p.attrib["id"] for p in m.findall(".//iq:uses-permission", ns))
    assert perms == ["ComplicationSubscriber", "SensorHistory", "UserProfile"], f"Unexpected perms: {perms}"

    im_icon = Image.open(ROOT / "resources/images/launcher_icon.png")
    assert im_icon.size == (65, 65), f"Expected 65x65 launcher icon, got {im_icon.size}"
    bg_names = ["goku_bg_ssb.png", "goku_bg_ui_sign.png", "goku_bg_ssj.png", "goku_bg_mui.png", "goku_bg_ssg.png"]
    for bg_name in bg_names:
        im_bg = Image.open(ROOT / "resources/images" / bg_name)
        assert im_bg.size == (160, 152), f"Expected 160x152 bust portrait for {bg_name}, got {im_bg.size}"
    print(f"Manifest OK: products={prods}, entry={app.attrib['entry']}, perms={perms}, icon={im_icon.size}, bgs={len(bg_names)}x(160, 152)")

    # 3. Verify fonts.xml IDs and all .fnt + .png atlas bounds
    fonts_root = ET.parse(ROOT / "resources/fonts/fonts.xml").getroot()
    font_ids = {f.attrib["id"]: f.attrib["filename"] for f in fonts_root.findall("font")}
    expected_ids = {
        "WarriorSolid", "WarriorMid", "WarriorGlass", "WarriorHollow", "WarriorCore",
        "WarriorHalo", "WarriorTiny", "WarriorMicro", "WarriorSub", "WarriorData", "WarriorFocus"
    }
    assert set(font_ids.keys()) == expected_ids, f"Font ID mismatch: {set(font_ids.keys())}"

    for fid, fname in sorted(font_ids.items()):
        fnt_path = ROOT / "resources/fonts" / fname
        lines = fnt_path.read_text(encoding="utf-8").splitlines()
        page_line = next(l for l in lines if l.startswith("page "))
        png_name = re.search(r'file="([^"]+)"', page_line).group(1)
        im = Image.open(fnt_path.parent / png_name)
        assert im.mode == "L", f"{png_name}: expected grayscale 'L', got {im.mode}"
        char_count = 0
        for l in lines:
            if l.startswith("char "):
                kv = dict(re.findall(r"(\w+)=(-?\d+)", l))
                x, y, w, h = int(kv["x"]), int(kv["y"]), int(kv["width"]), int(kv["height"])
                assert x >= 0 and y >= 0 and x + w <= im.width, f"X OOB in {fname}: {kv}"
                assert w == 0 or y + h <= im.height, f"Y OOB in {fname}: {kv} vs {im.size}"
                char_count += 1
        print(f"Font OK: {fid} ({fname} -> {png_name}, {im.size}, {char_count} glyphs)")

    # 4. Verify circular geometry bounds (center 227,227, outer rails r=197, inner HUD r<=190, Lv<=212)
    cx, cy = 227, 227
    core_pts = [
        (78, 244), (376, 244), (376, 306), (78, 306),
        (102, 316), (352, 316), (102, 362), (352, 362),
        (166, 316), (288, 360), (147, 84), (307, 84),
    ]
    max_r = max(math.hypot(px - cx, py - cy) for px, py in core_pts)
    assert max_r <= 198.0, f"Inner HUD point exceeded safe r=198: {max_r:.1f}"
    lv_r = math.hypot(148 - cx, 36 - cy)
    assert lv_r <= 212.0, f"Top-left Lv label exceeded safe r=212: {lv_r:.1f}"
    print(f"Geometry OK: max inner HUD radius = {max_r:.1f} px, Lv crown radius = {lv_r:.1f} px")

    # 5. Check source/ & test/ Monkey C files exist and have zero Arches leftovers
    mc_files = sorted(list((ROOT / "source").glob("*.mc")) + list((ROOT / "test").glob("*.mc")))
    assert len(mc_files) >= 10
    for p in mc_files:
        txt = p.read_text(encoding="utf-8")
        assert "Arches" not in txt, f"Stray Arches reference in {p}"
        code_only = "\n".join(line.split("//", 1)[0] for line in txt.splitlines())
        assert "dc.drawRectangle" not in code_only, f"Banned dc.drawRectangle in {p}"
        print(f"Source OK: {p.relative_to(ROOT)} ({len(txt.splitlines())} lines)")

    # 6. Check preview.html exists and contains required state modes
    preview = (ROOT / "design/preview.html").read_text(encoding="utf-8")
    for token in ["SYSTEM_DEFAULT", "AWAKENED", "PEAK_COMBAT", "ULTRA_INSTINCT", "RECOVERY_FOCUS", "AOD", "454"]:
        assert token in preview, f"Missing {token} in preview.html"
    print("Preview OK: design/preview.html verified")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
