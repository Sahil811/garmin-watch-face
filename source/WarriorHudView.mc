using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

// MK.IV "Sovereign Monarch" HUD view for Garmin Forerunner 970 (454x454 AMOLED).
// Fuses 360-deg concentric curved energy rails (HP, Quest, XP), 1-Hz sweeping
// plasma comet, tall condensed gradient numerals, open hairline cockpit telemetry
// rail, leader-linked vital callouts, and fine corner-bracket bio-wave scope.
class WarriorHudView extends WatchUi.WatchFace {
    private const CX = 227;
    private const CY = 227;

    private var _telemetry as TelemetryManager;
    private var _engine as WarriorEngine;
    private var _inLowPower as Lang.Boolean = false;
    private var _forceEval as Lang.Boolean = true;

    private var _fontSolid as WatchUi.FontResource? = null;
    private var _fontGlass as WatchUi.FontResource? = null;
    private var _fontHollow as WatchUi.FontResource? = null;
    private var _fontCore as WatchUi.FontResource? = null;
    private var _fontHalo as WatchUi.FontResource? = null;
    private var _fontTiny as WatchUi.FontResource? = null;
    private var _fontMicro as WatchUi.FontResource? = null;
    private var _fontSub as WatchUi.FontResource? = null;
    private var _fontData as WatchUi.FontResource? = null;
    private var _radialFont as Gfx.VectorFont? = null;
    private var _radialFontChecked as Lang.Boolean = false;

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
        _forceEval = true;
    }

    function onHide() as Void {}

    function onExitSleep() as Void {
        _inLowPower = false;
        _forceEval = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _inLowPower = true;
        WatchUi.requestUpdate();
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
        dc.setColor(AuraTheme.BG, AuraTheme.BG);
        dc.clear();

        var snap = _telemetry.getSnapshot(_forceEval);
        var state = _engine.evaluate(snap, _forceEval);
        _forceEval = false;

        if (_inLowPower) {
            drawAlwaysOnDisplay(dc, snap, state);
            return;
        }

        drawFullSystemHud(dc, snap, state);
    }

    // ── Burn-In-Safe Always-On Display (AOD) ──────────────────────────────────
    private function drawAlwaysOnDisplay(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Void {
        var clock = System.getClockTime();
        var is24H = System.getDeviceSettings().is24Hour;
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");
        var timeStr = hStr + ":" + mStr;

        var dx = ((clock.min % 5) - 2) * 3;
        var dy = (((clock.min / 5) % 5) - 2) * 3;
        var dimCol = 0x6B8299;

        dc.setPenWidth(2);
        dc.setColor(0x3A4C5E, Gfx.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            var deg = i * 90;
            var p1 = HudPrimitives.polar(CX + dx, CY + dy, 215, deg);
            var p2 = HudPrimitives.polar(CX + dx, CY + dy, 222, deg);
            dc.drawLine(p1[0], p1[1], p2[0], p2[1]);
        }

        ensureFontsLoaded();
        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontCore != null) {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx, 158 + dy, _fontCore, timeStr, Gfx.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx, 178 + dy, Gfx.FONT_NUMBER_THAI_HOT, timeStr, Gfx.TEXT_JUSTIFY_CENTER);
        }

        var bbStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var stStr = formatCompactSteps(snap.steps);
        var sub = Lang.format("RANK $1$  ·  LV.$2$  ·  HP $3$  ·  $4$", [state.rank, state.level.format("%d"), bbStr, stStr]);
        dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX + dx, 276 + dy, uiMicroFont(), sub, Gfx.TEXT_JUSTIFY_CENTER);
    }

    // ── Full Active MK.IV "Sovereign Monarch" HUD ─────────────────────────────
    private function drawFullSystemHud(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Void {
        var pal = state.palette;
        ensureFontsLoaded();
        var tinyFont = uiTinyFont();
        var microFont = uiMicroFont();
        var subFont = uiSubFont();
        var dataFont = uiDataFont();
        var clock = System.getClockTime();

        // 1. 60-Tick Chronograph Bezel + 1-Hz Sweeping Plasma Seconds Comet
        HudPrimitives.drawBezelDial(dc, CX, CY, pal.primary);
        if (WarriorConfig.SHOW_SECONDS_IN_WAKE) {
            HudPrimitives.drawSecondsComet(dc, CX, CY, clock.sec, pal);
        }

        // 2. Three Concentric Curved Energy Rails (r = 197: HP Left, Quest Right, XP Bottom)
        var lowHP = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var hpHalo = lowHP ? AuraTheme.ALERT_HALO : pal.halo;
        var hpPrim = lowHP ? AuraTheme.ALERT_CRIMSON : pal.primary;
        var hpCore = lowHP ? AuraTheme.ALERT_CORE : pal.core;
        var hpDim = lowHP ? 0x7D0E2A : pal.dimTint;

        var bbRatio = snap.bodyBattery != null ? (snap.bodyBattery.toFloat() / 100.0f) : 0.0f;
        HudPrimitives.drawCurvedEnergyRail(
            dc, CX, CY, 197, 214, 316, 20, bbRatio,
            hpHalo, hpPrim, hpCore, true, false
        );
        drawRadialBezelLabel(dc, "HP", 323, 197, hpPrim);

        var questFrac = snap.stepGoal > 0 ? (snap.steps.toFloat() / snap.stepGoal.toFloat()) : 0.0f;
        if (questFrac > 1.0f) { questFrac = 1.0f; }
        HudPrimitives.drawCurvedEnergyRail(
            dc, CX, CY, 197, 146, 44, 20, questFrac,
            pal.halo, pal.primary, pal.core, false, (questFrac >= 1.0f)
        );
        drawRadialBezelLabel(dc, "QUEST", 36, 197, pal.primary);

        HudPrimitives.drawCurvedEnergyRail(
            dc, CX, CY, 197, 208, 152, 12, state.levelProgress,
            pal.halo, pal.primary, pal.core, false, (state.levelProgress >= 1.0f)
        );

        // 3. Top Apex Monarch Crown: LV.N | [Diamond-Shield Crest] | Battery% + Status Dot
        HudPrimitives.drawMonarchCrest(dc, CX, 45, pal);

        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(150, 32, 3, 9);
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(197, 24, microFont, "LV." + state.level.format("%d"), Gfx.TEXT_JUSTIFY_RIGHT);

        var batLow = (snap.batteryPct <= 20 && !snap.isCharging);
        var batCol = batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_SECONDARY;
        var batStr = snap.batteryPct.format("%d") + "%";
        dc.setColor(batCol, Gfx.COLOR_TRANSPARENT);
        dc.drawText(257, 24, microFont, batStr, Gfx.TEXT_JUSTIFY_LEFT);
        var batW = dc.getTextWidthInPixels(batStr, microFont);
        HudPrimitives.drawVectorBattery(dc, 257 + batW + 5, 29, snap.batteryPct, snap.isCharging, batCol);

        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, 45, subFont, state.rank, Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        var cleanBanner = state.bannerText;
        if (state.auraMode == :SYSTEM_DEFAULT && snap.sleepScore != null && snap.sleepScore >= 80) {
            cleanBanner = "PEAK RECOVERY";
        }
        var bW = dc.getTextWidthInPixels(cleanBanner, tinyFont);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillCircle(CX - bW / 2 - 8, 79, 3);
        dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX + 3, 73, tinyFont, cleanBanner, Gfx.TEXT_JUSTIFY_CENTER);

        // 4. Upper Shoulder Horizon: Date (Left) + Dedicated Live HR (Right)
        drawTopTelemetryBar(dc, snap, pal, tinyFont, microFont, subFont);

        // 5. Commanding Tall Hero Clock + Slim Vertical Seconds Rail
        dc.setPenWidth(2);
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(50, 171, 62, 171);
        dc.drawLine(392, 171, 404, 171);
        drawHeroClock(dc, clock, pal, tinyFont, subFont);

        // 6. Open-HUD Instrument Telemetry Rail (REC | SLP | VO2 | WK)
        drawTelemetryRail(dc, snap, pal, tinyFont, dataFont);

        // 7. Lower Bio-Wave Scope + Leader-Linked HP & STEPS Callouts
        drawLowerBridge(dc, snap, pal, hpPrim, hpDim, tinyFont, subFont, dataFont);

        // 8. Bottom XP Anchor above the 12-cell curved XP reactor rail
        var pctInt = Math.round(state.levelProgress * 100.0).toNumber();
        var xpLine = formatThousands(state.totalXP) + " XP  ·  " + pctInt.format("%d") + "%";
        dc.setColor(AuraTheme.TEXT_SECONDARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, 372, tinyFont, xpLine, Gfx.TEXT_JUSTIFY_CENTER);
    }

    private function drawRadialBezelLabel(
        dc as Gfx.Dc,
        text as Lang.String,
        designAngle as Lang.Number,
        radius as Lang.Number,
        col as Lang.Number
    ) as Void {
        if (_radialFont == null || !(dc has :drawRadialText)) {
            return;
        }
        var garminDeg = (90 - designAngle + 360) % 360;
        dc.setColor(col, Gfx.COLOR_TRANSPARENT);
        try {
            dc.drawRadialText(
                CX,
                CY,
                _radialFont,
                text,
                Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER,
                garminDeg,
                radius,
                Gfx.RADIAL_TEXT_DIRECTION_CLOCKWISE
            );
        } catch (e) {}
    }

    private function drawTopTelemetryBar(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        tinyFont,
        microFont,
        subFont
    ) as Void {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dowStr = (nowInfo.day_of_week as Lang.String).toUpper();
        var monStr = (nowInfo.month as Lang.String).toUpper();
        var dateStr = dowStr + " " + nowInfo.day.format("%d") + " " + monStr;

        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.fillRectangle(96, 101, 3, 12);
        dc.setColor(0xB8CCE0, Gfx.COLOR_TRANSPARENT);
        dc.drawText(105, 98, microFont, dateStr, Gfx.TEXT_JUSTIFY_LEFT);

        var hrHigh = (snap.liveHR != null && snap.liveHR >= 150);
        var hrStr = snap.liveHR != null ? snap.liveHR.format("%d") : "--";
        var hrW = dc.getTextWidthInPixels(hrStr, subFont);

        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(358, 102, tinyFont, "BPM", Gfx.TEXT_JUSTIFY_RIGHT);

        dc.setColor(hrHigh ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(328, 95, subFont, hrStr, Gfx.TEXT_JUSTIFY_RIGHT);

        HudPrimitives.drawHeartIcon(dc, 328 - hrW - 11, 106, hrHigh ? AuraTheme.ALERT_CRIMSON : pal.primary);
    }

    private function drawHeroClock(
        dc as Gfx.Dc,
        clock as System.ClockTime,
        pal as AuraPalette,
        tinyFont,
        subFont
    ) as Void {
        var is24H = System.getDeviceSettings().is24Hour;
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");
        var secStr = clock.sec.format("%02d");

        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontSolid != null && _fontGlass != null) {
            var hW = dc.getTextWidthInPixels(hStr, _fontSolid);
            var cW = dc.getTextWidthInPixels(":", _fontSolid);
            var mW = dc.getTextWidthInPixels(mStr, _fontSolid);
            var secW = WarriorConfig.SHOW_SECONDS_IN_WAKE ? 38 : 0;
            var totalW = hW + cW + mW + secW;
            var x = CX - totalW / 2;
            var y = 122;

            // Hours: Machined brushed titanium vertical gradient
            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x, y, _fontSolid, hStr, Gfx.TEXT_JUSTIFY_LEFT);

            // Sleek glowing diamond colon
            var colCx = x + hW + cW / 2;
            for (var i = 0; i < 2; i++) {
                var cy = (i == 0) ? (y + 32) : (y + 66);
                var dPts = [[colCx, cy - 5], [colCx + 5, cy], [colCx, cy + 5], [colCx - 5, cy]];
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.fillPolygon(dPts);
                dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                dc.fillCircle(colCx, cy, 1);
            }

            // Minutes: Luminous Core smooth vertical gradient (Halo -> Primary base -> Ice-Core gradient -> Rim)
            var mX = x + hW + cW;
            if (_fontHalo != null) {
                dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontHalo, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontSolid, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
            dc.drawText(mX, y, _fontGlass, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            if (_fontHollow != null) {
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.drawText(mX, y, _fontHollow, mStr, Gfx.TEXT_JUSTIFY_LEFT);
            }

            // Borderless Slim Vertical Seconds Rail
            if (WarriorConfig.SHOW_SECONDS_IN_WAKE) {
                var sx = mX + mW + 7;
                dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
                dc.fillRectangle(sx, y + 32, 2, 62);

                var modeTag = is24H ? "24H" : (clock.hour >= 12 ? "PM" : "AM");
                dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
                dc.drawText(sx + 6, y + 31, tinyFont, modeTag, Gfx.TEXT_JUSTIFY_LEFT);
                dc.drawText(sx + 6, y + 46, tinyFont, "SEC", Gfx.TEXT_JUSTIFY_LEFT);

                dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                dc.drawText(sx + 6, y + 66, subFont, secStr, Gfx.TEXT_JUSTIFY_LEFT);
            }
        } else {
            var hFont = Gfx.FONT_NUMBER_THAI_HOT;
            var hW = dc.getTextWidthInPixels(hStr, hFont);
            var cW = dc.getTextWidthInPixels(":", hFont);
            var mW = dc.getTextWidthInPixels(mStr, hFont);
            var x = CX - (hW + cW + mW) / 2;
            var y = 128;
            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x, y, hFont, hStr, Gfx.TEXT_JUSTIFY_LEFT);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + hW, y, hFont, ":" + mStr, Gfx.TEXT_JUSTIFY_LEFT);
        }
    }

    private function drawTelemetryRail(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        tinyFont,
        dataFont
    ) as Void {
        HudPrimitives.drawFadingDivider(dc, 228);
        HudPrimitives.drawFadingDivider(dc, 295);

        var recVal = "--";
        var recHi = false;
        var recFrac = 0.08f;
        if (snap.recoveryHours != null) {
            var rH = Math.round(snap.recoveryHours).toNumber();
            recVal = rH.format("%d") + "h";
            recHi = (rH == 0);
            var ratio = rH.toFloat() / 24.0f;
            if (ratio > 1.0f) { ratio = 1.0f; }
            recFrac = 1.0f - ratio;
            if (recFrac < 0.08f) { recFrac = 0.08f; }
        }

        var slpVal = snap.sleepScore != null ? snap.sleepScore.format("%d") : "--";
        var slpHi = (snap.sleepScore != null && snap.sleepScore >= 80);
        var slpFrac = snap.sleepScore != null ? (snap.sleepScore.toFloat() / 100.0f) : 0.0f;
        if (slpFrac > 1.0f) { slpFrac = 1.0f; }

        var vo2Val = snap.vo2Max != null ? snap.vo2Max.format("%d") : "--";
        var vo2Frac = 0.2f;
        if (snap.vo2Max != null) {
            vo2Frac = (snap.vo2Max.toFloat() - 34.0f) / 34.0f;
            if (vo2Frac < 0.15f) { vo2Frac = 0.15f; }
            if (vo2Frac > 1.0f) { vo2Frac = 1.0f; }
        }

        var wkVal = snap.weeklyTotalMins.format("%d") + "m";
        var wkHi = (snap.weeklyTotalMins >= WarriorConfig.WEEKLY_INTENSITY_GOAL);
        var wkFrac = WarriorConfig.WEEKLY_INTENSITY_GOAL > 0
            ? (snap.weeklyTotalMins.toFloat() / WarriorConfig.WEEKLY_INTENSITY_GOAL.toFloat())
            : 0.0f;
        if (wkFrac > 1.0f) { wkFrac = 1.0f; }

        var labels = ["REC", "SLP", "VO2", "WK"];
        var values = [recVal, slpVal, vo2Val, wkVal];
        var highlights = [recHi, slpHi, false, wkHi];
        var fracs = [recFrac, slpFrac, vo2Frac, wkFrac];

        var colW = 79;
        var railLeft = CX - colW * 2; // 69..385

        for (var i = 0; i < 4; i++) {
            var cxP = railLeft + i * colW + colW / 2;
            if (i > 0) {
                var sxSep = railLeft + i * colW;
                dc.setPenWidth(1);
                dc.setColor(0x192837, Gfx.COLOR_TRANSPARENT);
                dc.drawLine(sxSep, 240, sxSep, 282);
            }

            dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cxP, 234, tinyFont, labels[i], Gfx.TEXT_JUSTIFY_CENTER);

            var hi = highlights[i];
            var valCol = hi ? (i == 0 ? AuraTheme.TREND_UP : pal.core) : AuraTheme.TEXT_PRIMARY;
            dc.setColor(valCol, Gfx.COLOR_TRANSPARENT);
            if (i == 2 && snap.vo2Max != null) {
                var vw = dc.getTextWidthInPixels(vo2Val, dataFont);
                dc.drawText(cxP - 4, 249, dataFont, vo2Val, Gfx.TEXT_JUSTIFY_CENTER);
                HudPrimitives.drawVo2TrendBadge(dc, cxP + vw / 2 + 3, 265, snap.vo2Trend, pal);
            } else {
                dc.drawText(cxP, 249, dataFont, values[i], Gfx.TEXT_JUSTIFY_CENTER);
            }

            var bw = 48;
            var bx0 = cxP - bw / 2;
            if (i == 2) {
                // 5-dot VO2 fitness tier indicator
                var activeDots = Math.round(fracs[i] * 5.0f).toNumber();
                if (snap.vo2Max != null && activeDots < 1) { activeDots = 1; }
                for (var d = 0; d < 5; d++) {
                    var dxDot = bx0 + 4 + (d * (bw - 8)) / 4;
                    var litDot = (snap.vo2Max != null && d < activeDots);
                    dc.setColor(litDot ? pal.primary : 0x182534, Gfx.COLOR_TRANSPARENT);
                    dc.fillCircle(dxDot, 285, litDot ? 2 : 1);
                }
            } else {
                dc.setColor(0x131F2C, Gfx.COLOR_TRANSPARENT);
                dc.fillRectangle(bx0, 284, bw, 3);
                var fillW = Math.round(bw.toFloat() * fracs[i]).toNumber();
                if (fillW > 0) {
                    dc.setColor((i == 0 && hi) ? AuraTheme.TREND_UP : pal.primary, Gfx.COLOR_TRANSPARENT);
                    dc.fillRectangle(bx0, 284, fillW, 3);
                    var tipW = fillW < 3 ? fillW : 3;
                    dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                    dc.fillRectangle(bx0 + fillW - tipW, 284, tipW, 3);
                }
            }
        }
    }

    private function drawLowerBridge(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        hpPrim as Lang.Number,
        hpDim as Lang.Number,
        tinyFont,
        subFont,
        dataFont
    ) as Void {
        var hpLow = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var hpStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var stStr = formatCompactSteps(snap.steps);

        // Angled leader traces linking curved side rails to HP and STEPS callouts
        var leftArcEnd = HudPrimitives.polar(CX, CY, 191, 216);
        HudPrimitives.drawLeaderTrace(dc, [[leftArcEnd[0] + 2, leftArcEnd[1] - 12], [96, 338], [106, 338]], hpDim);

        var rightArcEnd = HudPrimitives.polar(CX, CY, 191, 144);
        HudPrimitives.drawLeaderTrace(dc, [[rightArcEnd[0] - 2, rightArcEnd[1] - 12], [358, 338], [348, 338]], pal.dimTint);

        // Left Open Callout: HP
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : hpPrim, Gfx.COLOR_TRANSPARENT);
        dc.drawText(132, 312, tinyFont, "HP", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(132, 328, dataFont, hpStr, Gfx.TEXT_JUSTIFY_CENTER);

        // Center Bio-Wave Oscilloscope
        var isHrScope = (WarriorConfig.GRAPH_MODE == :HR);
        var scopeTitle = isHrScope ? "HR 2H" : "STRESS 2H";
        SparklineRenderer.drawBioScope(
            dc, snap.sparkline, 163, 307, 128, 54,
            scopeTitle, isHrScope ? snap.liveHR : null, pal, tinyFont
        );

        // Right Open Callout: STEPS
        var questDone = (snap.stepGoal > 0 && snap.steps >= snap.stepGoal);
        dc.setColor(AuraTheme.LABEL_MUTED, Gfx.COLOR_TRANSPARENT);
        dc.drawText(322, 312, tinyFont, "STEPS", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(questDone ? pal.core : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(322, 333, subFont, stStr, Gfx.TEXT_JUSTIFY_CENTER);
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

    private function ensureFontsLoaded() as Void {
        if (!_radialFontChecked) {
            _radialFontChecked = true;
            if (Gfx has :getVectorFont) {
                try {
                    _radialFont = Gfx.getVectorFont({
                        :face => ["RobotoCondensedBold", "RobotoRegular"],
                        :size => 12
                    });
                } catch (e) {
                    _radialFont = null;
                }
            }
        }
        if (!WarriorConfig.USE_CUSTOM_HERO_FONT) {
            return;
        }
        if (_fontSolid == null) {
            _fontSolid = WatchUi.loadResource(Rez.Fonts.WarriorSolid) as WatchUi.FontResource;
            _fontGlass = WatchUi.loadResource(Rez.Fonts.WarriorGlass) as WatchUi.FontResource;
            _fontHollow = WatchUi.loadResource(Rez.Fonts.WarriorHollow) as WatchUi.FontResource;
            _fontCore = WatchUi.loadResource(Rez.Fonts.WarriorCore) as WatchUi.FontResource;
            _fontHalo = WatchUi.loadResource(Rez.Fonts.WarriorHalo) as WatchUi.FontResource;
            _fontTiny = WatchUi.loadResource(Rez.Fonts.WarriorTiny) as WatchUi.FontResource;
            _fontMicro = WatchUi.loadResource(Rez.Fonts.WarriorMicro) as WatchUi.FontResource;
            _fontSub = WatchUi.loadResource(Rez.Fonts.WarriorSub) as WatchUi.FontResource;
            _fontData = WatchUi.loadResource(Rez.Fonts.WarriorData) as WatchUi.FontResource;
        }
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
