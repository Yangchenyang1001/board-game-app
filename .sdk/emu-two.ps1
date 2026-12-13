# Launch TWO Android emulators for local 2-player testing (host + client).
# Run this in YOUR OWN PowerShell window (not inside the agent), so the
# emulators stay open while you play:
#   Set-ExecutionPolicy -Scope Process Bypass -Force
#   cd C:\Users\43779\Desktop\board-game-app
#   .\.sdk\emu-two.ps1
# Optional: .\.sdk\emu-two.ps1 -Gpu swiftshader_indirect   (if -Gpu host crashes)
param([string]$Gpu = 'host')

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
. .\.sdk\env.ps1

$emu = "$env:ANDROID_HOME\emulator\emulator.exe"
$adb = "$env:ANDROID_HOME\platform-tools\adb.exe"
$apk = 'G:\boardgame_build\project\app\build\app\outputs\flutter-apk\app-debug.apk'

if (-not (Test-Path $apk)) { throw "APK not found: $apk  (build it first via .sdk\build-apk-ascii.ps1)" }

Write-Output "[1/4] launching bg_test (host, emulator-5554) and bg_test2 (client, emulator-5556), gpu=$Gpu ..."
$common = @('-no-snapshot', '-no-boot-anim', '-netdelay', 'none', '-netspeed', 'full', '-gpu', $Gpu)
Start-Process $emu -ArgumentList (@('-avd', 'bg_test',  '-port', '5554') + $common) -WindowStyle Normal
Start-Process $emu -ArgumentList (@('-avd', 'bg_test2', '-port', '5556') + $common) -WindowStyle Normal

Write-Output "[2/4] waiting for both to boot (first boot can take 1-3 min) ..."
foreach ($s in 'emulator-5554', 'emulator-5556') {
    & $adb -s $s wait-for-device
    $ok = $false
    for ($i = 0; $i -lt 150; $i++) {
        $b = (& $adb -s $s shell getprop sys.boot_completed 2>$null)
        if ("$b".Trim() -eq '1') { $ok = $true; break }
        Start-Sleep -Seconds 2
    }
    if (-not $ok) { throw "$s did not finish booting in time" }
    Write-Output "  $s booted"
}

Write-Output "[3/4] installing app on both ..."
& $adb -s emulator-5554 install -r $apk
& $adb -s emulator-5556 install -r $apk

Write-Output "[4/4] bridging host WS port 47651 to PC loopback ..."
& $adb -s emulator-5554 forward tcp:47651 tcp:47651

Write-Output ''
Write-Output '================ READY ================'
Write-Output 'HOST   = emulator-5554 (bg_test)   -> create a room'
Write-Output 'CLIENT = emulator-5556 (bg_test2)  -> join room, MANUAL address: 10.0.2.2:47651'
Write-Output ''
Write-Output 'NOTE: auto-discovery (UDP broadcast) does NOT cross emulators.'
Write-Output '      Use MANUAL join 10.0.2.2:47651 on the client. (10.0.2.2 = this PC.)'
Write-Output '      If the host room shows a different port, forward+join that port instead.'
Write-Output 'Close both later with: .\.sdk\emu-stop.ps1'
Write-Output '======================================='
