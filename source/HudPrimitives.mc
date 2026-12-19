using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry, OLED bezel, and Yutaka Nakamura sakuga burst primitives for 454x454 fr970.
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

    // Precision 60-tick chronograph bezel + crisp vector rim glow at r = 218 + split 12 o'clock index.
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        dc.setPenWidth(4);
        dc.setColor(fadeColor(accentCol, 0.16f), Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 218);

        dc.setPenWidth(1);
        dc.setColor(fadeColor(accentCol, 0.42f), Gfx.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, 218);

        if (_cachedBezelTicks == null || _cachedBezelCx != cx || _cachedBezelCy != cy) {
            var ticks = [] as Lang.Array<Lang.Array<Lang.Number> >;
            for (var i = 1; i < 60; i++) {
                var deg = i * 6;
                var cardinal = (i % 15 == 0);
                var major = (i % 5 == 0);
                var rIn = cardinal ? 212 : (major ? 215 : 218);
                var p1 = polar(cx, cy, rIn, deg);
                var p2 = polar(cx, cy, 223, deg);
                ticks.add([
                    p1[0], p1[1], p2[0], p2[1],
                    cardinal ? 2 : 1,
                    cardinal ? 0x7A94AE : (major ? 0x3B5066 : 0x1B2633)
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

        // Four diagonal faceted indices at 45/135/225/315 degrees (2-pass bloom)
        for (var q = 0; q < 4; q++) {
            var idx = polar(cx, cy, 220, 45 + q * 90);
            dc.setColor(fadeColor(accentCol, 0.26f), Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([
                [idx[0], idx[1] - 4], [idx[0] + 4, idx[1]],
                [idx[0], idx[1] + 4], [idx[0] - 4, idx[1]]
            ]);
            dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([
                [idx[0], idx[1] - 2], [idx[0] + 2, idx[1]],
                [idx[0], idx[1] + 2], [idx[0] - 2, idx[1]]
            ]);
        }

        // Sharp split-chevron 12 o'clock index at bezel rim
        dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[cx - 6, 4], [cx - 1, 4], [cx - 1, 14]]);
        dc.fillPolygon([[cx + 6, 4], [cx + 1, 4], [cx + 1, 14]]);
    }

    // Continuous sub-pixel sweeping plasma seconds comet orbiting at r = 218.
    function drawSmoothSecondsComet(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        secDeg as Lang.Float,
        pal as AuraPalette
    ) as Void {
        var rComet = 218.0f;
        var tailSteps = 18;
        var stepDeg = 1.9f;
        // Inline polar math avoids per-segment array allocations on this 12.5 FPS hot path.
        var degToRad = (Math.PI / 180.0f) as Lang.Float;
        var cxF = cx.toFloat();
        var cyF = cy.toFloat();

        for (var i = tailSteps - 1; i >= 0; i--) {
            var d1 = secDeg - i.toFloat() * stepDeg;
            var d0 = d1 - stepDeg;
            var rad0 = (d0 - 90.0f) * degToRad;
            var rad1 = (d1 - 90.0f) * degToRad;
            var x0 = cxF + rComet * Math.cos(rad0);
            var y0 = cyF + rComet * Math.sin(rad0);
            var x1 = cxF + rComet * Math.cos(rad1);
            var y1 = cyF + rComet * Math.sin(rad1);
            var frac = 1.0f - (i.toFloat() / tailSteps.toFloat());
            var col = fadeColor(pal.primary, 0.85f * frac * frac);
            var w = 1 + Math.round(2.5f * frac).toNumber();
            dc.setPenWidth(w);
            dc.setColor(col, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(x0, y0, x1, y1);
        }

        var radHead = (secDeg - 90.0f) * degToRad;
        var hx = cxF + rComet * Math.cos(radHead);
        var hy = cyF + rComet * Math.sin(radHead);
        dc.setColor(fadeColor(pal.primary, 0.36f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hy, 5.6f);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hy, 3.2f);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(hx, hy, 1.5f);
    }

    // Faceted Yutaka Nakamura "Yutapon" parallelogram/diamond energy shard with white specular core.
    function drawYutaponShard(
        dc as Gfx.Dc,
        cx as Lang.Float,
        cy as Lang.Float,
        sz as Lang.Float,
        rotDeg as Lang.Float,
        primCol as Lang.Number,
        coreCol as Lang.Number,
        alpha as Lang.Float
    ) as Void {
        if (alpha <= 0.03f || sz <= 0.8f) {
            return;
        }
        var ox = [0, 0, 0, 0] as Lang.Array<Lang.Number>;
        var oy = [0, 0, 0, 0] as Lang.Array<Lang.Number>;
        var ix = [0, 0, 0, 0] as Lang.Array<Lang.Number>;
        var iy = [0, 0, 0, 0] as Lang.Array<Lang.Number>;
        for (var k = 0; k < 4; k++) {
            var aDeg = rotDeg + (k * 90.0f) + ((k % 2 == 0) ? 16.0f : -16.0f);
            var rad = (aDeg * Math.PI) / 180.0f;
            var rk = sz * ((k % 2 == 0) ? 1.18f : 0.76f);
            var dx = rk * Math.cos(rad);
            var dy = rk * Math.sin(rad);
            ox[k] = Math.round(cx + dx).toNumber();
            oy[k] = Math.round(cy + dy).toNumber();
            ix[k] = Math.round(cx + dx * 0.44f).toNumber();
            iy[k] = Math.round(cy + dy * 0.44f).toNumber();
        }

        dc.setColor(fadeColor(primCol, 0.90f * alpha), Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[ox[0], oy[0]], [ox[1], oy[1]], [ox[2], oy[2]], [ox[3], oy[3]]]);
        drawPolyStroke(dc, [[ox[0], oy[0]], [ox[1], oy[1]], [ox[2], oy[2]], [ox[3], oy[3]]], 1, fadeColor(coreCol, 0.95f * alpha));
        dc.setColor(fadeColor(0xFFFFFF, 0.95f * alpha), Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[ix[0], iy[0]], [ix[1], iy[1]], [ix[2], iy[2]], [ix[3], iy[3]]]);
    }

    // Battery-safe Yutaka Nakamura sakuga burst (runs ONLY during 2.2s wrist wake or clock hold):
    //   1. Brief impact flash on outer r=218 rim & expanding hexagonal crest echo pulse
    //   2. 4 counter-rotating bloomed kinetic slash arcs along r=218 with white core tips
    //   3. Sleek outer-flank kinetic speed tapers strictly inside pure-black pockets (clear of HH:MM)
    //   4. 4 rotating Yutapon diamond shards launching cleanly inside outer pockets (zero sparkline overlap)
    function drawNakamuraSakugaSurge(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        nowMs as Lang.Number,
        surgeRemMs as Lang.Number,
        pal as AuraPalette
    ) as Void {
        if (surgeRemMs <= 0) {
            return;
        }
        var dur = WarriorConfig.AURA_SURGE_DURATION_MS.toFloat();
        if (dur <= 1.0f) { return; }
        var t = 1.0f - (surgeRemMs.toFloat() / dur);
        if (t < 0.0f) { t = 0.0f; }
        if (t > 1.0f) { t = 1.0f; }

        var inv = 1.0f - t;
        var ease = 1.0f - (inv * inv * inv);
        var fade = inv;

        // 1. Impact frame flash (0..200ms) on outer bezel + Saiyan crest rim
        if (t < 0.09f) {
            var flash = 1.0f - (t / 0.09f);
            dc.setPenWidth(3);
            dc.setColor(fadeColor(0xFFFFFF, 0.55f * flash), Gfx.COLOR_TRANSPARENT);
            dc.drawCircle(cx, cy, 218);

            var crestRim = [
                [cx, 28], [cx + 18, 37], [cx + 18, 55],
                [cx, 64], [cx - 18, 55], [cx - 18, 37]
            ];
            drawPolyStroke(dc, crestRim, 2, fadeColor(0xFFFFFF, 0.85f * flash));
        }

        // Expanding hexagonal crest echo pulse
        var ex = 1.0f + ease * 0.42f;
        var exW = Math.round(18.0f * ex).toNumber();
        var exH1 = Math.round(9.0f * ex).toNumber();
        var exH2 = Math.round(18.0f * ex).toNumber();
        var echoRing = [
            [cx, 46 - exH2], [cx + exW, 46 - exH1], [cx + exW, 46 + exH1],
            [cx, 46 + exH2], [cx - exW, 46 + exH1], [cx - exW, 46 - exH1]
        ];
        drawPolyStroke(dc, echoRing, 1, fadeColor(pal.primary, 0.55f * fade));

        // 2. 4 counter-rotating bloomed kinetic slash arcs on r = 218
        var slashHalo = fadeColor(pal.primary, 0.30f * fade);
        var slashCol = fadeColor(pal.primary, 0.90f * fade);
        var slashTip = fadeColor(0xFFFFFF, 0.95f * fade);
        for (var b = 0; b < 4; b++) {
            var base = 45.0f + b.toFloat() * 90.0f;
            var dir = (b % 2 == 0) ? 1.0f : -1.0f;
            var a0 = base + dir * ease * 72.0f;
            dc.setPenWidth(7);
            dc.setColor(slashHalo, Gfx.COLOR_TRANSPARENT);
            drawDesignArc(dc, cx, cy, 218, a0 - 15.0f, a0 + 15.0f);
            dc.setPenWidth(3);
            dc.setColor(slashCol, Gfx.COLOR_TRANSPARENT);
            drawDesignArc(dc, cx, cy, 218, a0 - 13.0f, a0 + 13.0f);
            dc.setPenWidth(2);
            dc.setColor(slashTip, Gfx.COLOR_TRANSPARENT);
            drawDesignArc(dc, cx, cy, 218, a0 - 3.0f, a0 + 13.0f);
        }

        // 3. Sleek outer-flank kinetic speed tapers (strictly in pure black pockets, zero zigzags)
        var travel = Math.round(ease * 8.0f).toNumber();
        var speedCol = fadeColor(pal.primary, 0.82f * fade);
        var coreCol = fadeColor(0xFFFFFF, 0.95f * fade);

        var slashY = [152, 177, 202];
        var slashDy = [-9, 0, 9];
        var slashLen = [20, 26, 20];
        var slashW = [2, 3, 2];

        for (var s = 0; s < 2; s++) {
            var side = (s == 0) ? -1 : 1;
            for (var k = 0; k < 3; k++) {
                var xIn = cx + side * (150 + travel);
                var xOut = xIn + side * slashLen[k];
                var y0 = slashY[k];
                var dy = slashDy[k];
                dc.setPenWidth(slashW[k]);
                dc.setColor(speedCol, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(xIn, y0, xOut, y0 + dy);
                dc.setPenWidth(1);
                dc.setColor(coreCol, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(xIn + side * ((slashLen[k] * 9) / 20), y0 + (dy * 9) / 20, xOut, y0 + dy);
            }
        }

        // 4. 4 rotating Yutapon diamond shards in clean open outer black pockets
        var sxBase = [60.0f, 60.0f, 394.0f, 394.0f];
        var sxVel  = [-10.0f, -10.0f, 10.0f, 10.0f];
        var syBase = [140.0f, 216.0f, 140.0f, 216.0f];
        var syVel  = [-10.0f, 10.0f, -10.0f, 10.0f];
        var sSize  = [5.4f, 4.8f, 5.4f, 4.8f];
        var sRot0  = [24.0f, -28.0f, -24.0f, 28.0f];
        var sRotV  = [72.0f, 56.0f, -72.0f, -56.0f];

        var szScale = 0.65f + 0.35f * fade;
        for (var j = 0; j < 4; j++) {
            drawYutaponShard(
                dc,
                sxBase[j] + ease * sxVel[j],
                syBase[j] + ease * syVel[j],
                sSize[j] * szScale,
                sRot0[j] + t * sRotV[j],
                pal.primary,
                pal.core,
                fade
            );
        }
    }

    // 3-pass bloomed segmented curved energy rail on r = 197 with machined hairline end-cap ticks.
    function drawCurvedEnergyRail(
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
        fullGlow as Lang.Boolean,
        midNotch as Lang.Boolean
    ) as Void {
        var clamped = fillRatio;
        if (clamped < 0.0f) { clamped = 0.0f; }
        if (clamped > 1.0f) { clamped = 1.0f; }
        var activeCount = Math.round(clamped * cells.toFloat()).toNumber();
        if (clamped > 0.0f && activeCount == 0) { activeCount = 1; }
        if (activeCount > cells) { activeCount = cells; }

        var span = (endDeg - startDeg).toFloat();
        if (span < 0.0f) { span = -span; }
        var gap = 1.6f;
        var segSpan = (span - gap * (cells - 1).toFloat()) / cells.toFloat();

        // Machined hairline end-cap ticks bracketing the rail cleanly
        var dirSign = cw ? 1.0f : -1.0f;
        var eStart = startDeg.toFloat() - 1.4f * dirSign;
        var eEnd = endDeg.toFloat() + 1.4f * dirSign;
        dc.setPenWidth(1);
        dc.setColor(0x2D3E52, Gfx.COLOR_TRANSPARENT);
        var s1 = polarF(cx, cy, (r - 4).toFloat(), eStart);
        var s2 = polarF(cx, cy, (r + 4).toFloat(), eStart);
        dc.drawLine(s1[0], s1[1], s2[0], s2[1]);
        var t1 = polarF(cx, cy, (r - 4).toFloat(), eEnd);
        var t2 = polarF(cx, cy, (r + 4).toFloat(), eEnd);
        dc.drawLine(t1[0], t1[1], t2[0], t2[1]);

        var haloCol = fadeColor(primCol, fullGlow ? 0.30f : 0.22f);
        var coreCol = lerpColor(primCol, 0xFFFFFF, fullGlow ? 0.72f : 0.45f);
        var trackCol = 0x151F2B;

        for (var i = 0; i < cells; i++) {
            var a0 = cw
                ? (startDeg.toFloat() + i.toFloat() * (segSpan + gap))
                : (startDeg.toFloat() - i.toFloat() * (segSpan + gap));
            var a1 = cw ? (a0 + segSpan) : (a0 - segSpan);

            if (i < activeCount) {
                var isLead = (i == activeCount - 1);
                dc.setPenWidth(9);
                dc.setColor(haloCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);

                dc.setPenWidth(isLead ? 6 : 5);
                dc.setColor(primCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);

                dc.setPenWidth(isLead ? 3 : (fullGlow ? 2 : 1));
                dc.setColor(isLead ? 0xFFFFFF : coreCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            } else {
                dc.setPenWidth(4);
                dc.setColor(trackCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            }
        }

        if (midNotch) {
            var midDeg = (startDeg.toFloat() + endDeg.toFloat()) / 2.0f;
            var n1 = polarF(cx, cy, (r - 5).toFloat(), midDeg);
            var n2 = polarF(cx, cy, (r + 5).toFloat(), midDeg);
            dc.setPenWidth(2);
            dc.setColor(AuraTheme.BG, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(n1[0], n1[1], n2[0], n2[1]);
        }
    }

    // Centered symmetric hexagonal Saiyan Crest (+/-18px, +/-18px) + cutout-ringed 4-Star Dragon Ball pip.
    function drawSaiyanCrest(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        // Symmetric shortened wing lines stop cleanly with 5px air before Lv and Battery
        dc.setPenWidth(1);
        dc.setColor(fadeColor(pal.primary, 0.45f), Gfx.COLOR_TRANSPARENT);
        dc.drawLine(cx - 20, cy, cx - 30, cy);
        dc.drawLine(cx - 30, cy, cx - 34, cy + 4);
        dc.drawLine(cx + 20, cy, cx + 30, cy);
        dc.drawLine(cx + 30, cy, cx + 34, cy + 4);
        dc.setColor(fadeColor(pal.primary, 0.70f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(cx - 34, cy + 4, 1);
        dc.fillCircle(cx + 34, cy + 4, 1);

        var shield = [
            [cx, cy - 18], [cx + 18, cy - 9], [cx + 18, cy + 9],
            [cx, cy + 18], [cx - 18, cy + 9], [cx - 18, cy - 9]
        ];
        dc.setColor(AuraTheme.POD_BG, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(shield);

        drawPolyStroke(dc, shield, 5, fadeColor(pal.primary, 0.24f));
        drawPolyStroke(dc, shield, 2, pal.primary);

        var inner = [
            [cx, cy - 15], [cx + 15, cy - 7], [cx + 15, cy + 7],
            [cx, cy + 15], [cx - 15, cy + 7], [cx - 15, cy - 7]
        ];
        drawPolyStroke(dc, inner, 1, fadeColor(pal.core, 0.18f));

        // 4-Star Dragon Ball pip with pure-black cutout ring so it pops sharply even on gold borders
        var dbX = cx + 15;
        var dbY = cy - 11;
        dc.setColor(AuraTheme.BG, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(dbX, dbY, 5);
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

    // Sleek tapered vector heart icon centered at (cx, cy).
    function drawHeartIcon(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, col as Lang.Number) as Void {
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx, cy + 6],
            [cx - 3, cy + 3],
            [cx - 5, cy],
            [cx - 6, cy - 2],
            [cx - 5, cy - 4],
            [cx - 3, cy - 5],
            [cx - 1, cy - 4],
            [cx, cy - 2],
            [cx + 1, cy - 4],
            [cx + 3, cy - 5],
            [cx + 5, cy - 4],
            [cx + 6, cy - 2],
            [cx + 5, cy],
            [cx + 3, cy + 3]
        ]);
    }
}
