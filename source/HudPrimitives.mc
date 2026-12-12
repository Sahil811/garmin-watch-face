using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry & 3-pass neon bloom primitives for 454x454 AMOLED.
// Engineered for 360-deg concentric horology: 60-tick bezel dial, sweeping
// kinetic seconds comet, 3 segmented bezel rails (HP/Quest/XP), double-beveled
// Monarch crest, fading divider hairlines, and crisp vector micro-badges.
module HudPrimitives {
    // Design angle convention: 0 deg = 12 o'clock top, clockwise positive.
    function polar(ox as Lang.Number, oy as Lang.Number, r as Lang.Number, angleDesign as Lang.Numeric) as Lang.Array<Lang.Number> {
        var rad = ((angleDesign.toFloat() - 90.0) * Math.PI) / 180.0;
        return [
            Math.round(ox + r * Math.cos(rad)).toNumber(),
            Math.round(oy + r * Math.sin(rad)).toNumber()
        ];
    }

    function drawDesignArc(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDesign as Lang.Number,
        endDesign as Lang.Number
    ) as Void {
        var a0 = startDesign;
        var a1 = endDesign;
        if (a1 < a0) {
            a0 = endDesign;
            a1 = startDesign;
        }
        if (a1 == a0) {
            return;
        }
        dc.drawArc(cx, cy, r, Gfx.ARC_CLOCKWISE, 90 - a0, 90 - a1);
    }

    function drawGlowArc(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDesign as Lang.Number,
        endDesign as Lang.Number,
        haloCol as Lang.Number,
        primaryCol as Lang.Number,
        coreCol as Lang.Number
    ) as Void {
        dc.setPenWidth(10);
        dc.setColor(haloCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);

        dc.setPenWidth(5);
        dc.setColor(primaryCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);

        dc.setPenWidth(2);
        dc.setColor(coreCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);
    }

    function drawGlowPoly(
        dc as Gfx.Dc,
        pts as Lang.Array<Lang.Array<Lang.Number> >,
        closed as Lang.Boolean,
        haloCol as Lang.Number,
        primaryCol as Lang.Number,
        coreCol as Lang.Number
    ) as Void {
        drawGlowPolyWidths(dc, pts, closed, haloCol, primaryCol, coreCol, 6, 3, 1);
    }

