using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Timer;
using Toybox.WatchUi;

// MK.IX "Ultra Instinct Dual-Aura" HUD view for Garmin Forerunner 970 (454x454 AMOLED).
// Architecture:
//   - 454x454 dark-centered Ultra Instinct Goku + fire/lightning dual-aura backdrop
//   - 60-tick bezel + continuous smooth sweeping seconds comet (r = 200)
//   - 16/16/12 gradient segmented outer rails (r = 180: HP, Steps, XP) + '>>>'/'<<<' chevrons
//   - Saiyan Royal Crest + 4-Star Dragon Ball, Lv + Saiyan Tier, Battery %, Power Level banner
//   - Electric frosted-titanium HH : luminous neon MM framed around Goku's face
//   - Smart 3-slot Focus Band (Sleep | VO2 Max Hero | Week) + Gold->Cyan Stress/HR wave + XP
//   - Burn-in-safe hollow wireframe AOD (< 5% lit pixels, zero backdrop) with 5x5 minute pixel shift
class WarriorHudView extends WatchUi.WatchFace {
    private const CX = 227;
    private const CY = 227;

    private var _telemetry as TelemetryManager;
    private var _engine as WarriorEngine;
    private var _inLowPower as Lang.Boolean = false;
    private var _isVisible as Lang.Boolean = false;
    private var _lowBatterySave as Lang.Boolean = false;
    private var _forceEval as Lang.Boolean = true;

    // Continuous smooth seconds comet state (high-power wake only)
    private var _cometTimer as Timer.Timer? = null;
    private var _cometTimerActive as Lang.Boolean = false;
    private var _lastClockSec as Lang.Number = -1;
    private var _lastClockMin as Lang.Number = -1;
    private var _secAnchorMs as Lang.Number = 0;

    // Offscreen 454x454 layer cache so ~15 FPS comet sweeps only blit + draw comet
    private var _staticBufRef as Gfx.BufferedBitmapReference? = null;
    private var _bufKey as Lang.String = "";

    private var _gokuBg as WatchUi.BitmapResource? = null;
    private var _gokuBgMode as Lang.Symbol? = null;
    private var _fontSolid as WatchUi.FontResource? = null;
    private var _fontMid as WatchUi.FontResource? = null;
    private var _fontGlass as WatchUi.FontResource? = null;
    private var _fontHollow as WatchUi.FontResource? = null;
    private var _fontCore as WatchUi.FontResource? = null;
    private var _fontHalo as WatchUi.FontResource? = null;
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
        _forceEval = true;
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
        _forceEval = true;
        _lastClockSec = -1;
        _bufKey = "";
        startCometTimer();
        WatchUi.requestUpdate();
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

    private function startCometTimer() as Void {
        if (_cometTimerActive || _inLowPower || !_isVisible || _lowBatterySave) {
            return;
        }
        if (!WarriorConfig.SHOW_SECONDS_IN_WAKE || WarriorConfig.SMOOTH_COMET_MS <= 0) {
            return;
        }
        try {
            if (_cometTimer == null) {
                _cometTimer = new Timer.Timer();
            }
            (_cometTimer as Timer.Timer).start(method(:onCometTick), WarriorConfig.SMOOTH_COMET_MS, true);
            _cometTimerActive = true;
        } catch (e) {
            _cometTimerActive = false;
        }
    }

    private function stopCometTimer() as Void {
        if (_cometTimerActive && _cometTimer != null) {
            try {
                (_cometTimer as Timer.Timer).stop();
            } catch (e) {}
        }
        _cometTimerActive = false;
    }

    function isLowPower() as Lang.Boolean {
        return _inLowPower;
    }

    function getTelemetryManager() as TelemetryManager {
        return _telemetry;
    }

