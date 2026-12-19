using Toybox.Application.Storage;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;
using Toybox.Time.Gregorian;

// Evaluated RPG progression & HUD state produced by WarriorEngine.
class WarriorState {
    public var totalXP as Lang.Number = 0;
    public var todayXP as Lang.Number = 0;
    public var committedXP as Lang.Number = 0;
    public var level as Lang.Number = 1;
    public var levelFloorXP as Lang.Number = 0;
    public var nextLevelXP as Lang.Number = 250;
    public var levelProgress as Lang.Float = 0.0;

    public var rank as Lang.String = "D";
    public var rankBadge as Lang.String = "WARRIOR";
    public var rankTitle as Lang.String = "SAIYAN WARRIOR";
    public var streakDays as Lang.Number = 0;
    public var rhrBaseline as Lang.Float? = null;

    public var auraMode as Lang.Symbol = :SYSTEM_DEFAULT;
    public var palette as AuraPalette;
    public var statusTag as Lang.String = "[SYSTEM ACTIVE]";
    public var bannerText as Lang.String = "SYSTEM ONLINE";
    public var questCleared as Lang.Boolean = false;

    function initialize() {
        palette = AuraTheme.paletteFor(:SYSTEM_DEFAULT);
    }
}

// Idempotent RPG progression engine backed by Toybox.Application.Storage.
// Never mutates cumulative XP inside high-frequency render calls; caches
// full evaluation for WarriorConfig.CACHE_INTERVAL_SECS and commits past
// days once per integer YYYYMMDD date rollover.
class WarriorEngine {
    // Storage keys
    private const KEY_COMMITTED_XP = "w_committed_xp";
    private const KEY_LAST_DATE = "w_last_date";
    private const KEY_LAST_TODAY_XP = "w_last_today_xp";
    private const KEY_LAST_STEPS = "w_last_steps";
    private const KEY_DAY_START_WMOD = "w_day_start_wmod";
    private const KEY_DAY_START_WVIG = "w_day_start_wvig";
    private const KEY_STREAK_DAYS = "w_streak_days";
    private const KEY_RHR_BASELINE = "w_rhr_baseline";
    private const KEY_RHR_DATE = "w_rhr_date";
    private const KEY_BACKFILLED_DATES = "w_backfilled_dates";

    private var _lastEvalMs as Lang.Number = -1;
    private var _cachedDayKey as Lang.Number = 0;
    private var _cachedState as WarriorState? = null;

    function initialize() {}

    // ── Pure, unit-testable progression helpers ──────────────────────────────

    // Computes non-negative XP for a single day from real physiological workload.
    // Includes active-calorie strength credit (activeCalories / 15) and recovery bonus
    // for sleep >= 80, with zero punitive 0.5x XP debuffs.
    static function computeDayXP(
        steps as Lang.Number,
        modMins as Lang.Number,
        vigMins as Lang.Number,
        activeCalories as Lang.Number,
        sleepScore as Lang.Number?,
        streakDays as Lang.Number
    ) as Lang.Number {
        var safeSteps = steps > 0 ? steps : 0;
        var safeMod = modMins > 0 ? modMins : 0;
        var safeVig = vigMins > 0 ? vigMins : 0;
        var safeCal = activeCalories > 0 ? activeCalories : 0;

        var neatXP = safeSteps / 100;
        var trainXP = (safeMod * 4) + (safeVig * 10);
        var strengthXP = safeCal / 15;
        var recoveryBonus = (sleepScore != null && sleepScore >= 80) ? 100 : 0;

        var mult = (streakDays >= 3) ? 1.15 : 1.0;
        var xp = Math.floor((neatXP + trainXP + strengthXP + recoveryBonus) * mult).toNumber();
        return xp > 0 ? xp : 0;
    }

    // Computes weekly-delta minutes safely across Monday weekly counter resets.
    // Returns [deltaMinutes, resetSnapshotToZero (0 or 1)].
    static function computeMondaySafeDelta(
        currentWeekly as Lang.Number,
        dayStartSnapshot as Lang.Number
    ) as Lang.Array<Lang.Number> {
        var safeCurr = currentWeekly > 0 ? currentWeekly : 0;
        var safeSnap = dayStartSnapshot > 0 ? dayStartSnapshot : 0;
        if (safeCurr < safeSnap) {
            // Monday rollover detected: Garmin reset weekly counter below stored start snapshot.
            return [safeCurr, 1];
        }
        return [safeCurr - safeSnap, 0];
    }

