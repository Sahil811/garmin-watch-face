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
        if (x >= 230 && x <= 368 && y >= 92 && y <= 125) {
            return :HEART_RATE;
        }
        // 3-Slot State-Adaptive Focus Band (x = 70..384, y = 242..308)
        if (y >= 242 && y <= 308) {
            if (x >= 70 && x < 171) { return :INTENSITY_MINUTES; }
            if (x >= 171 && x <= 283) { return :SLEEP; }
            if (x > 283 && x <= 384) { return :TRAINING_STATUS; }
        }
        // Lower Bio-Bridge: HP | Bio-Wave Sparkline | Steps (y = 312..368)
        if (y >= 312 && y <= 368) {
            if (x >= 94 && x < 164) { return :BODY_BATTERY; }
            if (x >= 164 && x <= 290) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 290 && x <= 362) { return :STEPS; }
        }
        return null;
    }
}
