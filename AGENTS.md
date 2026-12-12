# Ultimate Warrior — Garmin Forerunner 970 (`fr970`) Watch Face

## Workspace Layout
- **Active Connect IQ Project Root:** Repository root (`manifest.xml`, `monkey.jungle`, `source/`, `test/`, `resources/`, `tools/`). Note: `gregor-srdic/garmin-watchface` places the Connect IQ project directly at the repository root rather than in a `monkeyc/` subfolder.
- **Read-Only Reference:** `reference/segment34mk3` (cloned from `ludw/segment34mk3`, MIT license). **Do not edit files here.** Consult it whenever verified `fr970`-compatible Monkey C patterns are needed (`Toybox.Complications`, `ActivityMonitor`, `UserProfile`, `SensorHistory`, VO2 Max trends, Training Status, Recovery Time, Sleep Score, or memory-safe sparkline graphs).

## Hardware Target Lock
- **Exclusively `fr970`**: 454×454 round AMOLED display, center `(227, 227)`, radius `227`, safe inner draw radius `212`, `65×65` launcher icon (`resources/images/launcher_icon.png`).
- Keep `manifest.xml` locked to `<iq:product id="fr970"/>` with no legacy MIP or multi-device fallback code.

## Strict Monkey C Engineering Rules
1. **Never guess Toybox APIs or enum names:** Verify against `reference/segment34mk3` or installed Connect IQ SDK documentation.
2. **Runtime API & Null Safety:**
   - Wrap every telemetry read (`Complications`, `SensorHistory`, `UserProfile`, `ActivityMonitor`) in null-safe guards with clean fallbacks (`"--"` or `0`) so the watch face never crashes on boot or reset.
   - Guard `COMPLICATION_TYPE_SLEEP_SCORE` with a runtime `has` check (`Complications has :COMPLICATION_TYPE_SLEEP_SCORE`).
   - Parse `COMPLICATION_TYPE_TRAINING_STATUS` using case-insensitive substring matching, never strict equality.
3. **Battery & Caching:**
   - High-power `onUpdate()` runs at 1 Hz on AMOLED. Cache `SensorHistory` (HR/stress) and XP calculations so they refresh at most once every 3 minutes; redraw only seconds/live HR at 1 Hz.
4. **Idempotent RPG Engine (`WarriorEngine.mc`):**
   - Never add XP directly inside `onUpdate()`. Persist committed XP and day snapshots in `Toybox.Application.Storage`.
   - Include `BASE_XP_SEED` in `WarriorConfig.mc` for manual restore and backfill missed days (up to 7 days) on startup/day-change via `ActivityMonitor.getHistory()`.
   - Credit strength/gym sessions via active calories (`activeCalories / 15`) alongside steps and intensity minutes.
   - Do not apply punitive `0.5x` XP debuffs; use a neutral `[RECOVERY FOCUS]` advisory and reward high sleep/recovery with bonus XP.
5. **Vector Rendering & Memory:**
   - Prefer lightweight vector calls (`dc.drawArc`, `dc.drawPolygon`, `dc.drawLine`, `dc.fillRectangle`) on pure black (`0x000000`) over large bitmaps.
6. **AMOLED Burn-In Protection (AOD):**
   - In `onEnterSleep()`, keep lit pixels well under 10% of the display, clear heavy arcs/panels/grid, and apply deterministic minute-based pixel shifting across a 5×5 grid.

## Visual Art Direction ("System HUD" Spec)
- **Visual Prototype Gate:** Before writing `WarriorHudView.mc`, build `design/preview.html` (454×454 interactive canvas with 1:1 wrist-size toggle and `SYSTEM_DEFAULT`, `AWAKENED`, `PEAK_COMBAT`, `RECOVERY_FOCUS`, and `AOD` state previews) and get user sign-off.
- **3-Pass Fake Neon Bloom (`HudPrimitives.mc`):** Render luminous arcs/lines/panels with Halo (7px dark tint) -> Mid (4px vivid primary) -> Core (1–2px near-white) on pure `0x000000`.
- **No Plain Boxes or Smooth Rings:** Ban `dc.drawRectangle()` for HUD framing; use 45° chamfered corners, segmented glowing power cells over a faint 60-tick bezel dial, and a diamond/hexagonal `[RANK]` crest.
- **80 / 15 / 5 Color Discipline:** 80% pure black/dark slate, 15% crisp white/ice-grey readouts, 5% focused single-hue neon aura.
- **Wrist Legibility:** Keep the telemetry grid to 4 bold metrics (`REC`, `SLP`, `VO2`, `WK MIN`). Defer custom bitmap fonts (Phase 4b) until native-font wrist legibility (Phase 4a) is confirmed.

## Mandatory Compile & Test Gate
After every phase, compile and run against the Forerunner 970 simulator:
```powershell
monkeyc -f monkey.jungle -d fr970 -y developer_key.der -o bin/warrior.prg
monkeydo bin/warrior.prg fr970
```
And for unit tests:
```powershell
monkeyc -f monkey.jungle -d fr970 -y developer_key.der -o bin/warrior_test.prg -t
monkeydo bin/warrior_test.prg fr970 /t
```
Do not advance phases until compilation succeeds with zero errors and simulator/test checks pass.