    // Resolves today's minutes preferring direct daily activeMinutesDay when higher
    // than the Monday-safe weekly delta (handles mid-day fresh installs cleanly).
    static function resolveTodayMinutes(
        directDaily as Lang.Number,
        currentWeekly as Lang.Number,
        dayStartSnapshot as Lang.Number
    ) as Lang.Number {
        var deltaRes = computeMondaySafeDelta(currentWeekly, dayStartSnapshot);
        var delta = deltaRes[0];
        var direct = directDaily > 0 ? directDaily : 0;
        return direct > delta ? direct : delta;
    }

    // Quadratic RPG level curve: Lv 1 = 0..249, Lv 2 = 250..999, Lv 3 = 1000..2249...
    static function levelForXP(totalXP as Lang.Number) as Lang.Number {
        var xp = totalXP > 0 ? totalXP : 0;
        return Math.floor(Math.sqrt(xp.toFloat() / 250.0)).toNumber() + 1;
    }

    static function floorXPForLevel(lvl as Lang.Number) as Lang.Number {
        var n = lvl > 1 ? (lvl - 1) : 0;
        return n * n * 250;
    }

    // Composite Rank driven by aerobic fitness (VO2 Max), Training Status, Level, and Weekly Volume
    // so Rank remains rewarding even when Garmin VO2 Max temporarily plateaus.
    static function computeRank(
        level as Lang.Number,
        vo2Max as Lang.Number?,
        trainingStatus as Lang.String?,
        weeklyTotalMins as Lang.Number
    ) as Lang.String {
        var score = 0;

        // Aerobic capacity contribution (0..60)
        if (vo2Max != null) {
            if (vo2Max >= 58) { score += 60; }
            else if (vo2Max >= 54) { score += 50; }
            else if (vo2Max >= 50) { score += 42; }
            else if (vo2Max >= 46) { score += 32; }
            else if (vo2Max >= 42) { score += 22; }
            else { score += 12; }
        } else {
            // Fallback contribution if VO2 hasn't been calibrated yet
            score += 24;
        }

        // Consistency level contribution (0..25)
        var lvlPts = level * 2;
        if (lvlPts > 25) { lvlPts = 25; }
        score += lvlPts;

        // Weekly intensity output contribution (0..15)
        if (weeklyTotalMins >= WarriorConfig.WEEKLY_INTENSITY_GOAL) { score += 15; }
        else if (weeklyTotalMins >= (WarriorConfig.WEEKLY_INTENSITY_GOAL * 2) / 3) { score += 10; }
        else if (weeklyTotalMins >= WarriorConfig.WEEKLY_INTENSITY_GOAL / 3) { score += 5; }

        if (AuraTheme.containsStatus(trainingStatus, "PEAKING") && score >= 75) {
            return "S+";
        }
        if (score >= 82) { return "S"; }
        if (score >= 68) { return "A"; }
        if (score >= 54) { return "B"; }
        if (score >= 40) { return "C"; }
        if (score >= 28) { return "D"; }
        return "E";
    }

    static function saiyanBadgeForRank(rank as Lang.String) as Lang.String {
        if (rank.equals("S+")) { return "MUI"; }
        if (rank.equals("S")) { return "SSJ GOD"; }
        if (rank.equals("A")) { return "SAIYAN"; }
        if (rank.equals("B")) { return "WARRIOR"; }
        if (rank.equals("C")) { return "ELITE"; }
        return "ROOKIE";
    }

    static function saiyanTitleForRank(rank as Lang.String) as Lang.String {
        if (rank.equals("S+")) { return "ULTRA INSTINCT"; }
        if (rank.equals("S")) { return "SUPER SAIYAN GOD"; }
        if (rank.equals("A")) { return "ELITE SAIYAN"; }
        if (rank.equals("B")) { return "SAIYAN WARRIOR"; }
        if (rank.equals("C")) { return "LOW-CLASS ELITE"; }
        return "INITIATE";
    }

    // ── Stateful Storage-backed evaluation ───────────────────────────────────

