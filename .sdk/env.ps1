# Flutter/Dart env wrapper (all state stays inside workspace).
# Usage: Set-ExecutionPolicy -Scope Process Bypass -Force; . <workspace>\.sdk\env.ps1
# NOTE: ASCII only. Non-ASCII comments break Windows PowerShell 5.1 (GBK decode
# of BOM-less UTF-8 swallows newlines). Root derives from the current directory
# (pwsh workdir defaults to the session workspace), so no non-ASCII literals.
$root = $PWD.Path
$env:USERPROFILE = Join-Path $root '.sdk\home'
# flutter_tools Config reads APPDATA on Windows (config.dart _userHomePath).
$env:APPDATA = Join-Path $env:USERPROFILE 'AppData\Roaming'
$env:LOCALAPPDATA = Join-Path $env:USERPROFILE 'AppData\Local'
$env:PUB_CACHE = Join-Path $root '.sdk\pub-cache'
$env:PUB_HOSTED_URL = 'https://pub.flutter-io.cn'
$env:FLUTTER_STORAGE_BASE_URL = 'https://storage.flutter-io.cn'
# SDK relocated to ASCII path G:\flutter_sdk (non-ASCII workspace path breaks
# the native impellerc shader compiler include resolution). See review-impl I-08.
# User directive (m01642): keep compile-related toolchains off C:, on G:.
$env:FLUTTER_ROOT = 'G:\flutter_sdk'
$env:PATH = 'G:\flutter_sdk\bin;' + $env:PATH
# Android build toolchain (ASCII path G:\android-build; see review-impl I-09).
$env:JAVA_HOME = 'G:\android-build\jdk21'
$env:ANDROID_HOME = 'G:\android-build\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\cmdline-tools\latest\bin;$env:ANDROID_HOME\platform-tools;" + $env:PATH
New-Item -ItemType Directory -Force -Path $env:USERPROFILE, $env:APPDATA, $env:LOCALAPPDATA, $env:PUB_CACHE | Out-Null
