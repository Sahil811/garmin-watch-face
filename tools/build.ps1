<#
.SYNOPSIS
    Compiles, unit-tests, and optionally launches Ultimate Warrior in the fr970 simulator.
#>
param(
    [string]$KeyPath = "developer_key.der",
    [switch]$RunTests,
    [switch]$LaunchSimulator,
    [switch]$Release
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Push-Location $Root

try {
    function Find-GarminTool([string]$ToolName) {
        $cmd = Get-Command $ToolName -ErrorAction SilentlyContinue
        if ($cmd) { return $cmd.Source }

        $sdkRoot = Join-Path $env:APPDATA "Garmin\ConnectIQ\sdks"
        if (Test-Path $sdkRoot) {
            $bins = Get-ChildItem $sdkRoot -Directory | Sort-Object Name -Descending
            foreach ($sdk in $bins) {
                $candidate = Join-Path $sdk.FullName "bin\$ToolName.bat"
                if (Test-Path $candidate) { return $candidate }
                $candidateExe = Join-Path $sdk.FullName "bin\$ToolName.exe"
                if (Test-Path $candidateExe) { return $candidateExe }
            }
        }
        return $null
    }

    $monkeyc = Find-GarminTool "monkeyc"
    $monkeydo = Find-GarminTool "monkeydo"

    if (-not $monkeyc) {
        throw "monkeyc not found on PATH or in %APPDATA%\Garmin\ConnectIQ\sdks. Install Garmin Connect IQ SDK Manager and download SDK + fr970 device profile."
    }

    if (-not (Test-Path $KeyPath)) {
        if (Test-Path "developer_key") {
            $KeyPath = "developer_key"
        } else {
            throw "Developer signing key not found at '$KeyPath' or 'developer_key'. Generate one in VS Code ('Monkey C: Generate a Developer Key') or pass -KeyPath."
        }
    }

    if (-not (Test-Path "bin")) { New-Item -ItemType Directory "bin" | Out-Null }

    $outPrg = if ($Release) { "bin\warrior_release.prg" } else { "bin\warrior.prg" }
    $buildArgs = @("-f", "monkey.jungle", "-d", "fr970", "-y", $KeyPath, "-o", $outPrg, "-w")
    if ($Release) { $buildArgs += "-r" }

    Write-Host "Compiling Ultimate Warrior for fr970..." -ForegroundColor Cyan
    & $monkeyc @buildArgs
    if ($LASTEXITCODE -ne 0) { throw "monkeyc build failed with exit code $LASTEXITCODE" }
    Write-Host "Build succeeded: $outPrg" -ForegroundColor Green

    if ($RunTests) {
        if (-not $monkeydo) { throw "monkeydo not found for test execution." }
        $testPrg = "bin\warrior_test.prg"
        & $monkeyc -f monkey.jungle -d fr970 -y $KeyPath -o $testPrg -t
        if ($LASTEXITCODE -ne 0) { throw "Test compilation failed with exit code $LASTEXITCODE" }
        Write-Host "Running fr970 unit tests (make sure Connect IQ simulator is open)..." -ForegroundColor Cyan
        & $monkeydo $testPrg fr970 /t
        if ($LASTEXITCODE -ne 0) { throw "Unit tests failed with exit code $LASTEXITCODE" }
    }

    if ($LaunchSimulator) {
        if (-not $monkeydo) { throw "monkeydo not found for simulator launch." }
        Write-Host "Deploying to fr970 simulator..." -ForegroundColor Cyan
        & $monkeydo $outPrg fr970
    }
} finally {
    Pop-Location
}
