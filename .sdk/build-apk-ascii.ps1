# Build APK from an ASCII mirror copy on G (AGP/impellerc reject non-ASCII paths).
# Source of truth stays in workspace (桌游\project); this mirrors source to
# G:\boardgame_build\project and builds there. See review-impl I-11.
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'env.ps1')
$env:JAVA_HOME = 'G:\android-build\jdk21'
$env:ANDROID_HOME = 'G:\android-build\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = 'G:\android-build\gradle-home'
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\cmdline-tools\latest\bin;" + $env:PATH
$ws = Split-Path $PSScriptRoot -Parent
$src = Join-Path $ws 'project'
$dst = 'G:\boardgame_build\project'
$log = 'G:\android-build\apkbuild-ascii.log'
function Log($m){ $line = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $line; Write-Output $line }
Log "mirror $src -> $dst"
New-Item -ItemType Directory -Force -Path $dst | Out-Null
robocopy $src $dst /E /XD build .dart_tool .gradle .idea /XF *.log /NFL /NDL /NJH /NJS /NP | Out-Null
Log "robocopy rc=$LASTEXITCODE (0-7 = success)"
$app = Join-Path $dst 'app'
Set-Location $app
Log "app=$app"
Log '=== flutter pub get ==='
dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' pub get 2>&1 | ForEach-Object { Write-Output $_ }
Log "pub get rc=$LASTEXITCODE"
Log '=== flutter build apk --release ==='
dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' build apk --release 2>&1 | ForEach-Object { Write-Output $_ }
Log "build rc=$LASTEXITCODE"
$apk = Join-Path $app 'build\app\outputs\flutter-apk\app-release.apk'
Log "APK exists: $(Test-Path $apk)"
if (Test-Path $apk) {
  Log ("APK size: {0:N1} MB" -f ((Get-Item $apk).Length/1MB))
  $back = Join-Path $src 'app\build\app\outputs\flutter-apk'
  New-Item -ItemType Directory -Force -Path $back | Out-Null
  Copy-Item -LiteralPath $apk -Destination (Join-Path $back 'app-release.apk') -Force
  Log "copied APK back to workspace: $back"
}
Log 'ASCII APK BUILD SCRIPT COMPLETE'
