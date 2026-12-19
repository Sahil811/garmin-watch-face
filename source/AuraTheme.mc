using Toybox.Lang;

// Single-hue state-driven palette following the 80 / 15 / 5 OLED discipline:
//   80% pure OLED black (0x000000) & deep structural titanium slate
//   15% crisp white / ice-silver readouts
//    5% focused neon aura with luminous bloom
class AuraPalette {
    public var mode as Lang.Symbol;
    public var halo as Lang.Number;
    public var primary as Lang.Number;
    public var core as Lang.Number;
    public var dimTint as Lang.Number;

    function initialize(
        m as Lang.Symbol,
        h as Lang.Number,
        p as Lang.Number,
        c as Lang.Number,
        d as Lang.Number
    ) {
        mode = m;
        halo = h;
        primary = p;
        core = c;
        dimTint = d;
    }
}

module AuraTheme {
    // Constant structural & neutral readouts (Google OLED + Nakamura Edition)
    const BG = 0x000000;
    const SLATE = 0x131D27;
    const SLATE_TRACK = 0x121A24;
    const SLATE_BORDER = 0x212E3C;
    const POD_BG = 0x060B11;
    const GRID = 0x1E2B38;
    const LABEL_MUTED = 0x90A7BD;
    const STEEL = 0xD8E6F5;
    const TEXT_PRIMARY = 0xF4F8FC;
    const TEXT_SECONDARY = 0xCFE0F0;
    const TI_SHADOW = 0xCBD8E6;
    const TI_MID = 0xECF3FA;
    const TI_TOP = 0xFFFFFF;
    const TREND_UP = 0x2EE6A6;
    const GOLD = 0xFFD166;
    const GOLD_TEXT = 0xFFF0B8;
    const AMBER = 0xFFB703;
    const FIRE_ORANGE = 0xFF7A18;
    const HP_LABEL = 0xFFB88C;
    const VIOLET = 0xA855F7;
    const ELECTRIC_BLUE = 0x38BDF8;
    const ALERT_CRIMSON = 0xFF3358;
    const ALERT_HALO = 0x470717;
    const ALERT_CORE = 0xFFE8EE;
    const ALERT_DIM = 0x8C122B;

    // Case-insensitive substring helper for Garmin Training Status strings.
    function containsStatus(statusStr as Lang.String?, keywordUpper as Lang.String) as Lang.Boolean {
        if (statusStr == null) {
            return false;
        }
        return statusStr.toUpper().find(keywordUpper) != null;
    }

    // True when Body Battery is a valid low reading (0 is valid and means fully drained).
    function isLowBodyBattery(bb as Lang.Number?) as Lang.Boolean {
        return (bb != null && bb >= 0 && bb < 20);
    }

    // Evaluates physiological priority (highest first) to pick the active Aura mode:
    //   1. RECOVERY_FOCUS (SSG Red: low Body Battery < 20, strained/overreaching, or RHR +5 bpm spike)
    //   2. ULTRA_INSTINCT (MUI Silver: 0h recovery AND ready AND daily step quest >= 100%)
    //   3. PEAK_COMBAT    (SSJ Gold: 0h recovery AND (Productive/Peaking OR Body Battery >= 75))
    //   4. AWAKENED       (UI Sign Violet: daily step quest cleared >= 100%)
    //   5. SYSTEM_DEFAULT (SSB Cyan-Blue)
    function selectMode(
        snap as TelemetrySnapshot,
        rhrBaseline as Lang.Float?,
        forceTheme as Lang.Symbol?
    ) as Lang.Symbol {
        if (forceTheme != null) {
            return forceTheme;
        }

        var lowBB = isLowBodyBattery(snap.bodyBattery);
        var strained = containsStatus(snap.trainingStatus, "STRAINED")
            || containsStatus(snap.trainingStatus, "OVERREACHING");
        var rhrSpike = (snap.restingHR != null && rhrBaseline != null && rhrBaseline > 0.0f
            && snap.restingHR.toFloat() >= (rhrBaseline + 5.0));

        if (lowBB || strained || rhrSpike) {
            return :RECOVERY_FOCUS;
        }

        var recReady = (snap.recoveryHours != null && snap.recoveryHours <= 0.5);
        var highReady = containsStatus(snap.trainingStatus, "PRODUCTIVE")
            || containsStatus(snap.trainingStatus, "PEAKING")
            || (snap.bodyBattery != null && snap.bodyBattery >= 75);
        var questDone = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);

        if (recReady && highReady && questDone) {
            return :ULTRA_INSTINCT;
        }
        if (recReady && highReady) {
            return :PEAK_COMBAT;
        }
        if (questDone) {
            return :AWAKENED;
        }

        return :SYSTEM_DEFAULT;
    }

    function paletteFor(mode as Lang.Symbol) as AuraPalette {
        if (mode == :RECOVERY_FOCUS) {
            return new AuraPalette(:RECOVERY_FOCUS, 0x420906, 0xFF453A, 0xFFE3DC, 0x991510);
        }
        if (mode == :ULTRA_INSTINCT) {
            return new AuraPalette(:ULTRA_INSTINCT, 0x1D2A42, 0xB8D4FF, 0xFFFFFF, 0x637CA6);
        }
        if (mode == :PEAK_COMBAT) {
            return new AuraPalette(:PEAK_COMBAT, 0x422E00, 0xFFC933, 0xFFF7D6, 0x996B00);
        }
        if (mode == :AWAKENED) {
            return new AuraPalette(:AWAKENED, 0x281054, 0xB07CFF, 0xEFE5FF, 0x622CC2);
        }
        return new AuraPalette(:SYSTEM_DEFAULT, 0x003442, 0x00D8FF, 0xE8FBFF, 0x006B80);
    }
}
