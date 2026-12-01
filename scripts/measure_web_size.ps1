param(
    [string]$BuildDirectory = 'build/web',
    [string]$SummaryTitle = 'Web transfer-size report'
)

$ErrorActionPreference = 'Stop'

function Get-GzipSize([string]$Path) {
    $inputStream = [System.IO.File]::OpenRead($Path)
    $outputStream = [System.IO.MemoryStream]::new()
    try {
        $gzipStream = [System.IO.Compression.GZipStream]::new(
            $outputStream,
            [System.IO.Compression.CompressionLevel]::Optimal,
            $true
        )
        try {
            $inputStream.CopyTo($gzipStream)
        }
        finally {
            $gzipStream.Dispose()
        }
        return [long]$outputStream.Length
    }
    finally {
        $inputStream.Dispose()
        $outputStream.Dispose()
    }
}

function Format-Bytes([long]$Bytes) {
    if ($Bytes -ge 1GB) { return '{0:N2} GiB' -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return '{0:N2} MiB' -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return '{0:N2} KiB' -f ($Bytes / 1KB) }
    return "$Bytes B"
}

if (-not (Test-Path $BuildDirectory)) {
    throw "Web build directory not found: $BuildDirectory"
}

$jsPath = Join-Path $BuildDirectory 'main.dart.js'
if (-not (Test-Path $jsPath)) {
    throw "Compiled JavaScript bundle not found: $jsPath"
}

$wasm = Get-ChildItem -Path $BuildDirectory -Filter 'canvaskit.wasm' -File -Recurse |
    Select-Object -First 1
if (-not $wasm) {
    throw "CanvasKit wasm was not found under $BuildDirectory"
}

$directoryBytes = [long]((
    Get-ChildItem -Path $BuildDirectory -File -Recurse |
        Measure-Object -Property Length -Sum
).Sum)
$jsBytes = (Get-Item $jsPath).Length
$jsGzip = Get-GzipSize $jsPath
$wasmBytes = $wasm.Length
$wasmGzip = Get-GzipSize $wasm.FullName
$wasmRelativePath = $wasm.FullName.Substring((Resolve-Path $BuildDirectory).Path.Length).TrimStart([char[]]@('/', '\'))

$rows = @(
    [pscustomobject]@{ Asset = 'build/web directory'; RawBytes = $directoryBytes; GzipBytes = $null },
    [pscustomobject]@{ Asset = 'main.dart.js'; RawBytes = $jsBytes; GzipBytes = $jsGzip },
    [pscustomobject]@{ Asset = "CanvasKit wasm ($wasmRelativePath)"; RawBytes = $wasmBytes; GzipBytes = $wasmGzip }
)

Write-Host ''
Write-Host $SummaryTitle -ForegroundColor Cyan
$rows | ForEach-Object {
    $gzip = if ($null -eq $_.GzipBytes) { '—' } else { "$(Format-Bytes $_.GzipBytes) ($($_.GzipBytes) bytes)" }
    Write-Host ("{0,-38} raw {1} ({2} bytes); gzip {3}" -f $_.Asset, (Format-Bytes $_.RawBytes), $_.RawBytes, $gzip)
}

if ($env:GITHUB_STEP_SUMMARY) {
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value ""
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value "### $SummaryTitle"
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value '| Asset | Raw size | Gzip size |'
    Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value '|---|---:|---:|'
    foreach ($row in $rows) {
        $gzipText = if ($null -eq $row.GzipBytes) { '—' } else { "$(Format-Bytes $row.GzipBytes) ($($row.GzipBytes) bytes)" }
        Add-Content -Path $env:GITHUB_STEP_SUMMARY -Value "| $($row.Asset) | $(Format-Bytes $row.RawBytes) ($($row.RawBytes) bytes) | $gzipText |"
    }
}
