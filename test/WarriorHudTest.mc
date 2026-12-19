using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.System;
using Toybox.Test;
using Toybox.WatchUi;

// Unit tests for WarriorHudView formatting, rendering, and dynamic delegate zone hit-testing.

(:test)
function formatHourHandles12And24HourModes(logger as Test.Logger) as Lang.Boolean {
    Test.assertEqual(WarriorHudView.formatHour(0, true), "00");
    Test.assertEqual(WarriorHudView.formatHour(17, true), "17");
    Test.assertEqual(WarriorHudView.formatHour(0, false), "12");
    Test.assertEqual(WarriorHudView.formatHour(12, false), "12");
    Test.assertEqual(WarriorHudView.formatHour(17, false), "05");
    return true;
}

(:test)
function formatCompactStepsAndThousands(logger as Test.Logger) as Lang.Boolean {
    Test.assertEqual(WarriorHudView.formatCompactSteps(850), "850");
    Test.assertEqual(WarriorHudView.formatCompactSteps(12400), "12.4K");
    Test.assertEqual(WarriorHudView.formatThousands(950), "950");
    Test.assertEqual(WarriorHudView.formatThousands(14250), "14,250");
    Test.assertEqual(WarriorHudView.formatThousands(1005), "1,005");
    return true;
}

(:test)
function powerTiersAndAodPathsWork(logger as Test.Logger) as Lang.Boolean {
    Test.assert(WarriorHudView.powerTierFor(100, false) == :FULL);
    Test.assert(WarriorHudView.powerTierFor(36, false) == :FULL);
    Test.assert(WarriorHudView.powerTierFor(35, false) == :ECO);
    Test.assert(WarriorHudView.powerTierFor(21, false) == :ECO);
    Test.assert(WarriorHudView.powerTierFor(20, false) == :LOW);
    Test.assert(WarriorHudView.powerTierFor(0, false) == :LOW);
    Test.assert(WarriorHudView.powerTierFor(15, true) == :FULL);

    var mgr = new TelemetryManager();
    var snap = mgr.getSnapshotForAod(false);
    Test.assert(snap != null);
    Test.assert(snap.sparkline.size() == WarriorConfig.GRAPH_BUCKETS);

    var eng = new WarriorEngine();
    var st = eng.evaluateForAod(snap, false);
    Test.assert(st != null);
    Test.assert(st.level >= 1);
    return true;
}

(:test)
function formatDateLineAndAmpmRespectClockMode(logger as Test.Logger) as Lang.Boolean {
    Test.assertEqual(WarriorHudView.ampmForHour(0), "AM");
    Test.assertEqual(WarriorHudView.ampmForHour(11), "AM");
    Test.assertEqual(WarriorHudView.ampmForHour(12), "PM");
    Test.assertEqual(WarriorHudView.ampmForHour(23), "PM");
    Test.assertEqual(WarriorHudView.ampmForHour(24), "AM");
    Test.assertEqual(WarriorHudView.ampmForHour(-1), "AM");

    Test.assertEqual(
        WarriorHudView.formatDateLine("Saturday", 19, "December", true, 14),
        "Saturday 19 December"
    );
    Test.assertEqual(
        WarriorHudView.formatDateLine("Saturday", 19, "December", false, 14),
        "19 December PM"
    );
    Test.assertEqual(
        WarriorHudView.formatDateLine("Saturday", 5, "December", false, 9),
        "05 December AM"
    );
    return true;
}

(:test)
function aodShiftCoversDeterministic5x5Grid(logger as Test.Logger) as Lang.Boolean {
    var grid = new Lang.Array<Lang.Boolean>[25];
    for (var i = 0; i < 25; i++) {
        grid[i] = false;
    }
    for (var m = 0; m < 60; m++) {
        var s = WarriorHudView.aodShiftForMinute(m);
        var dx = s[0];
        var dy = s[1];
        Test.assert(dx >= -6 && dx <= 6);
        Test.assert(dy >= -6 && dy <= 6);
        Test.assertEqual(dx % 3, 0);
        Test.assertEqual(dy % 3, 0);
        var repeated = WarriorHudView.aodShiftForMinute(m + 60);
        Test.assertEqual(repeated[0], dx);
        Test.assertEqual(repeated[1], dy);
        var ix = (dx / 3) + 2;
        var iy = (dy / 3) + 2;
        grid[ix * 5 + iy] = true;
    }
    for (var g = 0; g < 25; g++) {
        Test.assert(grid[g]);
    }
    var s0 = WarriorHudView.aodShiftForMinute(0);
    Test.assertEqual(s0[0], -6);
    Test.assertEqual(s0[1], -6);
    var s59 = WarriorHudView.aodShiftForMinute(59);
    Test.assertEqual(s59[0], 6);
    Test.assertEqual(s59[1], -3);
    var neg = WarriorHudView.aodShiftForMinute(-1);
    Test.assertEqual(neg[0], -6);
    Test.assertEqual(neg[1], -6);
    return true;
}

