using Toybox.Complications;
using Toybox.Lang;
using Toybox.WatchUi;

// Touch-and-hold complication launcher & Sakuga Surge trigger for Ultimate Warrior fr970.
// Adapts 3-slot Focus Band hit targets dynamically to the active AuraMode.
class WarriorWatchFaceDelegate extends WatchUi.WatchFaceDelegate {
    private var _view as WarriorHudView;

    function initialize(view as WarriorHudView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onPress(evt as WatchUi.ClickEvent) as Lang.Boolean {
        try {
            if (_view.isLowPower()) {
                return false;
            }
            var xy = evt.getCoordinates();
            var zone = zoneAtPointForMode(xy[0], xy[1], _view.getCurrentAuraMode());
            if (zone == null) {
                return false;
            }
            if (zone == :CLOCK_SURGE) {
                _view.triggerAuraSurge();
                WatchUi.requestUpdate();
                return true;
            }
            if (!(Toybox has :Complications)) {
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
        return zoneAtPointForMode(x, y, :SYSTEM_DEFAULT);
    }

    static function zoneAtPointForMode(
        x as Lang.Number,
        y as Lang.Number,
        auraMode as Lang.Symbol
    ) as Lang.Symbol? {
        // Top Saiyan Crest & Status -> Training Status
        if (y < 90 && x >= 140 && x <= 314) {
            return :TRAINING_STATUS;
        }
        // Left Outer HP Rail -> Body Battery
        if (x < 86 && y >= 82 && y <= 368) {
            return :BODY_BATTERY;
        }
        // Right Outer Quest Rail -> Steps
        if (x > 368 && y >= 82 && y <= 368) {
            return :STEPS;
        }
        // Upper Right Live HR -> Heart Rate
        if (x >= 230 && x <= 368 && y >= 90 && y <= 120) {
            return :HEART_RATE;
        }
        // Center Hero Clock & Goku Bust -> Interactive Nakamura Sakuga Surge
        if (x >= 94 && x <= 360 && y >= 118 && y <= 236) {
            return :CLOCK_SURGE;
        }
        // 3-Slot Focus Band (x = 70..384, y = 242..308) adapted to active AuraMode
        if (y >= 242 && y <= 308 && x >= 70 && x <= 384) {
            var slot = (x < 171) ? 0 : ((x <= 283) ? 1 : 2);
            return focusZoneForSlot(auraMode, slot);
        }
        // Lower Bio-Bridge: HP | Bio-Wave Sparkline | Steps (y = 312..368)
        if (y >= 312 && y <= 368) {
            if (x >= 94 && x < 164) { return :BODY_BATTERY; }
            if (x >= 164 && x <= 290) { return (WarriorConfig.GRAPH_MODE == :HR) ? :HEART_RATE : :STRESS; }
            if (x > 290 && x <= 362) { return :STEPS; }
        }
        return null;
    }

    private static function focusZoneForSlot(auraMode as Lang.Symbol, slot as Lang.Number) as Lang.Symbol {
        if (auraMode == :AWAKENED) {
            // Sleep | Goal % | Week
            return (slot == 0) ? :SLEEP : ((slot == 1) ? :STEPS : :INTENSITY_MINUTES);
        }
        if (auraMode == :PEAK_COMBAT) {
            // Recover | VO2 | Week
            return (slot == 0) ? :RECOVERY : ((slot == 1) ? :TRAINING_STATUS : :INTENSITY_MINUTES);
        }
        if (auraMode == :ULTRA_INSTINCT) {
            // Goal % | VO2 | Week
            return (slot == 0) ? :STEPS : ((slot == 1) ? :TRAINING_STATUS : :INTENSITY_MINUTES);
        }
        if (auraMode == :RECOVERY_FOCUS) {
            // Sleep | Recover | Week
            return (slot == 0) ? :SLEEP : ((slot == 1) ? :RECOVERY : :INTENSITY_MINUTES);
        }
        // SYSTEM_DEFAULT: Week | Sleep | VO2
        return (slot == 0) ? :INTENSITY_MINUTES : ((slot == 1) ? :SLEEP : :TRAINING_STATUS);
    }
}
