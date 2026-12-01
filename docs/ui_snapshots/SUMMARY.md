# UI snapshot audit summary

Generated from 90 viewport reports.
Findings are deduplicated across viewport/theme configurations.
Tap-target scoring includes real actionable semantics nodes only; decorative icon glyphs are listed separately in each report.

## Unique findings by screen

| Screen | Small actionable controls | Decorative glyphs (not controls) | WCAG AA color pairs | Layout signatures |
|---|---:|---:|---:|---:|
| about | 0 | 2 | 0 | 0 |
| add transaction | 1 | 5 | 1 | 1 |
| analytics | 8 | 19 | 8 | 2 |
| backup | 1 | 4 | 3 | 1 |
| budgets | 8 | 17 | 7 | 2 |
| dashboard | 8 | 24 | 8 | 6 |
| profile menu | 0 | 1 | 0 | 0 |
| setup wizard | 7 | 10 | 1 | 0 |
| transactions | 12 | 19 | 7 | 2 |

## Small real controls (unique labels/roles)

### add transaction
- Change date (button)

### analytics
- (no label) (button)
- Analysis (node)
- Back up now (button)
- Backup & Restore (button)
- Backup & Restore (node)
- Budgets (node)
- Overview (node)
- Transactions (node)

### backup
- Copy JSON (button)

### budgets
- (no label) (button)
- Analysis (node)
- Back up now (button)
- Backup & Restore (button)
- Backup & Restore (node)
- Budgets (node)
- Overview (node)
- Transactions (node)

### dashboard
- (no label) (button)
- Analysis (node)
- Back up now (button)
- Backup & Restore (button)
- Backup & Restore (node)
- Budgets (node)
- Overview (node)
- Transactions (node)

### setup wizard
- (no label) (node)
- Back (button)
- Bucket name (text field)
- Continue (button)
- Finish setup (button)
- Import plan JSON (button)
- Saving bucket (node)

### transactions
- (no label) (button)
- + EGP 25,000 (node)
- All (button)
- Analysis (node)
- Back up now (button)
- Backup & Restore (button)
- Backup & Restore (node)
- Budgets (node)
- Expenses (button)
- Income (button)
- Overview (node)
- Transactions (node)


## WCAG AA contrast failures (unique foreground/background pairs)

### add transaction
- #FFFFFF on #7967F8

### analytics
- #45C7A5 on #F1F2FA
- #7967F8 on #101322
- #7967F8 on #474459
- #7967F8 on #E5DFF9
- #FF7C85 on #474459
- #FF7C85 on #E5DFF9
- #FF7C85 on #F1F2FA
- #FFFFFF on #7967F8

### backup
- #7967F8 on #2A292F
- #7967F8 on #EBE6EF
- #FFFFFF on #7967F8

### budgets
- #7967F8 on #101322
- #7967F8 on #474459
- #7967F8 on #E5DFF9
- #7967F8 on #F1F2FA
- #FF7C85 on #474459
- #FF7C85 on #E5DFF9
- #FFFFFF on #7967F8

### dashboard
- #45C7A5 on #F1F2FA
- #7967F8 on #101322
- #7967F8 on #474459
- #7967F8 on #E5DFF9
- #7967F8 on #F1F2FA
- #FF7C85 on #474459
- #FF7C85 on #E5DFF9
- #FFFFFF on #7967F8

### setup wizard
- #45C7A5 on #F8F9FF

### transactions
- #45C7A5 on #F1F2FA
- #7967F8 on #101322
- #7967F8 on #474459
- #7967F8 on #E5DFF9
- #FF7C85 on #474459
- #FF7C85 on #E5DFF9
- #FFFFFF on #7967F8


## Layout overflow signatures (deduplicated)

### add transaction
- [FLAG] A RenderFlex overflowed by # pixels on the right.

### analytics
- [FLAG] A RenderFlex overflowed by # pixels on the bottom.
- [FLAG] A RenderFlex overflowed by # pixels on the right.

### backup
- [FLAG] A RenderFlex overflowed by # pixels on the right.

### budgets
- [FLAG] A RenderFlex overflowed by # pixels on the bottom.
- [FLAG] A RenderFlex overflowed by # pixels on the right.

### dashboard
- Dashboard header child overflow: backup IconButton
- Dashboard header child overflow: month selector Text
- Dashboard header child overflow: next month IconButton
- Dashboard header child overflow: profile PopupMenuButton
- [FLAG] A RenderFlex overflowed by # pixels on the bottom.
- [FLAG] A RenderFlex overflowed by # pixels on the right.

### transactions
- [FLAG] A RenderFlex overflowed by # pixels on the bottom.
- [FLAG] A RenderFlex overflowed by # pixels on the right.

