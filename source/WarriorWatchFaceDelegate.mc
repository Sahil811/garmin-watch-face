using Toybox.Complications;
using Toybox.Lang;
using Toybox.WatchUi;

// Touch-and-hold complication launcher for Ultimate Warrior MK.X HUD zones.
// Maps outer r=196 rails, Saiyan crest, focus band, and bio-wave scope to native fr970 glances.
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
            if (zone == :CLOCK_SURGE) {
                _view.triggerAuraSurge();
                WatchUi.requestUpdate();
                return true;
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
        // Top Saiyan Crest & Status -> Training Status
        if (y < 86 && x >= 135 && x <= 319) {
            return :TRAINING_STATUS;
        }
        // Left Outer HP Rail -> Body Battery
        if (x < 78 && y >= 75 && y <= 375) {
            return :BODY_BATTERY;
        }
        // Right Outer Quest Rail -> Steps
        if (x > 376 && y >= 75 && y <= 375) {
            return :STEPS;
        }
        // Upper Right Live HR -> Heart Rate
        if (x >= 230 && x <= 370 && y >= 86 && y <= 116) {
            return :HEART_RATE;
        }
        // Center Hero Clock & Goku -> Interactive Ki Power-Up Surge on touch-and-hold
        if (x >= 88 && x <= 366 && y >= 116 && y <= 234) {
            return :CLOCK_SURGE;
        }
        // 3-Slot Focus Band: Sleep | VO2 Max | Week (x = 62..392, y = 244..310)
        if (y >= 244 && y <= 310) {
            if (x >= 62 && x < 168) { return :SLEEP; }
            if (x >= 168 && x <= 286) { return :TRAINING_STATUS; }
            if (x > 286 && x <= 392) { return :INTENSITY_MINUTES; }
        }
        // Lower Bio-Bridge: HP | Bio-Wave Sparkline | Steps (y = 314..372)
        if (y >= 314 && y <= 372) {
            if (x >= 84 && x < 164) { return :BODY_BATTERY; }
            if (x >= 164 && x <= 290) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 290 && x <= 370) { return :STEPS; }
        }
        return null;
    }
}
