# Bootstrap Android build toolchain into ASCII path C:\android-build.
$ErrorActionPreference = 'Stop'
$base = 'G:\android-build'
New-Item -ItemType Directory -Force -Path $base | Out-Null
$log = Join-Path $base 'bootstrap.log'
function Log($m){ $line = "[{0}] {1}" -f (Get-Date -Format HH:mm:ss), $m; Add-Content -Path $log -Value $line; Write-Output $line }

# 1. JDK 21 (copy Minecraft Microsoft OpenJDK 21 to stable ASCII path)
$jdkSrc = 'C:\Users\43779\AppData\Roaming\.minecraft\runtime\java-runtime-delta'
$jdkDst = Join-Path $base 'jdk21'
if (-not (Test-Path (Join-Path $jdkDst 'bin\javac.exe'))) {
  Log "copying JDK21 from $jdkSrc"
  robocopy $jdkSrc $jdkDst /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
  Log "JDK copy done (rc=$LASTEXITCODE)"
} else { Log 'JDK21 already present' }

# 2. Gradle 9.5.0 distribution (tencent mirror reachable)
$gradleZip = Join-Path $base 'gradle-9.5.0-all.zip'
$gradleDir = Join-Path $base 'gradle-dist'
if (-not (Test-Path (Join-Path $gradleDir 'gradle-9.5.0\bin\gradle.bat'))) {
  if (-not (Test-Path $gradleZip)) {
    Log 'downloading gradle 9.5.0 from tencent mirror'
    & curl.exe -L --retry 3 --connect-timeout 30 -o $gradleZip 'https://mirrors.cloud.tencent.com/gradle/gradle-9.5.0-all.zip'
    Log "gradle download rc=$LASTEXITCODE size=$((Get-Item $gradleZip).Length)"
  }
  Log 'extracting gradle'
  Expand-Archive -LiteralPath $gradleZip -DestinationPath $gradleDir -Force
  Log 'gradle extracted'
} else { Log 'gradle already present' }

# 3. Android cmdline-tools
$sdk = Join-Path $base 'android-sdk'
$ctZip = Join-Path $base 'cmdtools.zip'
$ctLatest = Join-Path $sdk 'cmdline-tools\latest'
if (-not (Test-Path (Join-Path $ctLatest 'bin\sdkmanager.bat'))) {
  if (-not (Test-Path $ctZip)) {
    Log 'downloading android cmdline-tools'
    & curl.exe -L --retry 3 --connect-timeout 30 -o $ctZip 'https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip'
    Log "cmdtools download rc=$LASTEXITCODE size=$((Get-Item $ctZip).Length)"
  }
  $tmp = Join-Path $base 'ct-extract'
  Expand-Archive -LiteralPath $ctZip -DestinationPath $tmp -Force
  New-Item -ItemType Directory -Force -Path (Join-Path $sdk 'cmdline-tools') | Out-Null
  if (Test-Path $ctLatest) { Remove-Item $ctLatest -Recurse -Force }
  Move-Item (Join-Path $tmp 'cmdline-tools') $ctLatest -Force
  Log 'cmdline-tools installed'
} else { Log 'cmdline-tools already present' }

Log 'BOOTSTRAP STAGE 1 COMPLETE'
