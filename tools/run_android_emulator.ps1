# Exporta (opcional), inicia o emulador Android Medium_Phone e abre o Projeto Holloway via terminal.
param(
    [switch]$SkipExport
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$GodotExe = "C:\Users\Usuario\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
$SdkRoot = "C:\Users\Usuario\AppData\Local\Android\Sdk"
$AdbExe = Join-Path $SdkRoot "platform-tools\adb.exe"
$EmulatorExe = Join-Path $SdkRoot "emulator\emulator.exe"
$ApkPath = Join-Path $ProjectRoot "builds\projeto-holloway-debug.apk"

if (-not $SkipExport) {
    New-Item -ItemType Directory -Force -Path (Split-Path $ApkPath) | Out-Null
    Write-Host ">>> Exportando APK debug via Godot 4.7.2..." -ForegroundColor Cyan
    & $GodotExe --headless --path $ProjectRoot --export-debug "Android" "builds/projeto-holloway-debug.apk"
}

& $AdbExe start-server
$devices = (& $AdbExe devices) -join "`n"
if ($devices -notmatch "emulator-") {
    Write-Host ">>> Iniciando emulador Android (Medium_Phone)..." -ForegroundColor Cyan
    Start-Process -FilePath $EmulatorExe -ArgumentList "-avd Medium_Phone -no-boot-anim"
}

Write-Host ">>> Aguardando boot completo do Android..." -ForegroundColor Yellow
& $AdbExe wait-for-device
for ($i = 0; $i -lt 60; $i++) {
    $boot = (& $AdbExe shell getprop sys.boot_completed 2>$null)
    if ($null -ne $boot -and $boot.Trim() -eq "1") { break }
    Start-Sleep -Seconds 2
}

Write-Host ">>> Instalando APK e iniciando com.holloway.strategy..." -ForegroundColor Green
& $AdbExe install -r $ApkPath
& $AdbExe shell wm dismiss-keyguard
& $AdbExe shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n com.holloway.strategy/com.godot.game.GodotAppLauncher
Write-Host ">>> Projeto Holloway em execução no emulador!" -ForegroundColor Green
