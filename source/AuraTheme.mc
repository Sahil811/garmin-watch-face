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
    // Constant structural & neutral readouts (MK.VIII fused AMOLED palette)
    const BG = 0x000000;
    const SLATE = 0x131D27;
    const SLATE_TRACK = 0x121A24;
    const SLATE_BORDER = 0x212E3C;
    const POD_BG = 0x060B11;
    const GRID = 0x1E2B38;
    const LABEL_MUTED = 0x90A7BD;
    const STEEL = 0xA3B8CC;
    const TEXT_PRIMARY = 0xF4F8FC;
    const TEXT_SECONDARY = 0xCFE0F0;
    const TI_SHADOW = 0xEDF3FA;
    const TI_MID = 0xF7FAFD;
    const TI_TOP = 0xFFFFFF;
    const TREND_UP = 0x2EE6A6;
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

    // Evaluates physiological priority (highest first) to pick the active Aura mode:
    //   1. RECOVERY_FOCUS (low Body Battery < 20, strained/overreaching, or RHR +5 bpm spike)
    //   2. PEAK_COMBAT (0h recovery AND (Productive/Peaking OR Body Battery >= 75))
    //   3. AWAKENED (Daily step quest cleared >= 100%)
    //   4. SYSTEM_DEFAULT
    function selectMode(
        snap as TelemetrySnapshot,
        rhrBaseline as Lang.Float?,
        forceTheme as Lang.Symbol?
    ) as Lang.Symbol {
        if (forceTheme != null) {
            return forceTheme;
        }

        var lowBB = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var strained = containsStatus(snap.trainingStatus, "STRAINED")
            || containsStatus(snap.trainingStatus, "OVERREACHING");
        var rhrSpike = (snap.restingHR != null && rhrBaseline != null && snap.restingHR.toFloat() >= (rhrBaseline + 5.0));

        if (lowBB || strained || rhrSpike) {
            return :RECOVERY_FOCUS;
        }

        var recReady = (snap.recoveryHours != null && snap.recoveryHours <= 0.5);
        var highReady = containsStatus(snap.trainingStatus, "PRODUCTIVE")
            || containsStatus(snap.trainingStatus, "PEAKING")
            || (snap.bodyBattery != null && snap.bodyBattery >= 75);

        if (recReady && highReady) {
            return :PEAK_COMBAT;
        }

        if (snap.stepGoal > 0 && snap.steps >= snap.stepGoal) {
            return :AWAKENED;
        }

        return :SYSTEM_DEFAULT;
    }

    function paletteFor(mode as Lang.Symbol) as AuraPalette {
        if (mode == :RECOVERY_FOCUS) {
            return new AuraPalette(:RECOVERY_FOCUS, 0x3D1208, 0xFF6B4A, 0xFFE3DC, 0xCC4426);
        }
        if (mode == :PEAK_COMBAT) {
            return new AuraPalette(:PEAK_COMBAT, 0x3D2A00, 0xFFC933, 0xFFF2C2, 0xCC9500);
        }
        if (mode == :AWAKENED) {
            return new AuraPalette(:AWAKENED, 0x2B0C47, 0xC084FC, 0xEEDBFF, 0x8F52CF);
        }
        return new AuraPalette(:SYSTEM_DEFAULT, 0x003442, 0x00E5FF, 0xCCF8FF, 0x00A6C4);
    }
}
