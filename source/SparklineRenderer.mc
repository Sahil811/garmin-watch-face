using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// MK.IX Dual-Aura Bio-Wave Sparkline renderer for 2h Stress or HR biofeedback.
// Renders gold-to-cyan gradient curve over an RGB-faded area wash with crisp shadowed labels
// so values remain legible over the Goku backdrop.
module SparklineRenderer {
    function drawBioScope(
        dc as Gfx.Dc,
        samples as Lang.Array<Lang.Number>,
        x as Lang.Number,
        y as Lang.Number,
        w as Lang.Number,
        h as Lang.Number,
        title as Lang.String,
        liveOverride as Lang.Number?,
        pal as AuraPalette,
        tinyFont
    ) as Void {
        // Dark halo shadow + warm gold title for readability over lower artwork
        dc.setColor(0x000000, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x + 1, y + 1, tinyFont, title, Gfx.TEXT_JUSTIFY_LEFT);
        dc.setColor(AuraTheme.GOLD_TEXT, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x, y, tinyFont, title, Gfx.TEXT_JUSTIFY_LEFT);

        var gx0 = x;
        var gw = w;
        var gy0 = y + 18;
        var gh = h - 18;
        var baseLineY = gy0 + gh;

        // Subtle dotted baseline across the bottom of the bio-wave
        dc.setColor(AuraTheme.GRID, Gfx.COLOR_TRANSPARENT);
        for (var dx = gx0; dx <= gx0 + gw; dx += 8) {
            dc.fillRectangle(dx, baseLineY, 2, 1);
        }

        var n = samples.size();
        var validX = [] as Lang.Array<Lang.Number>;
        var validY = [] as Lang.Array<Lang.Number>;
        var lastVal = -1;

        for (var i = 0; i < n; i++) {
            var v = samples[i];
            if (v < 0) {
                continue;
            }
            if (v > 100) { v = 100; }
            var px = gx0 + Math.round((i.toFloat() * gw.toFloat()) / (n > 1 ? (n - 1).toFloat() : 1.0f)).toNumber();
            var py = gy0 + gh - 2 - Math.round((v.toFloat() / 100.0f) * (gh - 4).toFloat()).toNumber();
            if (py < gy0) { py = gy0; }
            validX.add(px);
            validY.add(py);
            lastVal = v;
        }

        var count = validX.size();
        var spanX = count >= 2 ? (validX[count - 1] - validX[0]) : 0;

        if (count < 3 || spanX < 14) {
            dc.setColor(0x000000, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + w + 1, y + 1, tinyFont, "SYNC", Gfx.TEXT_JUSTIFY_RIGHT);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + w, y, tinyFont, "SYNC", Gfx.TEXT_JUSTIFY_RIGHT);

            var midY = gy0 + gh / 2;
            dc.setPenWidth(1);
            dc.setColor(HudPrimitives.fadeColor(pal.primary, 0.50f), Gfx.COLOR_TRANSPARENT);
            for (var sx = gx0; sx < gx0 + gw; sx += 7) {
                var ex = sx + 3;
                if (ex > gx0 + gw) { ex = gx0 + gw; }
                dc.drawLine(sx, midY, ex, midY);
            }
            return;
        }

        var topVal = liveOverride != null ? liveOverride : lastVal;
        var valStr = topVal.format("%d");
        dc.setColor(0x000000, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x + w + 1, y + 1, tinyFont, valStr, Gfx.TEXT_JUSTIFY_RIGHT);
        dc.setColor(AuraTheme.GOLD_TEXT, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x + w, y, tinyFont, valStr, Gfx.TEXT_JUSTIFY_RIGHT);

        // Dual-aura RGB-faded vertical gradient wash beneath the bio-wave
        drawGradientArea(dc, validX, validY, gx0, gw, baseLineY, pal);

        // 2-pass gold-to-cyan luminous curve
        drawGradientTrace(dc, validX, validY, gx0, gw, 4, pal, true);
        drawGradientTrace(dc, validX, validY, gx0, gw, 2, pal, false);

        // Bright core terminal bead at the latest valid point
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(validX[count - 1], validY[count - 1], 2);
    }

    function drawGradientArea(
        dc as Gfx.Dc,
        xs as Lang.Array<Lang.Number>,
        ys as Lang.Array<Lang.Number>,
        gx0 as Lang.Number,
        gw as Lang.Number,
        baseLineY as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var colors = [AuraTheme.AMBER, AuraTheme.TREND_UP, pal.primary];
        var stops = [0.0f, 0.55f, 1.0f];

        for (var i = 1; i < xs.size(); i++) {
            var x0 = xs[i - 1];
            var y0 = ys[i - 1];
            var x1 = xs[i];
            var y1 = ys[i];
            var spanX = x1 - x0;
            if (spanX <= 0) { continue; }

            for (var dx = 0; dx < spanX; dx += 2) {
                var t = dx.toFloat() / spanX.toFloat();
                var yTop = Math.round(y0.toFloat() + (y1 - y0).toFloat() * t).toNumber();
                var colH = baseLineY - yTop;
                if (colH <= 1) { continue; }
                var px = x0 + dx;
                var u = (gw > 0) ? ((px - gx0).toFloat() / gw.toFloat()) : 0.0f;
                var baseCol = HudPrimitives.sampleRamp(colors, stops, u);

                var h1 = colH / 3;
                var h2 = (colH * 2) / 3;
                var wBar = (dx + 2 <= spanX) ? 2 : 1;
                if (h1 > 0) {
                    dc.setColor(HudPrimitives.fadeColor(baseCol, 0.30f), Gfx.COLOR_TRANSPARENT);
                    dc.fillRectangle(px, yTop, wBar, h1);
                }
                if (h2 > h1) {
                    dc.setColor(HudPrimitives.fadeColor(baseCol, 0.16f), Gfx.COLOR_TRANSPARENT);
                    dc.fillRectangle(px, yTop + h1, wBar, h2 - h1);
                }
                if (colH > h2) {
                    dc.setColor(HudPrimitives.fadeColor(baseCol, 0.06f), Gfx.COLOR_TRANSPARENT);
                    dc.fillRectangle(px, yTop + h2, wBar, colH - h2);
                }
            }
        }
    }

    function drawGradientTrace(
        dc as Gfx.Dc,
        xs as Lang.Array<Lang.Number>,
        ys as Lang.Array<Lang.Number>,
        gx0 as Lang.Number,
        gw as Lang.Number,
        penW as Lang.Number,
        pal as AuraPalette,
        isHalo as Lang.Boolean
    ) as Void {
        var colors = [AuraTheme.AMBER, AuraTheme.TREND_UP, pal.primary];
        var stops = [0.0f, 0.55f, 1.0f];
        dc.setPenWidth(penW);
        for (var i = 1; i < xs.size(); i++) {
            var midX = (xs[i - 1] + xs[i]).toFloat() * 0.5f;
            var u = (gw > 0) ? ((midX - gx0.toFloat()) / gw.toFloat()) : 0.0f;
            var c = HudPrimitives.sampleRamp(colors, stops, u);
            dc.setColor(isHalo ? HudPrimitives.fadeColor(c, 0.28f) : c, Gfx.COLOR_TRANSPARENT);
            dc.drawLine(xs[i - 1], ys[i - 1], xs[i], ys[i]);
        }
    }
}
