using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry & RGB-blended neon primitives for 454x454 AMOLED (MK.IX Ultra Instinct).
// Uses true RGB blending against 0x000000 OLED black (fadeColor / lerpColor) so dual-aura
// gradients, comet tails, chevrons, and Saiyan crest render reliably across simulator & hardware.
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

    // Linearly interpolates between two 24-bit RGB colors (t in 0.0..1.0).
    function lerpColor(rgbA as Lang.Number, rgbB as Lang.Number, t as Lang.Float) as Lang.Number {
        var u = t;
        if (u <= 0.0f) { return rgbA; }
        if (u >= 1.0f) { return rgbB; }
        var ar = (rgbA >> 16) & 0xFF;
        var ag = (rgbA >> 8) & 0xFF;
        var ab = rgbA & 0xFF;
        var br = (rgbB >> 16) & 0xFF;
        var bg = (rgbB >> 8) & 0xFF;
        var bb = rgbB & 0xFF;
        var r = Math.round(ar.toFloat() + (br - ar).toFloat() * u).toNumber();
        var g = Math.round(ag.toFloat() + (bg - ag).toFloat() * u).toNumber();
        var b = Math.round(ab.toFloat() + (bb - ab).toFloat() * u).toNumber();
        return (r << 16) | (g << 8) | b;
    }

    // Samples a multi-stop color gradient ramp at t in 0.0..1.0.
    function sampleRamp(
        colors as Lang.Array<Lang.Number>,
        stops as Lang.Array<Lang.Float>,
        t as Lang.Float
    ) as Lang.Number {
        var n = colors.size();
        if (n == 0) { return 0xFFFFFF; }
        if (n == 1 || t <= stops[0]) { return colors[0]; }
        if (t >= stops[n - 1]) { return colors[n - 1]; }
        for (var i = 0; i < n - 1; i++) {
            var s0 = stops[i];
            var s1 = stops[i + 1];
            if (t <= s1) {
                var span = s1 - s0;
                var u = span > 0.0001f ? ((t - s0) / span) : 0.0f;
                return lerpColor(colors[i], colors[i + 1], u);
            }
        }
        return colors[n - 1];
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

    // Precision 60-tick chronograph bezel dial (r = 194..205) riding along the dual-aura spine (r = 200).
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x1B2634, Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 200);

        if (_cachedBezelTicks == null || _cachedBezelCx != cx || _cachedBezelCy != cy) {
            var ticks = [] as Lang.Array<Lang.Array<Lang.Number> >;
            for (var i = 1; i < 60; i++) {
                var deg = i * 6;
                var cardinal = (i % 15 == 0);
                var major = (i % 5 == 0);
                var rIn = cardinal ? 194 : (major ? 197 : 199);
                var p1 = polar(cx, cy, rIn, deg);
                var p2 = polar(cx, cy, 205, deg);
                ticks.add([
                    p1[0], p1[1], p2[0], p2[1],
                    cardinal ? 2 : 1,
                    cardinal ? 0xA8C0D8 : (major ? 0x5B738C : 0x263547)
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

        // Split-chevron 12 o'clock index perched cleanly above the r=200 aura spine
        dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[cx - 6, 17], [cx - 1, 17], [cx - 1, 27]]);
        dc.fillPolygon([[cx + 6, 17], [cx + 1, 17], [cx + 1, 27]]);
    }

    // Continuous sub-pixel sweeping plasma seconds comet orbiting at r = 200.
    function drawSmoothSecondsComet(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        secDeg as Lang.Float,
        pal as AuraPalette
    ) as Void {
        var rComet = 200.0f;
        var tailSteps = 18;
        var stepDeg = 1.9f;

        // 18-segment smoothly tapered RGB-faded plasma tail
        for (var i = tailSteps - 1; i >= 0; i--) {
            var d0 = secDeg - (i + 1).toFloat() * stepDeg;
            var d1 = secDeg - i.toFloat() * stepDeg;
            var p0 = polarF(cx, cy, rComet, d0);
            var p1 = polarF(cx, cy, rComet, d1);
            var frac = 1.0f - (i.toFloat() / tailSteps.toFloat());
            var col = fadeColor(pal.primary, 0.90f * frac * frac);
            var w = 1 + Math.round(2.0f * frac).toNumber();
            dc.setPenWidth(w);
            dc.setColor(col, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }

        // 3-layer glowing comet head orb
        var head = polarF(cx, cy, rComet, secDeg);
        dc.setColor(fadeColor(pal.primary, 0.42f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 6.0f);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 3.2f);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 1.5f);
    }

    // Multi-stop gradient segmented curved energy rail on r = 180.
    function drawGradientEnergyRail(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDeg as Lang.Number,
        endDeg as Lang.Number,
        cells as Lang.Number,
        fillRatio as Lang.Float,
        rampColors as Lang.Array<Lang.Number>,
        rampStops as Lang.Array<Lang.Float>,
        cw as Lang.Boolean,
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
            var t = (cells > 1) ? (i.toFloat() / (cells - 1).toFloat()) : 1.0f;

            if (i < activeCount) {
                var isLead = (i == activeCount - 1);
                var segCol = isLead ? 0xFFFFFF : sampleRamp(rampColors, rampStops, t);
                dc.setPenWidth(isLead ? 7 : 6);
                dc.setColor(segCol, Gfx.COLOR_TRANSPARENT);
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

    // Symmetrical '>>>' / '<<<' chevrons along r=180 pointing toward the bottom XP arc.
    function drawArcChevrons(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        centerDeg as Lang.Number,
        cwDir as Lang.Number,
        col as Lang.Number
    ) as Void {
        dc.setPenWidth(2);
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        for (var k = -1; k <= 1; k++) {
            var deg = centerDeg.toFloat() + k.toFloat() * 2.8f;
            var rad = ((deg - 90.0f) * Math.PI) / 180.0f;
            var nx = Math.cos(rad);
            var ny = Math.sin(rad);
            var tx = (cwDir >= 0) ? (-ny) : ny;
            var ty = (cwDir >= 0) ? nx : (-nx);
            var px = cx.toFloat() + r.toFloat() * nx;
            var py = cy.toFloat() + r.toFloat() * ny;

            var tipX = px + 2.4f * tx;
            var tipY = py + 2.4f * ty;
            var w1X = px - 2.2f * tx + 3.0f * nx;
            var w1Y = py - 2.2f * ty + 3.0f * ny;
            var w2X = px - 2.2f * tx - 3.0f * nx;
            var w2Y = py - 2.2f * ty - 3.0f * ny;

            dc.drawLine(w1X, w1Y, tipX, tipY);
            dc.drawLine(w2X, w2Y, tipX, tipY);
        }
    }

    // Centered hexagonal Saiyan Royal Crest + 4-Star Dragon Ball badge at (cx, 58).
    function drawSaiyanCrest(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        dc.setPenWidth(1);
        dc.setColor(fadeColor(pal.primary, 0.42f), Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 18, cy, cx - 30, cy);
        dc.drawLine(cx - 30, cy, cx - 36, cy + 4);
        dc.drawLine(cx + 18, cy, cx + 30, cy);
        dc.drawLine(cx + 30, cy, cx + 36, cy + 4);

        var shield = [
            [cx, cy - 16], [cx + 15, cy - 8], [cx + 15, cy + 8],
            [cx, cy + 16], [cx - 15, cy + 8], [cx - 15, cy - 8]
        ];
        dc.setColor(AuraTheme.POD_BG, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(shield);

        drawPolyStroke(dc, shield, 4, fadeColor(pal.primary, 0.30f));
        drawPolyStroke(dc, shield, 2, pal.primary);

        // Saiyan Royal Crest inside hex
        dc.setPenWidth(2);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 8, cy - 3, cx - 5, cy + 4);
        dc.drawLine(cx - 5, cy + 4, cx, cy + 8);
        dc.drawLine(cx, cy + 8, cx + 5, cy + 4);
        dc.drawLine(cx + 5, cy + 4, cx + 8, cy - 3);

        dc.fillPolygon([[cx, cy - 8], [cx + 2, cy + 1], [cx, cy + 7], [cx - 2, cy + 1]]);
        dc.setPenWidth(1);
        dc.drawLine(cx - 5, cy - 5, cx, cy - 1);
        dc.drawLine(cx, cy - 1, cx + 5, cy - 5);

        // Tiny 4-Star Dragon Ball orb perched on upper-right vertex
        var dbX = cx + 13;
        var dbY = cy - 11;
        dc.setColor(AuraTheme.AMBER, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(dbX, dbY, 5);
        dc.setColor(0xFFF6B8, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(dbX - 1, dbY - 1, 2);
        dc.setColor(0xB80D24, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(dbX - 2, dbY - 1, 1, 1);
        dc.fillRectangle(dbX + 1, dbY - 1, 1, 1);
        dc.fillRectangle(dbX - 1, dbY + 1, 1, 1);
        dc.fillRectangle(dbX + 1, dbY + 1, 1, 1);
    }

    // Crisp electric micro-arcs along the outer rims of the hero clock digits.
    function drawElectricDigitSparks(dc as Gfx.Dc, cx as Lang.Number, pal as AuraPalette) as Void {
        dc.setPenWidth(1);
        dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 116, 148, cx - 123, 158);
        dc.drawLine(cx - 123, 158, cx - 117, 166);

        dc.drawLine(cx + 116, 144, cx + 124, 155);
        dc.drawLine(cx + 124, 155, cx + 118, 165);
        dc.drawLine(cx + 118, 165, cx + 126, 175);

        dc.drawLine(cx + 112, 206, cx + 120, 214);
        dc.drawLine(cx + 120, 214, cx + 113, 223);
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
        dc.fillRectangle(x, y, 18, 1);
        dc.fillRectangle(x, y + 8, 18, 1);
        dc.fillRectangle(x, y, 1, 9);
        dc.fillRectangle(x + 17, y, 1, 9);
        dc.fillRectangle(x + 19, y + 2, 2, 5);

        var fillW = Math.round((pct.toFloat() / 100.0f) * 14.0f).toNumber();
        if (fillW < 1 && pct > 0) { fillW = 1; }
        if (fillW > 14) { fillW = 14; }
        dc.setColor(isCharging ? AuraTheme.TREND_UP : fillCol, Gfx.COLOR_TRANSPARENT);
        if (fillW > 0) {
            dc.fillRectangle(x + 2, y + 2, fillW, 5);
        }
    }

    // Clean vector VO2 trend badge: accent up-triangle, crimson down-triangle, or gold steady bar.
    function drawVo2TrendBadge(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        trend as Lang.String,
        pal as AuraPalette
    ) as Void {
        if (trend.equals("^")) {
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx, cy - 5], [cx + 4, cy + 3], [cx - 4, cy + 3]]);
        } else if (trend.equals("v")) {
            dc.setColor(AuraTheme.ALERT_CRIMSON, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx, cy + 4], [cx + 4, cy - 4], [cx - 4, cy - 4]]);
        } else {
            dc.setColor(AuraTheme.GOLD, Gfx.COLOR_TRANSPARENT);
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
