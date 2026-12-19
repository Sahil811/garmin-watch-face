using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Timer;
using Toybox.WatchUi;

// Google OLED + Yutaka Nakamura Edition HUD view for Garmin Forerunner 970 (454x454 AMOLED).
// Combines Wear OS glanceability & 80/15/5 pure #000000 contrast with dynamic sakuga energy:
//   - Outer 60-tick chronograph bezel + vector rim halo + smooth comet at r = 218
//   - Crisp segmented rails at r = 197 (16 HP, 16 Steps, 12 XP) with white lead cells
//   - Compact 160x152 Goku transformation portrait framed cleanly inside CX +/- 24 hero channel
//   - Fades smoothly to pure #000000 before y = 240 so Focus Band, Bio-Wave, and XP sit on pure black
//   - Battery-safe 2.2s Nakamura Sakuga Surge (impact flash, kinetic slashes, Yutapon shards, step-lightning)
//   - Burn-in-safe hollow wireframe AOD (< 5% lit pixels, zero backdrop) with 5x5 minute pixel shift
class WarriorHudView extends WatchUi.WatchFace {
    private const CX = 227;
    private const CY = 227;

    private var _telemetry as TelemetryManager;
    private var _engine as WarriorEngine;
    private var _inLowPower as Lang.Boolean = false;
    private var _isVisible as Lang.Boolean = false;
    private var _lowBatterySave as Lang.Boolean = false;
    private var _energySaver as Lang.Boolean = false;
    private var _forceEval as Lang.Boolean = true;
    private var _currentAuraMode as Lang.Symbol = :SYSTEM_DEFAULT;
    private var _hasRenderedState as Lang.Boolean = false;
    private var _lastRenderedLevel as Lang.Number = 0;
    private var _fontsLoaded as Lang.Boolean = false;

    // Continuous smooth seconds comet state (high-power wake only)
    private var _cometTimer as Timer.Timer? = null;
    private var _cometTimerActive as Lang.Boolean = false;
    private var _cometIntervalMs as Lang.Number = 0;
    private var _lastClockSec as Lang.Number = -1;
    private var _lastClockMin as Lang.Number = -1;
    private var _secAnchorMs as Lang.Number = 0;
    private var _surgeUntilMs as Lang.Number = -1;

    // Offscreen 454x454 layer cache so 12.5 FPS comet sweeps only blit + draw comet (+ 2.2s surge)
    private var _staticBufRef as Gfx.BufferedBitmapReference? = null;
    private var _bufKey as Lang.String = "";

    private var _gokuBg as WatchUi.BitmapResource? = null;
    private var _gokuBgMode as Lang.Symbol? = null;
    private var _fontSolid as WatchUi.FontResource? = null;
    private var _fontMid as WatchUi.FontResource? = null;
    private var _fontGlass as WatchUi.FontResource? = null;
    private var _fontCore as WatchUi.FontResource? = null;
    private var _fontTiny as WatchUi.FontResource? = null;
    private var _fontMicro as WatchUi.FontResource? = null;
    private var _fontSub as WatchUi.FontResource? = null;
    private var _fontData as WatchUi.FontResource? = null;
    private var _fontFocus as WatchUi.FontResource? = null;

    function initialize() {
        WatchFace.initialize();
        _telemetry = new TelemetryManager();
        _engine = new WarriorEngine();
    }

    function onLayout(dc as Gfx.Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
    }

    function onShow() as Void {
        _isVisible = true;
        _lastClockSec = -1;
        _bufKey = "";
        if (!_inLowPower) {
            startCometTimer();
        }
    }

    function onHide() as Void {
        _isVisible = false;
        stopCometTimer();
        _staticBufRef = null;
        _gokuBg = null;
        _gokuBgMode = null;
        _bufKey = "";
    }

    function onExitSleep() as Void {
        _inLowPower = false;
        // Do not force heavy SensorHistory/ActivityMonitor queries on every wrist raise:
        // TelemetryManager's monotonic 3-minute cache and midnight check handle freshness.
        _lastClockSec = -1;
        _bufKey = "";
        triggerAuraSurge();
        startCometTimer();
        WatchUi.requestUpdate();
    }

    function triggerAuraSurge() as Void {
        if (!_lowBatterySave && !_energySaver && WarriorConfig.ENABLE_LIVE_AURA) {
            _surgeUntilMs = System.getTimer() + WarriorConfig.AURA_SURGE_DURATION_MS;
        }
    }

    function onEnterSleep() as Void {
        _inLowPower = true;
        stopCometTimer();
        _staticBufRef = null;
        _gokuBg = null;
        _gokuBgMode = null;
        _bufKey = "";
        WatchUi.requestUpdate();
    }

    function onCometTick() as Void {
        if (!_inLowPower && _isVisible) {
            WatchUi.requestUpdate();
        } else {
            stopCometTimer();
        }
    }

