using Toybox.Complications;
using Toybox.Lang;
using Toybox.WatchUi;

// Touch-and-hold complication launcher for Ultimate Warrior MK.IV HUD zones.
// Maps bezel rails, Monarch crest, open cockpit rail, and bio-wave scope to native fr970 glances.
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
        // Top Monarch Rank Crest -> Training Status
        if (y < 92 && x >= 145 && x <= 309) {
            return :TRAINING_STATUS;
        }
        // Left Outer HP Rail -> Body Battery
        if (x < 88 && y >= 85 && y <= 365) {
            return :BODY_BATTERY;
        }
        // Right Outer Quest Rail -> Steps
        if (x > 366 && y >= 85 && y <= 365) {
            return :STEPS;
        }
        // Upper Right Live HR -> Heart Rate
        if (x >= 230 && x <= 368 && y >= 92 && y <= 122) {
            return :HEART_RATE;
        }
        // Open-HUD Cockpit Telemetry Rail (x = 69..385, y = 228..296)
        if (y >= 228 && y <= 296) {
            if (x >= 65 && x < 148) { return :RECOVERY; }
            if (x >= 148 && x < 227) { return :SLEEP; }
            if (x >= 227 && x < 306) { return :TRAINING_STATUS; }
            if (x >= 306 && x <= 390) { return :INTENSITY_MINUTES; }
        }
        // Lower Bridge: HP | Bio-Wave Scope | STEPS (y = 304..366)
        if (y >= 304 && y <= 366) {
            if (x >= 96 && x < 162) { return :BODY_BATTERY; }
            if (x >= 162 && x <= 292) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 292 && x <= 358) { return :STEPS; }
        }
        return null;
    }
}
