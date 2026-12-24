$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$lock = Get-Content -LiteralPath (Join-Path $root 'sources.lock.json') -Raw | ConvertFrom-Json
$id = $lock.buildId
& (Join-Path $root 'verify-build.ps1')
$dist = Join-Path $root 'dist'
$zip = Join-Path $dist "$id.zip"
$sourceArchive = Join-Path $dist "$id-sources.tar.xz"
foreach ($archive in @($zip, $sourceArchive)) {
    if (Test-Path -LiteralPath $archive) { throw "Release archive already exists; do not overwrite published builds: $archive" }
}
$package = Join-Path $root "work/package/$id"
$sourcePackage = Join-Path $root "work/source-package/$id-sources"
foreach ($path in @($dist, "$package/bin", "$package/build-info", "$sourcePackage/sources", "$sourcePackage/build-info")) {
    New-Item -ItemType Directory -Path $path -Force | Out-Null
}
foreach ($source in $lock.sources) {
    $path = Join-Path $root ('sources/' + $source.archive)
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $source.sha256) {
        throw "Source checksum mismatch: $($source.name)"
    }
    Copy-Item -LiteralPath $path -Destination "$sourcePackage/sources"
}
foreach ($executable in @('ffmpeg.exe','ffprobe.exe')) {
    Copy-Item -LiteralPath "$root/work/bin/$executable" -Destination "$package/bin"
}
foreach ($file in @('README.md', 'sources.lock.json', 'THIRD-PARTY-LICENSES.txt')) {
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $package
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $sourcePackage
}
foreach ($file in @('build.sh', 'prepare-sources.ps1', 'collect-licenses.ps1', 'verify-build.ps1', 'package.ps1', '.gitattributes')) {
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $sourcePackage
}
Copy-Item -LiteralPath "$root/licenses/FFmpeg-COPYING.GPLv3" -Destination "$package/COPYING.GPLv3"
Copy-Item -LiteralPath "$root/licenses/FFmpeg-COPYING.GPLv3" -Destination "$sourcePackage/COPYING.GPLv3"
Copy-Item -LiteralPath "$root/licenses" -Destination $sourcePackage -Recurse -Force
$notice = @"
MoniV FFmpeg $id
FFmpeg is distributed as a separate command-line program under GPL-3.0-or-later.
Corresponding Source (including dependency sources and build scripts):
https://github.com/Konamotsu/moniv-ffmpeg/releases/tag/$id
https://github.com/Konamotsu/moniv-ffmpeg/releases/download/$id/$id-sources.tar.xz
Copyright and component licenses: THIRD-PARTY-LICENSES.txt
GNU GPL version 3: COPYING.GPLv3
This software is provided without warranty.
"@
[IO.File]::WriteAllText("$package/NOTICE.txt", $notice, [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath "$package/NOTICE.txt" -Destination $sourcePackage
# Preserve configuration and versions; omit the noisy build transcript and local diagnostics.
foreach ($file in Get-ChildItem -LiteralPath "$root/work/logs" -File | Where-Object { $_.Name -ne 'build.log' -and $_.Name -ne 'config.log' }) {
    $text = Get-Content -LiteralPath $file.FullName -Raw
    $normalizedRoot = $root.Replace('\', '/')
    $msysRoot = '/' + $normalizedRoot.Substring(0, 1).ToLowerInvariant() + $normalizedRoot.Substring(2)
    $text = $text.Replace($normalizedRoot, '/build/moniv-ffmpeg').Replace($root, '/build/moniv-ffmpeg')
    $text = $text.Replace($msysRoot, '/build/moniv-ffmpeg')
    foreach ($destination in @($package, $sourcePackage)) {
        [IO.File]::WriteAllText("$destination/build-info/$($file.Name)", $text, [Text.UTF8Encoding]::new($false))
    }
}
Compress-Archive -LiteralPath $package -DestinationPath $zip -CompressionLevel Optimal
& tar.exe -cJf $sourceArchive -C "$root/work/source-package" "$id-sources"
if ($LASTEXITCODE -ne 0) { throw 'Source packaging failed' }
Copy-Item -LiteralPath "$package/COPYING.GPLv3" -Destination $dist
$hashes = foreach ($file in Get-ChildItem -LiteralPath $dist -File | Where-Object { $_.Name -ne 'SHA256SUMS' } | Sort-Object Name) {
    (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $file.Name
}
[IO.File]::WriteAllText("$dist/SHA256SUMS", ($hashes -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
Get-ChildItem -LiteralPath $dist -File | Select-Object Name, Length
