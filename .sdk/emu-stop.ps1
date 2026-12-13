# Close both test emulators cleanly.
#   .\.sdk\emu-stop.ps1
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
. .\.sdk\env.ps1
$adb = "$env:ANDROID_HOME\platform-tools\adb.exe"
foreach ($s in 'emulator-5554', 'emulator-5556') {
    & $adb -s $s emu kill 2>$null
    Write-Output "sent kill to $s"
}
& $adb forward --remove tcp:47651 2>$null
Write-Output 'done'
