# Paste-to-Parse message rules

Paste-to-Parse is a deterministic, on-device convenience parser, not a bank integration. It makes no network calls and uses no AI/API, telemetry, or source-text persistence. The raw input is cleared after parsing; it is never stored in a transaction, logged, emitted in analytics, copied into a parser reason, or included in a snapshot.

## Implemented rules and assumptions

- Input is limited to 2,000 characters. Empty and over-limit inputs return one low-confidence result without throwing.
- The canonical parser API is `BankMessageParser.parseMessages`, returning an immutable list of `ParsedMessage` results. It splits newline-separated messages only when every non-empty line independently has a transaction direction verb and an amount candidate. Otherwise it treats the paste as one message. The legacy `parse` accessor returns the first result for compatibility.
- The confirmation dialog reviews multiple messages sequentially in the existing single-result review screen. It shows the total and current position, saves only the current item on explicit confirmation, then advances in parser order. Cancel/close confirms how many unsaved items will be discarded. Per-item list/checkbox selection, batch editing, batch save, and one batch Undo are deferred to a follow-up UI PR.
- Arabic text normalization occurs before keyword matching and merchant extraction: أ/إ/آ become ا, ى becomes ي, ة becomes ه, Arabic diacritics and tatweel are removed, and Arabic-Indic/Eastern Arabic digits become Latin digits. Extracted Arabic merchant names therefore use normalized spelling.
- Runs of eight or more digits, optionally separated by spaces or hyphens, are redacted before parsing unless the number is directly attached to an explicit amount keyword or currency marker; supported hyphenated full-date patterns are also preserved. This allows the parser to recognize and range-check large amounts without returning an unsupported value. Unlabelled card/account/reference/terminal digit runs remain redacted and are never copied to a parsed output field. Merchant cleanup also strips long numeric runs.
- Amounts may have EGP/currency markers before or after the number. Integer amounts are valid. EGP markers include EGP, LE, جنيه, ج.م, and جم. EGP is assumed only when no foreign currency is detected. Recognized foreign currencies include USD, EUR, SAR, AED, GBP, KWD, QAR, CAD, AUD, SGD, HKD, NZD, JPY, CNY, CHF, INR, BHD, OMR, JOD, TND, MAD, and TRY; the amount is cleared and the user is asked to enter the EGP value. No conversion is performed.
- Separator behavior is deterministic: with both comma and dot, the last separator is decimal, so 1,500.00 and 1.500,00 both mean 1,500.00. With one separator, exactly three trailing digits means thousands (1,500 = 1500); one or two trailing digits means decimal (12,50 = 12.50). Arabic ٬ is treated as a thousands separator and ٫ as decimal. Amounts are converted to integer piastres with BigInt and capped at EGP 1,000,000.
- Direction is decided from transaction verbs, not from/to markers. Debit terms include debited/debited by, debit, purchase/purchased/purchase for, paid/payment, withdrawal/withdrawn, spent, charged, تم خصم, خصم من حسابك, تم تنفيذ تحويل, من بطاقتكم, شراء, سحب, and دفع. Credit terms include credited/has been credited with, credit, received, deposited/deposit, incoming transfer, تم إضافة, إيداع, استلام, and تحويل وارد. If both or neither direction groups match, direction is unknown with low confidence. A discount/promotion phrase (percent sign, promo/offer/discount/coupon, عرض, كوبون, or خصم with a percentage) is rejected before debit matching.
- OTP, verification, and login-alert messages are rejected. Amounts associated with balance/available balance/available now/available/الرصيد المتاح/الرصيد الحالي/رصيد/المتاح are excluded even when a currency marker is adjacent. Numbers near call/hotline/اتصل/اتصال are excluded. Bare integer candidates of five digits or fewer are not amounts unless close to a transaction amount keyword (amount, for, بمبلغ) or a currency marker.
- Candidate amounts are ranked by proximity to transaction verbs, currency markers, and amount keywords. If multiple candidates have equal best scores, no amount is guessed. Time values are ignored.
- Supported dates are dd/MM/yyyy, dd-MM-yyyy, yyyy-MM-dd, dd/MM/yy, and dd/MM without a year. Day/month order is assumed. Two-digit years 00–69 map to 2000–2069 and 70–99 to 1970–1999. A yearless date uses the injected clock's year; if it falls after the injected current date, the previous year is used. Invalid, future full-year, and dates older than five years default to today with a warning. When a POS purchase has no date, today is supplied as the parsed date; for other missing dates the parser returns null and the confirmation UI defaults to today.
- Counterparty extraction depends on direction: expenses look after to, إلى/الي, at, لدى, عند, and Arabic من markers (with account/card source phrases skipped); ATM locations may follow ATM on markers; income looks after from/من, with at/لدى supported for bank/processor deposit wording. Account/card source phrases (your account, your card, account, card, بطاقة, بطاقتكم, حساب) are skipped. Extraction stops at reference/day/date/time, balance, hotline, and more-information markers.
- Merchant cleanup removes a single processor-prefix separator and keeps the text after it (for example, GEIDEAE*Name), removes a trailing two-letter country code, strips long digit runs, collapses whitespace, and caps output at 64 characters. Multiple asterisks in masked names are preserved.
- `ParsedKind` is a non-persisted classification for future category suggestions: atm, pos, instapay (IPN), cardTransfer, or unknown. It does not change the transaction schema.
- The existing UI uses the injected clock for date defaults and existing category ranking. Every result remains subject to user confirmation; parsing never saves automatically.

## Synthetic regression fixtures

The addendum fixtures in `test/unit/bank_message_parser_addendum_test.dart` are fabricated examples only. They cover credited and debited balances, POS processor strings, IPN, Arabic card transfers, masked counterparties, ATM dates, yearless dates with injected clocks, suffix/prefix currencies, integer amounts, and both thousands/decimal conventions. Earlier synthetic coverage remains in `test/unit/bank_message_parser_test.dart` for OTP, promotions, foreign currency, ambiguous amounts, invalid dates, and privacy redaction.

## Known limitations

- The current confirmation dialog reviews a multi-message paste one item at a time. The full list/checkbox UI, cross-item duplicate review, batch save, and atomic batch Undo remain follow-up work.
- Bank templates with unusual verbs, ambiguous amounts, merchant names containing stop phrases, or an account/card source not covered by the source-word list may need a new explicit pattern.
- A long digit sequence is intentionally removed even if a particular bank uses it as part of a merchant identifier. Foreign-currency conversion is never attempted.

## Adding a message pattern

1. Add a fabricated message to `test/unit/bank_message_parser_addendum_test.dart`; never paste a real bank notification or real account/card/reference identifier into the repository.
2. Add or refine the narrowest matching verb, amount, date, counterparty, or kind rule in `BankMessageParser`.
3. Assert direction, integer piastres, currency, merchant, date, kind, and confidence. Add a multi-line fixture if it affects segmentation.
4. Add a widget test if a user-visible warning, handoff, or save behavior changes.
5. Run `scripts/verify.ps1`, including the full UI snapshot suite. Never print or snapshot raw pasted text.
