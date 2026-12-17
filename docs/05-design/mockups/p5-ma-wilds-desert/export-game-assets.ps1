# 从 p5 矢量场景离线导出游戏资源：
#   ma_board_wild.png          750x1624 纯棋盘背景（无站号/特殊格/终点牌/HUD）
#   special_trip/star/mud.png  160x160 透明背景特殊格贴图
# 用法：powershell -ExecutionPolicy Bypass -File .\export-game-assets.ps1
$ErrorActionPreference = 'Stop'

$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $edge)) { throw "找不到 Edge：$edge" }

$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$index = Join-Path $dir 'index.html'
$url = ([System.Uri]::new($index)).AbsoluteUri
$root = Resolve-Path (Join-Path $dir '..\..\..\..')
$appDir = Join-Path $root 'project\app'
$bgOut = Join-Path $appDir 'assets\art\backgrounds\ma_board_wild.png'
$specialDir = Join-Path $appDir 'assets\art\ma'
$tmp = Join-Path $env:TEMP 'edge-p5-game-assets'
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

function Invoke-EdgeShot([string]$shotUrl, [string]$outPath, [int]$width, [int]$height, [string]$profile, [switch]$Transparent) {
  if (Test-Path $outPath) { Remove-Item -Force $outPath }
  $args = @(
    '--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run',
    "--user-data-dir=$profile",
    '--force-device-scale-factor=2',
    "--window-size=$width,$height",
    '--virtual-time-budget=6000',
    "--screenshot=$outPath"
  )
  if ($Transparent) { $args += '--default-background-color=00000000' }
  $args += $shotUrl
  & $edge @args | Out-Null
  if (-not (Test-Path $outPath)) { throw "Edge 未生成截图：$outPath" }
}

function Assert-AlphaAtCorners([string]$path) {
  Add-Type -AssemblyName System.Drawing
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  try {
    $points = @(
      @(0, 0), @(($bmp.Width - 1), 0),
      @(0, ($bmp.Height - 1)), @(($bmp.Width - 1), ($bmp.Height - 1))
    )
    foreach ($p in $points) {
      if ($bmp.GetPixel($p[0], $p[1]).A -ne 0) {
        throw "特殊格贴图四角不是透明：$path ($($p[0]),$($p[1])) alpha=$($bmp.GetPixel($p[0], $p[1]).A)"
      }
    }
  } finally { $bmp.Dispose() }
}

# 1) 背景：440x920@2x 截图后裁切为 750x1624
$rawBg = Join-Path $tmp 'raw-gamebg.png'
Invoke-EdgeShot -shotUrl "$url`?export=gamebg" -outPath $rawBg -width 440 -height 920 -profile "$tmp\profile-bg"
Add-Type -AssemblyName System.Drawing
$raw = [System.Drawing.Image]::FromFile($rawBg)
try {
  if ($raw.Width -ne 880 -or $raw.Height -ne 1840) {
    throw "背景原图尺寸异常：$($raw.Width)x$($raw.Height)，应为 880x1840"
  }
  $out = New-Object System.Drawing.Bitmap 750,1624
  try {
    $g = [System.Drawing.Graphics]::FromImage($out)
    try {
      $g.DrawImage($raw,
        (New-Object System.Drawing.Rectangle 0, 0, 750, 1624),
        (New-Object System.Drawing.Rectangle 109, 108, 750, 1624),
        [System.Drawing.GraphicsUnit]::Pixel)
    } finally { $g.Dispose() }
    $out.Save($bgOut, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally { $out.Dispose() }
} finally { $raw.Dispose() }
Write-Host "background -> $bgOut (750x1624)"

# 2) 特殊格：80x80@2x 透明截图，直接作为 160x160 游戏贴图
foreach ($name in 'trip', 'star', 'mud') {
  $raw = Join-Path $tmp "raw-$name.png"
  Invoke-EdgeShot -shotUrl "$url`?export=special&type=$name" -outPath $raw -width 80 -height 80 -profile "$tmp\profile-$name" -Transparent
  Add-Type -AssemblyName System.Drawing
  $bmp = [System.Drawing.Bitmap]::FromFile($raw)
  try {
    if ($bmp.Width -ne 160 -or $bmp.Height -ne 160) {
      throw "特殊格原图尺寸异常：$name $($bmp.Width)x$($bmp.Height)，应为 160x160"
    }
  } finally { $bmp.Dispose() }
  Assert-AlphaAtCorners $raw
  $out = Join-Path $specialDir "special_$name.png"
  Copy-Item -Force $raw $out
  Write-Host "special_$name -> $out (160x160, transparent)"
}

Write-Host 'done'