    static function powerTierFor(batteryPct as Lang.Number, isCharging as Lang.Boolean) as Lang.Symbol {
        if (isCharging) { return :FULL; }
        if (batteryPct <= WarriorConfig.LOW_BATTERY_POWER_SAVE_PCT) { return :LOW; }
        if (batteryPct <= WarriorConfig.ENERGY_SAVE_PCT) { return :ECO; }
        return :FULL;
    }

    private function desiredCometIntervalMs() as Lang.Number {
        if (_lowBatterySave) { return 0; }
        if (_energySaver) { return WarriorConfig.ENERGY_SAVE_COMET_MS; }
        return WarriorConfig.SMOOTH_COMET_MS;
    }

    private function startCometTimer() as Void {
        if (_cometTimerActive || _inLowPower || !_isVisible || _lowBatterySave) {
            return;
        }
        if (!WarriorConfig.SHOW_SECONDS_IN_WAKE) {
            return;
        }
        var intervalMs = desiredCometIntervalMs();
        if (intervalMs <= 0) {
            return;
        }
        try {
            if (_cometTimer == null) {
                _cometTimer = new Timer.Timer();
            }
            (_cometTimer as Timer.Timer).start(method(:onCometTick), intervalMs, true);
            _cometTimerActive = true;
            _cometIntervalMs = intervalMs;
        } catch (e) {
            _cometTimerActive = false;
            _cometIntervalMs = 0;
        }
    }

    private function stopCometTimer() as Void {
        if (_cometTimerActive && _cometTimer != null) {
            try {
                (_cometTimer as Timer.Timer).stop();
            } catch (e) {}
        }
        _cometTimerActive = false;
        _cometIntervalMs = 0;
    }

    function isLowPower() as Lang.Boolean {
        return _inLowPower;
    }

    function getCurrentAuraMode() as Lang.Symbol {
        return _currentAuraMode;
    }

    function getTelemetryManager() as TelemetryManager {
        return _telemetry;
    }

