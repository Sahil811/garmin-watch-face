using Toybox.Activity;
using Toybox.ActivityMonitor;
using Toybox.Complications;
using Toybox.Lang;
using Toybox.Math;
using Toybox.SensorHistory;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.UserProfile;

// Clean immutable-style telemetry bundle consumed by WarriorEngine & WarriorHudView.
class TelemetrySnapshot {
    public var bodyBattery as Lang.Number? = null;
    public var stress as Lang.Number? = null;
    public var recoveryHours as Lang.Float? = null;
    public var sleepScore as Lang.Number? = null;
    public var trainingStatus as Lang.String? = null;
    public var vo2Max as Lang.Number? = null;
    public var vo2Trend as Lang.String = ""; // "^", "=", "v", or ""
    public var restingHR as Lang.Number? = null;
    public var liveHR as Lang.Number? = null;

    public var steps as Lang.Number = 0;
    public var stepGoal as Lang.Number = WarriorConfig.DAILY_STEP_QUEST;
    public var todayModMins as Lang.Number = 0;
    public var todayVigMins as Lang.Number = 0;
    public var weeklyModMins as Lang.Number = 0;
    public var weeklyVigMins as Lang.Number = 0;
    public var weeklyTotalMins as Lang.Number = 0;
    public var activeCalories as Lang.Number = 0;

    public var batteryPct as Lang.Number = 100;
    public var isCharging as Lang.Boolean = false;

    // Normalized 0..100 sparkline samples (-1 = gap)
    public var sparkline as Lang.Array<Lang.Number> = [] as Lang.Array<Lang.Number>;

    // Historical daily records (up to 7 completed past days, oldest -> newest)
    // Each entry: { :dateKey => "YYYY-MM-DD", :steps => Number, :modMins => Number, :vigMins => Number, :activeCal => Number }
    public var historyDays as Lang.Array<Lang.Dictionary> = [] as Lang.Array<Lang.Dictionary>;

    function initialize() {}
}

// Null-safe telemetry aggregator with 3-minute heavy-query caching.
// High-power onUpdate() runs at 1 Hz on AMOLED, so SensorHistory, UserProfile,
// and ActivityMonitor.getHistory() are cached for WarriorConfig.CACHE_INTERVAL_SECS
// while live HR and system battery update cleanly.
class TelemetryManager {
    private var _bbId as Complications.Id? = null;
    private var _stressId as Complications.Id? = null;
    private var _recId as Complications.Id? = null;
    private var _sleepId as Complications.Id? = null;
    private var _trainId as Complications.Id? = null;
    private var _stepsId as Complications.Id? = null;
    private var _hrId as Complications.Id? = null;
    private var _intMinId as Complications.Id? = null;

    private const FAST_CACHE_MS = 2000;

    private var _lastHeavyRefreshEpoch as Lang.Number = -1;
    private var _lastFastRefreshMs as Lang.Number = -10000;
    private var _cachedSnapshot as TelemetrySnapshot? = null;
    private var _lastVo2Val as Lang.Number? = null;

    function initialize() {
        if (Toybox has :Complications) {
            _bbId = createCompId(Complications.COMPLICATION_TYPE_BODY_BATTERY);
            _stressId = createCompId(Complications.COMPLICATION_TYPE_STRESS);
            _recId = createCompId(Complications.COMPLICATION_TYPE_RECOVERY_TIME);
            _trainId = createCompId(Complications.COMPLICATION_TYPE_TRAINING_STATUS);
            _stepsId = createCompId(Complications.COMPLICATION_TYPE_STEPS);
            _hrId = createCompId(Complications.COMPLICATION_TYPE_HEART_RATE);
            if (Complications has :COMPLICATION_TYPE_SLEEP_SCORE) {
                _sleepId = createCompId(Complications.COMPLICATION_TYPE_SLEEP_SCORE);
            }
            if (Complications has :COMPLICATION_TYPE_INTENSITY_MINUTES) {
                _intMinId = createCompId(Complications.COMPLICATION_TYPE_INTENSITY_MINUTES);
            }
        }
    }

    private function createCompId(compType) as Complications.Id? {
        try {
            return new Complications.Id(compType);
        } catch (e) {
            return null;
        }
    }

