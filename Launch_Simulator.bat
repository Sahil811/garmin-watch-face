@echo off
setlocal
cd /d "%~dp0"
set "SDK_BIN="
for /f "delims=" %%i in ('dir /b /ad /o-n "%APPDATA%\Garmin\ConnectIQ\sdks" 2^>nul') do (
    if not defined SDK_BIN set "SDK_BIN=%APPDATA%\Garmin\ConnectIQ\sdks\%%i\bin"
)
if not defined SDK_BIN (
    echo Connect IQ SDK not found in %APPDATA%\Garmin\ConnectIQ\sdks
    pause
    exit /b 1
)
echo Starting Garmin Connect IQ Simulator...
start "" "%SDK_BIN%\simulator.exe"
timeout /t 4 /nobreak >nul
echo Loading Ultimate Warrior on Forerunner 970 (fr970)...
call "%SDK_BIN%\monkeydo.bat" "%~dp0bin\warrior.prg" fr970
endlocal
