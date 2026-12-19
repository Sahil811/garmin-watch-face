using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// MK.X Clean OLED Bio-Wave Sparkline renderer for 2h Stress or HR biofeedback.
// Renders on pure 0x000000 OLED black beneath the Goku bust with single-hue discipline.
module SparklineRenderer {
    function drawBioScope(
        dc as Gfx.Dc,
        samples as Lang.Array<Lang.Number>,
        x as Lang.Number,
        y as Lang.Number,
        w as Lang.Number,
        h as Lang.Number,
        title as Lang.String,
        topReadoutOverride as Lang.Number?,
        fallbackToLastSample as Lang.Boolean,
        pal as AuraPalette,
        tinyFont
    ) as Void {
        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x, y, tinyFont, title, Gfx.TEXT_JUSTIFY_LEFT);

        var gx0 = x;
        var gw = w;
        var gy0 = y + 18;
        var gh = h - 18;
        var baseLineY = gy0 + gh;

        // Subtle 50% dotted reference line and baseline across the bio-wave
        var midRefY = gy0 + gh / 2;
        dc.setColor(0x1C2836, Gfx.COLOR_TRANSPARENT);
        for (var rx = gx0; rx <= gx0 + gw; rx += 10) {
            dc.fillRectangle(rx, midRefY, 1, 1);
        }
        dc.setColor(0x253547, Gfx.COLOR_TRANSPARENT);
        for (var dx = gx0; dx <= gx0 + gw; dx += 6) {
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
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + w, y, tinyFont, "SYNC", Gfx.TEXT_JUSTIFY_RIGHT);

            var midY = gy0 + gh / 2;
            dc.setPenWidth(1);
            dc.setColor(HudPrimitives.fadeColor(pal.primary, 0.45f), Gfx.COLOR_TRANSPARENT);
            for (var sx = gx0; sx < gx0 + gw; sx += 7) {
                var ex = sx + 3;
                if (ex > gx0 + gw) { ex = gx0 + gw; }
                dc.drawLine(sx, midY, ex, midY);
            }
            return;
        }

        // Normalized sparkline samples are 0..100; only show the last sample as a
        // numeric readout when the scope is in its native units (e.g. Stress).
        // For HR scope, show live bpm or "--" rather than a misleading 0..100 value.
        var topVal = -1;
        if (topReadoutOverride != null && topReadoutOverride > 0) {
            topVal = topReadoutOverride;
        } else if (fallbackToLastSample) {
            topVal = lastVal;
        }
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        var topStr = topVal >= 0 ? topVal.format("%d") : "--";
        dc.drawText(x + w, y, tinyFont, topStr, Gfx.TEXT_JUSTIFY_RIGHT);

        // Smooth 6-band vertical gradient wash beneath the bio-wave
        drawGradientArea(dc, validX, validY, baseLineY, pal);

        // 3-pass luminous curve
        drawTrace(dc, validX, validY, 5, HudPrimitives.fadeColor(pal.primary, 0.18f));
        drawTrace(dc, validX, validY, 3, HudPrimitives.fadeColor(pal.primary, 0.45f));
        drawTrace(dc, validX, validY, 2, pal.primary);

        // Bloomed core terminal bead at the latest valid point
        var termX = validX[count - 1];
        var termY = validY[count - 1];
        dc.setColor(HudPrimitives.fadeColor(pal.primary, 0.35f), Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(termX, termY, 4);
        dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(termX, termY, 2);
    }

    function drawGradientArea(
        dc as Gfx.Dc,
        xs as Lang.Array<Lang.Number>,
        ys as Lang.Array<Lang.Number>,
        baseLineY as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var alphas = [0.34f, 0.26f, 0.19f, 0.13f, 0.08f, 0.03f];
        var bandCount = alphas.size();
        var bandCols = new Lang.Array<Lang.Number>[bandCount];
        for (var c = 0; c < bandCount; c++) {
            bandCols[c] = HudPrimitives.fadeColor(pal.primary, alphas[c]);
        }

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
                var wBar = (dx + 2 <= spanX) ? 2 : 1;
                for (var bi = 0; bi < bandCount; bi++) {
                    var by0 = yTop + (colH * bi) / bandCount;
                    var by1 = yTop + (colH * (bi + 1)) / bandCount;
                    if (by1 > by0) {
                        dc.setColor(bandCols[bi], Gfx.COLOR_TRANSPARENT);
                        dc.fillRectangle(px, by0, wBar, by1 - by0);
                    }
                }
            }
        }
    }

    function drawTrace(
        dc as Gfx.Dc,
        xs as Lang.Array<Lang.Number>,
        ys as Lang.Array<Lang.Number>,
        penW as Lang.Number,
        col as Lang.Number
    ) as Void {
        dc.setPenWidth(penW);
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        for (var i = 1; i < xs.size(); i++) {
            dc.drawLine(xs[i - 1], ys[i - 1], xs[i], ys[i]);
        }
    }
}
