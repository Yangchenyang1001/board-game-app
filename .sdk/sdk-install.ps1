# Stage 2: accept Android SDK licenses + install platform/build tools.
$ErrorActionPreference = 'Continue'
# Use $PSScriptRoot (runtime-resolved) to avoid non-ASCII literals in source
# (Windows PowerShell 5.1 GBK-decodes BOM-less UTF-8 and mangles the path).
. (Join-Path $PSScriptRoot 'env.ps1')
$env:JAVA_HOME = 'G:\android-build\jdk21'
$env:ANDROID_HOME = 'G:\android-build\android-sdk'
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\cmdline-tools\latest\bin;" + $env:PATH
$log = 'G:\android-build\sdkinstall.log'
function Log($m){ $line = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $line; Write-Output $line }
$sdkmgr = 'G:\android-build\android-sdk\cmdline-tools\latest\bin\sdkmanager.bat'
Log "JAVA_HOME=$env:JAVA_HOME"
Log 'accepting licenses'
$ys = (1..40 | ForEach-Object { 'y' }) -join "`n"
$ys | & $sdkmgr --licenses 2>&1 | Out-Null
Log "licenses rc=$LASTEXITCODE"
Log 'installing platform-tools, platforms;android-36, build-tools;36.0.0'
& $sdkmgr 'platform-tools' 'platforms;android-36' 'build-tools;36.0.0' 2>&1 | ForEach-Object { Write-Output $_ }
Log "install rc=$LASTEXITCODE"
Log "platform dir: $(Test-Path 'G:\android-build\android-sdk\platforms\android-36')"
Log "build-tools dir: $(Test-Path 'G:\android-build\android-sdk\build-tools\36.0.0')"
Log "platform-tools dir: $(Test-Path 'G:\android-build\android-sdk\platform-tools')"
Log 'SDK INSTALL COMPLETE'
