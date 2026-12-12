# Ultimate Warrior — Garmin Forerunner 970 (`fr970`) Watch Face

An exclusive **Garmin Forerunner 970 (454×454 AMOLED)** System HUD watch face fusing sports-science training & recovery telemetry with an idempotent anime/RPG progression engine.

## Features
- **3-Pass Neon Vector HUD:** Segmented outer power cells (`HP / Body Battery`, `Daily Step Quest`, `XP Level Progress`) layered over a 60-tick tactical bezel dial, diamond `[RANK]` crest, and 45° chamfered core brackets on pure `0x000000` OLED black.
- **Custom Mecha Typography:** Solid ice-white Hours contrasted against 3-pass neon-bloom hollow Minutes (`tools/gen_hud_fonts.py`), plus crisp DIN-style telemetry values (`WarriorData` & `WarriorMicro`).
- **4-Metric Sunlight-Legible Telemetry Grid:** `REC` (Recovery Time), `SLP` (Sleep Score), `VO2` (VO2 Max + trend), and `WK` (Weekly Intensity Minutes), paired with live HR/seconds and a 2h Stress/HR vector sparkline.
- **Idempotent RPG Engine (`WarriorEngine.mc`):** Persists committed XP, streaks, and rolling RHR baseline in `Toybox.Application.Storage`, supports `BASE_XP_SEED` restore, backfills up to 7 missed days from `ActivityMonitor.getHistory()`, credits strength sessions (`activeCalories / 15`), and guards against Monday weekly counter resets.
- **State-Driven 80/15/5 Aura Palettes (`AuraTheme.mc`):** Automatically transitions across `SYSTEM_DEFAULT` (Cyan), `AWAKENED` (Shadow Violet), `PEAK_COMBAT` (Sovereign Gold), and `RECOVERY_FOCUS` (Tactical Coral, advisory only—no punitive XP penalty).
- **Burn-In-Safe Always-On Display (AOD):** Drops heavy graphics to render only thin hollow wireframe `HH:MM` + compact rank/HP tag (~2.1% lit pixels) shifted across a 5×5 minute grid.
- **Touch-and-Hold Deep Links (`WarriorWatchFaceDelegate.mc`):** Hold outer arcs, rank crest, telemetry cells, or the sparkline to open the native `fr970` glance.

## Visual Prototype
Open [`design/preview.html`](design/preview.html) in any modern browser to preview `SYSTEM_DEFAULT`, `AWAKENED`, `PEAK_COMBAT`, `RECOVERY_FOCUS`, and `AOD` at 1:1 pixel scale or 1.4" physical wrist size.

## Project Layout
- `manifest.xml` & `monkey.jungle` — Locked strictly to `<iq:product id="fr970"/>`
- `source/` — `WarriorConfig.mc`, `TelemetryManager.mc`, `AuraTheme.mc`, `WarriorEngine.mc`, `HudPrimitives.mc`, `SparklineRenderer.mc`, `WarriorHudView.mc`, `WarriorWatchFaceDelegate.mc`, `WarriorWatchFaceApp.mc`
- `test/` — `WarriorEngineTest.mc`, `WarriorHudTest.mc`
- `resources/` — 65×65 `launcher_icon.png`, custom grayscale `.fnt`/`.png` font atlases, strings
- `tools/` — `gen_hud_fonts.py`, `gen_warrior_launcher.py`, `verify_assets.py`, `build.ps1`

## Build, Test & Sideload to Forerunner 970
1. Install the [Garmin Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/), sign in, download the latest SDK + the **Forerunner 970 (`fr970`)** device profile, and set the SDK active.
2. Generate a signing key (`developer_key.der`) in VS Code (`Monkey C: Generate a Developer Key`) and place it in the repository root.
3. Verify assets, compile, run unit tests (with the simulator open), and launch:
   ```powershell
   python tools\verify_assets.py
   .\tools\build.ps1 -RunTests -LaunchSimulator
   ```
4. Build a release `.prg` and copy `bin\warrior_release.prg` to `GARMIN\Apps\` over USB:
   ```powershell
   .\tools\build.ps1 -Release
   ```