    function drawGlowPolyWidths(
        dc as Gfx.Dc,
        pts as Lang.Array<Lang.Array<Lang.Number> >,
        closed as Lang.Boolean,
        haloCol as Lang.Number,
        primaryCol as Lang.Number,
        coreCol as Lang.Number,
        wHalo as Lang.Number,
        wMid as Lang.Number,
        wCore as Lang.Number
    ) as Void {
        var passes = [
            [wHalo, haloCol],
            [wMid, primaryCol],
            [wCore, coreCol]
        ] as Lang.Array<Lang.Array<Lang.Number> >;
        var n = pts.size();
        if (n < 2) { return; }

        for (var p = 0; p < passes.size(); p++) {
            dc.setPenWidth(passes[p][0]);
            dc.setColor(passes[p][1], Gfx.COLOR_TRANSPARENT);
            for (var i = 0; i < n - 1; i++) {
                dc.drawLine(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]);
            }
            if (closed) {
                dc.drawLine(pts[n - 1][0], pts[n - 1][1], pts[0][0], pts[0][1]);
            }
        }
    }

    // Precision 60-tick chronograph bezel dial (r = 211..224) with cardinal anchors.
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x111A24, Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 211);

        for (var i = 0; i < 60; i++) {
            var deg = i * 6;
            var cardinal = (i % 15 == 0);
            var major = (i % 5 == 0);
            var rIn = cardinal ? 213 : (major ? 216 : 219);
            var p1 = polar(cx, cy, rIn, deg);
            var p2 = polar(cx, cy, 224, deg);
            dc.setPenWidth(cardinal ? 2 : (major ? 2 : 1));
            dc.setColor(i == 0 ? accentCol : (cardinal ? 0x627D98 : (major ? 0x33485D : 0x1B2835)), Gfx.COLOR_TRANSPARENT);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }
    }

    // Live 1-Hz kinetic plasma comet orbiting the 60-tick bezel at r = 218.
    function drawSecondsComet(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        sec as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var secDeg = (sec % 60) * 6;
        dc.setPenWidth(5);
        dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, 218, secDeg - 26, secDeg);

        dc.setPenWidth(3);
        dc.setColor(pal.dimTint, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, 218, secDeg - 14, secDeg);

        dc.setPenWidth(2);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, 218, secDeg - 6, secDeg);

        var sp = polar(cx, cy, 218, secDeg);
        dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(sp[0], sp[1], 5);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(sp[0], sp[1], 3);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(sp[0], sp[1], 1);
    }

    // Tapered segmented curved energy rail on r = 197 inside recessed dark titanium channel.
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
        fullGlow as Lang.Boolean
    ) as Void {
        var minD = startDeg < endDeg ? startDeg : endDeg;
        var maxD = startDeg > endDeg ? startDeg : endDeg;

        dc.setPenWidth(11);
        dc.setColor(0x080F17, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, minD - 1, maxD + 1);

        dc.setPenWidth(1);
        dc.setColor(0x182635, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r + 6, minD - 1, maxD + 1);
        drawDesignArc(dc, cx, cy, r - 6, minD - 1, maxD + 1);

        var clamped = fillRatio;
        if (clamped < 0.0f) { clamped = 0.0f; }
        if (clamped > 1.0f) { clamped = 1.0f; }
        var activeCount = Math.round(clamped * cells.toFloat()).toNumber();

        var span = (maxD - minD).toFloat();
        var step = span / cells.toFloat();
        var gap = 1.4f;

        for (var i = 0; i < cells; i++) {
            var a0f = cw ? (startDeg.toFloat() + i.toFloat() * step) : (startDeg.toFloat() - i.toFloat() * step);
            var a1f = cw ? (a0f + (step - gap)) : (a0f - (step - gap));
            var a0 = Math.round(a0f).toNumber();
            var a1 = Math.round(a1f).toNumber();

            if (i < activeCount) {
                var isLead = (i == activeCount - 1);
                dc.setPenWidth(9);
                dc.setColor(haloCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);

                dc.setPenWidth((isLead || fullGlow) ? 6 : 5);
                dc.setColor((isLead || fullGlow) ? coreCol : primCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);

                if (!isLead && !fullGlow) {
                    dc.setPenWidth(1);
                    dc.setColor(coreCol, Gfx.COLOR_TRANSPARENT);
                    drawDesignArc(dc, cx, cy, r, a0, a1);
                }
            } else {
                dc.setPenWidth(4);
                dc.setColor(0x15202C, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            }
        }
    }

    // Centered double-beveled Diamond-Shield Monarch Rank Crest + symmetrical wing hairlines.
    function drawMonarchCrest(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        dc.setPenWidth(1);
        dc.setColor(pal.dimTint, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 24, cy, cx - 69, cy);
        dc.drawLine(cx - 69, cy, cx - 81, cy + 7);
        dc.drawLine(cx + 24, cy, cx + 69, cy);
        dc.drawLine(cx + 69, cy, cx + 81, cy + 7);

        var outer = [
            [cx, cy - 23], [cx + 22, cy - 11], [cx + 18, cy + 12],
            [cx, cy + 23], [cx - 18, cy + 12], [cx - 22, cy - 11]
        ];
        dc.setColor(0x060C13, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(outer);

        drawGlowPolyWidths(dc, outer, true, pal.halo, pal.primary, pal.primary, 4, 2, 1);

        var inner = [
            [cx, cy - 19], [cx + 17, cy - 9], [cx + 14, cy + 9],
            [cx, cy + 18], [cx - 14, cy + 9], [cx - 17, cy - 9]
        ];
        dc.setPenWidth(1);
        dc.setColor(0x324558, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < inner.size(); i++) {
            var nxt = (i + 1) % inner.size();
            dc.drawLine(inner[i][0], inner[i][1], inner[nxt][0], inner[nxt][1]);
        }
    }

    // Minimal vector watch battery icon built solely from fillRectangle (no drawRectangle).
    function drawVectorBattery(
        dc as Gfx.Dc,
        x as Lang.Number,
        y as Lang.Number,
        pct as Lang.Number,
        isCharging as Lang.Boolean,
        col as Lang.Number
    ) as Void {
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(x, y, 14, 1);
        dc.fillRectangle(x, y + 7, 14, 1);
        dc.fillRectangle(x, y, 1, 8);
        dc.fillRectangle(x + 13, y, 1, 8);
        dc.fillRectangle(x + 14, y + 2, 2, 4);

        var fillW = Math.round((pct.toFloat() / 100.0f) * 10.0f).toNumber();
        if (fillW < 1 && pct > 0) { fillW = 1; }
        if (fillW > 10) { fillW = 10; }
        if (isCharging) {
            dc.setColor(AuraTheme.TREND_UP, Gfx.COLOR_TRANSPARENT);
        }
        if (fillW > 0) {
            dc.fillRectangle(x + 2, y + 2, fillW, 4);
        }
    }

    // Fading horizontal hairline divider for open-HUD cockpit telemetry rail.
    function drawFadingDivider(dc as Gfx.Dc, y as Lang.Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x0D1620, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(64, y, 114, y);
        dc.drawLine(340, y, 390, y);
        dc.setColor(0x203245, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(114, y, 340, y);
    }

    // Fine hairline corner brackets framing Bio-Wave oscilloscope (no closed box).
    function drawScopeBrackets(
        dc as Gfx.Dc,
        x as Lang.Number,
        y as Lang.Number,
        w as Lang.Number,
        h as Lang.Number,
        len as Lang.Number,
        col as Lang.Number
    ) as Void {
        var x1 = x + w;
        var y1 = y + h;
        dc.setPenWidth(1);
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(x, y + len, x, y);
        dc.drawLine(x, y, x + len, y);
        dc.drawLine(x1 - len, y, x1, y);
        dc.drawLine(x1, y, x1, y + len);
        dc.drawLine(x, y1 - len, x, y1);
        dc.drawLine(x, y1, x + len, y1);
        dc.drawLine(x1 - len, y1, x1, y1);
        dc.drawLine(x1, y1, x1, y1 - len);
    }

    // Crisp angled leader line linking outer side rails to HP / STEPS callouts.
    function drawLeaderTrace(
        dc as Gfx.Dc,
        pts as Lang.Array<Lang.Array<Lang.Number> >,
        col as Lang.Number
    ) as Void {
        dc.setPenWidth(1);
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < pts.size() - 1; i++) {
            dc.drawLine(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1]);
        }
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
            dc.fillRectangle(cx - 3, cy - 2, 6, 3);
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