    // Returns cached snapshot refreshed every 3 minutes for heavy queries,
    // with live HR, steps & system battery throttled cleanly to ~1 Hz even during 20 FPS comet sweeps.
    function getSnapshot(forceRefresh as Lang.Boolean) as TelemetrySnapshot {
        var nowEpoch = Time.now().value();
        var nowMs = System.getTimer();
        var needsHeavy = forceRefresh
            || _cachedSnapshot == null
            || _lastHeavyRefreshEpoch < 0
            || (nowEpoch - _lastHeavyRefreshEpoch >= WarriorConfig.CACHE_INTERVAL_SECS);

        if (needsHeavy) {
            _cachedSnapshot = buildFullSnapshot(nowEpoch);
            _lastHeavyRefreshEpoch = nowEpoch;
            _lastFastRefreshMs = nowMs;
        } else {
            var dt = nowMs - _lastFastRefreshMs;
            if (dt < 0 || dt >= FAST_CACHE_MS) {
                refreshFastMetrics(_cachedSnapshot as TelemetrySnapshot);
                _lastFastRefreshMs = nowMs;
            }
        }

        return _cachedSnapshot as TelemetrySnapshot;
    }

    // Exposes complication IDs for touch-and-hold deep links.
    function getComplicationIdForZone(zone as Lang.Symbol) as Complications.Id? {
        if (zone == :BODY_BATTERY) { return _bbId; }
        if (zone == :STEPS) { return _stepsId; }
        if (zone == :RECOVERY) { return _recId; }
        if (zone == :SLEEP) { return _sleepId; }
        if (zone == :TRAINING_STATUS) { return _trainId; }
        if (zone == :INTENSITY_MINUTES) { return _intMinId; }
        if (zone == :HEART_RATE) { return _hrId; }
        if (zone == :STRESS) { return _stressId; }
        return null;
    }

    function safeGetComplication(id as Complications.Id?) as Complications.Complication? {
        if (id == null || !(Toybox has :Complications)) {
            return null;
        }
        try {
            return Complications.getComplication(id);
        } catch (e) {
            return null;
        }
    }

    private function refreshFastMetrics(snap as TelemetrySnapshot) as Void {
        snap.liveHR = readLiveHeartRate();
        var stats = System.getSystemStats();
        if (stats != null) {
            snap.batteryPct = clampInt(Math.round(stats.battery).toNumber(), 0, 100);
            snap.isCharging = (stats.charging == true);
        }
        var info = ActivityMonitor.getInfo();
        if (info != null && info.steps != null) {
            snap.steps = info.steps;
        }
    }

    private function buildFullSnapshot(nowEpoch as Lang.Number) as TelemetrySnapshot {
        var snap = new TelemetrySnapshot();
        refreshFastMetrics(snap);

        // 1. Complications (null-safe)
        snap.bodyBattery = readNumericComplication(_bbId);
        if (snap.bodyBattery == null) {
            snap.bodyBattery = readLatestBodyBatteryFallback();
        }
        snap.stress = readNumericComplication(_stressId);

        var recMins = readNumericComplication(_recId);
        if (recMins != null) {
            snap.recoveryHours = recMins.toFloat() / 60.0;
        }

        snap.sleepScore = readNumericComplication(_sleepId);
        snap.trainingStatus = readStringComplication(_trainId);

        // 2. UserProfile (VO2 Max & Resting HR)
        var profile = null;
        try {
            profile = UserProfile.getProfile();
        } catch (e) {
            profile = null;
        }
        if (profile != null) {
            if (profile.vo2maxRunning != null) {
                var vo2 = (profile.vo2maxRunning as Lang.Numeric).toNumber();
                snap.vo2Max = vo2;
                snap.vo2Trend = computeVo2Trend(vo2);
            }
            if (profile.restingHeartRate != null) {
                snap.restingHR = (profile.restingHeartRate as Lang.Numeric).toNumber();
            }
        }

        // 3. ActivityMonitor (Steps, Active Minutes, Active Calories)
        var info = ActivityMonitor.getInfo();
        if (info != null) {
            if (info.steps != null) {
                snap.steps = info.steps;
            }
            snap.stepGoal = WarriorConfig.DAILY_STEP_QUEST;

            if (info.activeMinutesDay != null) {
                snap.todayModMins = info.activeMinutesDay.moderate != null ? info.activeMinutesDay.moderate : 0;
                snap.todayVigMins = info.activeMinutesDay.vigorous != null ? info.activeMinutesDay.vigorous : 0;
            }
            if (info.activeMinutesWeek != null) {
                snap.weeklyModMins = info.activeMinutesWeek.moderate != null ? info.activeMinutesWeek.moderate : 0;
                snap.weeklyVigMins = info.activeMinutesWeek.vigorous != null ? info.activeMinutesWeek.vigorous : 0;
                snap.weeklyTotalMins = info.activeMinutesWeek.total != null
                    ? info.activeMinutesWeek.total
                    : (snap.weeklyModMins + snap.weeklyVigMins * 2);
            }
            if (info.calories != null) {
                var restCal = estimateRestCaloriesToNow(profile);
                var active = info.calories - restCal;
                snap.activeCalories = active > 0 ? active : 0;
            }
        }

        // 4. Biofeedback Sparkline (SensorHistory)
        snap.sparkline = sampleSparkline(nowEpoch, snap.restingHR);

        // 5. Up to 7-day history for XP gap backfill
        snap.historyDays = readHistoryDays(profile);

        return snap;
    }

