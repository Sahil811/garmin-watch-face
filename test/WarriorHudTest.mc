using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.System;
using Toybox.Test;

// Unit tests for WarriorHudView formatting, rendering, and delegate zone hit-testing.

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
function delegateHitTestsExpectedComplicationZones(logger as Test.Logger) as Lang.Boolean {
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 46) == :TRAINING_STATUS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(35, 227) == :BODY_BATTERY);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(420, 227) == :STEPS);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(110, 280) == :RECOVERY);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(185, 280) == :SLEEP);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(340, 280) == :INTENSITY_MINUTES);
    Test.assert(WarriorWatchFaceDelegate.zoneAtPoint(227, 175) == null);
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
            view.onUpdate(dc);
            view.onEnterSleep();
            Test.assert(view.isLowPower());
            view.onUpdate(dc);
            view.onExitSleep();
            Test.assert(!view.isLowPower());
        }
    } else {
        view.onEnterSleep();
        Test.assert(view.isLowPower());
        view.onExitSleep();
        Test.assert(!view.isLowPower());
    }

    var stats = System.getSystemStats();
    logger.debug("fr970 memory used=" + stats.usedMemory + " free=" + stats.freeMemory);
    return true;
}
