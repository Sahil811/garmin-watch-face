using Toybox.Complications;
using Toybox.Lang;
using Toybox.WatchUi;

// Touch-and-hold complication launcher for Ultimate Warrior MK.IX HUD zones.
// Maps bezel rails, Saiyan crest, focus band, and bio-wave scope to native fr970 glances.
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
        // Top Saiyan Crest & Power Banner -> Training Status
        if (y < 94 && x >= 135 && x <= 319) {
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
        if (x >= 230 && x <= 360 && y >= 94 && y <= 122) {
            return :HEART_RATE;
        }
        // 3-Slot Focus Band: Sleep | VO2 Max | Week (x = 70..384, y = 242..304)
        if (y >= 242 && y <= 304) {
            if (x >= 70 && x < 171) { return :SLEEP; }
            if (x >= 171 && x <= 283) { return :TRAINING_STATUS; }
            if (x > 283 && x <= 384) { return :INTENSITY_MINUTES; }
        }
        // Lower Bio-Bridge: HP | Bio-Wave Sparkline | Steps (y = 308..365)
        if (y >= 308 && y <= 365) {
            if (x >= 94 && x < 168) { return :BODY_BATTERY; }
            if (x >= 168 && x <= 286) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 286 && x <= 362) { return :STEPS; }
        }
        return null;
    }
}