    private function readNumericComplication(id as Complications.Id?) as Lang.Number? {
        var comp = safeGetComplication(id);
        if (comp == null || comp.value == null) {
            return null;
        }
        if (comp.value instanceof Lang.Number || comp.value instanceof Lang.Float || comp.value instanceof Lang.Long || comp.value instanceof Lang.Double) {
            return (comp.value as Lang.Numeric).toNumber();
        }
        return null;
    }

    private function readStringComplication(id as Complications.Id?) as Lang.String? {
        var comp = safeGetComplication(id);
        if (comp == null || comp.value == null) {
            return null;
        }
        return comp.value.toString();
    }

    private function readLiveHeartRate() as Lang.Number? {
        try {
            var actInfo = Activity.getActivityInfo();
            if (actInfo != null && actInfo.currentHeartRate != null) {
                return actInfo.currentHeartRate;
            }
        } catch (e) {}

        try {
            var hist = ActivityMonitor.getHeartRateHistory(1, true);
            if (hist != null) {
                var sample = hist.next();
                if (sample != null && sample.heartRate != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                    return sample.heartRate;
                }
            }
        } catch (e) {}

        var compHr = readNumericComplication(_hrId);
        return compHr;
    }

    private function readLatestBodyBatteryFallback() as Lang.Number? {
        if (!(Toybox has :SensorHistory) || !(SensorHistory has :getBodyBatteryHistory)) {
            return null;
        }
        try {
            var iter = SensorHistory.getBodyBatteryHistory({
                :period => 1,
                :order => SensorHistory.ORDER_NEWEST_FIRST
            });
            if (iter != null) {
                var sample = iter.next();
                if (sample != null && sample.data != null) {
                    return (sample.data as Lang.Numeric).toNumber();
                }
            }
        } catch (e) {}
        return null;
    }

    private function computeVo2Trend(currentVo2 as Lang.Number) as Lang.String {
        if (_lastVo2Val == null) {
            _lastVo2Val = currentVo2;
            return "=";
        }
        if (currentVo2 > _lastVo2Val) {
            _lastVo2Val = currentVo2;
            return "^";
        }
        if (currentVo2 < _lastVo2Val) {
            _lastVo2Val = currentVo2;
            return "v";
        }
        return "=";
    }

    // Shared daily BMR calculation (Mifflin/Harris pattern from segment34mk3).
    private function computeDailyBmr(profile, year as Lang.Number) as Lang.Float {
        var bmr = 1650.0;
        if (profile != null && profile.birthYear != null && profile.weight != null && profile.height != null) {
            var age = year - profile.birthYear;
            var weightKg = profile.weight / 1000.0;
            bmr = (profile.gender == UserProfile.GENDER_MALE)
                ? (5.2 - 6.116 * age + 7.628 * profile.height + 12.2 * weightKg)
                : (-197.6 - 6.116 * age + 7.628 * profile.height + 12.2 * weightKg);
            if (bmr < 900.0) {
                bmr = 1400.0;
            }
        }
        return bmr;
    }

    private function estimateRestCaloriesToNow(profile) as Lang.Number {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var bmrDaily = computeDailyBmr(profile, nowInfo.year);
        var minsToday = (nowInfo.hour * 60) + nowInfo.min;
        var restSoFar = Math.round((minsToday * bmrDaily) / 1440.0).toNumber();
        return restSoFar > 0 ? restSoFar : 0;
    }

    private function estimateDailyFullBmr(profile) as Lang.Number {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return Math.round(computeDailyBmr(profile, nowInfo.year)).toNumber();
    }

