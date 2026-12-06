# Paste-to-Parse message rules

Paste-to-Parse is an on-device convenience parser, not a bank integration. It has no network, AI, API, telemetry, or persistence path for source text. The raw input is cleared as soon as parsing completes and is never included in an exception, log, analytics event, or transaction field.

## Implemented assumptions

- Input is limited to 2,000 characters. Empty and over-limit inputs return a low-confidence result without throwing.
- Latin, Arabic-Indic (٠١٢٣٤٥٦٧٨٩), and Eastern Arabic/Persian (۰۱۲۳۴۵۶۷۸۹) digits are normalized before parsing.
- A sequence of eight or more digits separated only by optional spaces or hyphens is removed before extraction, except supported hyphenated date patterns (dd-MM-yyyy and yyyy-MM-dd), which are preserved for date parsing. A redacted number cannot become a merchant, amount, date, or note.
- Integer piastres are calculated with BigInt; no floating-point amount arithmetic or currency conversion is used. The supported EGP transaction amount is capped at EGP 1,000,000; larger candidates are rejected with a manual-entry reason.
- If both comma and dot occur, the final separator is decimal: 1,500.00 and 1.500,00 both mean EGP 1,500.00. With one separator, exactly three trailing digits means thousands (1,500 = 1500); one or two trailing digits means decimal (12,50 = 12.50). Arabic ٬ is thousands and ٫ is decimal.
- EGP is the default when no foreign currency is detected. EGP markers include EGP, LE, جنيه, ج.م, and جم. USD, EUR, SAR, AED, GBP, KWD, QAR, CAD, AUD, SGD, HKD, NZD, JPY, CNY, CHF, INR, BHD, OMR, JOD, TND, MAD, and TRY are recognized as foreign; their numeric amount is intentionally cleared and the user must enter the EGP equivalent. A bare dollar sign is treated as USD after more specific dollar-prefixed codes are checked.
- Debit terms include debited/debit, purchase/purchased, paid/payment, withdrawal/withdrawn, spent, charged, تم خصم, خصم من حسابك, شراء, سحب, and دفع.
- Credit terms include credited/credit, received, deposited/deposit, incoming transfer, تم إضافة, إيداع, استلام, and تحويل وارد.
- If both or neither direction groups match, direction is unknown and confidence is low. Promotion wording (percent signs, promo/offer/discount/coupon, عرض, كوبون, خصم 20%, or 20% خصم) is rejected before debit detection. OTP, verification, login-alert, and related Arabic security wording are also rejected.
- Amount candidates within 32 characters after balance/available/رصيد/الرصيد المتاح/المتاح are excluded; a balance phrase within 12 characters after a candidate also excludes it unless transaction wording precedes that candidate. A candidate with equally strong competing amounts is not guessed; amount remains empty and confidence is low. Transaction/currency association is scored in a 34-character context.
- Date formats are dd/MM/yyyy, dd-MM-yyyy, yyyy-MM-dd, and dd/MM/yy. Numeric day/month dates are day-first. For two-digit years, 00–69 map to 2000–2069 and 70–99 to 1970–1999. Time is ignored. Missing dates remain null in the parse result and the confirmation UI uses today. Invalid, future, and more-than-five-year-old dates default to today with a warning.
- Merchant extraction uses text after at, to, from, لدى, إلى, من, or عند; it stops at known date/time and balance markers, removes amount/currency tails, collapses whitespace, and caps output at 64 characters. If the marker or result is unclear, merchant is null.

## Known failure modes

Bank and wallet templates vary. Unusual abbreviations, a merchant name containing a stop keyword, transaction messages with no explicit debit/credit wording, and messages containing multiple equally plausible amounts may not parse. Some balance layouts may still be ambiguous. Foreign-currency amounts are never converted. Review every field; parser confidence is advisory and does not replace user confirmation.

## Adding a message pattern

1. Add a small synthetic example to test/unit/bank_message_parser_test.dart; do not copy a real bank SMS or use real card/account identifiers.
2. Add or refine only the relevant keyword/marker/date rule in BankMessageParser.
3. Assert direction, amount in piastres, currency, merchant, date, and confidence for the new example.
4. Add a widget test if the new pattern changes a user-visible warning or handoff.
5. Re-run scripts/verify.ps1, including the UI snapshot suite. Never print or snapshot a raw pasted message.
