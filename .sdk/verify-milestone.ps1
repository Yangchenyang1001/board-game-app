# Fresh verification of the milestone criteria (engine tests / analyze / APK).
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'env.ps1')
$env:JAVA_HOME = 'G:\android-build\jdk21'
$env:ANDROID_HOME = 'G:\android-build\android-sdk'
$env:PATH = "$env:JAVA_HOME\bin;" + $env:PATH
$ws = Split-Path $PSScriptRoot -Parent
$rc = Join-Path $ws 'project\packages\rules_core'
$app = Join-Path $ws 'project\app'
Write-Output '=== MA tests ==='
Set-Location $rc; dart run tool/ma_tests.dart 2>&1 | Select-Object -Last 1
Write-Output '=== SD tests ==='
dart run tool/sd_tests.dart 2>&1 | Select-Object -Last 1
Write-Output '=== session tests ==='
dart run tool/session_tests.dart 2>&1 | Select-Object -Last 1
Write-Output '=== flutter analyze (app) ==='
Set-Location $app; dart 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot' analyze 2>&1 | Select-Object -Last 2
Write-Output '=== APK ==='
$apk = Join-Path $app 'build\app\outputs\flutter-apk\app-release.apk'
if (Test-Path $apk) { Write-Output ("APK OK: {0:N1} MB" -f ((Get-Item $apk).Length/1MB)) } else { Write-Output 'APK MISSING' }
