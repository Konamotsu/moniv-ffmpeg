$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$lock = Get-Content -LiteralPath (Join-Path $root 'sources.lock.json') -Raw | ConvertFrom-Json
New-Item -ItemType Directory -Path (Join-Path $root 'sources') -Force | Out-Null
foreach ($source in $lock.sources) {
    $archive = Join-Path $root ('sources/' + $source.archive)
    if (-not (Test-Path -LiteralPath $archive)) {
        Invoke-WebRequest -Uri $source.url -OutFile $archive
    }
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $source.sha256) {
        throw "Source checksum mismatch: $($source.name)"
    }
    $destination = Join-Path $root ('work/src/' + $source.name)
    if (Test-Path -LiteralPath $destination) { throw "Use a fresh work directory: $destination" }
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    & tar.exe -xf $archive --strip-components=1 -C $destination
    if ($LASTEXITCODE -ne 0) { throw "Source extraction failed: $($source.name)" }
}
