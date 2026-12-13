# Rebuild DEBUG apk from the ASCII mirror and push to BOTH running emulators.
# Use after a code fix while the user is testing on emulator-5554 / emulator-5556.
#   .\.sdk\update-app.ps1
# Debug signature matches the debug app already installed, so `install -r` works.
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'env.ps1')
$env:GRADLE_USER_HOME = 'G:\android-build\gradle-home'
$ws  = Split-Path $PSScriptRoot -Parent
$src = Join-Path $ws 'project'
$dst = 'G:\boardgame_build\project'
$log = 'G:\android-build\update-app.log'
function Log($m){ $l = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $l; Write-Output $l }

Log "mirror $src -> $dst"
robocopy $src $dst /E /XD build .dart_tool .gradle .idea /XF *.log /NFL /NDL /NJH /NJS /NP | Out-Null
$app = Join-Path $dst 'app'
Set-Location $app
Log '=== flutter build apk --debug ==='
dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' build apk --debug 2>&1 | ForEach-Object { Write-Output $_ }
Log "build rc=$LASTEXITCODE"
$apk = Join-Path $app 'build\app\outputs\flutter-apk\app-debug.apk'
Log "APK exists: $(Test-Path $apk)"
$adb = "$env:ANDROID_HOME\platform-tools\adb.exe"
foreach ($s in 'emulator-5554', 'emulator-5556') {
    Log "install -r on $s"
    & $adb -s $s install -r $apk 2>&1 | ForEach-Object { Write-Output $_ }
}
& $adb -s emulator-5554 forward tcp:47651 tcp:47651 | Out-Null
Log 'UPDATE COMPLETE'