(:test)
function delegateHitTestsExpectedComplicationZones(logger as Test.Logger) as Lang.Boolean {
    // Default SYSTEM_DEFAULT: Week | Sleep | VO2
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 46) == :TRAINING_STATUS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(35, 227) == :BODY_BATTERY);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(420, 227) == :STEPS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(110, 280) == :INTENSITY_MINUTES);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 280) == :SLEEP);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(340, 280) == :TRAINING_STATUS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 340) == :STRESS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 175) == :CLOCK_SURGE);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(10, 10) == null);

    // Dynamic mode-aware Focus Band routing across all transformation states
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(227, 280, :AWAKENED) == :STEPS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(110, 280, :AWAKENED) == :SLEEP);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(110, 280, :PEAK_COMBAT) == :RECOVERY);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(227, 280, :PEAK_COMBAT) == :TRAINING_STATUS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(110, 280, :ULTRA_INSTINCT) == :STEPS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(227, 280, :ULTRA_INSTINCT) == :TRAINING_STATUS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPointForMode(227, 280, :RECOVERY_FOCUS) == :RECOVERY);
    return true;
}

(:test)
function telemetryAndViewInstantiateAndRenderOnFr970(logger as Test.Logger) as Lang.Boolean {
    var mgr = new TelemetryManager();
    var snap = mgr.getSnapshot(true);
    Test.assert(snap != null);
    Test.assert(snap.sparkline.size() == WarriorConfig.GRAPH_BUCKETS);

    var eng = new WarriorEngine();
    var st = eng.evaluate(snap, true);
    Test.assert(st != null);
    Test.assert(st.level >= 1);

    var view = new WarriorHudView();
    Test.assert(!view.isLowPower());

    if (Gfx has :createBufferedBitmap) {
        var bufRef = Gfx.createBufferedBitmap({ :width => 454, :height => 454 });
        var buf = bufRef.get() as Gfx.BufferedBitmap?;
        if (buf != null) {
            var dc = buf.getDc();
            view.onLayout(dc);
            view.onShow();
            view.triggerAuraSurge();
            // Simulate multiple wake frames (12.5 FPS comet + 2.2s Nakamura surge + static cache hit)
            view.onUpdate(dc);
            view.onCometTick();
            view.onUpdate(dc);
            view.onEnterSleep();
            Test.assert(view.isLowPower());
            view.onUpdate(dc);
            view.onExitSleep();
            Test.assert(!view.isLowPower());
            view.onUpdate(dc);
            view.onHide();
        }
    } else {
        view.onShow();
        view.onEnterSleep();
        Test.assert(view.isLowPower());
        view.onExitSleep();
        Test.assert(!view.isLowPower());
        view.onHide();
    }

    var stats = System.getSystemStats();
    Test.assert(stats.usedMemory < 110000);
    logger.debug("fr970 memory used=" + stats.usedMemory + " free=" + stats.freeMemory);
    return true;
}

(:test)
function smoothCometAndAllAuraPalettesRenderCleanly(logger as Test.Logger) as Lang.Boolean {
    if (Gfx has :createBufferedBitmap) {
        var bufRef = Gfx.createBufferedBitmap({ :width => 454, :height => 454 });
        var buf = bufRef.get() as Gfx.BufferedBitmap?;
        if (buf != null) {
            var dc = buf.getDc();
            var modes = [:SYSTEM_DEFAULT, :AWAKENED, :PEAK_COMBAT, :ULTRA_INSTINCT, :RECOVERY_FOCUS];
            var angles = [0.0f, 45.35f, 180.75f, 270.25f, 359.4f];
            for (var i = 0; i < modes.size(); i++) {
                var pal = AuraTheme.paletteFor(modes[i]);
                HudPrimitives.drawBezelDial(dc, 227, 227, pal.primary);
                HudPrimitives.drawSmoothSecondsComet(dc, 227, 227, angles[i], pal);
                HudPrimitives.drawNakamuraSakugaSurge(dc, 227, 227, 1200 + i * 250, 1900, pal);
                HudPrimitives.drawSaiyanCrest(dc, 227, 46, pal);
                HudPrimitives.drawCurvedEnergyRail(dc, 227, 227, 197, 220, 318, 16, 0.75f, pal.primary, true, false, true);
            }
        }
    }
    Test.assertEqual(AuraTheme.paletteFor(:ULTRA_INSTINCT).primary, 0xB8D4FF);
    Test.assertEqual(HudPrimitives.sampleRamp([0x000000, 0xFFFFFF], [0.0f, 1.0f], 0.0f), 0x000000);
    Test.assertEqual(HudPrimitives.sampleRamp([0x000000, 0xFFFFFF], [0.0f, 1.0f], 1.0f), 0xFFFFFF);

    // Verify all 5 compact 160x152 Goku bust resources load cleanly on fr970
    var bgRes = [
        Rez.Drawables.GokuBgDefault,
        Rez.Drawables.GokuBgAwakened,
        Rez.Drawables.GokuBgPeak,
        Rez.Drawables.GokuBgUi,
        Rez.Drawables.GokuBgRecovery
    ];
    for (var j = 0; j < bgRes.size(); j++) {
        var bmp = WatchUi.loadResource(bgRes[j]) as WatchUi.BitmapResource?;
        Test.assert(bmp != null);
        if (bmp != null) {
            Test.assertEqual(bmp.getWidth(), 160);
            Test.assertEqual(bmp.getHeight(), 152);
        }
    }
    return true;
}
