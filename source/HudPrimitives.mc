using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry & RGB-blended neon primitives for 454x454 AMOLED (MK.VIII Ultimate).
// Uses true RGB blending against 0x000000 OLED black (fadeColor) instead of Dc alpha bytes
// so gradients, comet tails, and area fills render reliably across Connect IQ simulator & hardware.
module HudPrimitives {
    // Design angle convention: 0 deg = 12 o'clock top, clockwise positive.
    function polar(ox as Lang.Number, oy as Lang.Number, r as Lang.Numeric, angleDesign as Lang.Numeric) as Lang.Array<Lang.Number> {
        var rad = ((angleDesign.toFloat() - 90.0f) * Math.PI) / 180.0f;
        return [
            Math.round(ox.toFloat() + r.toFloat() * Math.cos(rad)).toNumber(),
            Math.round(oy.toFloat() + r.toFloat() * Math.sin(rad)).toNumber()
        ];
    }

    function polarF(ox as Lang.Number, oy as Lang.Number, r as Lang.Float, angleDesign as Lang.Float) as Lang.Array<Lang.Float> {
        var rad = ((angleDesign - 90.0f) * Math.PI) / 180.0f;
        return [
            ox.toFloat() + r * Math.cos(rad),
            oy.toFloat() + r * Math.sin(rad)
        ];
    }

    // Blends an RGB color cleanly toward 0x000000 OLED black by factor (0.0..1.0).
    function fadeColor(rgb as Lang.Number, factor as Lang.Float) as Lang.Number {
        var f = factor;
        if (f <= 0.0f) { return 0x000000; }
        if (f >= 1.0f) { return rgb; }
        var r = Math.round(((rgb >> 16) & 0xFF).toFloat() * f).toNumber();
        var g = Math.round(((rgb >> 8) & 0xFF).toFloat() * f).toNumber();
        var b = Math.round((rgb & 0xFF).toFloat() * f).toNumber();
        return (r << 16) | (g << 8) | b;
    }

    function drawDesignArc(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDesign as Lang.Numeric,
        endDesign as Lang.Numeric
    ) as Void {
        var a0 = startDesign.toFloat();
        var a1 = endDesign.toFloat();
        if (a1 < a0) {
            var tmp = a0;
            a0 = a1;
            a1 = tmp;
        }
        if ((a1 - a0) < 0.1f) {
            return;
        }
        dc.drawArc(cx, cy, r, Gfx.ARC_CLOCKWISE, 90.0f - a0, 90.0f - a1);
    }

    // Cached 59 bezel tick geometry ([x1, y1, x2, y2, width, color]) to eliminate repeat trig calls
    var _cachedBezelTicks as Lang.Array<Lang.Array<Lang.Number> >? = null;
    var _cachedBezelCx as Lang.Number = -1;
    var _cachedBezelCy as Lang.Number = -1;