    function onUpdate(dc as Gfx.Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        if (_inLowPower) {
            var aodSnap = _telemetry.getSnapshotForAod(_forceEval);
            var aodState = _engine.evaluateForAod(aodSnap, _forceEval);
            _forceEval = false;
            _currentAuraMode = aodState.auraMode;
            dc.setColor(AuraTheme.BG, AuraTheme.BG);
            dc.clear();
            drawAlwaysOnDisplay(dc, aodSnap, aodState);
            return;
        }

        var snap = _telemetry.getSnapshot(_forceEval);
        var state = _engine.evaluate(snap, _forceEval);
        _forceEval = false;

        // Celebrate live aura transitions and level-ups with one budgeted surge.
        var modeChanged = (_hasRenderedState && state.auraMode != _currentAuraMode);
        var leveledUp = (_hasRenderedState && state.level > _lastRenderedLevel);
        _currentAuraMode = state.auraMode;
        _lastRenderedLevel = state.level;
        _hasRenderedState = true;

        // Three-tier AMOLED power policy: FULL >35%, ECO <=35% (6.25 FPS comet, no
        // surges), LOW <=20% (comet timer off). Charging always runs FULL.
        var tier = powerTierFor(snap.batteryPct, snap.isCharging);
        _lowBatterySave = (tier == :LOW);
        _energySaver = (tier == :ECO);
        if (_lowBatterySave) {
            stopCometTimer();
        } else {
            var wantedMs = desiredCometIntervalMs();
            if (_cometTimerActive && _cometIntervalMs != wantedMs) {
                stopCometTimer();
            }
            if (_isVisible && !_cometTimerActive) {
                startCometTimer();
            }
        }
        if (modeChanged || leveledUp) {
            triggerAuraSurge();
        }

        var clock = System.getClockTime();
        var pal = state.palette;
        ensureFontsLoaded();
        ensureBackdropForMode(state.auraMode);

        var is24H = is24HourClock();
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");

        // The cache key covers every dependency that can change the static layers:
        // telemetry revision (HR/BB/steps/battery/sleep/VO2/weekly/recovery/sparkline/date),
        // engine state (aura/XP/level/rank/quest), minute rollover, and 12/24h mode.
        var key = hStr + ":" + mStr
            + "|" + snap.revision.format("%d")
            + "|" + snap.dateKey.format("%d")
            + "|" + state.auraMode.toString()
            + "|" + state.totalXP.format("%d")
            + "|" + state.todayXP.format("%d")
            + "|" + state.level.format("%d")
            + "|" + state.rank
            + "|" + (is24H ? "24" : "12")
            + "|" + clock.hour.format("%02d");

        var buf = getStaticBuffer();
        if (buf != null) {
            if (!key.equals(_bufKey)) {
                var bufDc = buf.getDc();
                if (bufDc has :setAntiAlias) {
                    bufDc.setAntiAlias(true);
                }
                bufDc.setColor(AuraTheme.BG, AuraTheme.BG);
                bufDc.clear();
                drawStaticHudLayers(bufDc, snap, state, hStr, mStr, is24H, clock.hour);
                _bufKey = key;
            }
            dc.drawBitmap(0, 0, buf);
        } else {
            dc.setColor(AuraTheme.BG, AuraTheme.BG);
            dc.clear();
            drawStaticHudLayers(dc, snap, state, hStr, mStr, is24H, clock.hour);
        }

        // Dynamic smooth comet + optional 2.2s Nakamura Sakuga Surge
        // (Eco <=35% mutes surges; Low <=20% drops the comet timer to 0 ms).
        if (WarriorConfig.SHOW_SECONDS_IN_WAKE) {
            var secDeg = _lowBatterySave ? (clock.sec.toFloat() * 6.0f) : computeContinuousSecDeg(clock);
            HudPrimitives.drawSmoothSecondsComet(dc, CX, CY, secDeg, pal);

            if (WarriorConfig.ENABLE_LIVE_AURA && !_lowBatterySave && !_energySaver && _surgeUntilMs > 0) {
                var nowMs = System.getTimer();
                if (_surgeUntilMs > nowMs) {
                    var surgeRem = _surgeUntilMs - nowMs;
                    if (surgeRem <= WarriorConfig.AURA_SURGE_DURATION_MS + 1000) {
                        HudPrimitives.drawNakamuraSakugaSurge(dc, CX, CY, nowMs, surgeRem, pal);
                    } else {
                        _surgeUntilMs = -1;
                    }
                } else {
                    _surgeUntilMs = -1;
                }
            }

            if (WarriorConfig.SHOW_DIGITAL_SECONDS) {
                var secStr = clock.sec.format("%02d");
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawText(374, 207, uiSubFont(), secStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
        }
    }

    private function computeContinuousSecDeg(clock as System.ClockTime) as Lang.Float {
        var nowTimer = System.getTimer();
        if (_lastClockSec != clock.sec || _lastClockMin != clock.min) {
            _lastClockSec = clock.sec;
            _lastClockMin = clock.min;
            _secAnchorMs = nowTimer;
        }
        var elapsedMs = nowTimer - _secAnchorMs;
        if (elapsedMs < 0) {
            elapsedMs = 0;
            _secAnchorMs = nowTimer;
        } else if (elapsedMs > 980) {
            elapsedMs = 980;
        }
        var secFloat = clock.sec.toFloat() + (elapsedMs.toFloat() / 1000.0f);
        return secFloat * 6.0f;
    }

    private function getStaticBuffer() as Gfx.BufferedBitmap? {
        if (!(Gfx has :createBufferedBitmap)) {
            return null;
        }
        if (_staticBufRef == null) {
            try {
                _staticBufRef = Gfx.createBufferedBitmap({
                    :width => 454,
                    :height => 454,
                    :alphaBlending => Gfx.ALPHA_BLENDING_FULL
                });
            } catch (e) {
                _staticBufRef = null;
                return null;
            }
        }
        return _staticBufRef != null ? (_staticBufRef.get() as Gfx.BufferedBitmap?) : null;
    }

    // ── Burn-In-Safe Always-On Display (AOD) (< 5% Lit Pixels, Zero Backdrop) ──
    private function drawAlwaysOnDisplay(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Void {
        var clock = System.getClockTime();
        var is24H = is24HourClock();
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");

        var shift = aodShiftForMinute(clock.min);
        var dx = shift[0];
        var dy = shift[1];
        var dimCol = 0x7D93A8;

        dc.setPenWidth(2);
        dc.setColor(0x3E5063, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            var deg = i * 90;
            var p1 = HudPrimitives.polar(CX + dx, CY + dy, 215, deg);
            var p2 = HudPrimitives.polar(CX + dx, CY + dy, 222, deg);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }
        // Four low-power diagonal compass pips echoing the wake-mode bezel diamonds
        dc.setColor(0x34465A, Gfx.COLOR_TRANSPARENT);
        for (var q = 0; q < 4; q++) {
            var dp = HudPrimitives.polar(CX + dx, CY + dy, 218, 45 + q * 90);
            dc.fillPolygon([
                [dp[0], dp[1] - 2], [dp[0] + 2, dp[1]],
                [dp[0], dp[1] + 2], [dp[0] - 2, dp[1]]
            ]);
        }

        ensureFontsLoaded();
        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontCore != null) {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx - 16, 160 + dy, _fontCore, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            dc.drawText(CX + dx + 16, 160 + dy, _fontCore, mStr, Gfx.TEXT_JUSTIFY_LEFT);

            dc.setPenWidth(2);
            for (var c = 0; c < 2; c++) {
                var cy = (c == 0) ? (196 + dy) : (236 + dy);
                var dPts = [[CX + dx, cy - 4], [CX + dx + 4, cy], [CX + dx, cy + 4], [CX + dx - 4, cy]];
                HudPrimitives.drawPolyStroke(dc, dPts, 1, dimCol);
            }
        } else {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx, 178 + dy, Gfx.FONT_NUMBER_THAI_HOT, hStr + ":" + mStr, Gfx.TEXT_JUSTIFY_CENTER);
        }

        var bbStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var sub = Lang.format("Rank $1$  ·  Lv $2$  ·  HP $3$", [state.rank, state.level.format("%d"), bbStr]);
        if (!is24H) {
            sub = sub + "  ·  " + ampmForHour(clock.hour);
        }
        dc.setColor(0x6D8298, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX + dx, 290 + dy, uiMicroFont(), sub, Gfx.TEXT_JUSTIFY_CENTER);
    }

    // ── Static & Low-Frequency Layers (Pure #000000 OLED + Compact 160x152 Portrait) ──
    private function drawStaticHudLayers(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState,
        hStr as Lang.String,
        mStr as Lang.String,
        is24H as Lang.Boolean,
        hour24 as Lang.Number
    ) as Void {
        var pal = state.palette;
        var tinyFont = uiTinyFont();
        var microFont = uiMicroFont();
        var subFont = uiSubFont();
        var dataFont = uiDataFont();
        var focusFont = uiFocusFont();

        // 0. Compact 160x152 Goku Upper-Bust Portrait (fades cleanly to #000000 by y = 236)
        if (_gokuBg != null) {
            dc.drawBitmap(CX - 80, 84, _gokuBg);
        }

        // 1. 60-Tick Chronograph Bezel + Vector Rim Halo at r = 218
        HudPrimitives.drawBezelDial(dc, CX, CY, pal.primary);

        // 2. Crisp Segmented Energy Rails at r = 197 (16 HP, 16 Steps, 12 XP)
        var lowHP = AuraTheme.isLowBodyBattery(snap.bodyBattery);
        var hpPrim = lowHP ? AuraTheme.ALERT_CRIMSON : pal.primary;
        var bbRatio = snap.bodyBattery != null ? (snap.bodyBattery.toFloat() / 100.0f) : 0.0f;
        HudPrimitives.drawCurvedEnergyRail(dc, CX, CY, 197, 220, 318, 16, bbRatio, hpPrim, true, false, true);

        var questFrac = snap.stepGoal > 0 ? (snap.steps.toFloat() / snap.stepGoal.toFloat()) : 0.0f;
        if (questFrac > 1.0f) { questFrac = 1.0f; }
        HudPrimitives.drawCurvedEnergyRail(dc, CX, CY, 197, 140, 42, 16, questFrac, pal.primary, false, (questFrac >= 1.0f), true);

        HudPrimitives.drawCurvedEnergyRail(
            dc, CX, CY, 197, 208, 152, 12, state.levelProgress,
            pal.primary, false, (state.levelProgress >= 1.0f), false
        );

        // 3. Clean Top Apex Crown — exact vertical datum lock at cy = 46 with 5px wing clearance
        HudPrimitives.drawSaiyanCrest(dc, CX, 46, pal);

        var rankIsMulti = (state.rank.length() > 1);
        var rankFont = rankIsMulti ? microFont : subFont;
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, rankIsMulti ? 37 : 34, rankFont, state.rank, Gfx.TEXT_JUSTIFY_CENTER);

        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(187, 37, microFont, "Lv " + state.level.format("%d"), Gfx.TEXT_JUSTIFY_RIGHT);

        var batLow = (snap.batteryPct <= 20 && !snap.isCharging);
        var batOutline = batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.STEEL;
        var batFill = batLow ? AuraTheme.ALERT_CRIMSON : pal.primary;
        HudPrimitives.drawVectorBattery(dc, 263, 41, snap.batteryPct, snap.isCharging, batOutline, batFill);

        var batStr = snap.batteryPct.format("%d") + "%";
        dc.setColor(batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(289, 37, microFont, batStr, Gfx.TEXT_JUSTIFY_LEFT);

        var statusStr = buildCleanStatus(snap, state);
        var bW = dc.getTextWidthInPixels(statusStr, tinyFont);
        var stX = CX - (bW + 10) / 2;
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(stX + 3, 78, 3);
        dc.setColor(AuraTheme.STEEL, Gfx.COLOR_TRANSPARENT);
        dc.drawText(stX + 10, 71, tinyFont, statusStr, Gfx.TEXT_JUSTIFY_LEFT);

        // 4. Shoulder Context Row: Date (Left) + Heart / HR / bpm (Right)
        drawTopTelemetryBar(dc, snap, pal, tinyFont, microFont, subFont, is24H, hour24);

        // 5. Crisp Solid Hero Time Block (CX +/- 24 framing Goku's face & hair)
        drawHeroClock(dc, hStr, mStr, pal);

        // 6. Pure #000000 3-Slot Focus Band
        drawFocusBand(dc, snap, state.auraMode, pal, tinyFont, dataFont, focusFont);

        // 7. Pure #000000 Lower Bio-Row: HP | Stress/HR Bio-Wave | Steps
        drawLowerBridge(dc, snap, pal, tinyFont, dataFont);

        // 8. Centered Bottom XP Anchor above the r = 197 XP arc (total + today's gain)
        drawXpAnchor(dc, state, pal, microFont);
    }

    private function drawXpAnchor(
        dc as Gfx.Dc,
        state as WarriorState,
        pal as AuraPalette,
        microFont
    ) as Void {
        var totalStr = formatThousands(state.totalXP) + " XP";
        var todayStr = "+" + formatThousands(state.todayXP) + " TODAY";
        var wTotal = dc.getTextWidthInPixels(totalStr, microFont);
        var wToday = dc.getTextWidthInPixels(todayStr, microFont);
        var gap = 16;
        var x0 = CX - (wTotal + gap + wToday) / 2;
        var todayX = x0 + wTotal + gap;
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(x0, 375, microFont, totalStr, Gfx.TEXT_JUSTIFY_LEFT);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawText(todayX, 375, microFont, todayStr, Gfx.TEXT_JUSTIFY_LEFT);

        // Faceted diamond divider centered on warrior_micro cap midline (y = 384)
        var midX = x0 + wTotal + gap / 2;
        var midY = 384;
        dc.setColor(pal.dimTint, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[midX, midY - 4], [midX + 4, midY], [midX, midY + 4], [midX - 4, midY]]);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillPolygon([[midX, midY - 2], [midX + 2, midY], [midX, midY + 2], [midX - 2, midY]]);
    }

