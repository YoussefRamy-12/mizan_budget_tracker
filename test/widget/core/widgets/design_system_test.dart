import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/core/widgets/amount_keypad.dart';
import 'package:budget_glass/core/widgets/app_bottom_sheet.dart';
import 'package:budget_glass/core/widgets/app_button.dart';
import 'package:budget_glass/core/widgets/app_card.dart';
import 'package:budget_glass/core/widgets/app_chip.dart';
import 'package:budget_glass/core/widgets/app_glass_surface.dart';
import 'package:budget_glass/core/widgets/count_up_text.dart';
import 'package:budget_glass/core/widgets/empty_state.dart';
import 'package:budget_glass/core/widgets/glass_card.dart';
import 'package:budget_glass/core/widgets/progress_ring.dart';
import 'package:budget_glass/core/widgets/skeleton_loader.dart';
import 'package:budget_glass/core/theme/app_theme.dart';

void main() {
  Widget app(Widget child) => MaterialApp(
        theme: AppTheme.buildTheme(Brightness.light),
        home: Scaffold(body: Center(child: child)),
      );

  testWidgets('shared card, glass surface and progress ring render',
      (tester) async {
    await tester.pumpWidget(app(
      const AppCard(
        child: AppGlassSurface(
          child: ProgressRing(
            value: .5,
            label: Text('50%'),
            semanticLabel: 'Budget used',
          ),
        ),
      ),
    ));
    expect(find.text('50%'), findsOneWidget);
    expect(find.bySemanticsLabel('Budget used'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });

  testWidgets('legacy glass card is solid and avoids backdrop blur',
      (tester) async {
    await tester.pumpWidget(app(
      const GlassCard(
        dark: false,
        child: Text('Legacy card'),
      ),
    ));
    expect(find.text('Legacy card'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('skeleton exposes a loading semantic', (tester) async {
    await tester.pumpWidget(app(const SkeletonLoader(rows: 2)));
    expect(find.bySemanticsLabel('Loading content'), findsOneWidget);
    expect(find.byType(SkeletonBlock), findsNWidgets(9));
  });

  testWidgets('empty state renders its message and optional action',
      (tester) async {
    await tester.pumpWidget(app(const EmptyState(
      title: 'Nothing here yet',
      body: 'Add a transaction to get started.',
      action: Text('Add transaction'),
    )));
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(find.text('Add transaction'), findsOneWidget);
  });

  testWidgets('buttons preserve 48 px minimum target at 200% text scale',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.buildTheme(Brightness.light),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
          ),
          child: const Scaffold(
            body: Center(
              child: AppButton(label: 'Continue', onPressed: null),
            ),
          ),
        ),
      ),
    ));
    expect(tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(48));
  });

  testWidgets('chip exposes selection interaction', (tester) async {
    bool? selected;
    await tester.pumpWidget(app(AppChip(
      label: 'Food',
      selected: false,
      onSelected: (value) => selected = value,
    )));
    await tester.tap(find.byType(FilterChip));
    expect(selected, isTrue);
  });

  testWidgets('amount keypad normalizes decimal input and caps precision',
      (tester) async {
    final controller = TextEditingController();
    int? parsed;
    await tester.pumpWidget(app(AmountKeypad(
      controller: controller,
      onAmountChanged: (value) => parsed = value,
    )));
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '12,3456');
    await tester.pump();
    expect(controller.text, '12.34');
    expect(parsed, 1234);
    expect(controller.text.contains(','), isFalse);
  });

  testWidgets('hardware keypad accepts leading decimal and normalizes it',
      (tester) async {
    final controller = TextEditingController();
    int? parsed;
    await tester.pumpWidget(app(AmountKeypad(
      controller: controller,
      onAmountChanged: (value) => parsed = value,
    )));
    await tester.enterText(find.byType(TextField), '.5');
    await tester.pump();
    expect(controller.text, '0.5');
    expect(parsed, 50);
  });

  testWidgets('MoneyUnits range validation is applied to keypad input',
      (tester) async {
    final controller = TextEditingController();
    int? parsed = 1;
    await tester.pumpWidget(app(AmountKeypad(
      controller: controller,
      onAmountChanged: (value) => parsed = value,
    )));
    await tester.enterText(
      find.byType(TextField),
      '999999999999999999999999999999',
    );
    await tester.pump();
    expect(parsed, isNull);
  });

  testWidgets('physical keypad buttons enforce the two-decimal limit',
      (tester) async {
    final controller = TextEditingController(text: '12.34');
    await tester.pumpWidget(app(AmountKeypad(controller: controller)));
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(controller.text, '12.34');
  });

  testWidgets('keypad decimal button does not add a second separator',
      (tester) async {
    final controller = TextEditingController(text: '12.5');
    await tester.pumpWidget(app(AmountKeypad(controller: controller)));
    await tester.tap(find.text('.'));
    await tester.pump();
    expect(controller.text, '12.5');
  });

  testWidgets('count-up displays immediately and animates only on change',
      (tester) async {
    Widget value(int amount) => app(CountUpText(
          value: amount,
          format: (number) => number.round().toString(),
        ));

    await tester.pumpWidget(value(100));
    expect(find.text('100'), findsOneWidget);
    await tester.pumpWidget(value(200));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('200'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('200'), findsOneWidget);
  });

  testWidgets('bottom sheet respects bottom safe area', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => AppBottomSheet.show<void>(
              context,
              builder: (_) => const AppBottomSheet(
                title: 'Sheet',
                child: Text('Content'),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Sheet'), findsOneWidget);
    expect(find.text('Content'), findsOneWidget);
    expect(find.byType(SafeArea), findsWidgets);
  });
}
