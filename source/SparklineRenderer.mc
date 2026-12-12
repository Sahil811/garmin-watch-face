using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// MK.IV Bio-Wave Oscilloscope renderer for 2h Stress or HR biofeedback.
// Renders on an open obsidian sensor bay framed by fine corner brackets with a
// dot-matrix grid, equalizer halo columns, 2-pass glowing trace + live head bead,
// and an intentional standby ECG pulse ('SYNC') when SensorHistory has < 2 samples.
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
        dc.setColor(0x050B11, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(x, y, w, h);
        HudPrimitives.drawScopeBrackets(dc, x, y, w, h, 7, 0x1E3144);

        // Subtle tactical dot-matrix reference grid
        dc.setColor(0x182838, Gfx.COLOR_TRANSPARENT);
        for (var gx = x + 10; gx < x + w - 8; gx += 12) {
            dc.fillRectangle(gx, y + 24, 2, 1);
            dc.fillRectangle(gx, y + 39, 2, 1);
        }

        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x + 6, y + 2, tinyFont, title, Gfx.TEXT_JUSTIFY_LEFT);

        var gx0 = x + 6;
        var gw = w - 12;
        var gy0 = y + 17;
        var gh = h - 22;

        var n = samples.size();
        var xs = new Lang.Array<Lang.Number>[n];
        var ys = new Lang.Array<Lang.Number>[n];
        var validCount = 0;
        var lastVal = -1;

        for (var i = 0; i < n; i++) {
            var v = samples[i];
            if (v < 0) {
                xs[i] = -1;
                ys[i] = -1;
                continue;
            }
            if (v > 100) { v = 100; }
            var px = gx0 + Math.round((i.toFloat() * gw.toFloat()) / (n > 1 ? (n - 1).toFloat() : 1.0)).toNumber();
            var py = gy0 + gh - 1 - Math.round((v.toFloat() / 100.0) * (gh - 3).toFloat()).toNumber();
            if (py < gy0) { py = gy0; }
            xs[i] = px;
            ys[i] = py;
            validCount += 1;
            lastVal = v;
        }

        if (validCount < 2) {
            var midY = y + 35;
            dc.setPenWidth(1);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            var pulsePts = [
                [x + 8, midY], [x + 46, midY],
                [x + 52, midY - 9], [x + 58, midY + 7],
                [x + 64, midY - 3], [x + 69, midY],
                [x + w - 8, midY]
            ];
            for (var p = 0; p < pulsePts.size() - 1; p++) {
                dc.drawLine(pulsePts[p][0], pulsePts[p][1], pulsePts[p + 1][0], pulsePts[p + 1][1]);
            }
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + w - 6, y + 2, tinyFont, "SYNC", Gfx.TEXT_JUSTIFY_RIGHT);
            return;
        }

        var topVal = liveOverride != null ? liveOverride : lastVal;
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x + w - 6, y + 2, tinyFont, topVal.format("%d"), Gfx.TEXT_JUSTIFY_RIGHT);

        // Glowing vertical plasma equalizer columns every 2nd sample
        for (var j = 0; j < n; j += 2) {
            if (xs[j] >= 0 && ys[j] < gy0 + gh - 1) {
                dc.setPenWidth(2);
                dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(xs[j], ys[j] + 1, xs[j], gy0 + gh);
            }
        }

        drawTrace(dc, xs, ys, 4, pal.halo);
        drawTrace(dc, xs, ys, 2, pal.primary);

        // Glowing terminal head bead
        for (var k = n - 1; k >= 0; k--) {
            if (xs[k] >= 0) {
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.fillCircle(xs[k], ys[k], 3);
                dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
                dc.fillCircle(xs[k], ys[k], 1);
                break;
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
        var prevX = -1;
        var prevY = -1;
        for (var i = 0; i < xs.size(); i++) {
            if (xs[i] < 0) {
                prevX = -1;
                prevY = -1;
                continue;
            }
            if (prevX >= 0) {
                dc.drawLine(prevX, prevY, xs[i], ys[i]);
            }
            prevX = xs[i];
            prevY = ys[i];
        }
    }
}
