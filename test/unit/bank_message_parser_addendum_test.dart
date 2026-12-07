import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/transactions/domain/services/bank_message_parser.dart';

void main() {
  final today = DateTime(2026, 12, 6);
  final fixtures = <_Fixture>[
    _Fixture(
      id: 'fixture-01',
      name: 'credited EGP prefix with a balance suffix',
      text:
          'Your account 101XXX99XXX01 has been credited with EGP 9,500.00 on 28/11/2026. Account available balance is 9,780.25 EGP',
      direction: ParsedDirection.income,
      amount: 950000,
      currency: 'EGP',
      merchant: null,
      date: DateTime(2026, 11, 28),
      kind: ParsedKind.unknown,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-02',
      name: 'POS processor prefix, country code, and implicit today',
      text:
          'You have made a purchase for EGP 184.50 with your debit card at GEIDEAE*Example Market Giza EG. Account available balance is 9,595.75 EGP',
      direction: ParsedDirection.expense,
      amount: 18450,
      currency: 'EGP',
      merchant: 'Example Market Giza',
      date: DateTime(2026, 12, 6),
      kind: ParsedKind.pos,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-03',
      name: 'IPN debit source account is not a counterparty',
      text:
          'Transfer of EGP 35.50 has been instantly debited from your account XXX123 through IPN on 30-11-2026 14:00 with Ref. a1b2c3d4.',
      direction: ParsedDirection.expense,
      amount: 3550,
      currency: 'EGP',
      merchant: null,
      date: DateTime(2026, 11, 30),
      kind: ParsedKind.instapay,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-04',
      name: 'outgoing Arabic card transfer and masked counterparty',
      text:
          'تم تنفيذ تحويل لحظي من بطاقتكم رقم xxx1234 بمبلغ 70 جم إلى AHMED S********* M**** رقم مرجعي 123456789012 يوم 2026-11-25 الساعه 13:27 للمزيد اتصل ب 19888',
      direction: ParsedDirection.expense,
      amount: 7000,
      currency: 'EGP',
      merchant: 'AHMED S********* M****',
      date: DateTime(2026, 11, 25),
      kind: ParsedKind.cardTransfer,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-05',
      name: 'incoming Arabic card transfer uses sender not destination card',
      text:
          'تم إضافة تحويل لحظي الي بطاقة رقم xxx1234 بمبلغ 1000 جم من منى احمد سالم رقم مرجعي 210987654321 يوم 2026-11-23 الساعه 07:31 للمزيد اتصل علي 19888',
      direction: ParsedDirection.income,
      amount: 100000,
      currency: 'EGP',
      merchant: 'منى احمد سالم',
      date: DateTime(2026, 11, 23),
      kind: ParsedKind.cardTransfer,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-06',
      name: 'ATM debited by, balance, terminal, hotline, and yearless date',
      text:
          'Thank you for using BM card ****1234 now debited by EGP 200.00 on BM NEW EXAMPLE ATM-No 01234567 on 29/10 available now EGP 371.17, for more info call 19888.',
      direction: ParsedDirection.expense,
      amount: 20000,
      currency: 'EGP',
      merchant: 'BM NEW EXAMPLE ATM-No',
      date: DateTime(2026, 10, 29),
      kind: ParsedKind.atm,
      confidence: ParseConfidence.high,
    ),
    _Fixture(
      id: 'fixture-07',
      name: 'yearless ATM date rolls back one year against the injected clock',
      text:
          'Thank you for using BM card ****1234 now debited by EGP 200.00 on BM NEW EXAMPLE ATM-No 01234567 on 29/10 available now EGP 371.17, for more info call 19888.',
      direction: ParsedDirection.expense,
      amount: 20000,
      currency: 'EGP',
      merchant: 'BM NEW EXAMPLE ATM-No',
      date: DateTime(2025, 10, 29),
      kind: ParsedKind.atm,
      confidence: ParseConfidence.high,
      clock: DateTime(2026, 2, 1),
    ),
  ];

  for (final fixture in fixtures) {
    test('addendum ${fixture.id}: ${fixture.name}', () {
      final result = BankMessageParser.parseMessages(
        fixture.text,
        clock: () => fixture.clock ?? today,
      ).single;
      expect(result.direction, fixture.direction);
      expect(result.amountPiastres, fixture.amount);
      expect(result.currency, fixture.currency);
      expect(result.merchant, fixture.merchant);
      expect(result.date, fixture.date);
      expect(result.kind, fixture.kind);
      expect(result.confidence, fixture.confidence);
      final output = [
        result.merchant,
        result.reasons.join(' '),
        result.amountPiastres,
        result.currency,
        result.date,
        result.kind,
      ].join(' ');
      expect(output, isNot(contains('101XXX99XXX01')));
      expect(output, isNot(contains('123456789012')));
      expect(output, isNot(contains('210987654321')));
      expect(output, isNot(contains('01234567')));
    });
  }

  test('two independently recognizable lines return two parsed messages', () {
    const paste =
        '''Transfer of EGP 35.50 has been instantly debited from your account XXX123 through IPN on 30-11-2026 14:00 with Ref. a1b2c3d4.
Transfer of EGP 5005.00 has been instantly debited from your account XXX123 through IPN on 30-11-2026 20:03 with Ref. e5f6a7b8.''';
    final results = BankMessageParser.parseMessages(paste, clock: () => today);
    expect(results, hasLength(2));
    expect(results.map((r) => r.amountPiastres), [3550, 500500]);
    expect(
        results.map((r) => r.direction), everyElement(ParsedDirection.expense));
    expect(results.map((r) => r.currency), everyElement('EGP'));
    expect(results.map((r) => r.merchant), everyElement(isNull));
    expect(results.map((r) => r.date),
        [DateTime(2026, 11, 30), DateTime(2026, 11, 30)]);
    expect(results.map((r) => r.kind), everyElement(ParsedKind.instapay));
    expect(
        results.map((r) => r.confidence), everyElement(ParseConfidence.high));
    expect(results.toString(), isNot(contains('XXX123')));
    expect(results.toString(), isNot(contains('a1b2c3d4')));
    expect(results.toString(), isNot(contains('e5f6a7b8')));
  });

  test(
      'supplemental fixture-07 clock assertion: yearless ATM date uses previous year when future to injected clock',
      () {
    const message =
        'Thank you for using BM card ****1234 now debited by EGP 200.00 on BM NEW EXAMPLE ATM-No 01234567 on 29/10 available now EGP 371.17, for more info call 19888.';
    final result = BankMessageParser.parseMessages(message,
        clock: () => DateTime(2026, 2, 1)).single;
    expect(result.date, DateTime(2025, 10, 29));
    expect(result.amountPiastres, 20000);
    expect(result.merchant, 'BM NEW EXAMPLE ATM-No');
    expect(result.kind, ParsedKind.atm);
  });

  test(
      'prefix and suffix currency markers accept integers and both decimal conventions',
      () {
    const messages = [
      'Purchase at Store EGP 1000',
      'Purchase at Store 1000 EGP',
      'Purchase at Store 70 جم',
      'Purchase at Store ج.م 70',
      'Purchase at Store 1,500.00 EGP',
      'Purchase at Store 1.500,00 EGP',
    ];
    const expected = [100000, 100000, 7000, 7000, 150000, 150000];
    for (var i = 0; i < messages.length; i++) {
      final result =
          BankMessageParser.parseMessages(messages[i], clock: () => today)
              .single;
      expect(result.amountPiastres, expected[i], reason: messages[i]);
      expect(result.direction, ParsedDirection.expense);
    }
  });

  test('Arabic normalization and Arabic-Indic digits', () {
    const message =
        'تم إضافة تحويل لحظي الي بطاقة بمبلغ ١٬٥٠٠ جم من منى احمد سالم';
    final result =
        BankMessageParser.parseMessages(message, clock: () => today).single;
    expect(result.direction, ParsedDirection.income);
    expect(result.amountPiastres, 150000);
    expect(result.merchant, 'منى احمد سالم');
  });

  test('discount, OTP, and empty content stay non-transactions', () {
    for (final text in [
      'عرض خاص خصم 20% على مشترياتك EGP 100',
      'OTP 123456 is your verification code',
      '   ',
    ]) {
      final result =
          BankMessageParser.parseMessages(text, clock: () => today).single;
      expect(result.direction, ParsedDirection.unknown);
      expect(result.amountPiastres, isNull);
      expect(result.confidence, ParseConfidence.low);
    }
  });

  test('foreign currency is identified without conversion', () {
    final result = BankMessageParser.parseMessages('Purchase at Shop USD 10.00',
        clock: () => today).single;
    expect(result.currency, 'USD');
    expect(result.amountPiastres, isNull);
    expect(result.reasons.join(' '), contains('no conversion'));
  });

  test('card, reference, and hotline numbers never enter output fields', () {
    const message =
        'Purchase at Safe Shop EGP 40.00 card 4111-2222-3333-4444 Ref 123456789012 call 19888';
    final result =
        BankMessageParser.parseMessages(message, clock: () => today).single;
    final output = [
      result.merchant,
      result.reasons.join(' '),
      result.amountPiastres,
      result.currency,
      result.date,
      result.kind.name,
    ].join(' ');
    expect(output, isNot(contains('4111')));
    expect(output, isNot(contains('123456789012')));
    expect(output, isNot(contains('19888')));
  });

  group('balance phrasing robustness', () {
    const transaction = 'Purchase at Store EGP 12.50';
    final cases = <({String id, String phrase, int balancePiastres})>[
      (
        id: '01',
        phrase: 'available balance after this transaction is EGP 371.17',
        balancePiastres: 37117,
      ),
      (
        id: '02',
        phrase: 'Current balance: 371.17 EGP',
        balancePiastres: 37117,
      ),
      (
        id: '03',
        phrase: 'Your balance is now 1,240.50',
        balancePiastres: 124050,
      ),
      (
        id: '04',
        phrase: 'الرصيد الحالي 371.17 جم',
        balancePiastres: 37117,
      ),
      (
        id: '05',
        phrase: 'رصيدك المتاح بعد العملية 371.17 جم',
        balancePiastres: 37117,
      ),
    ];

    for (final item in cases) {
      for (final balanceBefore in [true, false]) {
        final order = balanceBefore ? 'before' : 'after';
        test('balance-phrasing-${item.id}-$order never selects the balance',
            () {
          final message = balanceBefore
              ? '${item.phrase}. $transaction'
              : '$transaction. ${item.phrase}';
          final result = BankMessageParser.parseMessages(
            message,
            clock: () => today,
          ).single;

          expect(
            result.amountPiastres == 1250 ||
                (result.amountPiastres == null &&
                    result.confidence == ParseConfidence.low),
            isTrue,
            reason:
                'Expected the transaction amount or an ambiguous low-confidence result: $message; got ${result.amountPiastres} / ${result.confidence}',
          );
          expect(result.amountPiastres, isNot(item.balancePiastres),
              reason: 'A balance value must never be selected: $message');
        });
      }
    }
  });

}

class _Fixture {
  const _Fixture({
    required this.id,
    required this.name,
    required this.text,
    required this.direction,
    required this.amount,
    required this.currency,
    required this.merchant,
    required this.date,
    required this.kind,
    required this.confidence,
    this.clock,
  });

  final String id;
  final String name;
  final String text;
  final ParsedDirection direction;
  final int amount;
  final String currency;
  final String? merchant;
  final DateTime? date;
  final ParsedKind kind;
  final ParseConfidence confidence;
  final DateTime? clock;
}
