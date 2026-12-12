using Toybox.Complications;
using Toybox.Lang;
using Toybox.WatchUi;

// Touch-and-hold complication launcher for Ultimate Warrior HUD zones.
// Maps bezel arcs, crest, telemetry cells, and sparkline to native fr970 glances.
class WarriorWatchFaceDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as WarriorHudView;

    function initialize(view as WarriorHudView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(evt as WatchUi.ClickEvent) as Lang.Boolean {
        try {
            if (!(Toybox has :Complications) || _view.isLowPower()) {
                return false;
            }
            var xy = evt.getCoordinates();
            var zone = zoneAtPoint(xy[0], xy[1]);
            if (zone == null) {
                return false;
            }
            var mgr = _view.getTelemetryManager();
            var id = mgr.getComplicationIdForZone(zone);
            if (id == null || mgr.safeGetComplication(id) == null) {
                return false;
            }
            Complications.exitTo(id);
            return true;
        } catch (e) {
            return false;
        }
    }

    static function zoneAtPoint(x as Lang.Number, y as Lang.Number) as Lang.Symbol? {
        // Top Diamond Rank Crest -> Training Status
        if (y < 96 && x >= 150 && x <= 304) {
            return :TRAINING_STATUS;
        }
        // Left Outer HP Arc -> Body Battery
        if (x < 92 && y >= 95 && y <= 355) {
            return :BODY_BATTERY;
        }
        // Right Outer Quest Arc -> Steps
        if (x > 362 && y >= 95 && y <= 355) {
            return :STEPS;
        }
        // Core Top Right HR -> Heart Rate
        if (x >= 230 && x <= 368 && y >= 92 && y <= 125) {
            return :HEART_RATE;
        }
        // 4-Metric Telemetry Deck (y = 236..320)
        if (y >= 236 && y <= 320) {
            if (x >= 64 && x < 145) { return :RECOVERY; }
            if (x >= 145 && x < 227) { return :SLEEP; }
            if (x >= 227 && x < 309) { return :TRAINING_STATUS; }
            if (x >= 309 && x <= 390) { return :INTENSITY_MINUTES; }
        }
        // Lower HP / Sparkline / Steps Strip (y = 322..376)
        if (y >= 322 && y <= 376) {
            if (x >= 95 && x < 162) { return :BODY_BATTERY; }
            if (x >= 162 && x <= 292) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 292 && x <= 360) { return :STEPS; }
        }
        return null;
    }
}
