param([Parameter(Mandatory=$true)][string]$MsysRoot)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$licenses = Join-Path $root 'licenses'
New-Item -ItemType Directory -Path $licenses -Force | Out-Null
$files = [ordered]@{
    'FFmpeg-COPYING.GPLv3' = 'work/src/ffmpeg/COPYING.GPLv3'
    'FFmpeg-COPYING.GPLv2' = 'work/src/ffmpeg/COPYING.GPLv2'
    'FFmpeg-COPYING.LGPLv2.1' = 'work/src/ffmpeg/COPYING.LGPLv2.1'
    'FFmpeg-COPYING.LGPLv3' = 'work/src/ffmpeg/COPYING.LGPLv3'
    'FFmpeg-LICENSE' = 'work/src/ffmpeg/LICENSE.md'
    'x264-COPYING' = 'work/src/x264/COPYING'
    'libvpx-LICENSE' = 'work/src/libvpx/LICENSE'
    'libvpx-PATENTS' = 'work/src/libvpx/PATENTS'
    'zlib-LICENSE' = 'work/src/zlib/LICENSE'
}
foreach ($item in $files.GetEnumerator()) {
    Copy-Item -LiteralPath (Join-Path $root $item.Value) -Destination (Join-Path $licenses $item.Key)
}
foreach ($package in @('crt', 'headers', 'libgcc', 'winpthreads', 'libwinpthread')) {
    $source = Join-Path $MsysRoot "ucrt64/share/licenses/$package"
    if (-not (Test-Path -LiteralPath $source)) { throw "Missing runtime license: $package" }
    foreach ($file in Get-ChildItem -LiteralPath $source -File -Recurse) {
        $suffix = $file.FullName.Substring($source.Length).TrimStart('\', '/').Replace('\', '-')
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $licenses "runtime-$package-$suffix")
    }
}
$parts = foreach ($file in Get-ChildItem -LiteralPath $licenses -File | Sort-Object Name) {
    "===== $($file.Name) =====`n`n" + (Get-Content -LiteralPath $file.FullName -Raw)
}
[IO.File]::WriteAllText((Join-Path $root 'THIRD-PARTY-LICENSES.txt'), ($parts -join "`n`n"), [Text.UTF8Encoding]::new($false))
