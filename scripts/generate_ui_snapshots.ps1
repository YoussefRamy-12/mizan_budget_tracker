param([switch]$Verify)
$ErrorActionPreference = 'Stop'

& ./scripts/ensure_snapshot_font.ps1
if ($LASTEXITCODE -ne 0) { throw "Snapshot font preparation failed with exit code $LASTEXITCODE" }

$arguments = @('test', 'test/ui_snapshots/ui_snapshot_test.dart', '--tags=ui-snapshot', '--reporter', 'expanded')
if (-not $Verify) { $arguments += '--update-goldens' }

Write-Host 'Running Mizan UI snapshot and accessibility audit...' -ForegroundColor Cyan
& flutter @arguments
if ($LASTEXITCODE -ne 0) { throw "UI snapshot test failed with exit code $LASTEXITCODE" }

Write-Host 'Building dark/light contact sheets...' -ForegroundColor Cyan
& ./scripts/make_contact_sheet.ps1
if ($LASTEXITCODE -ne 0) { throw "Contact-sheet generation failed with exit code $LASTEXITCODE" }
Write-Host 'UI snapshot reports, PNG baselines, summary, and contact sheets are ready.' -ForegroundColor Green
