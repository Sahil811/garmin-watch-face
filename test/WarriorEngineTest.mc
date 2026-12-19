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
        Storage.deleteValue("w_vo2_run_hist");
        Storage.deleteValue("w_vo2_bike_hist");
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

(:test)
function bodyBatteryZeroTriggersRecoveryFocus(logger as Test.Logger) as Lang.Boolean {
    Test.assert(AuraTheme.isLowBodyBattery(0));
    Test.assert(AuraTheme.isLowBodyBattery(19));
    Test.assert(!AuraTheme.isLowBodyBattery(20));
    Test.assert(!AuraTheme.isLowBodyBattery(null));
    Test.assert(!AuraTheme.isLowBodyBattery(-5));

    var snap = new TelemetrySnapshot();
    snap.steps = 20000;
    snap.recoveryHours = 0.0;
    snap.trainingStatus = "Peaking";
    snap.bodyBattery = 0; // Fully drained is a valid low reading, not "missing"
    Test.assert(AuraTheme.selectMode(snap, 50.0, null) == :RECOVERY_FOCUS);

    // A corrupt zero RHR baseline must not fabricate a +5 bpm spike
    snap.steps = 0;
    snap.bodyBattery = 80;
    snap.recoveryHours = 2.0;
    snap.trainingStatus = "Maintaining";
    snap.restingHR = 60;
    Test.assert(AuraTheme.selectMode(snap, 0.0, null) == :SYSTEM_DEFAULT);
    return true;
}

(:test)
function cachedEvaluationRefreshesLiveStateImmediately(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.dateKey = 20261212;
    snap.steps = 1000;
    snap.stepGoal = 15000;
    snap.weeklyModMins = 0;
    snap.weeklyVigMins = 0;

    var first = engine.evaluate(snap, false);
    Test.assert(first.auraMode == :SYSTEM_DEFAULT);
    Test.assert(!first.questCleared);
    var cachedTotal = first.totalXP;

    // Live telemetry changes inside the 3-minute XP reconciliation window:
    // aura/quest/rank/status must refresh immediately without doubling XP.
    snap.steps = 14999;
    snap.recoveryHours = 0.0;
    snap.trainingStatus = "Productive";
    snap.bodyBattery = 90;
    var second = engine.evaluate(snap, false);
    Test.assert(second.auraMode == :PEAK_COMBAT);
    Test.assert(second.palette.mode == :PEAK_COMBAT);
    Test.assert(!second.questCleared);
    Test.assertEqual(second.totalXP, cachedTotal);

    snap.steps = 15000;
    var third = engine.evaluate(snap, false);
    Test.assert(third.auraMode == :ULTRA_INSTINCT);
    Test.assert(third.questCleared);
    Test.assertEqual(third.totalXP, cachedTotal);

    snap.bodyBattery = 0;
    var fourth = engine.evaluate(snap, false);
    Test.assert(fourth.auraMode == :RECOVERY_FOCUS);
    Test.assertEqual(fourth.statusTag, "[RECOVERY FOCUS]");
    return true;
}

(:test)
function rolloverUpgradesStaleTodayXPFromHistory(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var day1 = new TelemetrySnapshot();
    day1.dateKey = 20261212;
    day1.steps = 1000; // Only 10 XP captured when watch face was last opened
    day1.weeklyModMins = 0;
    day1.weeklyVigMins = 0;
    var s1 = engine.evaluateWithDate(day1, 20261212);
    Test.assertEqual(s1.todayXP, 10);

    // Next day: history shows the completed day actually reached 200 XP
    var day2 = new TelemetrySnapshot();
    day2.dateKey = 20261213;
    day2.steps = 0;
    day2.stepGoal = 15000;
    day2.weeklyModMins = 0;
    day2.weeklyVigMins = 0;
    day2.historyDays = [
        { :dateKey => 20261212, :steps => 12000, :modMins => 20, :vigMins => 0, :activeCal => 0 }
    ];
    var s2 = engine.evaluateWithDate(day2, 20261213);
    Test.assertEqual(s2.committedXP, 200);
    Test.assertEqual(s2.todayXP, 0);
    Test.assertEqual(s2.streakDays, 1);

    // Re-evaluating same day stays idempotent
    var s2Again = engine.evaluateWithDate(day2, 20261213);
    Test.assertEqual(s2Again.committedXP, 200);
    Test.assertEqual(s2Again.streakDays, 1);
    return true;
}