    // Precision 60-tick chronograph bezel dial (r = 213..223) + faint r=218 track + split chevron 12 o'clock index.
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x111922, Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 218);

        if (_cachedBezelTicks == null || _cachedBezelCx != cx || _cachedBezelCy != cy) {
            var ticks = [] as Lang.Array<Lang.Array<Lang.Number> >;
            for (var i = 1; i < 60; i++) {
                var deg = i * 6;
                var cardinal = (i % 15 == 0);
                var major = (i % 5 == 0);
                var rIn = cardinal ? 213 : (major ? 216 : 219);
                var p1 = polar(cx, cy, rIn, deg);
                var p2 = polar(cx, cy, 223, deg);
                ticks.add([
                    p1[0], p1[1], p2[0], p2[1],
                    cardinal ? 2 : 1,
                    cardinal ? 0x526980 : (major ? 0x26384A : 0x121C26)
                ]);
            }
            _cachedBezelTicks = ticks;
            _cachedBezelCx = cx;
            _cachedBezelCy = cy;
        }

        var ticksArr = _cachedBezelTicks as Lang.Array<Lang.Array<Lang.Number> >;
        for (var j = 0; j < ticksArr.size(); j++) {
            var t = ticksArr[j];
            dc.setPenWidth(t[4]);
            dc.setColor(t[5], Gfx.COLOR_TRANSPARENT);
            dc.drawLine(t[0], t[1], t[2], t[3]);
        }

        // Sharp split-chevron 12 o'clock index in theme accent
        dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[cx - 6, 4], [cx - 1, 4], [cx - 1, 14]]);
        dc.fillPolygon([[cx + 6, 4], [cx + 1, 4], [cx + 1, 14]]);
    }

    // Continuous sub-pixel sweeping plasma seconds comet orbiting at r = 218.5.
    function drawSmoothSecondsComet(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        secDeg as Lang.Float,
        pal as AuraPalette
    ) as Void {
        var rComet = 218.5f;
        var tailSteps = 18;
        var stepDeg = 1.9f;

        // 18-segment smoothly tapered RGB-faded plasma tail (back-to-front into 0x000000)
        for (var i = tailSteps - 1; i >= 0; i--) {
            var d0 = secDeg - (i + 1).toFloat() * stepDeg;
            var d1 = secDeg - i.toFloat() * stepDeg;
            var p0 = polarF(cx, cy, rComet, d0);
            var p1 = polarF(cx, cy, rComet, d1);
            var frac = 1.0f - (i.toFloat() / tailSteps.toFloat());
            var col = fadeColor(pal.primary, 0.85f * frac * frac);
            var w = 1 + Math.round(2.0f * frac).toNumber();
            dc.setPenWidth(w);
            dc.setColor(col, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }

        // 3-layer glowing comet head orb
        var head = polarF(cx, cy, rComet, secDeg);
        dc.setColor(fadeColor(pal.primary, 0.36f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 5.8f);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 3.2f);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 1.5f);
    }

    // Razor-crisp segmented curved energy rail on r = 197 (no blurry halo bleed).
    function drawCurvedEnergyRail(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDeg as Lang.Number,
        endDeg as Lang.Number,
        cells as Lang.Number,
        fillRatio as Lang.Float,
        haloCol as Lang.Number,
        primCol as Lang.Number,
        coreCol as Lang.Number,
        cw as Lang.Boolean,
        fullGlow as Lang.Boolean,
        midNotch as Lang.Boolean
    ) as Void {
        var clamped = fillRatio;
        if (clamped < 0.0f) { clamped = 0.0f; }
        if (clamped > 1.0f) { clamped = 1.0f; }
        var activeCount = Math.round(clamped * cells.toFloat()).toNumber();

        var span = (endDeg - startDeg).toFloat();
        if (span < 0.0f) { span = -span; }
        var gap = 1.6f;
        var segSpan = (span - gap * (cells - 1).toFloat()) / cells.toFloat();

        for (var i = 0; i < cells; i++) {
            var a0 = cw
                ? (startDeg.toFloat() + i.toFloat() * (segSpan + gap))
                : (startDeg.toFloat() - i.toFloat() * (segSpan + gap));
            var a1 = cw ? (a0 + segSpan) : (a0 - segSpan);

            if (i < activeCount) {
                var isLead = (i == activeCount - 1);
                dc.setPenWidth(isLead ? 7 : 6);
                dc.setColor((isLead || fullGlow) ? 0xFFFFFF : primCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            } else {
                dc.setPenWidth(5);
                dc.setColor(AuraTheme.SLATE_TRACK, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            }
        }

        if (midNotch) {
            var midDeg = (startDeg.toFloat() + endDeg.toFloat()) / 2.0f;
            var n1 = polarF(cx, cy, (r - 4).toFloat(), midDeg);
            var n2 = polarF(cx, cy, (r + 4).toFloat(), midDeg);
            dc.setPenWidth(2);
            dc.setColor(AuraTheme.BG, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(n1[0], n1[1], n2[0], n2[1]);
        }
    }

    // Centered faceted hexagonal Monarch Rank Shield + ultra-thin symmetrical wing hairlines.
    function drawMonarchCrest(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        dc.setPenWidth(1);
        dc.setColor(fadeColor(pal.primary, 0.45f), Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 20, cy, cx - 35, cy);
        dc.drawLine(cx - 35, cy, cx - 42, cy + 5);
        dc.drawLine(cx + 20, cy, cx + 35, cy);
        dc.drawLine(cx + 35, cy, cx + 42, cy + 5);

        var shield = [
            [cx, cy - 19], [cx + 17, cy - 10], [cx + 17, cy + 8],
            [cx, cy + 17], [cx - 17, cy + 8], [cx - 17, cy - 10]
        ];
        dc.setColor(AuraTheme.POD_BG, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(shield);

        drawPolyStroke(dc, shield, 4, fadeColor(pal.primary, 0.25f));
        drawPolyStroke(dc, shield, 2, pal.primary);
    }

    function drawPolyStroke(
        dc as Gfx.Dc,
        pts as Lang.Array<Lang.Array<Lang.Number> >,
        width as Lang.Number,
        col as Lang.Number
    ) as Void {
        var n = pts.size();
        if (n < 2) { return; }
        dc.setPenWidth(width);
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < n; i++) {
            var nxt = (i + 1) % n;
            dc.drawLine(pts[i][0], pts[i][1], pts[nxt][0], pts[nxt][1]);
        }
    }

    // Minimal vector watch battery icon built from fillRectangle (no drawRectangle).
    function drawVectorBattery(
        dc as Gfx.Dc,
        x as Lang.Number,
        y as Lang.Number,
        pct as Lang.Number,
        isCharging as Lang.Boolean,
        outlineCol as Lang.Number,
        fillCol as Lang.Number
    ) as Void {
        dc.setColor(outlineCol, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(x, y, 19, 1);
        dc.fillRectangle(x, y + 9, 19, 1);
        dc.fillRectangle(x, y, 1, 10);
        dc.fillRectangle(x + 18, y, 1, 10);
        dc.fillRectangle(x + 20, y + 3, 2, 4);

        var fillW = Math.round((pct.toFloat() / 100.0f) * 15.0f).toNumber();
        if (fillW < 1 && pct > 0) { fillW = 1; }
        if (fillW > 15) { fillW = 15; }
        dc.setColor(isCharging ? AuraTheme.TREND_UP : fillCol, Gfx.COLOR_TRANSPARENT);
        if (fillW > 0) {
            dc.fillRectangle(x + 2, y + 2, fillW, 6);
        }
    }

    // Vertical fading hairline separator for the open-air 4-column cockpit.
    function drawVerticalFadeSep(dc as Gfx.Dc, x as Lang.Number, y0 as Lang.Number, h as Lang.Number) as Void {
        var endFade = h / 4;
        dc.setPenWidth(1);
        dc.setColor(0x0E151E, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(x, y0, x, y0 + endFade);
        dc.drawLine(x, y0 + h - endFade, x, y0 + h);
        dc.setColor(AuraTheme.SLATE_BORDER, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(x, y0 + endFade, x, y0 + h - endFade);
    }

    // Clean vector VO2 trend badge: emerald up-triangle, crimson down-triangle, or steady bar.
    function drawVo2TrendBadge(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        trend as Lang.String,
        pal as AuraPalette
    ) as Void {
        if (trend.equals("^")) {
            dc.setColor(AuraTheme.TREND_UP, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx, cy - 5], [cx + 4, cy + 3], [cx - 4, cy + 3]]);
        } else if (trend.equals("v")) {
            dc.setColor(AuraTheme.ALERT_CRIMSON, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx, cy + 4], [cx + 4, cy - 4], [cx - 4, cy - 4]]);
        } else {
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.fillRectangle(cx - 3, cy - 1, 7, 2);
        }
    }

    // Crisp vector heart icon centered at (cx, cy).
    function drawHeartIcon(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, col as Lang.Number) as Void {
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(cx - 3, cy - 2, 3);
        dc.fillCircle(cx + 3, cy - 2, 3);
        dc.fillPolygon([[cx - 6, cy - 1], [cx + 6, cy - 1], [cx, cy + 6]]);
    }
}
