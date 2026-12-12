using Toybox.Lang;

// Central configuration for the Ultimate Warrior fr970 watch face.
// Tune targets, graph source, XP seed, and display options here.
module WarriorConfig {
    // Manual XP restore seed (set to your last known totalXP before reinstall/reset)
    const BASE_XP_SEED = 0;

    // Daily Quest & Weekly Training targets
    const DAILY_STEP_QUEST = 15000;
    const WEEKLY_INTENSITY_GOAL = 150;

    // Sparkline biofeedback source: :STRESS or :HR
    const GRAPH_MODE = :STRESS;

    // Sparkline lookback window in seconds (2 hours = 7200, 4 hours = 14400)
    const GRAPH_WINDOW_SECS = 7200;

    // Number of sampled buckets across the sparkline strip
    const GRAPH_BUCKETS = 36;

    // Optional forced palette override for previewing:
    // null | :SYSTEM_DEFAULT | :AWAKENED | :PEAK_COMBAT | :RECOVERY_FOCUS
    const FORCE_THEME = null;

    // Show live seconds during high-power wake mode (1 Hz redraws seconds & live HR only)
    const SHOW_SECONDS_IN_WAKE = true;

    // Heavy telemetry & XP refresh interval in seconds (battery guard on 1 Hz AMOLED wake)
    const CACHE_INTERVAL_SECS = 180;

    // Use custom geometric hero bitmap fonts (Phase 4b) when true, native fonts when false
    const USE_CUSTOM_HERO_FONT = true;
}
