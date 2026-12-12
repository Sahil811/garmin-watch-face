using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Lightweight vector sparkline renderer for 2-4h Stress or HR biofeedback.
// Handles -1 gaps cleanly and uses 2-pass glow + slim vertical halo columns
// to stay well under AMOLED memory & battery budgets.
module SparklineRenderer {
    function drawSparkline(
        dc as Gfx.Dc,
        samples as Lang.Array<Lang.Number>,
        x as Lang.Number,
        y as Lang.Number,
        w as Lang.Number,
        h as Lang.Number,
        pal as AuraPalette
    ) as Void {
        // Subtle structural baseline & midline
        dc.setPenWidth(1);
        dc.setColor(0x16212C, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(x, y + h, x + w, y + h);
        dc.drawLine(x, y + h / 2, x + w, y + h / 2);

        var n = samples.size();
        if (n < 2) {
            return;
        }

        var xs = new Lang.Array<Lang.Number>[n];
        var ys = new Lang.Array<Lang.Number>[n];
        var validCount = 0;
        for (var i = 0; i < n; i++) {
            var v = samples[i];
            if (v < 0) {
                xs[i] = -1;
                ys[i] = -1;
                continue;
            }
            if (v > 100) { v = 100; }
            var px = x + Math.round((i.toFloat() * w.toFloat()) / (n - 1).toFloat()).toNumber();
            var py = y + h - 1 - Math.round((v.toFloat() / 100.0) * (h - 2).toFloat()).toNumber();
            if (py < y) { py = y; }
            xs[i] = px;
            ys[i] = py;
            validCount += 1;
        }

        if (validCount < 2) {
            return;
        }

        for (var j = 0; j < n; j++) {
            if (xs[j] >= 0 && ys[j] < y + h - 2) {
                dc.setPenWidth(2);
                dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(xs[j], ys[j] + 1, xs[j], y + h - 1);
            }
        }

        // Pass 1: halo trace
        drawTrace(dc, xs, ys, 4, pal.halo);
        // Pass 2: primary neon trace
        drawTrace(dc, xs, ys, 2, pal.primary);
        // Pass 3: razor hot core
        drawTrace(dc, xs, ys, 1, pal.core);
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
