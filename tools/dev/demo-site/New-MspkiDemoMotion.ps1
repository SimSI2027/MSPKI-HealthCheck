<#
.SYNOPSIS
DEVELOPER-ONLY (tools\dev, never shipped, never referenced by the product). Makes the demo site's short motion version: the window's
"replay discovery" frames (Start-MspkiHealthCheckGui.ps1 -Snapshot ... -SnapshotReplayFrames N, on a results file the real engine produced
for a demo-world scenario) stitched into an MP4 and an optimised GIF with ffmpeg (a developer tool, used for these outputs only).

.DESCRIPTION
The frames are cropped to the Overview's discovery map card (-Crop, ffmpeg's w:h:x:y; REVIEW-FINAL F-27: readable labels, never the
status bar or the info bar, which show a local folder), the last frame is held so the finished map can be read, and the outputs go to
-Output (default site\assets\media: discovery.mp4, discovery.gif, discovery-poster.jpg). With -OgFrame (the Overview frame,
10-summary.png) it also writes og-overview.png, the 1200 x 630 link-preview image (F-11), cropped to the score card (-OgCrop). Nothing
else is written.

.EXAMPLE
powershell -NoProfile -STA -File Start-MspkiHealthCheckGui.ps1 -Snapshot out\motion-frames -ResultsFile out\site-data\expired-crl\results.json -SnapshotReplayFrames 60
powershell -NoProfile -File tools\dev\demo-site\New-MspkiDemoMotion.ps1 -Frames out\motion-frames -OgFrame out\motion-frames\10-summary.png
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Frames,
    [string]$Output = '',
    [string]$FFmpeg = '',
    [int]$StepMs = 60,
    [string]$Crop = '1064:598:258:200',
    [string]$OgFrame = '',
    [string]$OgCrop = '1064:470:258:286',
    [double]$HoldSeconds = 2.5,
    # Audit 4 M-1: the link preview shows a window of a simulated company; it says so in the image, not only in the alt text.
    [string]$OgLabel = 'Simulated company - demo data',
    [string]$OgFont = 'C:/Windows/Fonts/segoeuib.ttf',
    # Only the link-preview image (needs -OgFrame); the clip, GIF and poster are left as they are.
    [switch]$OgOnly
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path (Split-Path (Split-Path $MyInvocation.MyCommand.Path)))
if (-not $Output) { $Output = Join-Path $repo 'site\assets\media' }
if (-not $FFmpeg) {
    $FFmpeg = @(Get-Command ffmpeg -ErrorAction SilentlyContinue | ForEach-Object { $_.Source }) + @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Gyan.FFmpeg*\*\bin\ffmpeg.exe" -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) | Select-Object -First 1
}
if (-not $FFmpeg -or -not (Test-Path -LiteralPath $FFmpeg)) { throw 'ffmpeg was not found: install it for this user or pass -FFmpeg.' }
$framesFull = (Resolve-Path -LiteralPath $Frames).Path
if ($OgOnly -and -not $OgFrame) { throw '-OgOnly needs -OgFrame.' }
if (-not $OgOnly -and @(Get-ChildItem -LiteralPath $framesFull -Filter '07-replay-*.png').Count -lt 2) { throw 'No replay frames (07-replay-NNNN.png) in that folder.' }
if ($OgLabel -notmatch '^[A-Za-z0-9 .-]{1,60}$') { throw 'The preview label may hold letters, digits, spaces, dots and hyphens only (it goes into an ffmpeg filter).' }
[void](New-Item -ItemType Directory -Path $Output -Force)
$fps = [math]::Round(1000.0 / $StepMs, 3).ToString([Globalization.CultureInfo]::InvariantCulture)
$hold = $HoldSeconds.ToString([Globalization.CultureInfo]::InvariantCulture)
$in = Join-Path $framesFull '07-replay-%04d.png'
if ($Crop -notmatch '^\d+:\d+:\d+:\d+$' -or $OgCrop -notmatch '^\d+:\d+:\d+:\d+$') { throw 'A crop is w:h:x:y in pixels.' }
$crop = 'crop=' + $Crop
$outs = @()
if (-not $OgOnly) {
    $mp4 = Join-Path $Output 'discovery.mp4'
    $gif = Join-Path $Output 'discovery.gif'
    $poster = Join-Path $Output 'discovery-poster.jpg'
    & $FFmpeg -hide_banner -loglevel error -y -framerate $fps -i $in -vf "$crop,tpad=stop_mode=clone:stop_duration=$hold,scale=960:-2:flags=lanczos,format=yuv420p" -c:v libx264 -preset slow -crf 24 -bsf:v filter_units=remove_types=6 -map_metadata -1 -fflags +bitexact -movflags +faststart -an $mp4
    if ($LASTEXITCODE -ne 0) { throw 'ffmpeg could not write the MP4.' }
    & $FFmpeg -hide_banner -loglevel error -y -framerate $fps -i $in -vf "$crop,tpad=stop_mode=clone:stop_duration=$hold,fps=12,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" -loop 0 $gif
    if ($LASTEXITCODE -ne 0) { throw 'ffmpeg could not write the GIF.' }
    $last = @(Get-ChildItem -LiteralPath $framesFull -Filter '07-replay-*.png' | Sort-Object Name)[-1].FullName
    # F-34: a JPEG poster (the PNG was the largest first-view byte).
    & $FFmpeg -hide_banner -loglevel error -y -i $last -vf "$crop,scale=960:-2:flags=lanczos" -frames:v 1 -q:v 5 $poster
    if ($LASTEXITCODE -ne 0) { throw 'ffmpeg could not write the poster.' }
    $outs = @($mp4, $gif, $poster)
}
if ($OgFrame) {
    $og = Join-Path $Output 'og-overview.png'
    # The score card, scaled to the full width, under a 100 px band that holds the product name and, at the right, the label in the
    # site's "Simulated" colours (warn background, warn text). The label covers nothing of the window, and no status bar or info bar (they
    # show a local folder) is in the crop.
    $font = $OgFont.Replace([string][char]92, '/').Replace(':', '\:')
    $title = "drawtext=fontfile='{0}':text='MSPKI Health Check':fontsize=34:fontcolor=0xF3F3F3:x=40:y=(100-th)/2" -f $font
    $label = "drawtext=fontfile='{0}':text='{1}':fontsize=30:fontcolor=0x7A4F00:box=1:boxcolor=0xFFF8E6:boxborderw=14:x=w-tw-44:y=(100-th)/2" -f $font, $OgLabel
    & $FFmpeg -hide_banner -loglevel error -y -i (Resolve-Path -LiteralPath $OgFrame).Path -vf ('crop={0},scale=1200:530:flags=lanczos,pad=1200:630:0:100:color=0x202020,{1},{2}' -f $OgCrop, $title, $label) -frames:v 1 -pred mixed $og
    if ($LASTEXITCODE -ne 0) { throw 'ffmpeg could not write the link-preview image.' }
    $outs += $og
}
foreach ($f in $outs) { '{0} {1:n0} KB' -f (Split-Path -Leaf $f), ((Get-Item -LiteralPath $f).Length / 1KB) }
