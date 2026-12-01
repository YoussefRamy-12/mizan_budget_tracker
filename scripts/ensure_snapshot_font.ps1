$ErrorActionPreference = 'Stop'

$fontDirectory = 'test/ui_snapshots/fonts'
$fontPath = Join-Path $fontDirectory 'IBMPlexSans-Regular.ttf'
New-Item -ItemType Directory -Force -Path $fontDirectory | Out-Null

if (-not (Test-Path $fontPath)) {
    $fontUrl = 'https://raw.githubusercontent.com/IBM/plex/master/packages/plex-sans/fonts/complete/ttf/IBMPlexSans-Regular.ttf'
    Write-Host 'Downloading IBM Plex Sans Regular for realistic UI snapshot metrics...' -ForegroundColor Cyan
    Invoke-WebRequest -Uri $fontUrl -OutFile $fontPath
}

if ((Get-Item $fontPath).Length -lt 50000) {
    throw "Snapshot font download appears incomplete: $fontPath"
}

Write-Host "Snapshot font ready: $fontPath" -ForegroundColor Green
