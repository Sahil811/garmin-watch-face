using Toybox.Lang;

// Single-hue state-driven palette following the 80 / 15 / 5 OLED discipline:
//   80% pure OLED black (0x000000) & deep structural slate
//   15% crisp white / ice-grey readouts
//    5% focused neon aura with 3-pass bloom (halo -> primary -> core)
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
    // Constant structural & neutral readouts (module-level for strict Monkey C compatibility)
    const BG = 0x000000;
    const SLATE = 0x131D27;
    const GRID = 0x1B2836;
    const LABEL_MUTED = 0x5C6F82;
    const TEXT_PRIMARY = 0xF4F8FB;
    const TEXT_SECONDARY = 0xC8D6E5;
    const ALERT_CRIMSON = 0xFF2A55;
    const ALERT_HALO = 0x450615;
    const ALERT_CORE = 0xFFE6EC;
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
            return new AuraPalette(:RECOVERY_FOCUS, 0x3D120A, 0xFF5A36, 0xFFEAE3, 0x802D1B);
        }
        if (mode == :PEAK_COMBAT) {
            return new AuraPalette(:PEAK_COMBAT, 0x3D2E00, 0xFFD60A, 0xFFFBE6, 0x806800);
        }
        if (mode == :AWAKENED) {
            return new AuraPalette(:AWAKENED, 0x2A0845, 0xB35CFF, 0xF6E6FF, 0x5A238C);
        }
        return new AuraPalette(:SYSTEM_DEFAULT, 0x002B3D, 0x00E5FF, 0xE6FCFF, 0x006680);
    }
}
