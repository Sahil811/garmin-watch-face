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
if not exist "%~dp0bin\warrior.prg" (
    echo Built binary bin\warrior.prg not found. Run tools\build.ps1 first.
    pause
    exit /b 1
)
tasklist /FI "IMAGENAME eq simulator.exe" 2>NUL | find /I /N "simulator.exe">NUL
if "%ERRORLEVEL%"=="0" (
    echo Garmin Connect IQ Simulator is already running.
) else (
    echo Starting Garmin Connect IQ Simulator...
    start "" "%SDK_BIN%\simulator.exe"
    timeout /t 5 /nobreak >nul
)
echo Loading Ultimate Warrior on Forerunner 970 (fr970)...
echo (monkeydo stays attached while the watch face runs; check the Simulator window!)
call "%SDK_BIN%\monkeydo.bat" "%~dp0bin\warrior.prg" fr970
endlocal