    function evaluate(snap as TelemetrySnapshot, forceRefresh as Lang.Boolean) as WarriorState {
        return evaluateWithCache(snap, forceRefresh, WarriorConfig.CACHE_INTERVAL_SECS);
    }

    // AOD-only evaluation throttles Storage reconciliation to AOD_CACHE_INTERVAL_SECS
    // while still refreshing live presentation fields cheaply from the AOD snapshot.
    function evaluateForAod(snap as TelemetrySnapshot, forceRefresh as Lang.Boolean) as WarriorState {
        return evaluateWithCache(snap, forceRefresh, WarriorConfig.AOD_CACHE_INTERVAL_SECS);
    }

    private function evaluateWithCache(
        snap as TelemetrySnapshot,
        forceRefresh as Lang.Boolean,
        cacheIntervalSecs as Lang.Number
    ) as WarriorState {
        var nowMs = System.getTimer();
        var todayKey = snap.dateKey;
        if (todayKey <= 0) {
            var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            todayKey = nowInfo.year * 10000 + (nowInfo.month as Lang.Number) * 100 + nowInfo.day;
        }

        var dayChanged = (_cachedDayKey > 0 && todayKey != _cachedDayKey);
        var elapsed = nowMs - _lastEvalMs;
        if (
            !forceRefresh
            && _cachedState != null
            && _lastEvalMs >= 0
            && elapsed >= 0
            && elapsed < (cacheIntervalSecs * 1000)
            && !dayChanged
        ) {
            // Storage-backed XP reconciliation stays cached, but live presentation
            // (Aura mode, quest completion, rank, status text) tracks fresh telemetry
            // immediately so crossing the step goal or a recovery threshold never lags.
            var cached = _cachedState as WarriorState;
            refreshLiveState(cached, snap);
            return cached;
        }

        var state = evaluateWithDate(snap, todayKey);
        _cachedState = state;
        _lastEvalMs = nowMs;
        _cachedDayKey = todayKey;
        return state;
    }

