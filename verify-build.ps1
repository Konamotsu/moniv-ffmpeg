$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$ffmpeg = Join-Path $root 'work/bin/ffmpeg.exe'
$lock = Get-Content -LiteralPath (Join-Path $root 'sources.lock.json') -Raw | ConvertFrom-Json
$ffmpegSource = $lock.sources | Where-Object { $_.name -eq 'ffmpeg' }
$versionOutput = & $ffmpeg -hide_banner -version 2>&1
if ($LASTEXITCODE -ne 0) { throw 'Cannot read FFmpeg version' }
if ($versionOutput[0] -notlike "ffmpeg version $($ffmpegSource.version)-moniv-*") {
    throw "FFmpeg binary does not match the pinned source version: $($versionOutput[0])"
}
$expected = @{
    encoders = @('libx264', 'ffv1', 'rawvideo')
    decoders = @('h264', 'ffv1', 'rawvideo')
}
foreach ($kind in $expected.Keys) {
    $text = & $ffmpeg -hide_banner "-$kind" 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Cannot enumerate $kind" }
    $actual = @($text | ForEach-Object {
        if ($_ -match '^\s*[VAS][A-Z.]{5}\s+(\S+)\s' -and $Matches[1] -ne '=') { $Matches[1] }
    })
    $difference = Compare-Object ($expected[$kind] | Sort-Object) ($actual | Sort-Object)
    if ($difference) { throw "Unexpected ${kind}: $($actual -join ', ')" }
}
$formats = @{
    demuxers = @('matroska,webm', 'mov,mp4,m4a,3gp,3g2,mj2', 'rawvideo')
    muxers = @('matroska', 'mov', 'mp4', 'rawvideo')
}
foreach ($kind in $formats.Keys) {
    $text = & $ffmpeg -hide_banner "-$kind" 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Cannot enumerate $kind" }
    $actual = @($text | ForEach-Object {
        if ($_ -match '^\s*[DE]\s+(\S+)\s' -and $Matches[1] -ne '=') { $Matches[1] }
    })
    if (Compare-Object ($formats[$kind] | Sort-Object) ($actual | Sort-Object)) {
        throw "Unexpected ${kind}: $($actual -join ', ')"
    }
}
$filters = & $ffmpeg -hide_banner -filters 2>&1
if ($LASTEXITCODE -ne 0) { throw 'Cannot enumerate filters' }
foreach ($filter in @('format', 'split', 'alphaextract', 'scale', 'hstack')) {
    if (-not ($filters -match "\s$filter\s")) { throw "Missing filter: $filter" }
}
$protocols = & $ffmpeg -hide_banner -protocols 2>&1
if ($LASTEXITCODE -ne 0) { throw 'Cannot enumerate protocols' }
$actualProtocols = @($protocols | Where-Object { $_ -match '^  \S+$' } | ForEach-Object { $_.Trim() } | Sort-Object -Unique)
if (Compare-Object @('file', 'pipe') $actualProtocols) { throw "Unexpected protocols: $actualProtocols" }
foreach ($tool in @('ffmpeg', 'ffprobe')) {
    $imports = @(Get-Content -LiteralPath (Join-Path $root "work/logs/$tool-imports.txt"))
    if ($imports.Count -eq 0) { throw "Missing import report: $tool" }
    foreach ($dll in $imports) {
        if ($dll -notmatch '^(KERNEL32|ADVAPI32|USER32|SHELL32|OLE32|MSVCRT|UCRTBASE|BCRYPT)\.dll$' -and
            $dll -notmatch '^api-ms-win-[a-z0-9-]+\.dll$') { throw "Review non-allowlisted DLL: $dll" }
    }
}
$probe = Join-Path $root 'work/bin/ffprobe.exe'
$sample = Join-Path $root 'work/check'
New-Item -ItemType Directory -Path $sample -Force | Out-Null
$pixels = [byte[]]::new(64*64*4)
for ($i = 0; $i -lt 64*64; $i++) {
    $pixels[4*$i] = 220
    if ($i % 64 -ge 32) { $pixels[4*$i+3] = 255 }
}
[IO.File]::WriteAllBytes("$sample/frame.rgba", $pixels)
& $ffmpeg -v error -nostdin -y -f rawvideo -pixel_format rgba -video_size 64x64 -i "$sample/frame.rgba" -c:v ffv1 -level 3 -pix_fmt bgra "$sample/master.mkv"
if ($LASTEXITCODE -ne 0) { throw 'FFV1 encode failed' }
& $ffmpeg -v error -nostdin -y -i "$sample/master.mkv" -filter_complex '[0:v]scale=32:32,format=rgba,split=2[rgb][a];[rgb]format=yuv420p[color];[a]alphaextract,format=yuv420p[mask];[color][mask]hstack=inputs=2[packed]' -map '[packed]' -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$sample/test.mp4"
if ($LASTEXITCODE -ne 0) { throw 'Packed H.264 encode failed' }
$stream = & $probe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$sample/test.mp4"
if ($LASTEXITCODE -ne 0 -or $stream -ne 'h264,64,32') { throw "Unexpected stream: $stream" }
& $ffmpeg -v error -nostdin -y -i "$sample/test.mp4" -f rawvideo -pix_fmt rgba "$sample/decoded.rgba"
if ($LASTEXITCODE -ne 0) { throw 'H.264 decode failed' }
$decoded = [IO.File]::ReadAllBytes("$sample/decoded.rgba")
if ($decoded.Length -ne 64*32*4 -or $decoded[4*40] -gt 20 -or $decoded[4*56] -lt 235) {
    throw 'Unexpected alpha panel'
}
Write-Output 'PASS: pinned version, codecs, formats, filters, file/pipe-only protocols, Windows system DLL imports, alpha round trip.'
