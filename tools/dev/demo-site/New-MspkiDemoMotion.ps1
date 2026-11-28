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
    [string]$OgCrop = '1064:558:258:286',
    [double]$HoldSeconds = 2.5
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path (Split-Path (Split-Path $MyInvocation.MyCommand.Path)))
if (-not $Output) { $Output = Join-Path $repo 'site\assets\media' }
if (-not $FFmpeg) {
    $FFmpeg = @(Get-Command ffmpeg -ErrorAction SilentlyContinue | ForEach-Object { $_.Source }) + @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Gyan.FFmpeg*\*\bin\ffmpeg.exe" -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) | Select-Object -First 1
}
if (-not $FFmpeg -or -not (Test-Path -LiteralPath $FFmpeg)) { throw 'ffmpeg was not found: install it for this user or pass -FFmpeg.' }
$framesFull = (Resolve-Path -LiteralPath $Frames).Path
if (@(Get-ChildItem -LiteralPath $framesFull -Filter '07-replay-*.png').Count -lt 2) { throw 'No replay frames (07-replay-NNNN.png) in that folder.' }
[void](New-Item -ItemType Directory -Path $Output -Force)
$fps = [math]::Round(1000.0 / $StepMs, 3).ToString([Globalization.CultureInfo]::InvariantCulture)
$hold = $HoldSeconds.ToString([Globalization.CultureInfo]::InvariantCulture)
$in = Join-Path $framesFull '07-replay-%04d.png'
if ($Crop -notmatch '^\d+:\d+:\d+:\d+$' -or $OgCrop -notmatch '^\d+:\d+:\d+:\d+$') { throw 'A crop is w:h:x:y in pixels.' }
$crop = 'crop=' + $Crop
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
if ($OgFrame) {
    $og = Join-Path $Output 'og-overview.png'
    & $FFmpeg -hide_banner -loglevel error -y -i (Resolve-Path -LiteralPath $OgFrame).Path -vf ('crop={0},scale=1200:630:flags=lanczos' -f $OgCrop) -frames:v 1 -pred mixed $og
    if ($LASTEXITCODE -ne 0) { throw 'ffmpeg could not write the link-preview image.' }
    $outs += $og
}
foreach ($f in $outs) { '{0} {1:n0} KB' -f (Split-Path -Leaf $f), ((Get-Item -LiteralPath $f).Length / 1KB) }