(:test)
function backfillEvolvesStreakChronologically(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.dateKey = 20261212;
    snap.stepGoal = 15000;
    snap.historyDays = [
        { :dateKey => 20261208, :steps => 12000, :modMins => 0, :vigMins => 0, :activeCal => 0 },
        { :dateKey => 20261209, :steps => 12000, :modMins => 0, :vigMins => 0, :activeCal => 0 },
        { :dateKey => 20261210, :steps => 12000, :modMins => 0, :vigMins => 0, :activeCal => 0 },
        { :dateKey => 20261211, :steps => 12000, :modMins => 0, :vigMins => 0, :activeCal => 0 }
    ];
    var boostedDayXP = WarriorEngine.computeDayXP(12000, 0, 0, 0, null, 3);
    Test.assert(boostedDayXP > 120); // Streak >= 3 unlocks 1.15x multiplier

    var st = engine.evaluateWithDate(snap, 20261212);
    Test.assertEqual(st.committedXP, 120 + 120 + 120 + boostedDayXP);
    Test.assertEqual(st.streakDays, 4);
    return true;
}

(:test)
function corruptNegativeStorageIsSanitized(logger as Test.Logger) as Lang.Boolean {
    clearTestStorage();
    Storage.setValue("w_committed_xp", -500);
    Storage.setValue("w_last_today_xp", -200);
    Storage.setValue("w_last_steps", -10);
    Storage.setValue("w_streak_days", -3);
    Storage.setValue("w_rhr_baseline", 0.0);
    Storage.setValue("w_rhr_date", 20261212);
    Storage.setValue("w_last_date", 20261212);
    Storage.setValue("w_day_start_wmod", -5);
    Storage.setValue("w_day_start_wvig", -5);

    var engine = new WarriorEngine();
    var snap = new TelemetrySnapshot();
    snap.dateKey = 20261212;
    snap.steps = 1000;
    snap.weeklyModMins = 0;
    snap.weeklyVigMins = 0;
    var st = engine.evaluateWithDate(snap, 20261212);

    Test.assertEqual(st.committedXP, 0);
    Test.assertEqual(st.streakDays, 0);
    Test.assertEqual(st.todayXP, 10);
    Test.assertEqual(st.totalXP, 10);
    Test.assert(st.rhrBaseline == null);
    return true;
}

(:test)
function vo2TrendEvaluatorSamplesAndPrunes(logger as Test.Logger) as Lang.Boolean {
    var res0 = TelemetryManager.evaluateVo2Trend([], 52, 20000);
    Test.assertEqual(res0[0], "");
    Test.assertEqual(res0[2], true);
    var hist0 = res0[1] as Lang.Array;
    Test.assertEqual(hist0.size(), 1);

    // No new sample before 5 days have elapsed
    var res1 = TelemetryManager.evaluateVo2Trend(hist0, 52, 20003);
    Test.assertEqual(res1[0], "");
    Test.assertEqual(res1[2], false);
    var hist1 = res1[1] as Lang.Array;
    Test.assertEqual(hist1.size(), 1);

    // 5-day sample compares against oldest retained baseline
    var res2 = TelemetryManager.evaluateVo2Trend(hist1, 54, 20005);
    Test.assertEqual(res2[0], "^");
    Test.assertEqual(res2[2], true);
    var hist2 = res2[1] as Lang.Array;
    Test.assertEqual(hist2.size(), 2);

    // Intraday read uses the oldest baseline without mutating history
    var res2b = TelemetryManager.evaluateVo2Trend(hist2, 50, 20005);
    Test.assertEqual(res2b[0], "v");
    Test.assertEqual(res2b[2], false);

    // Equal to oldest baseline
    var resEq = TelemetryManager.evaluateVo2Trend(hist2, 52, 20010);
    Test.assertEqual(resEq[0], "=");
    Test.assertEqual(resEq[2], true);

    // Entries older than 30 days are pruned; a fresh baseline starts
    var res3 = TelemetryManager.evaluateVo2Trend(hist2, 54, 20036);
    Test.assertEqual(res3[0], "");
    Test.assertEqual(res3[2], true);
    var hist3 = res3[1] as Lang.Array;
    Test.assertEqual(hist3.size(), 1);
    Test.assertEqual((hist3[0] as Lang.Array)[0], 20036);

    // Corrupt entries are discarded and trigger a storage rewrite
    var corrupt = [["bad", 50], [20008, 53], "junk", [20009]];
    var resC = TelemetryManager.evaluateVo2Trend(corrupt, 53, 20009);
    var histC = resC[1] as Lang.Array;
    Test.assertEqual(histC.size(), 1);
    Test.assertEqual(resC[2], true);
    return true;
}
