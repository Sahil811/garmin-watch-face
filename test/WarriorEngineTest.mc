using Toybox.Application.Storage;
using Toybox.Lang;
using Toybox.Test;

// Unit tests for WarriorEngine & AuraTheme.
// Run on simulator:
//   monkeyc -f monkey.jungle -d fr970 -y developer_key.der -o bin/warrior_test.prg -t
//   monkeydo bin/warrior_test.prg fr970 /t

// Helper to clear Application.Storage safely across SDK versions.
function clearTestStorage() as Void {
    if (Storage has :clearValues) {
        Storage.clearValues();
    } else {
        Storage.deleteValue("w_committed_xp");
        Storage.deleteValue("w_last_date");
        Storage.deleteValue("w_last_today_xp");
        Storage.deleteValue("w_last_steps");
        Storage.deleteValue("w_day_start_wmod");
        Storage.deleteValue("w_day_start_wvig");
        Storage.deleteValue("w_streak_days");
        Storage.deleteValue("w_rhr_baseline");
        Storage.deleteValue("w_rhr_date");
        Storage.deleteValue("w_backfilled_dates");
    }
}

(:test)
function repeatedUpdatesSameDayNeverDoubleCountXP(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.steps = 10000;          // 100 XP
    snap.todayModMins = 20;      // 80 XP
    snap.todayVigMins = 10;      // 100 XP
    snap.activeCalories = 300;   // 20 XP
    snap.sleepScore = 85;        // +100 XP
    snap.weeklyModMins = 20;
    snap.weeklyVigMins = 10;

    var s1 = engine.evaluateWithDate(snap, 20261212);
    var s2 = engine.evaluateWithDate(snap, 20261212);
    var s3 = engine.evaluateWithDate(snap, 20261212);

    Test.assertEqual(s1.todayXP, 400);
    Test.assertEqual(s1.totalXP, 400);
    Test.assertEqual(s2.totalXP, 400);
    Test.assertEqual(s3.totalXP, 400);
    return true;
}

(:test)
function midnightRolloverCommitsLastTodayXPOnce(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.steps = 12000;          // 120 XP (hits >= 80% of 15k -> increments streak)
    snap.todayModMins = 15;      // 60 XP
    snap.weeklyModMins = 15;

    var day1 = engine.evaluateWithDate(snap, 20261212);
    Test.assertEqual(day1.todayXP, 180);
    Test.assertEqual(day1.committedXP, 0);

    // Roll over to next day with 0 new work yet
    snap.steps = 0;
    snap.todayModMins = 0;
    snap.activeCalories = 0;
    var day2 = engine.evaluateWithDate(snap, 20261213);
    Test.assertEqual(day2.committedXP, 180);
    Test.assertEqual(day2.todayXP, 0);
    Test.assertEqual(day2.streakDays, 1);

    // Repeating same new day does not re-commit
    var day2Again = engine.evaluateWithDate(snap, 20261213);
    Test.assertEqual(day2Again.committedXP, 180);
    return true;
}

(:test)
function mondayWeeklyResetNeverProducesNegativeXP(logger as Test.Logger) as Lang.Boolean {
    var deltaRes = WarriorEngine.computeMondaySafeDelta(12, 140);
    Test.assertEqual(deltaRes[0], 12);
    Test.assertEqual(deltaRes[1], 1);

    var resolved = WarriorEngine.resolveTodayMinutes(0, 12, 140);
    Test.assertEqual(resolved, 12);

    // Strength session active calories still credit XP even with modest steps
    var gymXP = WarriorEngine.computeDayXP(3000, 10, 0, 450, null, 0);
    Test.assertEqual(gymXP, 30 + 40 + 30); // 100 XP
    return true;
}

(:test)
function noPunitiveDebuffOnLowRecovery(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.steps = 5000;           // 50 XP
    snap.activeCalories = 150;   // 10 XP
    snap.bodyBattery = 12;       // triggers RECOVERY_FOCUS
    snap.trainingStatus = "Strained";
    snap.sleepScore = 50;

    var st = engine.evaluateWithDate(snap, 20261212);
    Test.assert(st.auraMode == :RECOVERY_FOCUS);
    Test.assertEqual(st.todayXP, 60); // Full 1.0x XP preserved, no 0.5x penalty
    Test.assertEqual(st.statusTag, "[RECOVERY FOCUS]");
    return true;
}

(:test)
function recoveryFocusOverridesAwakenedAndPeakCombat(logger as Test.Logger) as Lang.Boolean {
    var snap = new TelemetrySnapshot();
    snap.steps = 8000;
    snap.stepGoal = 15000;
    snap.recoveryHours = 0.0;           // 0h recovery + BB >= 75 -> PEAK_COMBAT (SSJ Gold)
    snap.trainingStatus = "Productive";
    snap.bodyBattery = 90;

    Test.assert(AuraTheme.selectMode(snap, 50.0, null) == :PEAK_COMBAT);

    // 0h recovery + ready + step goal cleared -> ULTRA_INSTINCT (MUI Silver)
    snap.steps = 20000;
    snap.trainingStatus = "Peaking";
    Test.assert(AuraTheme.selectMode(snap, 50.0, null) == :ULTRA_INSTINCT);

    // With RHR +6 bpm spike -> RECOVERY_FOCUS (SSG Red) overrides everything
    snap.restingHR = 56;
    Test.assert(AuraTheme.selectMode(snap, 50.0, null) == :RECOVERY_FOCUS);

    // With normal RHR and Strained status (mixed case) -> RECOVERY_FOCUS
    snap.restingHR = 50;
    snap.trainingStatus = "strained";
    Test.assert(AuraTheme.selectMode(snap, 50.0, null) == :RECOVERY_FOCUS);
    return true;
}

(:test)
function backfillCreditsMissedDaysWithoutDoubleCounting(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.historyDays = [
        { :dateKey => 20261210, :steps => 10000, :modMins => 10, :vigMins => 0, :activeCal => 0 }, // 140 XP
        { :dateKey => 20261211, :steps => 5000,  :modMins => 0,  :vigMins => 5, :activeCal => 0 }  // 100 XP
    ];

    var s1 = engine.evaluateWithDate(snap, 20261212);
    Test.assertEqual(s1.committedXP, 240);

    var s2 = engine.evaluateWithDate(snap, 20261212);
    Test.assertEqual(s2.committedXP, 240);
    return true;
}
