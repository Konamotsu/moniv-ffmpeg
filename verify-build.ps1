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
    encoders = @('libx264', 'png', 'rawvideo', 'wrapped_avframe')
    decoders = @('h264', 'libvpx-vp9', 'vp9')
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
Write-Output 'PASS: pinned FFmpeg version, codec allowlists, file/pipe-only protocols, Windows system DLL imports.'
