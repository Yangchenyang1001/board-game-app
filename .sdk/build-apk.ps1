# Build release APK. Toolchain on G (I-09). Uses $PSScriptRoot to avoid
# non-ASCII source literals (PS5.1 GBK decode). Logs to G:\android-build\apkbuild.log.
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'env.ps1')
$env:JAVA_HOME = 'G:\android-build\jdk21'
$env:ANDROID_HOME = 'G:\android-build\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:GRADLE_USER_HOME = 'G:\android-build\gradle-home'
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\cmdline-tools\latest\bin;" + $env:PATH
$ws = Split-Path $PSScriptRoot -Parent
$app = Join-Path $ws 'project\app'
Set-Location $app
$log = 'G:\android-build\apkbuild.log'
function Log($m){ $line = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $line; Write-Output $line }
Log "JAVA_HOME=$env:JAVA_HOME ANDROID_HOME=$env:ANDROID_HOME"
Log "app=$app"
Log '=== flutter pub get ==='
dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' pub get 2>&1 | ForEach-Object { Write-Output $_ }
Log "pub get rc=$LASTEXITCODE"
Log '=== flutter build apk --release ==='
dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' build apk --release 2>&1 | ForEach-Object { Write-Output $_ }
Log "build rc=$LASTEXITCODE"
$apk = Join-Path $app 'build\app\outputs\flutter-apk\app-release.apk'
Log "APK exists: $(Test-Path $apk)"
if (Test-Path $apk) { Log ("APK size: {0:N1} MB" -f ((Get-Item $apk).Length/1MB)) }
Log 'APK BUILD SCRIPT COMPLETE'