    function onUpdate(dc as Gfx.Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var snap = _telemetry.getSnapshot(_forceEval);
        var state = _engine.evaluate(snap, _forceEval);
        _forceEval = false;

        if (_inLowPower) {
            dc.setColor(AuraTheme.BG, AuraTheme.BG);
            dc.clear();
            drawAlwaysOnDisplay(dc, snap, state);
            return;
        }

        _lowBatterySave = (!snap.isCharging && snap.batteryPct <= WarriorConfig.LOW_BATTERY_POWER_SAVE_PCT);
        if (_lowBatterySave) {
            stopCometTimer();
        } else if (_isVisible && !_cometTimerActive) {
            startCometTimer();
        }

        var clock = System.getClockTime();
        var pal = state.palette;
        ensureFontsLoaded();
        ensureBackdropForMode(state.auraMode);

        var is24H = System.getDeviceSettings().is24Hour;
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");

        var hrKey = snap.liveHR != null ? snap.liveHR.format("%d") : "-";
        var bbKey = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "-";
        var key = Lang.format("$1$:$2$|$3$|$4$|$5$|$6$|$7$|$8$", [
            hStr, mStr, state.auraMode.toString(),
            snap.steps.format("%d"), hrKey, bbKey,
            snap.batteryPct.format("%d"), state.totalXP.format("%d")
        ]);

        var buf = getStaticBuffer();
        if (buf != null) {
            if (!key.equals(_bufKey)) {
                var bufDc = buf.getDc();
                if (bufDc has :setAntiAlias) {
                    bufDc.setAntiAlias(true);
                }
                bufDc.setColor(AuraTheme.BG, AuraTheme.BG);
                bufDc.clear();
                drawStaticHudLayers(bufDc, snap, state, hStr, mStr);
                _bufKey = key;
            }
            dc.drawBitmap(0, 0, buf);
        } else {
            dc.setColor(AuraTheme.BG, AuraTheme.BG);
            dc.clear();
            drawStaticHudLayers(dc, snap, state, hStr, mStr);
        }

        // Dynamic smooth comet overlay (throttles to 1 Hz on <=15% battery)
        if (WarriorConfig.SHOW_SECONDS_IN_WAKE) {
            var secDeg = _lowBatterySave ? (clock.sec.toFloat() * 6.0f) : computeContinuousSecDeg(clock);
            HudPrimitives.drawSmoothSecondsComet(dc, CX, CY, secDeg, pal);

            if (WarriorConfig.SHOW_DIGITAL_SECONDS) {
                var secStr = clock.sec.format("%02d");
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawText(348, 207, uiSubFont(), secStr, Gfx.TEXT_JUSTIFY_LEFT);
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
        var is24H = System.getDeviceSettings().is24Hour;
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");

        var dx = ((clock.min % 5) - 2) * 3;
        var dy = (((clock.min / 5) % 5) - 2) * 3;
        var dimCol = 0x7D93A8;

        // 4 minimal cardinal bezel pips
        dc.setPenWidth(2);
        dc.setColor(0x3E5063, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            var deg = i * 90;
            var p1 = HudPrimitives.polar(CX + dx, CY + dy, 215, deg);
            var p2 = HudPrimitives.polar(CX + dx, CY + dy, 222, deg);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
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
        var sub = Lang.format("$1$  ·  Lv $2$  ·  HP $3$", [state.rankBadge, state.level.format("%d"), bbStr]);
        dc.setColor(0x6D8298, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX + dx, 290 + dy, uiMicroFont(), sub, Gfx.TEXT_JUSTIFY_CENTER);
    }

    // ── MK.IX Static & Low-Frequency Layers ───────────────────────────────────
    private function drawStaticHudLayers(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState,
        hStr as Lang.String,
        mStr as Lang.String
    ) as Void {
        var pal = state.palette;
        var tinyFont = uiTinyFont();
        var microFont = uiMicroFont();
        var subFont = uiSubFont();
        var dataFont = uiDataFont();
        var focusFont = uiFocusFont();

        // 0. 454x454 Ultra Instinct Goku + Dual-Aura OLED Backdrop
        if (_gokuBg != null) {
            dc.drawBitmap(0, 0, _gokuBg);
        }

        // 1. 60-Tick Chronograph Bezel + Split 12 O'Clock Index along r=200 aura spine
        HudPrimitives.drawBezelDial(dc, CX, CY, pal.primary);

        // 2. Triple Gradient Segmented Energy Rails (r = 180: 16 HP, 16 Steps, 12 XP) + Chevrons
        var lowHP = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var hpColors = lowHP
            ? ([0xFF1744, 0xFF5277] as Lang.Array<Lang.Number>)
            : ([AuraTheme.GOLD, AuraTheme.FIRE_ORANGE, 0xFF2E54] as Lang.Array<Lang.Number>);
        var hpStops = lowHP
            ? ([0.0f, 1.0f] as Lang.Array<Lang.Float>)
            : ([0.0f, 0.45f, 1.0f] as Lang.Array<Lang.Float>);

        var bbRatio = snap.bodyBattery != null ? (snap.bodyBattery.toFloat() / 100.0f) : 0.0f;
        HudPrimitives.drawGradientEnergyRail(
            dc, CX, CY, 180, 220, 318, 16, bbRatio,
            hpColors, hpStops, true, true
        );

        var questFrac = snap.stepGoal > 0 ? (snap.steps.toFloat() / snap.stepGoal.toFloat()) : 0.0f;
        if (questFrac > 1.0f) { questFrac = 1.0f; }
        var questColors = [0x00E5FF, AuraTheme.ELECTRIC_BLUE, AuraTheme.VIOLET] as Lang.Array<Lang.Number>;
        var questStops = [0.0f, 0.5f, 1.0f] as Lang.Array<Lang.Float>;
        HudPrimitives.drawGradientEnergyRail(
            dc, CX, CY, 180, 140, 42, 16, questFrac,
            questColors, questStops, false, true
        );

        var xpColors = [AuraTheme.AMBER, AuraTheme.TREND_UP, 0x00E5FF] as Lang.Array<Lang.Number>;
        var xpStops = [0.0f, 0.55f, 1.0f] as Lang.Array<Lang.Float>;
        HudPrimitives.drawGradientEnergyRail(
            dc, CX, CY, 180, 208, 152, 12, state.levelProgress,
            xpColors, xpStops, false, false
        );

        // Symmetrical '>>>' / '<<<' chevrons flanking the bottom XP arc
        HudPrimitives.drawArcChevrons(dc, CX, CY, 180, 214, -1, AuraTheme.AMBER);
        HudPrimitives.drawArcChevrons(dc, CX, CY, 180, 146, 1, 0x00E5FF);

        // 3. Top Saiyan Apex Crown: Lv + Tier | [Saiyan Crest + Dragon Ball] | Battery % + Power Level
        HudPrimitives.drawSaiyanCrest(dc, CX, 58, pal);

        var lvStr = "Lv " + state.level.format("%d") + " · " + state.rankBadge;
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(204, 50, microFont, lvStr, Gfx.TEXT_JUSTIFY_RIGHT);

        var batLow = (snap.batteryPct <= 20 && !snap.isCharging);
        var batOutline = batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.STEEL;
        var batFill = batLow ? AuraTheme.ALERT_CRIMSON : pal.primary;
        HudPrimitives.drawVectorBattery(dc, 253, 53, snap.batteryPct, snap.isCharging, batOutline, batFill);

        var batStr = snap.batteryPct.format("%d") + "%";
        dc.setColor(batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(278, 50, microFont, batStr, Gfx.TEXT_JUSTIFY_LEFT);

        var statusStr = buildPowerStatus(snap, state);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, 77, tinyFont, statusStr, Gfx.TEXT_JUSTIFY_CENTER);

        // 4. Shoulder Context Row: Date (Left) + Pulsing Heart / HR / bpm (Right)
        drawTopTelemetryBar(dc, snap, tinyFont, microFont, subFont);

        // 5. Electric Hero Time Block (Frosted White HH + Diamond Colon + Neon Electric MM)
        drawHeroClock(dc, hStr, mStr, pal);

        // 6. Smart 3-Slot Focus Band (Default: Sleep | VO2 Max | Week)
        drawFocusBand(dc, snap, state.auraMode, pal, tinyFont, dataFont, focusFont);

        // 7. Lower Bio-Row: HP | Gold->Cyan Stress/HR Bio-Wave | Steps
        drawLowerBridge(dc, snap, pal, tinyFont, dataFont);

        // 8. Clean Centered Bottom XP Anchor right above the 12-cell Gold->Cyan arc
        var xpStr = formatThousands(state.totalXP) + " XP";
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, 366, microFont, xpStr, Gfx.TEXT_JUSTIFY_CENTER);
    }

    private function buildPowerStatus(
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Lang.String {
        var pwrTag = (state.totalXP >= 9000)
            ? "POWER LEVEL OVER 9000"
            : ("POWER LEVEL " + formatThousands(state.totalXP));

        if (state.auraMode == :RECOVERY_FOCUS) {
            return "· SUPER SAIYAN GOD · RESTORE KI ·";
        }
        if (state.auraMode == :ULTRA_INSTINCT) {
            return "· ULTRA INSTINCT · " + pwrTag + " ·";
        }
        if (state.auraMode == :PEAK_COMBAT) {
            return "· SUPER SAIYAN · COMBAT READY ·";
        }
        if (state.auraMode == :AWAKENED) {
            return "· UI SIGN · DAILY QUEST CLEARED ·";
        }
        if (snap.recoveryHours != null && snap.recoveryHours >= 1.0) {
            return "· COOLDOWN " + Math.round(snap.recoveryHours).toNumber() + "H · " + pwrTag + " ·";
        }
        return "· SUPER SAIYAN BLUE · " + pwrTag + " ·";
    }

    private function drawTopTelemetryBar(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        tinyFont,
        microFont,
        subFont
    ) as Void {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dowStr = formatTitleCase(nowInfo.day_of_week as Lang.String);
        var monStr = formatTitleCase(nowInfo.month as Lang.String);
        var dateStr = dowStr + " " + nowInfo.day.format("%02d") + " " + monStr;

        dc.setColor(AuraTheme.STEEL, Gfx.COLOR_TRANSPARENT);
        dc.drawText(108, 96, microFont, dateStr, Gfx.TEXT_JUSTIFY_LEFT);

        var hrHigh = (snap.liveHR != null && snap.liveHR >= 150);
        var hrStr = snap.liveHR != null ? snap.liveHR.format("%d") : "--";
        var hrW = dc.getTextWidthInPixels(hrStr, subFont);

        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(346, 99, tinyFont, "bpm", Gfx.TEXT_JUSTIFY_RIGHT);

        dc.setColor(hrHigh ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(318, 91, subFont, hrStr, Gfx.TEXT_JUSTIFY_RIGHT);

        HudPrimitives.drawHeartIcon(dc, 318 - hrW - 11, 105, AuraTheme.ALERT_CRIMSON);
    }

    private function drawHeroClock(
        dc as Gfx.Dc,
        hStr as Lang.String,
        mStr as Lang.String,
        pal as AuraPalette
    ) as Void {
        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontSolid != null && _fontGlass != null) {
            var y = 121;
            var hX = CX - 17;
            var mX = CX + 17;

            // Left Hours: Frosted titanium white with subtle cool silver-blue rim glow
            if (_fontHalo != null) {
                dc.setColor(0x285675, Gfx.COLOR_TRANSPARENT);
                dc.drawText(hX, y, _fontHalo, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            }
            dc.setColor(AuraTheme.TI_SHADOW, Gfx.COLOR_TRANSPARENT);
            dc.drawText(hX, y, _fontSolid, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            if (_fontMid != null) {
                dc.setColor(AuraTheme.TI_MID, Gfx.COLOR_TRANSPARENT);
                dc.drawText(hX, y, _fontMid, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            }
            dc.setColor(AuraTheme.TI_TOP, Gfx.COLOR_TRANSPARENT);
            dc.drawText(hX, y, _fontGlass, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            if (_fontHollow != null) {
                dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
                dc.drawText(hX, y, _fontHollow, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            }

            // Right Minutes: Luminous electric neon aura + ice-core specular highlight & rim
            if (_fontHalo != null) {
                dc.setColor(HudPrimitives.fadeColor(pal.primary, 0.42f), Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontHalo, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(HudPrimitives.fadeColor(pal.primary, 0.72f), Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontSolid, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            if (_fontMid != null) {
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontMid, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontGlass, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            if (_fontHollow != null) {
                dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontHollow, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }

            // Electric rim sparks + Twin diamond colon cleanly framed below Goku's eyes
            HudPrimitives.drawElectricDigitSparks(dc, CX, pal);
            for (var i = 0; i < 2; i++) {
                var cy = (i == 0) ? 168 : 200;
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.fillPolygon([[CX, cy - 5], [CX + 4, cy], [CX, cy + 5], [CX - 4, cy]]);
                dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
                dc.fillPolygon([[CX, cy - 2], [CX + 2, cy], [CX, cy + 2], [CX - 2, cy]]);
            }
        } else {
            var hFont = Gfx.FONT_NUMBER_THAI_HOT;
            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX - 14, 134, hFont, hStr, Gfx.TEXT_JUSTIFY_RIGHT);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + 14, 134, hFont, mStr, Gfx.TEXT_JUSTIFY_LEFT);
        }
    }

    // Smart 3-Slot Focus Band:
    //   SYSTEM_DEFAULT : Sleep   | VO2 Max (40px Hero) | Week
    //   AWAKENED       : Sleep   | Goal %  (40px Hero) | Week
    //   PEAK_COMBAT    : Recover | VO2 Max (40px Hero) | Week
    //   RECOVERY_FOCUS : Sleep   | Recover (40px Hero) | Week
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
        var mVo2 = { :lbl => "VO2 Max", :val => vo2Val, :frac => vo2Frac, :trend => (snap.vo2Max != null ? snap.vo2Trend : "") };
        var mRec = { :lbl => "Recover", :val => recVal, :frac => recFrac, :trend => "" };
        var mGoal = { :lbl => "Goal", :val => goalVal, :frac => goalFrac, :trend => "" };

        var slots = [mSlp, mVo2, mWk];
        if (auraMode == :AWAKENED) {
            slots = [mSlp, mGoal, mWk];
        } else if (auraMode == :PEAK_COMBAT) {
            slots = [mRec, mVo2, mWk];
        } else if (auraMode == :ULTRA_INSTINCT) {
            slots = [mGoal, mVo2, mWk];
        } else if (auraMode == :RECOVERY_FOCUS) {
            slots = [mSlp, mRec, mWk];
        }

        // Crisp 1px vertical hairlines flanking the center hero column
        dc.setPenWidth(1);
        dc.setColor(AuraTheme.SLATE_BORDER, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(CX - 55, 244, CX - 55, 296);
        dc.drawLine(CX + 55, 244, CX + 55, 296);

        var xCoords = [128, CX, 326];
        for (var i = 0; i < 3; i++) {
            var item = slots[i] as Lang.Dictionary;
            var isHero = (i == 1);
            var cxP = xCoords[i];
            var lbl = item.get(:lbl) as Lang.String;
            var val = item.get(:val) as Lang.String;
            var frac = item.get(:frac) as Lang.Float;
            var trend = item.get(:trend) as Lang.String;

            dc.setColor(isHero ? AuraTheme.GOLD : AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cxP, isHero ? 243 : 248, tinyFont, lbl, Gfx.TEXT_JUSTIFY_CENTER);

            var useFont = isHero ? focusFont : dataFont;
            dc.setColor(0xFFFFFF, Gfx.COLOR_TRANSPARENT);
            var valY = isHero ? 259 : 266;
            if (!trend.equals("")) {
                var vw = dc.getTextWidthInPixels(val, useFont);
                dc.drawText(cxP - 5, valY, useFont, val, Gfx.TEXT_JUSTIFY_CENTER);
                HudPrimitives.drawVo2TrendBadge(dc, cxP + vw / 2 + 4, valY + (isHero ? 19 : 14), trend, pal);
            } else {
                dc.drawText(cxP, valY, useFont, val, Gfx.TEXT_JUSTIFY_CENTER);
            }

            // Progress Bar: 64x3px sovereign gold on center hero, 38x2px clean steel on flanks
            var bw = isHero ? 64 : 38;
            var bh = isHero ? 3 : 2;
            var bx0 = cxP - bw / 2;
            dc.setColor(AuraTheme.SLATE_TRACK, Gfx.COLOR_TRANSPARENT);
            dc.fillRectangle(bx0, 298, bw, bh);
            var fillW = Math.round(bw.toFloat() * frac).toNumber();
            if (fillW < 3 && frac > 0.0f) { fillW = 3; }
            if (fillW > 0) {
                dc.setColor(isHero ? AuraTheme.GOLD : 0x738BA3, Gfx.COLOR_TRANSPARENT);
                dc.fillRectangle(bx0, 298, fillW, bh);
            }
        }
    }

    private function drawLowerBridge(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        tinyFont,
        dataFont
    ) as Void {
        var hpLow = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var hpStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var stStr = formatCompactSteps(snap.steps);

        // Left Open Callout: HP (x = 132)
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.HP_LABEL, Gfx.COLOR_TRANSPARENT);
        dc.drawText(132, 312, tinyFont, "HP", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.GOLD, Gfx.COLOR_TRANSPARENT);
        dc.drawText(132, 329, dataFont, hpStr, Gfx.TEXT_JUSTIFY_CENTER);

        // Center Borderless 2H Bio-Wave Sparkline (x = 171..283)
        var isHrScope = (WarriorConfig.GRAPH_MODE == :HR);
        var scopeTitle = isHrScope ? "HR" : "Stress";
        SparklineRenderer.drawBioScope(
            dc, snap.sparkline, 171, 312, 112, 42,
            scopeTitle, isHrScope ? snap.liveHR : null, pal, tinyFont
        );

        // Right Open Callout: Steps (x = 321)
        var questDone = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);
        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(321, 312, tinyFont, "Steps", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(questDone ? pal.core : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(321, 329, dataFont, stStr, Gfx.TEXT_JUSTIFY_CENTER);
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
        if (!WarriorConfig.USE_CUSTOM_HERO_FONT) {
            return;
        }
        if (_fontSolid == null) {
            _fontSolid = WatchUi.loadResource(Rez.Fonts.WarriorSolid) as WatchUi.FontResource;
            _fontMid = WatchUi.loadResource(Rez.Fonts.WarriorMid) as WatchUi.FontResource;
            _fontGlass = WatchUi.loadResource(Rez.Fonts.WarriorGlass) as WatchUi.FontResource;
            _fontHollow = WatchUi.loadResource(Rez.Fonts.WarriorHollow) as WatchUi.FontResource;
            _fontCore = WatchUi.loadResource(Rez.Fonts.WarriorCore) as WatchUi.FontResource;
            _fontHalo = WatchUi.loadResource(Rez.Fonts.WarriorHalo) as WatchUi.FontResource;
            _fontTiny = WatchUi.loadResource(Rez.Fonts.WarriorTiny) as WatchUi.FontResource;
            _fontMicro = WatchUi.loadResource(Rez.Fonts.WarriorMicro) as WatchUi.FontResource;
            _fontSub = WatchUi.loadResource(Rez.Fonts.WarriorSub) as WatchUi.FontResource;
            _fontData = WatchUi.loadResource(Rez.Fonts.WarriorData) as WatchUi.FontResource;
            _fontFocus = WatchUi.loadResource(Rez.Fonts.WarriorFocus) as WatchUi.FontResource;
        }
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
