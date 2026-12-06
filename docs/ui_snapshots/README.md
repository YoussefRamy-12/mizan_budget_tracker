# UI snapshot and accessibility audit

This suite is intentionally separate from the normal fast test run. It is tooling only: it does not change application behavior, persistence, domain logic, or existing tests.

## Regenerate

From the repository root on Windows with Flutter stable and PowerShell 7 installed. The generator downloads IBM Plex Sans Regular (OFL-1.1) into an ignored local folder before running; it is used only by the snapshot harness and does not change the app theme or production assets:

```powershell
./scripts/generate_ui_snapshots.ps1
```

By default the script regenerates the golden baselines. After the first baseline is created, run `./scripts/generate_ui_snapshots.ps1 -Verify` to verify snapshots without changing them.

The test writes one text audit per scenario to this directory and golden PNGs to `png/`. These are generated local artifacts and are intentionally ignored by Git; only this README and the curated `SUMMARY.md` are tracked. Run the same test with `--update-goldens` when intentionally accepting visual baseline changes:

```powershell
flutter test test/ui_snapshots/ui_snapshot_test.dart --tags=ui-snapshot --update-goldens --reporter expanded
```

The contact-sheet script groups PNGs by the final `_dark` / `_light` filename token and creates JPEGs at approximately 1600 px wide with quality 80. Generated PNGs, reports, contact sheets and the downloaded font are not committed.

## Coverage matrix

The required viewports are:

| Configuration | Logical size | Brightness | Text scale |
|---|---:|---|---:|
| phone_dark | 375 × 812 | Dark | 1.0 |
| phone_light | 375 × 812 | Light | 1.0 |
| phone_200_text_dark | 375 × 812 | Dark | 2.0 |
| tablet_dark | 820 × 1180 | Dark | 1.0 |
| desktop_dark | 1280 × 800 | Dark | 1.0 |

Required scenarios: all seven setup wizard steps; empty and populated dashboard; add-transaction dialog; empty and populated transactions; budgets; empty and populated analytics; backup/restore dialog; about dialog; profile/appearance menu.

The dashboard and Monthly budgets also have populated Needs / Wants / Savings fixtures with category spending examples for on-track, watch, over-pace, exceeded, and zero-limit cases, plus a recurring bill. Snapshot fixtures use a fixed local clock of 2026-03-15 10:00; the shared application clock provider still defaults to the real system clock. The audit report's dashboard month diagnostic uses the same fixture date. The current `main` branch does not contain a Plan health chip, so no chip-specific snapshot is added without an out-of-scope UI change.

## Audit report format

Each generated `.txt` report records visible text in widget traversal order, the semantics tree, actionable semantics target sizes (with a 48 × 48 minimum-target flag), decorative icon glyphs in a separate non-control section, theme key colors and WCAG contrast calculations, captured Flutter layout exceptions, and a six-level widget outline. The summary deduplicates findings by screen and control/color/overflow signature across viewport configurations.

Contrast values in this tooling report are computed from the theme's declared foreground/background pairs. They are a useful baseline, not a pixel-by-pixel compositing analysis of translucent glass surfaces. The 4.5:1 normal-text and 3:1 large-text thresholds are reported separately.

## Notes

- Golden PNGs are rasterized to 375 pixels wide while retaining the requested logical viewport and aspect ratio, including tablet and desktop captures.
- Reports describe the actual rendered widget tree; they should not be hand-edited to claim a clean audit.
- CI regenerates and commits only the deduplicated `SUMMARY.md`; the per-viewport reports and PNGs remain in the downloadable CI artifact.
- The dashboard report also records the 375 px header row and measured bounds of its title, month selector, navigation icons and profile menu. This is diagnostic only; it does not change the layout.

The repository verification script and CI remain authoritative for standard formatting, analysis, unit/widget tests, and web build checks. CI uploads generated reports and PNGs as an artifact but does not commit them.
