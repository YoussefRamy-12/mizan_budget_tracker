$ErrorActionPreference = 'Stop'

$fontFiles = @(
    'assets/fonts/IBMPlexSans-Regular.ttf',
    'assets/fonts/IBMPlexSans-Medium.ttf',
    'assets/fonts/IBMPlexSans-SemiBold.ttf',
    'assets/fonts/IBMPlexSans-Bold.ttf'
)

foreach ($fontPath in $fontFiles) {
    if (-not (Test-Path $fontPath)) {
        throw "Required IBM Plex Sans font is missing: $fontPath"
    }
    if ((Get-Item $fontPath).Length -lt 50000) {
        throw "IBM Plex Sans font appears incomplete: $fontPath"
    }
}

Write-Host 'All four IBM Plex Sans font files are ready for theme and snapshot tests.' -ForegroundColor Green
