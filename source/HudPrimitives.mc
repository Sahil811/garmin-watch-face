using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry & RGB-blended neon primitives for 454x454 AMOLED (MK.X Sleek Titanium OLED).
// Enforces 80/15/5 OLED discipline: 80% pure #000000 black, 15% crisp white/steel readouts, 5% focused aura.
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

    // Cached 59 bezel tick geometry ([x1, y1, x2, y2, width, color])
    var _cachedBezelTicks as Lang.Array<Lang.Array<Lang.Number> >? = null;
    var _cachedBezelCx as Lang.Number = -1;
    var _cachedBezelCy as Lang.Number = -1;

    // Precision 60-tick chronograph bezel dial (r = 210..221) + faint r=216 track + split 12 o'clock index.
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(0x141D28, Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 216);

        if (_cachedBezelTicks == null || _cachedBezelCx != cx || _cachedBezelCy != cy) {
            var ticks = [] as Lang.Array<Lang.Array<Lang.Number> >;
            for (var i = 1; i < 60; i++) {
                var deg = i * 6;
                var cardinal = (i % 15 == 0);
                var major = (i % 5 == 0);
                var rIn = cardinal ? 210 : (major ? 213 : 216);
                var p1 = polar(cx, cy, rIn, deg);
                var p2 = polar(cx, cy, 221, deg);
                ticks.add([
                    p1[0], p1[1], p2[0], p2[1],
                    cardinal ? 2 : 1,
                    cardinal ? 0x8CA6C0 : (major ? 0x4A6078 : 0x223040)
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

        // Sharp split-chevron 12 o'clock index at bezel rim
        dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[cx - 6, 4], [cx - 1, 4], [cx - 1, 14]]);
        dc.fillPolygon([[cx + 6, 4], [cx + 1, 4], [cx + 1, 14]]);
    }

    // Continuous sub-pixel sweeping plasma seconds comet orbiting at r = 216.
    function drawSmoothSecondsComet(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        secDeg as Lang.Float,
        pal as AuraPalette
    ) as Void {
        var rComet = 216.0f;
        var tailSteps = 18;
        var stepDeg = 1.9f;

        for (var i = tailSteps - 1; i >= 0; i--) {
            var d0 = secDeg - (i + 1).toFloat() * stepDeg;
            var d1 = secDeg - i.toFloat() * stepDeg;
            var p0 = polarF(cx, cy, rComet, d0);
            var p1 = polarF(cx, cy, rComet, d1);
            var frac = 1.0f - (i.toFloat() / tailSteps.toFloat());
            var col = fadeColor(pal.primary, 0.82f * frac * frac);
            var w = 1 + Math.round(2.0f * frac).toNumber();
            dc.setPenWidth(w);
            dc.setColor(col, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }

        var head = polarF(cx, cy, rComet, secDeg);
        dc.setColor(fadeColor(pal.primary, 0.34f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 5.4f);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 3.0f);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(head[0], head[1], 1.4f);
    }

    // Battery-safe procedural live Ki aura: drifting outer rim wisps, rising Goku motes,
    // flickering shoulder sparks, and expanding Ki shockwave + digit arcs on wrist-wake or clock hold.
    function drawLiveKiAura(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        nowMs as Lang.Number,
        surgeRemMs as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var surgeFrac = 0.0f;
        if (surgeRemMs > 0) {
            surgeFrac = surgeRemMs.toFloat() / WarriorConfig.AURA_SURGE_DURATION_MS.toFloat();
            if (surgeFrac > 1.0f) { surgeFrac = 1.0f; }
        }

        // 1. Drifting counter-rotating rim wisps along r = 216
        var driftDeg = -((nowMs.toFloat() * 0.028f));
        dc.setPenWidth(2);
        var wispCol = fadeColor(pal.primary, 0.34f + 0.28f * surgeFrac);
        var wispTipCol = fadeColor(pal.core, 0.55f + 0.35f * surgeFrac);
        for (var k = 0; k < 2; k++) {
            var dBase = driftDeg + (k * 180.0f);
            dc.setColor(wispCol, Gfx.COLOR_TRANSPARENT);
            drawDesignArc(dc, cx, cy, 216, dBase - 7.0f, dBase + 7.0f);
            var wp = polarF(cx, cy, 216.0f, dBase + 7.0f);
            dc.setColor(wispTipCol, Gfx.COLOR_TRANSPARENT);
            dc.fillCircle(wp[0], wp[1], 1.6f);
        }

        // 2. 6 subtle rising Ki energy motes around Goku (y = 248 -> 104)
        var moteOffsets = [-32, -21, -11, 12, 23, 34];
        for (var i = 0; i < 6; i++) {
            var period = 2000 + i * 190;
            var phase = (((nowMs + i * 370) % period).toFloat()) / period.toFloat();
            var my = 248.0f - phase * 144.0f;
            var sway = ((i % 2 == 0) ? 1.0f : -1.0f) * (phase * 4.0f - 2.0f);
            var mx = cx.toFloat() + moteOffsets[i].toFloat() + sway;
            // Smooth triangle fade: 0 at edges -> 1 at midpoint
            var tri = (phase < 0.5f) ? (phase * 2.0f) : ((1.0f - phase) * 2.0f);
            var moteCol = fadeColor((i % 2 == 0) ? pal.core : pal.primary, (0.55f + 0.38f * surgeFrac) * tri);
            dc.setColor(moteCol, Gfx.COLOR_TRANSPARENT);
            dc.fillCircle(mx, my, (i % 2 == 0 ? 1.7f : 1.3f) + 0.6f * surgeFrac);
        }

        // 3. Flickering shoulder lightning wisps near Goku
        var sparkStep = (nowMs / 170) % 4;
        var sxFlip = (sparkStep % 2 == 0) ? 1 : -1;
        var syOff = (sparkStep % 3) * 14;
        dc.setPenWidth(surgeFrac > 0.2f ? 2 : 1);
        dc.setColor(fadeColor(pal.core, 0.45f + 0.45f * surgeFrac), Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 34, 152 + syOff, cx - 43, 144 + syOff - 4 * sxFlip);
        dc.drawLine(cx - 43, 144 + syOff - 4 * sxFlip, cx - 37, 134 + syOff);
        dc.drawLine(cx + 34, 146 + syOff, cx + 43, 138 + syOff + 4 * sxFlip);
        dc.drawLine(cx + 43, 138 + syOff + 4 * sxFlip, cx + 37, 128 + syOff);

        // 4. Ki Power-Up Surge (wrist raise or touch-and-hold on clock)
        if (surgeFrac > 0.0f) {
            var elapsed = WarriorConfig.AURA_SURGE_DURATION_MS - surgeRemMs;
            if (elapsed >= 0 && elapsed < 950) {
                var wt = elapsed.toFloat() / 950.0f;
                var wr = Math.round(34.0f + wt * 172.0f).toNumber();
                dc.setPenWidth(2);
                dc.setColor(fadeColor(pal.primary, (1.0f - wt) * 0.65f), Gfx.COLOR_TRANSPARENT);
                dc.drawCircle(cx, 174, wr);
                dc.setPenWidth(1);
                dc.setColor(fadeColor(pal.core, (1.0f - wt) * 0.85f), Gfx.COLOR_TRANSPARENT);
                dc.drawCircle(cx, 174, wr);
            }

            var boltPhase = (nowMs / 90) % 3;
            var j = (boltPhase - 1) * 5;
            dc.setPenWidth(1);
            dc.setColor(fadeColor(pal.core, surgeFrac * 0.85f), Gfx.COLOR_TRANSPARENT);
            dc.drawLine(cx - 118, 142 + j, cx - 127, 156);
            dc.drawLine(cx - 127, 156, cx - 117, 168 - j);
            dc.drawLine(cx + 118, 138 - j, cx + 128, 154);
            dc.drawLine(cx + 128, 154, cx + 119, 168 + j);
            dc.drawLine(cx - 114, 198 + j, cx - 123, 210);
            dc.drawLine(cx - 123, 210, cx - 115, 222);
            dc.drawLine(cx + 114, 196 - j, cx + 124, 210);
            dc.drawLine(cx + 124, 210, cx + 115, 224);
        }
    }

    // Slim precision segmented curved energy rail on r = 204.
    function drawSlimEnergyRail(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDeg as Lang.Number,
        endDeg as Lang.Number,
        cells as Lang.Number,
        fillRatio as Lang.Float,
        primCol as Lang.Number,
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

            if (i < activeCount) {
                var isLead = (i == activeCount - 1);
                dc.setPenWidth(isLead ? 6 : 4);
                dc.setColor(isLead ? 0xFFFFFF : primCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            } else {
                dc.setPenWidth(4);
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

    // Centered hexagonal Saiyan Royal Crest + subtle 4-Star Dragon Ball accent at (cx, 46).
    function drawSaiyanCrest(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        dc.setPenWidth(1);
        dc.setColor(fadeColor(pal.primary, 0.38f), Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 18, cy, cx - 32, cy);
        dc.drawLine(cx - 32, cy, cx - 38, cy + 4);
        dc.drawLine(cx + 18, cy, cx + 32, cy);
        dc.drawLine(cx + 32, cy, cx + 38, cy + 4);

        var shield = [
            [cx, cy - 15], [cx + 14, cy - 7], [cx + 14, cy + 7],
            [cx, cy + 15], [cx - 14, cy + 7], [cx - 14, cy - 7]
        ];
        dc.setColor(AuraTheme.POD_BG, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(shield);

        drawPolyStroke(dc, shield, 3, fadeColor(pal.primary, 0.25f));
        drawPolyStroke(dc, shield, 2, pal.primary);

        // Saiyan Royal Crest inside hex
        dc.setPenWidth(2);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 7, cy - 2, cx - 5, cy + 3);
        dc.drawLine(cx - 5, cy + 3, cx, cy + 7);
        dc.drawLine(cx, cy + 7, cx + 5, cy + 3);
        dc.drawLine(cx + 5, cy + 3, cx + 7, cy - 2);
        dc.fillPolygon([[cx, cy - 7], [cx + 2, cy + 1], [cx, cy + 6], [cx - 2, cy + 1]]);

        // Subtle 4-Star Dragon Ball pip on upper-right crest edge
        var dbX = cx + 12;
        var dbY = cy - 10;
        dc.setColor(AuraTheme.AMBER, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(dbX, dbY, 4);
        dc.setColor(0xB80D24, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(dbX - 1, dbY - 1, 1, 1);
        dc.fillRectangle(dbX + 1, dbY - 1, 1, 1);
        dc.fillRectangle(dbX - 1, dbY + 1, 1, 1);
        dc.fillRectangle(dbX + 1, dbY + 1, 1, 1);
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
