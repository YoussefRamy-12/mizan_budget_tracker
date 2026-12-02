# UI snapshot and accessibility audit

This suite is intentionally separate from the normal fast test run. It is tooling only: it does not change application behavior, persistence, domain logic, or existing tests.

## Regenerate

From the repository root on Windows with Flutter stable and PowerShell 7 installed. The generator verifies the four committed IBM Plex Sans TTF assets under `assets/fonts/`. The snapshot harness loads the real Regular font and the bundled Material icon font; it does not download substitute fonts:

```powershell
./scripts/generate_ui_snapshots.ps1
```

By default the script regenerates the golden baselines. After the first baseline is created, run `./scripts/generate_ui_snapshots.ps1 -Verify` to verify snapshots without changing them.

The test writes one text audit per scenario to this directory and golden PNGs to `png/`. These are generated local artifacts and are intentionally ignored by Git. CI regenerates `SUMMARY.md` from the checked-out PR head and publishes it with the per-viewport reports as an artifact; regenerated content is not committed. The checked-in `SUMMARY.md` is a historical reference and is not authoritative for a current PR. Its generated header records the full commit SHA, generation date, IBM Plex Sans load status, and Material icon font load status. Run the same test with `--update-goldens` when intentionally accepting visual baseline changes:

```powershell
flutter test test/ui_snapshots/ui_snapshot_test.dart --tags=ui-snapshot --update-goldens --reporter expanded
```

The contact-sheet script groups PNGs by the final `_dark` / `_light` filename token and creates JPEGs at approximately 1600 px wide with quality 80. Generated PNGs, reports, contact sheets and font copies are not committed.

## Coverage matrix

The required viewports are:

| Configuration | Logical size | Brightness | Text scale |
|---|---:|---|---:|
| phone_dark | 375 × 812 | Dark | 1.0 |
| phone_light | 375 × 812 | Light | 1.0 |
| phone_200_text_dark | 375 × 812 | Dark | 2.0 |
| phone_200_text_light | 375 × 812 | Light | 2.0 |
| tablet_dark | 820 × 1180 | Dark | 1.0 |
| desktop_dark | 1280 × 800 | Dark | 1.0 |

Required scenarios: all seven setup wizard steps; empty and populated dashboard; add-transaction dialog; empty and populated transactions; budgets; empty and populated analytics; backup/restore dialog; about dialog; profile/appearance menu.

## Audit report format

Each generated `.txt` report records visible text in widget traversal order, the semantics tree, actionable semantics target sizes (with a 48 × 48 minimum-target flag), decorative icon glyphs in a separate non-control section, theme key colors and WCAG contrast calculations using painted `BoxDecoration`, `Material`, `ColoredBox`, and `Ink` backgrounds, captured Flutter layout exceptions, and a six-level widget outline. Phase 3A acceptance assertions fail the test for any AA contrast failure, overflow, actionable target below 48 × 48, or unlabeled interactive button. The summary deduplicates findings by screen and control/color/overflow signature across viewport configurations.

Contrast checks resolve the nearest painted background layers, compositing translucent fills and checking each gradient stop. A regression test covers a known-good decorated fill and a known-bad dark surface. The 4.5:1 normal-text and 3:1 large-text thresholds remain unchanged.

## Notes

- Golden PNGs are rasterized to 375 pixels wide while retaining the requested logical viewport and aspect ratio, including tablet and desktop captures.
- Reports describe the actual rendered widget tree; they should not be hand-edited to claim a clean audit.
- CI prepares the committed fonts, runs the snapshot suite as a required step, and uploads `SUMMARY.md`, per-viewport reports, and PNGs. No generated snapshot outputs are committed.
- The dashboard report also records the 375 px header row and measured bounds of its title, month selector, navigation icons and profile menu. This is diagnostic only; it does not change the layout.

The repository verification script and CI remain authoritative for standard formatting, analysis, unit/widget tests, and web build checks. CI uploads generated reports and PNGs as an artifact but does not commit them.
