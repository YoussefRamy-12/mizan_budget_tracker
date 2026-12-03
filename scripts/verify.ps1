$ErrorActionPreference = 'Stop'

$steps = @(
    @{ Name = 'flutter pub get'; File = 'flutter'; Args = @('pub', 'get') },
    @{ Name = 'dart format --set-exit-if-changed --output=none lib test'; File = 'dart'; Args = @('format', '--set-exit-if-changed', '--output=none', 'lib', 'test') },
    @{ Name = 'flutter analyze'; File = 'flutter'; Args = @('analyze') },
    @{ Name = 'Prepare UI snapshot font'; File = 'pwsh'; Args = @('-File', './scripts/ensure_snapshot_font.ps1') },
    @{ Name = 'flutter test (excluding tagged UI snapshots)'; File = 'flutter'; Args = @('test', '--exclude-tags=ui-snapshot') },
    @{ Name = 'flutter test UI snapshot regression suite'; File = 'flutter'; Args = @('test', 'test/ui_snapshots/ui_snapshot_test.dart', '--tags=ui-snapshot', '--update-goldens', '--reporter', 'expanded') },
    @{ Name = 'flutter build web --release --base-href /'; File = 'flutter'; Args = @('build', 'web', '--release', '--base-href', '/') },
    @{ Name = 'gzip web transfer-size report'; File = 'pwsh'; Args = @('-File', './scripts/measure_web_size.ps1', '-BuildDirectory', 'build/web', '-SummaryTitle', 'Pull request web transfer sizes') }
)

$results = @()
foreach ($step in $steps) {
    Write-Host ""
    Write-Host "RUN  $($step.Name)" -ForegroundColor Cyan
    try {
        $arguments = $step.Args
        & $step.File @arguments
        if ($LASTEXITCODE -ne 0) {
            throw "Command exited with code $LASTEXITCODE"
        }
        $results += "[PASS] $($step.Name)"
        Write-Host "[PASS] $($step.Name)" -ForegroundColor Green
    }
    catch {
        $results += "[FAIL] $($step.Name): $($_.Exception.Message)"
        Write-Host "[FAIL] $($step.Name): $($_.Exception.Message)" -ForegroundColor Red
        break
    }
}

Write-Host ""
Write-Host "========== VERIFY SUMMARY ==========" -ForegroundColor Cyan
$results | ForEach-Object { Write-Host $_ }
if ($results.Count -lt $steps.Count) {
    Write-Host "[FAIL] Verification stopped at the first failing step." -ForegroundColor Red
    exit 1
}
Write-Host "[PASS] All verification steps completed." -ForegroundColor Green
exit 0
