using Toybox.Graphics as Gfx;
using Toybox.Lang;
using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.WatchUi;

// MK.II "Monarch HUD" view for Garmin Forerunner 970 (454x454 AMOLED).
// Engineered for instant wrist legibility with zero sub-17px fine print,
// sculpted obsidian glass depth, and 3-pass neon aura bloom.
class WarriorHudView extends WatchUi.WatchFace {
    private const CX = 227;
    private const CY = 227;

    private var _telemetry as TelemetryManager;
    private var _engine as WarriorEngine;
    private var _inLowPower as Lang.Boolean = false;
    private var _forceEval as Lang.Boolean = true;

    private var _fontSolid as WatchUi.FontResource? = null;
    private var _fontHollow as WatchUi.FontResource? = null;
    private var _fontCore as WatchUi.FontResource? = null;
    private var _fontHalo as WatchUi.FontResource? = null;
    private var _fontMicro as WatchUi.FontResource? = null;
    private var _fontSub as WatchUi.FontResource? = null;
    private var _fontData as WatchUi.FontResource? = null;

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
        var dimCol = 0x5A6A7A;

        ensureFontsLoaded();
        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontCore != null) {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx, 158 + dy, _fontCore, timeStr, Gfx.TEXT_JUSTIFY_CENTER);
        } else {
            dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
            dc.drawText(CX + dx, 180 + dy, Gfx.FONT_NUMBER_THAI_HOT, timeStr, Gfx.TEXT_JUSTIFY_CENTER);
        }

        var bbStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var sub = Lang.format("[RANK $1$] LV.$2$ | HP $3$", [state.rank, state.level.format("%d"), bbStr]);
        dc.setColor(dimCol, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX + dx, 272 + dy, uiMicroFont(), sub, Gfx.TEXT_JUSTIFY_CENTER);
    }

    // ── Full Active MK.II "Monarch HUD" ───────────────────────────────────────
    private function drawFullSystemHud(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        state as WarriorState
    ) as Void {
        var pal = state.palette;
        ensureFontsLoaded();
        var microFont = uiMicroFont();
        var subFont = uiSubFont();
        var dataFont = uiDataFont();

        // 1. 60-tick precision chronograph watch track
        HudPrimitives.drawBezelDial(dc, CX, CY, pal.primary);

        // 2. Chunky Sculpted Outer Bezel Energy Tanks (r = 204, 10 cells each)
        var bbVal = snap.bodyBattery != null ? snap.bodyBattery : 0;
        var bbCells = Math.round((bbVal.toFloat() / 100.0) * 10.0).toNumber();
        if (bbCells < 0) { bbCells = 0; }
        if (bbCells > 10) { bbCells = 10; }
        var lowHP = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        HudPrimitives.drawSegmentedPowerArc(
            dc, CX, CY, 204,
            212, 12, 8, 10, bbCells,
            lowHP ? AuraTheme.ALERT_HALO : pal.halo,
            lowHP ? AuraTheme.ALERT_CRIMSON : pal.primary,
            lowHP ? AuraTheme.ALERT_CORE : pal.core,
            AuraTheme.SLATE
        );

        var questFrac = snap.stepGoal > 0 ? (snap.steps.toFloat() / snap.stepGoal.toFloat()) : 0.0;
        if (questFrac > 1.0) { questFrac = 1.0; }
        var qCells = Math.round(questFrac * 10.0).toNumber();
        HudPrimitives.drawSegmentedPowerArc(
            dc, CX, CY, 204,
            148, -12, 8, 10, qCells,
            pal.halo, pal.primary, pal.core, AuraTheme.SLATE
        );

        // 3. Top Apex: Rank Crest Shield + LV.N side-by-side + crisp Status Tag
        HudPrimitives.drawRankShield(dc, 186, 46, pal);
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(186, 48, subFont, state.rank, Gfx.TEXT_JUSTIFY_CENTER | Gfx.TEXT_JUSTIFY_VCENTER);

        var lvStr = "LV." + state.level.format("%d");
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(218, 48, subFont, lvStr, Gfx.TEXT_JUSTIFY_LEFT | Gfx.TEXT_JUSTIFY_VCENTER);

        // Status tag pill (17px crisp uppercase, no cluttered brackets)
        var cleanBanner = state.bannerText;
        if (state.auraMode == :SYSTEM_DEFAULT && snap.sleepScore != null && snap.sleepScore >= 80) {
            cleanBanner = "PEAK RECOVERY";
        }
        dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawText(CX, 71, microFont, cleanBanner, Gfx.TEXT_JUSTIFY_CENTER);

        // 4. Top Date + Large Luminous Live Heart Rate & Seconds (y = 95..120)
        drawTopTelemetryBar(dc, snap, pal, microFont, subFont);

        // 5. Center Hero Clock flanked by open neon wing chevrons (y = 122..224)
        HudPrimitives.drawClockSideChevrons(dc, 134, 214, pal);
        drawHeroClock(dc, pal);

        // 6. Sculpted Obsidian Glass Telemetry Deck (x = 64..390, y = 236..320)
        drawTelemetryDeck(dc, snap, pal, microFont, dataFont);

        // 7. Lower Vital + Biofeedback Strip (HP | Sparkline | STEPS, y = 326..374)
        drawVitalsAndSparkline(dc, snap, pal, microFont, subFont);

        // 8. Bottom XP Anchor + 10-Cell Horizontal Neon Power Bar (y = 380..418)
        var xpStr = formatThousands(state.totalXP) + " XP";
        var batLow = (snap.batteryPct <= 20 && !snap.isCharging);
        var batStr = "  |  " + snap.batteryPct.format("%d") + (snap.isCharging ? "%+" : "%");
        var xW = dc.getTextWidthInPixels(xpStr, microFont);
        var bW = dc.getTextWidthInPixels(batStr, microFont);
        var ancX = CX - (xW + bW) / 2;
        dc.setColor(AuraTheme.TEXT_SECONDARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(ancX, 381, microFont, xpStr, Gfx.TEXT_JUSTIFY_LEFT);
        dc.setColor(batLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_SECONDARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(ancX + xW, 381, microFont, batStr, Gfx.TEXT_JUSTIFY_LEFT);

        var xpCells = Math.round(state.levelProgress * 10.0).toNumber();
        if (xpCells < 0) { xpCells = 0; }
        if (xpCells > 10) { xpCells = 10; }
        HudPrimitives.drawHorizontalXpBar(dc, 152, 410, 150, 10, xpCells, pal);
    }

    private function drawTopTelemetryBar(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        microFont,
        subFont
    ) as Void {
        var nowInfo = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dowStr = (nowInfo.day_of_week as Lang.String).toUpper();
        var monStr = (nowInfo.month as Lang.String).toUpper();
        var dateStr = dowStr + " " + nowInfo.day.format("%d") + " " + monStr;

        dc.setColor(0xA4B8CC, Gfx.COLOR_TRANSPARENT);
        dc.drawText(92, 100, microFont, dateStr, Gfx.TEXT_JUSTIFY_LEFT);

        // Right-aligned: [Heart icon] [Big 23px HR] [:SS]
        var hrStr = snap.liveHR != null ? snap.liveHR.format("%d") : "--";
        var secStr = WarriorConfig.SHOW_SECONDS_IN_WAKE ? (" :" + System.getClockTime().sec.format("%02d")) : "";

        var hrW = dc.getTextWidthInPixels(hrStr, subFont);
        var secW = secStr.length() > 0 ? dc.getTextWidthInPixels(secStr, microFont) : 0;
        var rightEdge = 362;

        if (secW > 0) {
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(rightEdge, 100, microFont, secStr, Gfx.TEXT_JUSTIFY_RIGHT);
        }
        var hrRight = rightEdge - secW;
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(hrRight, 95, subFont, hrStr, Gfx.TEXT_JUSTIFY_RIGHT);

        var heartCol = (snap.liveHR != null && snap.liveHR >= 150) ? AuraTheme.ALERT_CRIMSON : pal.primary;
        HudPrimitives.drawHeartIcon(dc, hrRight - hrW - 11, 107, heartCol);
    }

    private function drawHeroClock(dc as Gfx.Dc, pal as AuraPalette) as Void {
        var clock = System.getClockTime();
        var is24H = System.getDeviceSettings().is24Hour;
        var hStr = formatHour(clock.hour, is24H);
        var mStr = clock.min.format("%02d");

        if (WarriorConfig.USE_CUSTOM_HERO_FONT && _fontSolid != null && _fontHollow != null) {
            var hW = dc.getTextWidthInPixels(hStr, _fontSolid);
            var cW = dc.getTextWidthInPixels(":", _fontHollow);
            var mW = dc.getTextWidthInPixels(mStr, _fontHollow);
            var x = CX - (hW + cW + mW) / 2;
            var y = 123;

            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x, y, _fontSolid, hStr, Gfx.TEXT_JUSTIFY_LEFT);

            var cmX = x + hW;
            var cmText = ":" + mStr;
            if (_fontHalo != null) {
                dc.setColor(pal.halo, Gfx.COLOR_TRANSPARENT);
                dc.drawText(cmX, y, _fontHalo, cmText, Gfx.TEXT_JUSTIFY_LEFT);
            }
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(cmX, y, _fontHollow, cmText, Gfx.TEXT_JUSTIFY_LEFT);
            if (_fontCore != null) {
                dc.setColor(pal.core, Gfx.COLOR_TRANSPARENT);
                dc.drawText(cmX, y, _fontCore, cmText, Gfx.TEXT_JUSTIFY_LEFT);
            }
        } else {
            var hFont = Gfx.FONT_NUMBER_THAI_HOT;
            var hW = dc.getTextWidthInPixels(hStr, hFont);
            var cW = dc.getTextWidthInPixels(":", hFont);
            var mW = dc.getTextWidthInPixels(mStr, hFont);
            var x = CX - (hW + cW + mW) / 2;
            var y = 126;
            dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x, y, hFont, hStr, Gfx.TEXT_JUSTIFY_LEFT);
            dc.setColor(pal.primary, Gfx.COLOR_TRANSPARENT);
            dc.drawText(x + hW, y, hFont, ":" + mStr, Gfx.TEXT_JUSTIFY_LEFT);
        }
    }

    private function drawTelemetryDeck(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        microFont,
        dataFont
    ) as Void {
        // Obsidian glass deck card with chamfered corners and luminous top highlight
        HudPrimitives.drawGlassDeck(dc, 62, 236, 392, 318, 12, 0x091119, 0x1A2938, pal.primary);

        dc.setPenWidth(1);
        dc.setColor(0x162432, Gfx.COLOR_TRANSPARENT);
        dc.drawLine(145, 246, 145, 308);
        dc.drawLine(227, 246, 227, 308);
        dc.drawLine(309, 246, 309, 308);

        var recVal = "--";
        var recHi = false;
        if (snap.recoveryHours != null) {
            var rH = Math.round(snap.recoveryHours).toNumber();
            recVal = rH.format("%d") + "h";
            recHi = (rH == 0);
        }
        var slpVal = snap.sleepScore != null ? snap.sleepScore.format("%d") : "--";
        var slpHi = (snap.sleepScore != null && snap.sleepScore >= 80);
        var vo2Val = snap.vo2Max != null ? (snap.vo2Max.format("%d") + snap.vo2Trend) : "--";
        var wkVal = snap.weeklyTotalMins.format("%d") + "m";
        var wkHi = (snap.weeklyTotalMins >= WarriorConfig.WEEKLY_INTENSITY_GOAL);

        var labels = ["REC", "SLP", "VO2", "WK"];
        var values = [recVal, slpVal, vo2Val, wkVal];
        var highlights = [recHi, slpHi, false, wkHi];

        for (var i = 0; i < 4; i++) {
            var colX = 105 + i * 81;
            dc.setColor(0x7C95AD, Gfx.COLOR_TRANSPARENT);
            dc.drawText(colX, 243, microFont, labels[i], Gfx.TEXT_JUSTIFY_CENTER);

            dc.setColor(highlights[i] ? pal.core : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
            dc.drawText(colX, 267, dataFont, values[i], Gfx.TEXT_JUSTIFY_CENTER);
        }
    }

    private function drawVitalsAndSparkline(
        dc as Gfx.Dc,
        snap as TelemetrySnapshot,
        pal as AuraPalette,
        microFont,
        subFont
    ) as Void {
        var hpLow = (snap.bodyBattery != null && snap.bodyBattery > 0 && snap.bodyBattery < 20);
        var hpStr = snap.bodyBattery != null ? snap.bodyBattery.format("%d") : "--";
        var stStr = formatCompactSteps(snap.steps);

        // Left: HP (Body Battery)
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : pal.primary, Gfx.COLOR_TRANSPARENT);
        dc.drawText(128, 325, microFont, "HP", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(hpLow ? AuraTheme.ALERT_CRIMSON : AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(128, 344, subFont, hpStr, Gfx.TEXT_JUSTIFY_CENTER);

        // Center: Floating 2h Stress / HR Neon Sparkline
        SparklineRenderer.drawSparkline(dc, snap.sparkline, 166, 334, 122, 34, pal);

        // Right: Daily Steps
        dc.setColor(0x7C95AD, Gfx.COLOR_TRANSPARENT);
        dc.drawText(326, 325, microFont, "STEPS", Gfx.TEXT_JUSTIFY_CENTER);
        dc.setColor(AuraTheme.TEXT_PRIMARY, Gfx.COLOR_TRANSPARENT);
        dc.drawText(326, 344, subFont, stStr, Gfx.TEXT_JUSTIFY_CENTER);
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
        if (!WarriorConfig.USE_CUSTOM_HERO_FONT) {
            return;
        }
        if (_fontSolid == null) {
            _fontSolid = WatchUi.loadResource(Rez.Fonts.WarriorSolid) as WatchUi.FontResource;
            _fontHollow = WatchUi.loadResource(Rez.Fonts.WarriorHollow) as WatchUi.FontResource;
            _fontCore = WatchUi.loadResource(Rez.Fonts.WarriorCore) as WatchUi.FontResource;
            _fontHalo = WatchUi.loadResource(Rez.Fonts.WarriorHalo) as WatchUi.FontResource;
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
