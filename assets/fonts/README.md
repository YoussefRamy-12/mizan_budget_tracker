# Mizan typography assets

Selected family: IBM Plex Sans.

Planned bundled weights: Regular 400, Medium 500, SemiBold 600 and Bold 700.
Only the Latin font files will be bundled while the product is English-only.
IBM Plex Sans Arabic is intentionally deferred until RTL is enabled.

The IBM Plex typeface is licensed under the SIL Open Font License 1.1.
See LICENSE.txt. The license permits embedding and redistribution with the
application when the copyright notice and license are included.

The font binaries are not included in this commit because the connected
repository editing path cannot transfer binary font files. Do not add a
runtime font URL or declare missing asset paths in pubspec.yaml. Add the four
static Latin font files and register them in pubspec.yaml before enabling the
family in AppTheme.
