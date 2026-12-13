# Install Android emulator + system image, create an AVD. ASCII only.
# Usage: pwsh -File .sdk\install-emulator.ps1   (logs to G:\android-build\emu-install.log)
$ErrorActionPreference = 'Continue'
Set-ExecutionPolicy -Scope Process Bypass -Force
. (Join-Path $PSScriptRoot 'env.ps1')
$log = 'G:\android-build\emu-install.log'
"=== emulator install start $(Get-Date -Format o) ===" | Out-File $log
$sm = "$env:ANDROID_HOME\cmdline-tools\latest\bin\sdkmanager.bat"
$avd = "$env:ANDROID_HOME\cmdline-tools\latest\bin\avdmanager.bat"
$img = 'system-images;android-35;google_apis;x86_64'
# accept licenses
$ys = (1..20 | ForEach-Object { 'y' }) -join "`n"
$ys | & $sm --licenses 2>&1 | Out-File $log -Append
"=== installing emulator + $img ===" | Out-File $log -Append
$ys | & $sm 'emulator' $img 2>&1 | Out-File $log -Append
"=== sdkmanager rc=$LASTEXITCODE ===" | Out-File $log -Append
"=== create AVD bg_test ===" | Out-File $log -Append
'no' | & $avd create avd -n bg_test -k $img -d pixel_6 --force 2>&1 | Out-File $log -Append
"=== avdmanager rc=$LASTEXITCODE ===" | Out-File $log -Append
& "$env:ANDROID_HOME\emulator\emulator.exe" -list-avds 2>&1 | Out-File $log -Append
"=== done $(Get-Date -Format o) ===" | Out-File $log -Append