    // Recomputes cheap, read-only presentation fields from the live snapshot.
    private function refreshLiveState(state as WarriorState, snap as TelemetrySnapshot) as Void {
        var auraMode = AuraTheme.selectMode(snap, state.rhrBaseline, WarriorConfig.FORCE_THEME);
        if (auraMode != state.auraMode) {
            state.auraMode = auraMode;
            state.palette = AuraTheme.paletteFor(auraMode);
        }
        state.questCleared = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);
        state.rank = computeRank(state.level, snap.vo2Max, snap.trainingStatus, snap.weeklyTotalMins);
        state.rankBadge = saiyanBadgeForRank(state.rank);
        state.rankTitle = saiyanTitleForRank(state.rank);
        state.statusTag = buildStatusTag(snap, state.rhrBaseline, auraMode, state.streakDays);
        state.bannerText = buildBannerText(snap, auraMode, state.questCleared);
    }

    function evaluateWithDate(snap as TelemetrySnapshot, todayKey as Lang.Number) as WarriorState {
        var committed = nonNegative(readIntStorage(KEY_COMMITTED_XP, 0));
        var lastDate = readIntOrNull(KEY_LAST_DATE);
        var lastTodayXP = nonNegative(readIntStorage(KEY_LAST_TODAY_XP, 0));
        var lastSteps = nonNegative(readIntStorage(KEY_LAST_STEPS, 0));
        var startWMod = nonNegative(readIntStorage(KEY_DAY_START_WMOD, snap.weeklyModMins));
        var startWVig = nonNegative(readIntStorage(KEY_DAY_START_WVIG, snap.weeklyVigMins));
        var streak = nonNegative(readIntStorage(KEY_STREAK_DAYS, 0));
        var rhrBase = readFloatOrNull(KEY_RHR_BASELINE);
        if (rhrBase != null && (rhrBase < 25.0f || rhrBase > 220.0f)) {
            rhrBase = null;
        }
        var rhrDate = readIntOrNull(KEY_RHR_DATE);
        var backfilled = readIntArrayStorage(KEY_BACKFILLED_DATES);

        // 1. Handle midnight rollover idempotently (commits lastTodayXP exactly once)
        if (lastDate == null) {
            lastDate = todayKey;
            Storage.setValue(KEY_LAST_DATE, todayKey);
            Storage.setValue(KEY_DAY_START_WMOD, snap.weeklyModMins);
            Storage.setValue(KEY_DAY_START_WVIG, snap.weeklyVigMins);
            startWMod = snap.weeklyModMins;
            startWVig = snap.weeklyVigMins;
        } else if (todayKey > lastDate) {
            // The stored lastTodayXP can be stale if the watch face was not opened
            // late in the day. Prefer the completed day's history record when it
            // yields more XP (taking the max avoids double-counting and preserves
            // sleep bonuses already captured in lastTodayXP).
            var commitXP = lastTodayXP;
            var rollSteps = lastSteps;
            var histMatch = findHistoryDay(snap.historyDays, lastDate);
            if (histMatch != null) {
                var hSteps = recNumber(histMatch, :steps, 0);
                var hMod = recNumber(histMatch, :modMins, 0);
                var hVig = recNumber(histMatch, :vigMins, 0);
                var hCal = recNumber(histMatch, :activeCal, 0);
                var hXP = computeDayXP(hSteps, hMod, hVig, hCal, null, streak);
                if (hXP > commitXP) { commitXP = hXP; }
                if (hSteps > rollSteps) { rollSteps = hSteps; }
            }

            committed += commitXP;
            if (snap.stepGoal > 0 && rollSteps >= (snap.stepGoal * 4) / 5) {
                streak += 1;
            } else {
                streak = 0;
            }
            backfilled = appendUniqueDate(backfilled, lastDate);

            lastTodayXP = 0;
            lastSteps = 0;
            lastDate = todayKey;

            // Handle Monday weekly reset on rollover
            var modCheck = computeMondaySafeDelta(snap.weeklyModMins, startWMod);
            var vigCheck = computeMondaySafeDelta(snap.weeklyVigMins, startWVig);
            startWMod = modCheck[1] == 1 ? 0 : snap.weeklyModMins;
            startWVig = vigCheck[1] == 1 ? 0 : snap.weeklyVigMins;

            Storage.setValue(KEY_COMMITTED_XP, committed);
            Storage.setValue(KEY_STREAK_DAYS, streak);
            Storage.setValue(KEY_LAST_DATE, todayKey);
            Storage.setValue(KEY_LAST_TODAY_XP, 0);
            Storage.setValue(KEY_LAST_STEPS, 0);
            Storage.setValue(KEY_DAY_START_WMOD, startWMod);
            Storage.setValue(KEY_DAY_START_WVIG, startWVig);
            Storage.setValue(KEY_BACKFILLED_DATES, backfilled);
        }

        // 2. Backfill up to 7 missed days from ActivityMonitor.getHistory() without double-counting.
        // History is oldest -> newest, so the streak evolves chronologically through missed days.
        if (snap.historyDays != null && snap.historyDays.size() > 0) {
            var didBackfill = false;
            for (var i = 0; i < snap.historyDays.size(); i++) {
                var dayRec = snap.historyDays[i];
                var dKey = recNumberOrNull(dayRec, :dateKey);
                if (dKey == null || dKey >= todayKey) {
                    continue;
                }
                if (!containsInt(backfilled, dKey)) {
                    var dSteps = recNumber(dayRec, :steps, 0);
                    var dMod = recNumber(dayRec, :modMins, 0);
                    var dVig = recNumber(dayRec, :vigMins, 0);
                    var dCal = recNumber(dayRec, :activeCal, 0);
                    committed += computeDayXP(dSteps, dMod, dVig, dCal, null, streak);
                    if (snap.stepGoal > 0 && dSteps >= (snap.stepGoal * 4) / 5) {
                        streak += 1;
                    } else {
                        streak = 0;
                    }
                    backfilled = appendUniqueDate(backfilled, dKey);
                    didBackfill = true;
                }
            }
            if (didBackfill) {
                Storage.setValue(KEY_COMMITTED_XP, committed);
                Storage.setValue(KEY_BACKFILLED_DATES, backfilled);
                Storage.setValue(KEY_STREAK_DAYS, streak);
            }
        }

        // 3. Handle mid-day Monday weekly rollover without negative deltas
        var modDeltaRes = computeMondaySafeDelta(snap.weeklyModMins, startWMod);
        if (modDeltaRes[1] == 1) {
            startWMod = 0;
            Storage.setValue(KEY_DAY_START_WMOD, 0);
        }
        var vigDeltaRes = computeMondaySafeDelta(snap.weeklyVigMins, startWVig);
        if (vigDeltaRes[1] == 1) {
            startWVig = 0;
            Storage.setValue(KEY_DAY_START_WVIG, 0);
        }

        var effMod = resolveTodayMinutes(snap.todayModMins, snap.weeklyModMins, startWMod);
        var effVig = resolveTodayMinutes(snap.todayVigMins, snap.weeklyVigMins, startWVig);

        // 4. Rolling 7-day Resting HR baseline (updated at most once per day)
        if (snap.restingHR != null) {
            if (rhrBase == null) {
                rhrBase = snap.restingHR.toFloat();
                Storage.setValue(KEY_RHR_BASELINE, rhrBase);
                Storage.setValue(KEY_RHR_DATE, todayKey);
            } else if (rhrDate == null || todayKey > rhrDate) {
                rhrBase = (rhrBase * 6.0 + snap.restingHR.toFloat()) / 7.0;
                Storage.setValue(KEY_RHR_BASELINE, rhrBase);
                Storage.setValue(KEY_RHR_DATE, todayKey);
            }
        }

        // 5. Compute live today XP (overwrites today's snapshot cleanly, never adds cumulatively)
        var todayXP = computeDayXP(
            snap.steps,
            effMod,
            effVig,
            snap.activeCalories,
            snap.sleepScore,
            streak
        );

        if (todayXP != lastTodayXP) {
            Storage.setValue(KEY_LAST_TODAY_XP, todayXP);
        }
        if (snap.steps != lastSteps) {
            Storage.setValue(KEY_LAST_STEPS, snap.steps);
        }

        var totalXP = WarriorConfig.BASE_XP_SEED + committed + todayXP;
        if (totalXP < 0) { totalXP = 0; }

        var level = levelForXP(totalXP);
        var floorXP = floorXPForLevel(level);
        var nextXP = floorXPForLevel(level + 1);
        var span = nextXP - floorXP;
        var prog = span > 0 ? (totalXP - floorXP).toFloat() / span.toFloat() : 0.0;
        if (prog < 0.0) { prog = 0.0; }
        if (prog > 1.0) { prog = 1.0; }

        var auraMode = AuraTheme.selectMode(snap, rhrBase, WarriorConfig.FORCE_THEME);
        var palette = AuraTheme.paletteFor(auraMode);

        var state = new WarriorState();
        state.totalXP = totalXP;
        state.todayXP = todayXP;
        state.committedXP = committed;
        state.level = level;
        state.levelFloorXP = floorXP;
        state.nextLevelXP = nextXP;
        state.levelProgress = prog;
        state.streakDays = streak;
        state.rhrBaseline = rhrBase;
        state.auraMode = auraMode;
        state.palette = palette;
        state.questCleared = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);
        state.rank = computeRank(level, snap.vo2Max, snap.trainingStatus, snap.weeklyTotalMins);
        state.rankBadge = saiyanBadgeForRank(state.rank);
        state.rankTitle = saiyanTitleForRank(state.rank);

        state.statusTag = buildStatusTag(snap, rhrBase, auraMode, streak);
        state.bannerText = buildBannerText(snap, auraMode, state.questCleared);
        return state;
    }

    private function buildStatusTag(
        snap as TelemetrySnapshot,
        rhrBase as Lang.Float?,
        auraMode as Lang.Symbol,
        streak as Lang.Number
    ) as Lang.String {
        if (auraMode == :RECOVERY_FOCUS) {
            return "[RECOVERY FOCUS]";
        }
        var rhrStable = (snap.restingHR == null || rhrBase == null || snap.restingHR.toFloat() < (rhrBase + 4.0));
        if (snap.sleepScore != null && snap.sleepScore >= 80 && rhrStable) {
            return "[BUFF: PEAK REC]";
        }
        if (streak >= 3) {
            return "[BUFF: STREAK x" + streak + "]";
        }
        if (auraMode == :ULTRA_INSTINCT) {
            return "[ULTRA INSTINCT]";
        }
        if (auraMode == :PEAK_COMBAT) {
            return "[COMBAT READY]";
        }
        if (auraMode == :AWAKENED) {
            return "[AWAKENED]";
        }
        return "[SYSTEM ACTIVE]";
    }

    private function buildBannerText(
        snap as TelemetrySnapshot,
        auraMode as Lang.Symbol,
        questCleared as Lang.Boolean
    ) as Lang.String {
        if (auraMode == :RECOVERY_FOCUS) {
            return "RECOVERY FOCUS";
        }
        if (auraMode == :ULTRA_INSTINCT) {
            return "ULTRA INSTINCT";
        }
        if (auraMode == :PEAK_COMBAT) {
            return "COMBAT READY";
        }
        if (questCleared) {
            return "QUEST CLEARED";
        }
        if (snap.recoveryHours != null && snap.recoveryHours >= 1.0) {
            return "REC: " + Math.round(snap.recoveryHours).toNumber() + "H COOLDOWN";
        }
        return "SYSTEM ONLINE";
    }

    private function readIntStorage(key as Lang.String, fallback as Lang.Number) as Lang.Number {
        var v = readIntOrNull(key);
        return v != null ? v : fallback;
    }

    private function readIntOrNull(key as Lang.String) as Lang.Number? {
        var v = Storage.getValue(key);
        if (v instanceof Lang.Number) { return v; }
        if (v instanceof Lang.Float || v instanceof Lang.Long || v instanceof Lang.Double) {
            return (v as Lang.Numeric).toNumber();
        }
        return null;
    }

    private function readFloatOrNull(key as Lang.String) as Lang.Float? {
        var v = Storage.getValue(key);
        if (v instanceof Lang.Float) { return v; }
        if (v instanceof Lang.Number || v instanceof Lang.Long || v instanceof Lang.Double) {
            return (v as Lang.Numeric).toFloat();
        }
        return null;
    }

    private function readIntArrayStorage(key as Lang.String) as Lang.Array<Lang.Number> {
        var out = [] as Lang.Array<Lang.Number>;
        var v = null;
        try {
            v = Storage.getValue(key);
        } catch (e) {
            v = null;
        }
        if (v instanceof Lang.Array) {
            var arr = v as Lang.Array;
            for (var i = 0; i < arr.size(); i++) {
                var item = arr[i];
                if (item instanceof Lang.Number) {
                    out.add(item as Lang.Number);
                } else if (item instanceof Lang.Long || item instanceof Lang.Float || item instanceof Lang.Double) {
                    out.add((item as Lang.Numeric).toNumber());
                }
            }
        }
        return out;
    }

    static function nonNegative(v as Lang.Number) as Lang.Number {
        return v > 0 ? v : 0;
    }

    private function findHistoryDay(
        days as Lang.Array<Lang.Dictionary>,
        dateKey as Lang.Number
    ) as Lang.Dictionary? {
        for (var i = 0; i < days.size(); i++) {
            var rec = days[i];
            var dk = recNumberOrNull(rec, :dateKey);
            if (dk != null && dk == dateKey) {
                return rec;
            }
        }
        return null;
    }

    private function recNumberOrNull(rec as Lang.Dictionary, key as Lang.Symbol) as Lang.Number? {
        var v = rec.get(key);
        if (v instanceof Lang.Number) { return v as Lang.Number; }
        if (v instanceof Lang.Long || v instanceof Lang.Float || v instanceof Lang.Double) {
            return (v as Lang.Numeric).toNumber();
        }
        return null;
    }

    private function recNumber(rec as Lang.Dictionary, key as Lang.Symbol, fallback as Lang.Number) as Lang.Number {
        var v = recNumberOrNull(rec, key);
        return v != null ? v : fallback;
    }

    private function containsInt(arr as Lang.Array<Lang.Number>, target as Lang.Number) as Lang.Boolean {
        for (var i = 0; i < arr.size(); i++) {
            if (arr[i] == target) { return true; }
        }
        return false;
    }

    private function appendUniqueDate(arr as Lang.Array<Lang.Number>, dateKey as Lang.Number) as Lang.Array<Lang.Number> {
        if (!containsInt(arr, dateKey)) {
            arr.add(dateKey);
        }
        // Keep last 14 entries bounded so Storage stays tiny
        while (arr.size() > 14) {
            arr.remove(arr[0]);
        }
        return arr;
    }
}
