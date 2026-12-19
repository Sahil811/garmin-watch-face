using Toybox.Lang;

// Central configuration for the Ultimate Warrior fr970 watch face.
// Tune targets, graph source, XP seed, smooth comet frame rate, and display options here.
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
    // null | :SYSTEM_DEFAULT | :AWAKENED | :PEAK_COMBAT | :ULTRA_INSTINCT | :RECOVERY_FOCUS
    const FORCE_THEME = null;

    // Show continuous sweeping seconds comet during high-power wake mode
    const SHOW_SECONDS_IN_WAKE = true;

    // Optional digital seconds readout next to minutes (false = clean symmetric clock + comet indicator)
    const SHOW_DIGITAL_SECONDS = false;

    // Continuous smooth comet timer interval in ms during high-power wake (80ms = 12.5 FPS, smooth + battery-friendly)
    // Set to 0 to disable high-FPS timer and fall back to 1 Hz updates.
    const SMOOTH_COMET_MS = 80;

    // Automatically throttle continuous comet & suppress live aura surges when watch battery <= this % (unless charging)
    const LOW_BATTERY_POWER_SAVE_PCT = 20;

    // Adaptive Energy Saver tier: above low-battery cutoff but <= this %, slow the
    // smooth comet to a 6.25 FPS cadence and mute celebration surges (unless charging).
    const ENERGY_SAVE_PCT = 35;
    const ENERGY_SAVE_COMET_MS = 160;

    // Heavy telemetry & XP reconciliation interval while sleeping in low-power AOD
    const AOD_CACHE_INTERVAL_SECS = 600;

    // Battery-safe Yutaka Nakamura sakuga surge (wrist-wake & clock-hold kinetic burst)
    const ENABLE_LIVE_AURA = true;
    const AURA_SURGE_DURATION_MS = 2200;

    // Heavy telemetry & XP refresh interval in seconds (battery guard on AMOLED wake)
    const CACHE_INTERVAL_SECS = 180;

    // Use custom geometric hero bitmap fonts when true, native fonts when false
    const USE_CUSTOM_HERO_FONT = true;
}
