# Relocate build toolchains C: -> G: (user: keep compile-related off C:).
$ErrorActionPreference = 'Continue'
$log = 'G:\relocate.log'
function Log($m){ $line = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $line; Write-Output $line }

Log 'moving flutter_sdk C->G'
robocopy 'C:\flutter_sdk' 'G:\flutter_sdk' /E /MOVE /MT:16 /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
Log "flutter_sdk move rc=$LASTEXITCODE"

Log 'moving android-build C->G'
robocopy 'C:\android-build' 'G:\android-build' /E /MOVE /MT:16 /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
Log "android-build move rc=$LASTEXITCODE"

# cleanup leftover empty source dirs
foreach($d in 'C:\flutter_sdk','C:\android-build'){ if((Test-Path $d) -and -not (Get-ChildItem $d -Recurse -File -ErrorAction SilentlyContinue)){ Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue; Log "removed empty $d" } }

Log "verify G flutter snapshot: $(Test-Path 'G:\flutter_sdk\bin\cache\flutter_tools.snapshot')"
Log "verify G jdk javac: $(Test-Path 'G:\android-build\jdk21\bin\javac.exe')"
Log "verify G gradle.bat: $(Test-Path 'G:\android-build\gradle-dist\gradle-9.5.0\bin\gradle.bat')"
Log "verify G gradle.zip: $(Test-Path 'G:\android-build\gradle-9.5.0-all.zip')"
Log 'RELOCATE COMPLETE'
