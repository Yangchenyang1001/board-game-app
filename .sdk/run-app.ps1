# Sync workspace source -> ASCII mirror, then flutter run (debug) on the emulator.
# Source of truth = workspace\project; mirror = G:\boardgame_build\project (AGP/impellerc
# reject non-ASCII paths, review-impl I-11). Hot reload: edit workspace, re-run sync,
# then trigger reload via .sdk\hot-reload.ps1 (VM service). ASCII only.
$ErrorActionPreference = 'Continue'
Set-ExecutionPolicy -Scope Process Bypass -Force
. (Join-Path $PSScriptRoot 'env.ps1')
$env:GRADLE_USER_HOME = 'G:\android-build\gradle-home'
$ws = Split-Path $PSScriptRoot -Parent
$src = Join-Path $ws 'project'
$dst = 'G:\boardgame_build\project'
$log = 'G:\android-build\flutter-run.log'
"=== sync + run start $(Get-Date -Format o) ===" | Out-File $log
robocopy $src $dst /E /XD build .dart_tool .gradle .idea /XF *.log /NFL /NDL /NJH /NJS /NP | Out-Null
"robocopy rc=$LASTEXITCODE (0-7 ok)" | Out-File $log -Append
$app = Join-Path $dst 'app'
Set-Location $app
flutter run -d emulator-5554 --debug 2>&1 | ForEach-Object { $_ | Out-File $log -Append; $_ }