    // Bucketed SensorHistory sparkline (memory-safe, adapted from segment34mk3 GraphRenderer).
    private function sampleSparkline(nowEpoch as Lang.Number, restingHR as Lang.Number?) as Lang.Array<Lang.Number> {
        var buckets = WarriorConfig.GRAPH_BUCKETS;
        var out = new Lang.Array<Lang.Number>[buckets];
        for (var i = 0; i < buckets; i++) {
            out[i] = -1;
        }
        if (!(Toybox has :SensorHistory)) {
            return out;
        }

        var winSecs = WarriorConfig.GRAPH_WINDOW_SECS;
        var dur = new Time.Duration(winSecs);
        var isHrMode = (WarriorConfig.GRAPH_MODE == :HR);
        var iter = null;

        try {
            if (isHrMode) {
                if (!(SensorHistory has :getHeartRateHistory)) { return out; }
                iter = SensorHistory.getHeartRateHistory({
                    :period => dur,
                    :order => SensorHistory.ORDER_OLDEST_FIRST
                }) as SensorHistory.SensorHistoryIterator?;
            } else {
                if (!(SensorHistory has :getStressHistory)) { return out; }
                iter = SensorHistory.getStressHistory({
                    :period => dur,
                    :order => SensorHistory.ORDER_OLDEST_FIRST
                }) as SensorHistory.SensorHistoryIterator?;
            }
        } catch (e) {
            return out;
        }

        if (iter == null) {
            return out;
        }

        var newestMoment = iter.getNewestSampleTime();
        var oldestMoment = iter.getOldestSampleTime();
        var newestEpoch = newestMoment != null ? newestMoment.value() : nowEpoch;
        var oldestEpoch = oldestMoment != null ? oldestMoment.value() : (nowEpoch - winSecs);
        var windowEnd = newestEpoch > oldestEpoch ? newestEpoch : oldestEpoch;
        var windowStart = windowEnd - winSecs;
        var secsPerSlot = winSecs / buckets;
        if (secsPerSlot <= 0) { secsPerSlot = 1; }

        var hrFloor = (restingHR != null && restingHR > 30) ? restingHR : 45;
        var hrMaxObj = iter.getMax();
        var hrMax = hrMaxObj != null ? (hrMaxObj as Lang.Numeric).toNumber() : 160;
        if (hrMax <= hrFloor + 10) { hrMax = hrFloor + 40; }

        var sample = iter.next();
        while (sample != null) {
            if (sample.when != null && sample.data != null) {
                var slot = (sample.when.value() - windowStart) / secsPerSlot;
                if (slot < 0) { slot = 0; }
                if (slot >= buckets) { slot = buckets - 1; }

                var raw = (sample.data as Lang.Numeric).toFloat();
                var norm = -1;
                if (isHrMode) {
                    if (raw > 0 && raw < 255) {
                        norm = clampInt(Math.round(((raw - hrFloor) / (hrMax - hrFloor)) * 100.0).toNumber(), 0, 100);
                    }
                } else {
                    norm = clampInt(Math.round(raw).toNumber(), 0, 100);
                }
                if (norm >= 0) {
                    out[slot] = norm;
                }
            }
            sample = iter.next();
        }
        return out;
    }

    // Reads up to 7 past completed days from ActivityMonitor.getHistory() (oldest -> newest).
    private function readHistoryDays(profile) as Lang.Array<Lang.Dictionary> {
        var days = [] as Lang.Array<Lang.Dictionary>;
        var history = null;
        try {
            history = ActivityMonitor.getHistory();
        } catch (e) {
            return days;
        }
        if (history == null || history.size() == 0) {
            return days;
        }

        var fullBmr = estimateDailyFullBmr(profile);
        var count = history.size() < 7 ? history.size() : 7;
        // ActivityMonitor.getHistory() is newest-first; iterate backwards so output is oldest -> newest.
        for (var i = count - 1; i >= 0; i--) {
            var h = history[i] as ActivityMonitor.History?;
            if (h == null) { continue; }
            var dateKey = null;
            if ((h has :startOfDay) && h.startOfDay != null) {
                var g = Gregorian.info(h.startOfDay as Time.Moment, Time.FORMAT_SHORT);
                dateKey = g.year * 10000 + (g.month as Lang.Number) * 100 + g.day;
            } else {
                var fallbackMoment = Time.now().subtract(new Time.Duration((i + 1) * 86400));
                var g2 = Gregorian.info(fallbackMoment, Time.FORMAT_SHORT);
                dateKey = g2.year * 10000 + (g2.month as Lang.Number) * 100 + g2.day;
            }

            var st = h.steps != null ? h.steps : 0;
            var modM = 0;
            var vigM = 0;
            if (h.activeMinutes != null) {
                modM = h.activeMinutes.moderate != null ? h.activeMinutes.moderate : 0;
                vigM = h.activeMinutes.vigorous != null ? h.activeMinutes.vigorous : 0;
            }
            var actCal = 0;
            if (h.calories != null) {
                var diff = h.calories - fullBmr;
                actCal = diff > 0 ? diff : 0;
            }

            days.add({
                :dateKey => dateKey,
                :steps => st,
                :modMins => modM,
                :vigMins => vigM,
                :activeCal => actCal
            });
        }
        return days;
    }

    private function clampInt(v as Lang.Number, lo as Lang.Number, hi as Lang.Number) as Lang.Number {
        if (v < lo) { return lo; }
        if (v > hi) { return hi; }
        return v;
    }
}