    private function buildCleanStatus(
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Lang.String {
        var pwrTag = formatThousands(state.totalXP);
        if (state.auraMode == :RECOVERY_FOCUS) {
            return "SSG · RECOVERY FOCUS";
        }
        if (state.auraMode == :ULTRA_INSTINCT) {
            return "ULTRA INSTINCT · " + pwrTag;
        }
        if (state.auraMode == :PEAK_COMBAT) {
            return "SUPER SAIYAN · COMBAT READY";
        }
        if (state.auraMode == :AWAKENED) {
            return "UI SIGN · QUEST CLEARED";
        }
        if (snap.recoveryHours != null && snap.recoveryHours >= 1.0) {
            return "SSB · COOLDOWN " + Math.round(snap.recoveryHours).toNumber() + "H";
        }
        return "SSB · POWER " + pwrTag;
    }

    private function drawTopTelemetryBar(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        tinyFont,
        microFont,
        subFont,
        is24H as Lang.Boolean,
        hour24 as Lang.Number
    ) as Void {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dateStr = formatDateLine(
            nowInfo.day_of_week as Lang.String,
            nowInfo.day,
            nowInfo.month as Lang.String,
            is24H,
            hour24
        );

        // Exact baseline lock at y = 112 across date, heart rate, and bpm unit
        dc.setColor(AuraTheme.STEEL, Gfx.COLOR_TRANSPARENT);
        dc.drawText(88, 96, microFont, dateStr, Gfx.TEXT_JUSTIFY_LEFT);

        var hrHigh = (snap.liveHR != null && snap.liveHR >= 150);
        var hrStr = snap.liveHR != null ? snap.liveHR.format("%d") : "--";
        var hrW = dc.getTextWidthInPixels(hrStr, subFont);

        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(358, 99, tinyFont, "bpm", Gfx.TEXT_JUSTIFY_RIGHT);

        dc.setColor(hrHigh ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(330, 90, subFont, hrStr, Gfx.TEXT_JUSTIFY_RIGHT);

        HudPrimitives.drawHeartIcon(dc, 330 - hrW - 11, 102, hrHigh ? AuraTheme.ALERT_CRIMSON : pal.primary);
    }

    private function drawHeroClock(
        dc as Gfx.Dc,
        hStr as Lang.String,
        mStr as Lang.String,
        pal as AuraPalette
    ) as Void {
        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontSolid != null && _fontGlass != null) {
            var y = 121;
            var hX = CX - 36;
            var mX = CX + 36;

            // Hours: Sculpted satin titanium vertical sheen
            dc.setColor(AuraTheme.TI_SHADOW, Gfx.COLOR_TRANSPARENT);
            dc.drawText(hX, y, _fontSolid, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            if (_fontMid != null) {
                dc.setColor(AuraTheme.TI_MID, Gfx.COLOR_TRANSPARENT);
                dc.drawText(hX, y, _fontMid, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            }
            dc.setColor(AuraTheme.TI_TOP, Gfx.COLOR_TRANSPARENT);
            dc.drawText(hX, y, _fontGlass, hStr, Gfx.TEXT_JUSTIFY_RIGHT);

            // Minutes: Luminous plasma-glass vertical sheen (deepened base -> vivid primary -> core top)
            var minBase = HudPrimitives.lerpColor(pal.dimTint, pal.primary, 0.72f);
            var minTop = HudPrimitives.lerpColor(pal.primary, pal.core, 0.78f);
            dc.setColor(minBase, Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontSolid, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            if (_fontMid != null) {
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontMid, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(minTop, Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontGlass, mStr, Gfx.TEXT_JUSTIFY_LEFT);
        } else {
            var hFont = Gfx.FONT_NUMBER_THAI_HOT;
            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX - 34, 134, hFont, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + 34, 134, hFont, mStr, Gfx.TEXT_JUSTIFY_LEFT);
        }
    }

    // Pure #000000 3-Slot Focus Band matching Google Wear OS glance hierarchy:
    //   SYSTEM_DEFAULT : Week    | Sleep (42px Hero)   | VO2
    //   AWAKENED       : Sleep   | Goal % (42px Hero)  | Week
    //   PEAK_COMBAT    : Recover | VO2 (42px Hero)     | Week
    //   ULTRA_INSTINCT : Goal %  | VO2 (42px Hero)     | Week
    //   RECOVERY_FOCUS : Sleep   | Recover (42px Hero) | Week
    private function drawFocusBand(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        auraMode as Lang.Symbol,
        pal as AuraPalette,
        tinyFont,
        dataFont,
        focusFont
    ) as Void {
        var wkVal = snap.weeklyTotalMins.format("%d") + "m";
        var wkFrac = WarriorConfig.WEEKLY_INTENSITY_GOAL > 0
            ? (snap.weeklyTotalMins.toFloat() / WarriorConfig.WEEKLY_INTENSITY_GOAL.toFloat())
            : 0.0f;
        if (wkFrac < 0.06f && snap.weeklyTotalMins > 0) { wkFrac = 0.06f; }
        if (wkFrac > 1.0f) { wkFrac = 1.0f; }

        var slpVal = snap.sleepScore != null ? snap.sleepScore.format("%d") : "--";
        var slpFrac = snap.sleepScore != null ? (snap.sleepScore.toFloat() / 100.0f) : 0.0f;
        if (slpFrac < 0.06f && snap.sleepScore != null) { slpFrac = 0.06f; }
        if (slpFrac > 1.0f) { slpFrac = 1.0f; }

        var vo2Val = snap.vo2Max != null ? snap.vo2Max.format("%d") : "--";
        var vo2Frac = 0.0f;
        if (snap.vo2Max != null) {
            vo2Frac = (snap.vo2Max.toFloat() - 34.0f) / 34.0f;
            if (vo2Frac < 0.10f) { vo2Frac = 0.10f; }
            if (vo2Frac > 1.0f) { vo2Frac = 1.0f; }
        }

        var recVal = "--";
        var recFrac = 0.06f;
        if (snap.recoveryHours != null) {
            var rH = Math.round(snap.recoveryHours).toNumber();
            recVal = rH.format("%d") + "h";
            var ratio = rH.toFloat() / 24.0f;
            if (ratio > 1.0f) { ratio = 1.0f; }
            recFrac = 1.0f - ratio;
            if (recFrac < 0.06f) { recFrac = 0.06f; }
        }

        var goalPct = snap.stepGoal > 0 ? Math.round((snap.steps.toFloat() / snap.stepGoal.toFloat()) * 100.0f).toNumber() : 0;
        var goalVal = goalPct.format("%d") + "%";
        var goalFrac = goalPct.toFloat() / 100.0f;
        if (goalFrac > 1.0f) { goalFrac = 1.0f; }

        var mWk = { :lbl => "Week", :val => wkVal, :frac => wkFrac, :trend => "" };
        var mSlp = { :lbl => "Sleep", :val => slpVal, :frac => slpFrac, :trend => "" };
        var mVo2 = { :lbl => "VO2", :val => vo2Val, :frac => vo2Frac, :trend => (snap.vo2Max != null ? snap.vo2Trend : "") };
        var mRec = { :lbl => "Recover", :val => recVal, :frac => recFrac, :trend => "" };
        var mGoal = { :lbl => "Goal", :val => goalVal, :frac => goalFrac, :trend => "" };

        var slots = [mWk, mSlp, mVo2];
        if (auraMode == :AWAKENED) {
            slots = [mSlp, mGoal, mWk];
        } else if (auraMode == :PEAK_COMBAT) {
            slots = [mRec, mVo2, mWk];
        } else if (auraMode == :ULTRA_INSTINCT) {
            slots = [mGoal, mVo2, mWk];
        } else if (auraMode == :RECOVERY_FOCUS) {
            slots = [mSlp, mRec, mWk];
        }

        drawFocusBandFrames(dc, pal);

        var xCoords = [122, CX, 332];
        for (var i = 0; i < 3; i++) {
            var item = slots[i] as Lang.Dictionary;
            var isHero = (i == 1);
            var cxP = xCoords[i];
            var lbl = item.get(:lbl) as Lang.String;
            var val = item.get(:val) as Lang.String;
            var frac = item.get(:frac) as Lang.Float;
            var trend = item.get(:trend) as Lang.String;

            dc.setColor(isHero ? pal.primary : AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cxP, isHero ? 243 : 249, tinyFont, lbl, Gfx.TEXT_JUSTIFY_CENTER);

            var useFont = isHero ? focusFont : dataFont;
            dc.setColor(isHero ? 0xFFFFFF : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            var valY = isHero ? 260 : 270;
            if (!trend.equals("")) {
                var vw = dc.getTextWidthInPixels(val, useFont);
                dc.drawText(cxP - 5, valY, useFont, val, Gfx.TEXT_JUSTIFY_CENTER);
                HudPrimitives.drawVo2TrendBadge(dc, cxP + vw / 2 + 4, valY + (isHero ? 19 : 13), trend, pal);
            } else {
                dc.drawText(cxP, valY, useFont, val, Gfx.TEXT_JUSTIFY_CENTER);
            }

            var bw = isHero ? 64 : 38;
            var bh = isHero ? 3 : 2;
            var bx0 = cxP - bw / 2;
            dc.setColor(0x151F2B, Gfx.COLOR_TRANSPARENT);
            dc.fillRectangle(bx0, 304, bw, bh);
            var fillW = Math.round(bw.toFloat() * frac).toNumber();
            if (fillW < 3 && frac > 0.0f) { fillW = 3; }
            if (fillW > 0) {
                dc.setColor(isHero ? pal.primary : 0x6F869D, Gfx.COLOR_TRANSPARENT);
                dc.fillRectangle(bx0, 304, fillW, bh);
            }
        }
    }

    // Angular chamfered corner brackets + bloomed diamond pips between the 3 Focus Band slots.
    private function drawFocusBandFrames(dc as Gfx.Dc, pal as AuraPalette) as Void {
        var sepXs = [CX - 63, CX + 63];
        dc.setPenWidth(1);
        dc.setColor(HudPrimitives.lerpColor(AuraTheme.SLATE_BORDER, pal.dimTint, 0.32f), Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < 2; i++) {
            var sx = sepXs[i];
            var dir = (i == 0) ? 1 : -1;
            dc.drawLine(sx, 255, sx, 246);
            dc.drawLine(sx, 246, sx + dir * 10, 246);
            dc.drawLine(sx, 294, sx, 303);
            dc.drawLine(sx, 303, sx + dir * 10, 303);
        }
        for (var j = 0; j < 2; j++) {
            var px = sepXs[j];
            dc.setColor(pal.dimTint, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[px, 270], [px + 4, 274], [px, 278], [px - 4, 274]]);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.fillPolygon([[px, 272], [px + 2, 274], [px, 276], [px - 2, 274]]);
        }
    }

    private function drawLowerBridge(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        tinyFont,
        dataFont
    ) as Void {
        var hpLow = AuraTheme.isLowBodyBattery(snap.bodyBattery);
        var hpStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var stStr = formatCompactSteps(snap.steps);

        // Left Open Callout: HP (x = 122)
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(122, 319, tinyFont, "HP", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(122, 335, dataFont, hpStr, Gfx.TEXT_JUSTIFY_CENTER);

        // Center Borderless 2H Bio-Wave Sparkline (x = 166..288)
        var isHrScope = (WarriorConfig.GRAPH_MODE == :HR);
        var scopeTitle = isHrScope ? "HR" : "Stress";
        SparklineRenderer.drawBioScope(
            dc, snap.sparkline, 166, 319, 122, 44,
            scopeTitle, isHrScope ? snap.liveHR : null, !isHrScope, pal, tinyFont
        );

        // Right Open Callout: Steps (x = 332)
        var questDone = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);
        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(332, 319, tinyFont, "Steps", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(questDone ? pal.core : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(332, 335, dataFont, stStr, Gfx.TEXT_JUSTIFY_CENTER);
    }

    private function uiTinyFont() {
        return (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontTiny != null) ? _fontTiny : Gfx.FONT_XTINY;
    }

    private function uiMicroFont() {
        return (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontMicro != null) ? _fontMicro : Gfx.FONT_XTINY;
    }

    private function uiSubFont() {
        return (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontSub != null) ? _fontSub : Gfx.FONT_SMALL;
    }

    private function uiDataFont() {
        return (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontData != null) ? _fontData : Gfx.FONT_MEDIUM;
    }

    private function uiFocusFont() {
        return (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontFocus != null) ? _fontFocus : Gfx.FONT_NUMBER_MEDIUM;
    }

    private function ensureBackdropForMode(mode as Lang.Symbol) as Void {
        if (_gokuBg != null && _gokuBgMode == mode) {
            return;
        }
        _gokuBg = null;
        _gokuBgMode = mode;
        var resId = Rez.Drawables.GokuBgDefault;
        if (mode == :RECOVERY_FOCUS) {
            resId = Rez.Drawables.GokuBgRecovery;
        } else if (mode == :ULTRA_INSTINCT) {
            resId = Rez.Drawables.GokuBgUi;
        } else if (mode == :PEAK_COMBAT) {
            resId = Rez.Drawables.GokuBgPeak;
        } else if (mode == :AWAKENED) {
            resId = Rez.Drawables.GokuBgAwakened;
        }
        try {
            _gokuBg = WatchUi.loadResource(resId) as WatchUi.BitmapResource;
        } catch (e) {
            _gokuBg = null;
        }
    }

    private function ensureFontsLoaded() as Void {
        if (!WarriorConfig.USE_CUSTOM_HERO_FONT || _fontsLoaded) {
            return;
        }
        _fontsLoaded = true;
        _fontSolid = safeLoadFont(Rez.Fonts.WarriorSolid);
        _fontMid = safeLoadFont(Rez.Fonts.WarriorMid);
        _fontGlass = safeLoadFont(Rez.Fonts.WarriorGlass);
        _fontCore = safeLoadFont(Rez.Fonts.WarriorCore);
        _fontTiny = safeLoadFont(Rez.Fonts.WarriorTiny);
        _fontMicro = safeLoadFont(Rez.Fonts.WarriorMicro);
        _fontSub = safeLoadFont(Rez.Fonts.WarriorSub);
        _fontData = safeLoadFont(Rez.Fonts.WarriorData);
        _fontFocus = safeLoadFont(Rez.Fonts.WarriorFocus);
    }

    private function safeLoadFont(fontRes) as WatchUi.FontResource? {
        try {
            return WatchUi.loadResource(fontRes) as WatchUi.FontResource;
        } catch (e) {
            return null;
        }
    }

    static function is24HourClock() as Lang.Boolean {
        try {
            var settings = System.getDeviceSettings();
            if (settings != null) {
                return settings.is24Hour;
            }
        } catch (e) {}
        return true;
    }

    static function ampmForHour(hour24 as Lang.Number) as Lang.String {
        var h = hour24 % 24;
        if (h < 0) { h = 0; }
        return h >= 12 ? "PM" : "AM";
    }

    static function formatDateLine(
        dow as Lang.String,
        day as Lang.Number,
        mon as Lang.String,
        is24H as Lang.Boolean,
        hour24 as Lang.Number
    ) as Lang.String {
        if (!is24H) {
            return day.format("%02d") + " " + formatTitleCase(mon) + " " + ampmForHour(hour24);
        }
        return formatTitleCase(dow) + " " + day.format("%02d") + " " + formatTitleCase(mon);
    }

    // Deterministic 5x5 burn-in shift grid in 3 px steps: (-6..+6, -6..+6).
    static function aodShiftForMinute(minute as Lang.Number) as Lang.Array<Lang.Number> {
        var m = minute % 60;
        if (m < 0) { m = 0; }
        var dx = ((m % 5) - 2) * 3;
        var dy = (((m / 5) % 5) - 2) * 3;
        return [dx, dy];
    }

    static function formatTitleCase(s as Lang.String) as Lang.String {
        if (s.length() <= 1) {
            return s.toUpper();
        }
        return s.substring(0, 1).toUpper() + s.substring(1, s.length()).toLower();
    }

    static function formatHour(hour as Lang.Number, is24H as Lang.Boolean) as Lang.String {
        var h = hour;
        if (!is24H) {
            h = h % 12;
            if (h == 0) { h = 12; }
        }
        return h.format("%02d");
    }

    static function formatCompactSteps(steps as Lang.Number) as Lang.String {
        if (steps >= 1000) {
            var k = steps.toFloat() / 1000.0;
            return k.format("%.1f") + "K";
        }
        return steps.format("%d");
    }

    static function formatThousands(n as Lang.Number) as Lang.String {
        if (n < 1000) {
            return n.format("%d");
        }
        var hi = n / 1000;
        var lo = n % 1000;
        return hi.format("%d") + "," + lo.format("%03d");
    }
}
