import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/transactions/domain/services/bank_message_parser.dart';

void main() {
  final today = DateTime(2026, 12, 6);
  final cases = <({
    String name,
    String text,
    ParsedDirection direction,
    int? amount,
    String? currency,
    String? merchant,
    DateTime? date,
    ParseConfidence confidence,
  })>[
    (
      name: 'English card purchase',
      text: 'Purchase at Metro EGP 125.00 on 06/12/2026',
      direction: ParsedDirection.expense,
      amount: 12500,
      currency: 'EGP',
      merchant: 'Metro',
      date: DateTime(2026, 12, 6),
      confidence: ParseConfidence.high
    ),
    (
      name: 'debit with LE',
      text: 'Card debited at Coffee Shop LE 45.50',
      direction: ParsedDirection.expense,
      amount: 4550,
      currency: 'EGP',
      merchant: 'Coffee Shop',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'paid to merchant',
      text: 'Paid to Uber EGP 75.00',
      direction: ParsedDirection.expense,
      amount: 7500,
      currency: 'EGP',
      merchant: 'Uber',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'ATM withdrawal',
      text: 'Withdrawal from ATM EGP 500',
      direction: ParsedDirection.expense,
      amount: 50000,
      currency: 'EGP',
      merchant: 'ATM',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'spent at market',
      text: 'Spent at Market for EGP 210.25',
      direction: ParsedDirection.expense,
      amount: 21025,
      currency: 'EGP',
      merchant: 'Market',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'charged app',
      text: 'Charged at App Store EGP 19.99',
      direction: ParsedDirection.expense,
      amount: 1999,
      currency: 'EGP',
      merchant: 'App Store',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'wallet payment',
      text: 'Wallet payment at Kiosk EGP 35.00',
      direction: ParsedDirection.expense,
      amount: 3500,
      currency: 'EGP',
      merchant: 'Kiosk',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'purchase bookshop',
      text: 'Purchase at Bookstore for EGP 120.00',
      direction: ParsedDirection.expense,
      amount: 12000,
      currency: 'EGP',
      merchant: 'Bookstore',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'debit cinema',
      text: 'Debit at Cinema LE 100',
      direction: ParsedDirection.expense,
      amount: 10000,
      currency: 'EGP',
      merchant: 'Cinema',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'online purchase',
      text: 'Online purchase at Store EGP 88.50',
      direction: ParsedDirection.expense,
      amount: 8850,
      currency: 'EGP',
      merchant: 'Store',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'transfer out',
      text: 'Transfer debited to John EGP 400',
      direction: ParsedDirection.expense,
      amount: 40000,
      currency: 'EGP',
      merchant: 'John',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic debit',
      text: 'تم خصم ١٢٥٫٥٠ جنيه لدى سوبر ماركت',
      direction: ParsedDirection.expense,
      amount: 12550,
      currency: 'EGP',
      merchant: 'سوبر ماركت',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic purchase',
      text: 'شراء لدى صيدلية بمبلغ 80 جنيه',
      direction: ParsedDirection.expense,
      amount: 8000,
      currency: 'EGP',
      merchant: 'صيدلية',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic payment',
      text: 'تم دفع 55.00 EGP عند Cafe',
      direction: ParsedDirection.expense,
      amount: 5500,
      currency: 'EGP',
      merchant: 'Cafe',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic cash withdrawal',
      text: 'سحب من ATM 300 جنيه',
      direction: ParsedDirection.expense,
      amount: 30000,
      currency: 'EGP',
      merchant: 'ATM',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'account debit with merchant',
      text: 'تم خصم من حسابك ١٢٠ جنيه لدى متجر النور',
      direction: ParsedDirection.expense,
      amount: 12000,
      currency: 'EGP',
      merchant: 'متجر النور',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic restaurant',
      text: 'دفع لدى مطعم EGP 250',
      direction: ParsedDirection.expense,
      amount: 25000,
      currency: 'EGP',
      merchant: 'مطعم',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic store purchase',
      text: 'تم شراء من متجر ١٥٠ جنيه',
      direction: ParsedDirection.expense,
      amount: 15000,
      currency: 'EGP',
      merchant: 'متجر',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'salary credit',
      text: 'Credited from Employer EGP 15000',
      direction: ParsedDirection.income,
      amount: 1500000,
      currency: 'EGP',
      merchant: 'Employer',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'client receipt',
      text: 'Received from Client EGP 2200.00',
      direction: ParsedDirection.income,
      amount: 220000,
      currency: 'EGP',
      merchant: 'Client',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'bank deposit',
      text: 'Deposit at Bank EGP 500',
      direction: ParsedDirection.income,
      amount: 50000,
      currency: 'EGP',
      merchant: 'Bank',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic credit',
      text: 'تم إضافة ١٠٠٠ جنيه من الشركة',
      direction: ParsedDirection.income,
      amount: 100000,
      currency: 'EGP',
      merchant: 'الشركة',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic deposit',
      text: 'إيداع 2500 EGP من أحمد',
      direction: ParsedDirection.income,
      amount: 250000,
      currency: 'EGP',
      merchant: 'أحمد',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'incoming transfer',
      text: 'تحويل وارد من محمد 300 جنيه',
      direction: ParsedDirection.income,
      amount: 30000,
      currency: 'EGP',
      merchant: 'محمد',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'English credit',
      text: 'Money credited from Client 1250 LE',
      direction: ParsedDirection.income,
      amount: 125000,
      currency: 'EGP',
      merchant: 'Client',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic received',
      text: 'تم استلام ٧٥٠ جنيه من صديق',
      direction: ParsedDirection.income,
      amount: 75000,
      currency: 'EGP',
      merchant: 'صديق',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'available balance excluded',
      text: 'Purchase at Shop EGP 100.00. Available balance EGP 900.00',
      direction: ParsedDirection.expense,
      amount: 10000,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'Arabic available balance excluded',
      text: 'Card purchase at Store EGP 75.00. الرصيد المتاح 1,000.00',
      direction: ParsedDirection.expense,
      amount: 7500,
      currency: 'EGP',
      merchant: 'Store',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'two plausible transaction amounts',
      text: 'Purchase at Shop EGP 100.00; purchase at Shop EGP 200.00',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'OTP English',
      text: 'OTP 123456 is your verification code',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'OTP Arabic',
      text: 'رمز التحقق الخاص بك هو 123456',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'Arabic percent discount',
      text: 'خصم 20% على مشترياتك في المتجر',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'marketing offer',
      text: 'Special offer discount 25% this weekend',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'foreign USD purchase',
      text: 'Purchase at Store USD 10.00',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'USD',
      merchant: 'Store',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'foreign EUR purchase',
      text: 'Paid at Cafe EUR 12.50',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'EUR',
      merchant: 'Cafe',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'missing merchant',
      text: 'Purchase EGP 90.00',
      direction: ParsedDirection.expense,
      amount: 9000,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'missing date',
      text: 'Paid at Cafe EGP 12.50',
      direction: ParsedDirection.expense,
      amount: 1250,
      currency: 'EGP',
      merchant: 'Cafe',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'day first ambiguous date',
      text: 'Purchase at Shop EGP 10.00 on 05/06/2026',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: DateTime(2026, 6, 5),
      confidence: ParseConfidence.high
    ),
    (
      name: 'future date reset',
      text: 'Purchase at Shop EGP 10.00 on 07/12/2027',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: today,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'old date reset',
      text: 'Purchase at Shop EGP 10.00 on 01/01/2010',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: today,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'Arabic Indic digits',
      text: 'تم خصم ٣٥٫٧٥ جنيه لدى متجر',
      direction: ParsedDirection.expense,
      amount: 3575,
      currency: 'EGP',
      merchant: 'متجر',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'US thousands format',
      text: 'Purchase at Shop EGP 1,500.00',
      direction: ParsedDirection.expense,
      amount: 150000,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'European thousands format',
      text: 'Purchase at Shop EGP 1.500,00',
      direction: ParsedDirection.expense,
      amount: 150000,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'both directions ambiguous',
      text: 'Paid at Shop EGP 10.00 and credited from Bank EGP 20.00',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'direction absent',
      text: 'Card activity at Shop EGP 10.00',
      direction: ParsedDirection.unknown,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'very long message',
      text: List.filled(2001, 'x').join(),
      direction: ParsedDirection.unknown,
      amount: null,
      currency: null,
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'empty message',
      text: '   ',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: null,
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'card number never returned',
      text: 'Card 4111 2222 3333 4444 purchase at SafeShop EGP 42.00',
      direction: ParsedDirection.expense,
      amount: 4200,
      currency: 'EGP',
      merchant: 'SafeShop',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'invalid date reset',
      text: 'Purchase at Shop EGP 10.00 on 31/02/2026',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: today,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'dash date',
      text: 'Paid at Cafe EGP 12.00 on 06-12-2026',
      direction: ParsedDirection.expense,
      amount: 1200,
      currency: 'EGP',
      merchant: 'Cafe',
      date: today,
      confidence: ParseConfidence.high
    ),
    (
      name: 'ISO date',
      text: 'Purchase at Shop EGP 10.00 on 2026-12-05',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: DateTime(2026, 12, 5),
      confidence: ParseConfidence.high
    ),
    (
      name: 'two digit year',
      text: 'Purchase at Shop EGP 10.00 on 05/12/26',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: DateTime(2026, 12, 5),
      confidence: ParseConfidence.high
    ),
    (
      name: 'login alert',
      text: 'Login alert: new sign-in from a new device',
      direction: ParsedDirection.unknown,
      amount: null,
      currency: 'EGP',
      merchant: null,
      date: null,
      confidence: ParseConfidence.low
    ),
    (
      name: 'time is ignored',
      text: 'Purchase at Shop EGP 10.00 at 14:35',
      direction: ParsedDirection.expense,
      amount: 1000,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.high
    ),
    (
      name: 'foreign SAR purchase',
      text: 'Purchase at Shop SAR 20.00',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'SAR',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'foreign Canadian dollar purchase',
      text: 'Purchase at Shop CAD 20.00',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'CAD',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'absurd EGP amount rejected',
      text: 'Purchase at Shop EGP 10000000',
      direction: ParsedDirection.expense,
      amount: null,
      currency: 'EGP',
      merchant: 'Shop',
      date: null,
      confidence: ParseConfidence.medium
    ),
    (
      name: 'hyphenated card number is excluded',
      text: 'Card 4111-2222-3333-4444 purchase at SafeShop EGP 42.00',
      direction: ParsedDirection.expense,
      amount: 4200,
      currency: 'EGP',
      merchant: 'SafeShop',
      date: null,
      confidence: ParseConfidence.medium
    ),
  ];

  test('synthetic message corpus: every output field is asserted', () {
    expect(cases.length, greaterThanOrEqualTo(40));
    for (final c in cases) {
      final parsed = BankMessageParser.parse(c.text, clock: () => today);
      expect(parsed.direction, c.direction, reason: c.name);
      expect(parsed.amountPiastres, c.amount, reason: c.name);
      expect(parsed.currency, c.currency, reason: c.name);
      expect(parsed.merchant, c.merchant, reason: c.name);
      expect(parsed.date, c.date, reason: c.name);
      expect(parsed.confidence, c.confidence, reason: c.name);
    }
  });

  test('output is immutable and never contains the long card number', () {
    const raw = 'Card 4111 2222 3333 4444 purchase at SafeShop EGP 42.00';
    final parsed = BankMessageParser.parse(raw, clock: () => today);
    final outputs = [
      parsed.merchant ?? '',
      parsed.currency ?? '',
      ...parsed.reasons,
    ].join(' ');
    expect(outputs, isNot(contains('4111')));
    expect(outputs, isNot(contains('2222')));
    expect(parsed.amountPiastres, 4200);
    expect(() => parsed.reasons.add('changed'), throwsUnsupportedError);
  });

  test('day-first date and separator assumptions are explicit', () {
    expect(
        BankMessageParser.parse(
          'Purchase at Shop EGP 1,500.00 on 06/12/2026',
          clock: () => today,
        ).amountPiastres,
        150000);
    expect(
        BankMessageParser.parse(
          'Purchase at Shop EGP 1.500,00 on 06/12/2026',
          clock: () => today,
        ).amountPiastres,
        150000);
  });
}
