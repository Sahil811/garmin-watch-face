using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;

// Pure vector geometry & 3-pass fake neon bloom primitives for 454x454 AMOLED.
// Avoids dc.drawRectangle() in favor of 45-degree chamfered glass panels,
// thick beveled armor arcs, and layered bloom strokes on pure 0x000000 black.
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

    // 3-pass fake neon bloom arc: Halo (11px) -> Mid (6px) -> Core (2px).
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
        dc.setPenWidth(11);
        dc.setColor(haloCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);

        dc.setPenWidth(6);
        dc.setColor(primaryCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);

        dc.setPenWidth(2);
        dc.setColor(coreCol, Gfx.COLOR_TRANSPARENT);
        drawDesignArc(dc, cx, cy, r, startDesign, endDesign);
    }

    // 3-pass neon bloom over an open or closed polyline of [x, y] pairs.
    function drawGlowPoly(
        dc as Gfx.Dc,
        pts as Lang.Array<Lang.Array<Lang.Number> >,
        closed as Lang.Boolean,
        haloCol as Lang.Number,
        primaryCol as Lang.Number,
        coreCol as Lang.Number
    ) as Void {
        var passes = [
            [7, haloCol],
            [3, primaryCol],
            [1, coreCol]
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

    // Precision 60-tick chronograph bezel dial (r = 217..223) with luminous 12-o'clock anchor.
    function drawBezelDial(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, accentCol as Lang.Number) as Void {
        for (var i = 0; i < 60; i++) {
            var deg = i * 6;
            var major = (i % 5 == 0);
            var p1 = polar(cx, cy, major ? 215 : 218, deg);
            var p2 = polar(cx, cy, 223, deg);
            dc.setPenWidth(major ? 2 : 1);
            dc.setColor(i == 0 ? accentCol : (major ? 0x30455A : 0x182430), Gfx.COLOR_TRANSPARENT);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }
    }

    // Sculpted segmented armor-cell bezel gauge.
    function drawSegmentedPowerArc(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        r as Lang.Number,
        startDeg as Lang.Number,
        stepDeg as Lang.Number,
        sweepDeg as Lang.Number,
        cellCount as Lang.Number,
        activeCount as Lang.Number,
        haloCol as Lang.Number,
        primaryCol as Lang.Number,
        coreCol as Lang.Number,
        inactiveCol as Lang.Number
    ) as Void {
        var dir = stepDeg >= 0 ? 1 : -1;
        for (var i = 0; i < cellCount; i++) {
            var a0 = startDeg + i * stepDeg;
            var a1 = a0 + dir * sweepDeg;
            if (i < activeCount) {
                drawGlowArc(dc, cx, cy, r, a0, a1, haloCol, primaryCol, coreCol);
            } else {
                dc.setPenWidth(5);
                dc.setColor(inactiveCol, Gfx.COLOR_TRANSPARENT);
                drawDesignArc(dc, cx, cy, r, a0, a1);
            }
        }
    }

    // Filled 45-degree chamfered obsidian glass deck with bevel edge & top aura highlight.
    function drawGlassDeck(
        dc as Gfx.Dc,
        x0 as Lang.Number,
        y0 as Lang.Number,
        x1 as Lang.Number,
        y1 as Lang.Number,
        cut as Lang.Number,
        fillCol as Lang.Number,
        borderCol as Lang.Number,
        accentCol as Lang.Number
    ) as Void {
        var pts = [
            [x0 + cut, y0], [x1 - cut, y0],
            [x1, y0 + cut], [x1, y1 - cut],
            [x1 - cut, y1], [x0 + cut, y1],
            [x0, y1 - cut], [x0, y0 + cut]
        ];
        dc.setColor(fillCol, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);

        dc.setPenWidth(1);
        dc.setColor(borderCol, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < pts.size(); i++) {
            var nxt = (i + 1) % pts.size();
            dc.drawLine(pts[i][0], pts[i][1], pts[nxt][0], pts[nxt][1]);
        }

        // Crisp top energy bar highlight
        var mid = (x0 + x1) / 2;
        dc.setPenWidth(2);
        dc.setColor(accentCol, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(mid - 74, y0, mid + 74, y0);
    }

    // Open sculptural HUD blade brackets flanking the hero clock (no boxy cage).
    function drawClockSideChevrons(
        dc as Gfx.Dc,
        yTop as Lang.Number,
        yBot as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var midY = (yTop + yBot) / 2;
        var leftPts = [[72, yTop], [61, yTop + 11], [61, yBot - 11], [72, yBot]];
        var rightPts = [[382, yTop], [393, yTop + 11], [393, yBot - 11], [382, yBot]];
        drawGlowPoly(dc, leftPts, false, pal.halo, pal.primary, pal.core);
        drawGlowPoly(dc, rightPts, false, pal.halo, pal.primary, pal.core);

        dc.setPenWidth(2);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(53, midY, 61, midY);
        dc.drawLine(393, midY, 401, midY);
    }

    // Sculpted hexagonal/diamond Rank shield crest.
    function drawRankShield(
        dc as Gfx.Dc,
        cx as Lang.Number,
        cy as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var r = 19;
        var pts = [
            [cx, cy - r],
            [cx + r, cy],
            [cx, cy + r],
            [cx - r, cy]
        ];
        dc.setColor(0x0A131C, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon(pts);
        drawGlowPoly(dc, pts, true, pal.halo, pal.primary, pal.core);
    }

    // Crisp vector heart icon centered at (cx, cy).
    function drawHeartIcon(dc as Gfx.Dc, cx as Lang.Number, cy as Lang.Number, col as Lang.Number) as Void {
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(cx - 3, cy - 2, 3);
        dc.fillCircle(cx + 3, cy - 2, 3);
        dc.fillPolygon([[cx - 6, cy - 1], [cx + 6, cy - 1], [cx, cy + 6]]);
    }

    // Horizontal segmented 10-cell XP energy bar with 3-pass neon glow.
    function drawHorizontalXpBar(
        dc as Gfx.Dc,
        x0 as Lang.Number,
        y as Lang.Number,
        totalW as Lang.Number,
        cells as Lang.Number,
        activeCells as Lang.Number,
        pal as AuraPalette
    ) as Void {
        var gap = 4;
        var cellW = (totalW - (cells - 1) * gap) / cells;
        for (var i = 0; i < cells; i++) {
            var cx0 = x0 + i * (cellW + gap);
            var cx1 = cx0 + cellW;
            if (i < activeCells) {
                dc.setPenWidth(7);
                dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(cx0, y, cx1, y);
                dc.setPenWidth(4);
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(cx0, y, cx1, y);
                dc.setPenWidth(1);
                dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(cx0, y, cx1, y);
            } else {
                dc.setPenWidth(4);
                dc.setColor(AuraTheme.SLATE, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(cx0, y, cx1, y);
            }
        }
    }
}
