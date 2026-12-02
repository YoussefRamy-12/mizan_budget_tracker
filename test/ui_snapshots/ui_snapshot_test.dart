@Tags(['ui-snapshot'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budget_glass/app/home_shell.dart';
import 'package:budget_glass/core/theme/app_theme.dart';
import 'package:budget_glass/features/about/presentation/pages/about_screen.dart';
import 'package:budget_glass/features/backup/presentation/dialogs/backup_dialog.dart';
import 'package:budget_glass/features/categories/domain/entities/budget_category.dart';
import 'package:budget_glass/features/categories/presentation/providers/category_providers.dart';
import 'package:budget_glass/features/onboarding/presentation/pages/quick_setup_page.dart';
import 'package:budget_glass/features/onboarding/presentation/providers/quick_setup_providers.dart';
import 'package:budget_glass/features/shared/data/data_sources/budget_storage_data_source.dart';
import 'package:budget_glass/features/shared/presentation/providers/storage_providers.dart';
import 'package:budget_glass/features/transactions/domain/entities/money_transaction.dart';
import 'package:budget_glass/features/transactions/domain/entities/tx_type.dart';
import 'package:budget_glass/features/transactions/presentation/dialogs/add_transaction_dialog.dart';
import 'package:budget_glass/features/transactions/presentation/providers/transaction_providers.dart';

const categories = <BudgetCategory>[
  BudgetCategory.minorUnits(
      id: 'food',
      name: 'Food',
      iconCode: 0xe25a,
      colorValue: 0xFFEF8B55,
      monthlyLimitMinorUnits: 500000),
  BudgetCategory.minorUnits(
      id: 'transport',
      name: 'Transport',
      iconCode: 0xe1d7,
      colorValue: 0xFF55A99C,
      monthlyLimitMinorUnits: 150000),
  BudgetCategory.minorUnits(
      id: 'shopping',
      name: 'Shopping',
      iconCode: 0xe59c,
      colorValue: 0xFF6C9EEB,
      monthlyLimitMinorUnits: 200000),
];
final transactions = <MoneyTransaction>[
  MoneyTransaction.minorUnits(
      id: 'tx-1',
      title: 'Weekly groceries',
      categoryId: 'food',
      amountMinorUnits: 125000,
      type: TxType.expense,
      date: DateTime(2026, 12, 1),
      note: 'Market'),
  MoneyTransaction.minorUnits(
      id: 'tx-2',
      title: 'Monthly salary',
      categoryId: 'income',
      amountMinorUnits: 2500000,
      type: TxType.income,
      date: DateTime(2026, 12, 1)),
  MoneyTransaction.minorUnits(
      id: 'tx-3',
      title: 'Metro card',
      categoryId: 'transport',
      amountMinorUnits: 35000,
      type: TxType.expense,
      date: DateTime(2026, 12, 2)),
];

class FakeCategories extends CategoryListNotifier {
  FakeCategories(this.rows);
  final List<BudgetCategory> rows;
  @override
  Future<List<BudgetCategory>> build() async => rows;
}

class FakeTransactions extends TransactionListNotifier {
  FakeTransactions(this.rows);
  final List<MoneyTransaction> rows;
  @override
  Future<List<MoneyTransaction>> build() async => rows;
}

class Viewport {
  const Viewport(this.name, this.size, this.dark, {this.scale = 1});
  final String name;
  final Size size;
  final bool dark;
  final double scale;
}

const viewports = <Viewport>[
  Viewport('phone_dark', Size(375, 812), true),
  Viewport('phone_light', Size(375, 812), false),
  Viewport('phone_200_text_dark', Size(375, 812), true, scale: 2),
  Viewport('phone_200_text_light', Size(375, 812), false, scale: 2),
  Viewport('tablet_dark', Size(820, 1180), true),
  Viewport('desktop_dark', Size(1280, 800), true),
];
late Viewport activeViewport;
late SharedPreferences prefs;

const snapshotFontFamily = 'IBM Plex Sans';
var snapshotFontLoaded = false;
var snapshotIconFontLoaded = false;

Future<void> loadSnapshotFont() async {
  if (snapshotFontLoaded) return;
  final fontFile = File('assets/fonts/IBMPlexSans-Regular.ttf');
  if (!fontFile.existsSync()) {
    throw StateError(
        'Snapshot font is missing. Run scripts/ensure_snapshot_font.ps1 first.');
  }
  final bytes = fontFile.readAsBytesSync();
  final loader = FontLoader(snapshotFontFamily)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  await loadMaterialIconFont();
  snapshotFontLoaded = true;
}

Future<void> loadMaterialIconFont() async {
  if (snapshotIconFontLoaded) return;
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null || flutterRoot.isEmpty) {
    throw StateError(
        'FLUTTER_ROOT is not set; cannot load Material icon font.');
  }
  final fontFile = File([
    flutterRoot,
    'bin',
    'cache',
    'artifacts',
    'material_fonts',
    'MaterialIcons-Regular.otf',
  ].join(Platform.pathSeparator));
  if (!fontFile.existsSync()) {
    throw StateError('Material icon font is missing at ${fontFile.path}.');
  }
  final bytes = fontFile.readAsBytesSync();
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  snapshotIconFontLoaded = true;
}

ThemeData snapshotTheme(Viewport viewport) {
  final theme = AppTheme.buildTheme(
    viewport.dark ? Brightness.dark : Brightness.light,
  );
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: snapshotFontFamily),
    primaryTextTheme:
        theme.primaryTextTheme.apply(fontFamily: snapshotFontFamily),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('contrast audit resolves painted backgrounds', (tester) async {
    const foreground = Color(0xFF101810);
    const goodBackground = Color(0xFFC8F169);
    const darkBackground = Color(0xFF141A22);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ColoredBox(
            color: darkBackground,
            child: Center(
              child: Ink(
                decoration: const BoxDecoration(color: goodBackground),
                child: const Text(
                  'Known-good contrast',
                  key: ValueKey('known-good'),
                  style: TextStyle(color: foreground),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final goodElement =
        tester.element(find.byKey(const ValueKey('known-good')));
    final goodBackgrounds =
        resolvePaintedBackgrounds(goodElement, Colors.white);
    expect(
      goodBackgrounds
          .any((background) => contrastRatio(foreground, background) >= 4.5),
      isTrue,
      reason: 'Ink/BoxDecoration fill must be used instead of its dark parent.',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Material(
          color: darkBackground,
          child: ColoredBox(
            color: darkBackground,
            child: Text(
              'Known-bad contrast',
              key: ValueKey('known-bad'),
              style: TextStyle(color: foreground),
            ),
          ),
        ),
      ),
    );
    final badElement = tester.element(find.byKey(const ValueKey('known-bad')));
    final badBackgrounds = resolvePaintedBackgrounds(badElement, Colors.white);
    expect(
      badBackgrounds
          .every((background) => contrastRatio(foreground, background) < 4.5),
      isTrue,
      reason: 'A genuinely low-contrast painted surface must still fail.',
    );
  });

  final scenarios = <String, Future<void> Function(WidgetTester)>{
    for (var step = 0; step < 7; step++)
      'setup_step_${step + 1}': (t) => pumpSetup(t, step),
    'dashboard_empty': (t) => pumpShell(t, true, 0),
    'dashboard_populated': (t) => pumpShell(t, false, 0),
    'add_transaction_sheet': pumpAdd,
    'transactions_empty': (t) => pumpShell(t, true, 1),
    'transactions_populated': (t) => pumpShell(t, false, 1),
    'budgets': (t) => pumpShell(t, false, 2),
    'analytics_empty': (t) => pumpShell(t, true, 3),
    'analytics_populated': (t) => pumpShell(t, false, 3),
    'backup': pumpBackup,
    'backup_restore': pumpBackupRestore,
    'about': pumpAbout,
    'profile_menu': pumpMenu,
  };
  for (final scenario in scenarios.entries) {
    for (final viewport in viewports) {
      testWidgets('${scenario.key}__${viewport.name}', (tester) async {
        activeViewport = viewport;
        await configure(tester, viewport);
        final semanticsHandle = tester.ensureSemantics();
        final errors = <FlutterErrorDetails>[];
        final previous = FlutterError.onError;
        FlutterError.onError = errors.add;
        try {
          await scenario.value(tester);
          await tester.pumpAndSettle(const Duration(milliseconds: 100));
          final pendingException = tester.takeException();
          if (pendingException != null) {
            errors.add(FlutterErrorDetails(exception: pendingException));
          }
          final report = buildReport(tester, viewport, scenario.key, errors);
          Directory('docs/ui_snapshots').createSync(recursive: true);
          File('docs/ui_snapshots/${scenario.key}__${viewport.name}.txt')
              .writeAsStringSync(report);
          writeSummary();
          final summary =
              File('docs/ui_snapshots/SUMMARY.md').readAsStringSync();
          expect(summary, matches(RegExp(r'Commit: [0-9a-f]{40}')));
          expect(summary, matches(RegExp(r'Date: \d{4}-\d{2}-\d{2}')));
          expect(summary, contains('IBM Plex Sans: loaded'));
          expect(summary, contains('Material icon font: loaded'));
          if ((scenario.key == 'backup' || scenario.key == 'backup_restore') &&
              viewport.size.width == 375) {
            final visibleLabels = scenario.key == 'backup'
                ? const [
                    'Data Backup & Restore',
                    'Export Backup',
                    'Restore Backup',
                    'Download .json file',
                    'Copy JSON',
                  ]
                : const [
                    'Data Backup & Restore',
                    'Export Backup',
                    'Restore Backup',
                    'Choose backup file (.json)',
                    'Validate & Preview',
                  ];
            for (final label in visibleLabels) {
              final finder = find.text(label);
              if (finder.evaluate().isEmpty) continue;
              final render = tester.renderObject<RenderParagraph>(finder.first);
              expect(
                render.didExceedMaxLines,
                isFalse,
                reason: 'Backup text was clipped at 375 px: $label',
              );
              if (label == 'Download .json file' ||
                  label == 'Copy JSON' ||
                  label == 'Choose backup file (.json)' ||
                  label == 'Validate & Preview') {
                final text = tester.widget<Text>(finder.first);
                final plain =
                    text.data ?? text.textSpan?.toPlainText() ?? label;
                final boxes = render.getBoxesForSelection(
                  TextSelection(baseOffset: 0, extentOffset: plain.length),
                );
                expect(
                  boxes.length,
                  1,
                  reason: 'Backup button text wrapped at 375 px: $label',
                );
              }
            }
            final backupOverflows = report
                .split('\\n')
                .where((line) =>
                    line.startsWith('[FLAG]') &&
                    RegExp(r'overflow', caseSensitive: false).hasMatch(line))
                .toList();
            expect(
              backupOverflows,
              isEmpty,
              reason: 'Backup layout overflow at 375 px: '
                  '${viewport.name}, text scale ${viewport.scale}: '
                  '${backupOverflows.join('\\n')}',
            );
          }
          if (_isPhase3AScreen(scenario.key)) {
            final failures = _phase3AAcceptanceFailures(report);
            expect(
              failures,
              isEmpty,
              reason: 'Phase 3A acceptance failed for ${scenario.key} '
                  'at ${viewport.name}, viewport ${viewport.size.width.toInt()}×'
                  '${viewport.size.height.toInt()}, text scale ${viewport.scale}: '
                  '\n${failures.join('\n')}',
            );
          }
          await expectLater(
              find.byKey(const ValueKey('snapshot-capture')),
              matchesGoldenFile(
                  '../../docs/ui_snapshots/png/${scenario.key}__${viewport.name}.png'));
        } finally {
          semanticsHandle.dispose();
          FlutterError.onError = previous;
        }
      });
    }
  }
}

Future<void> configure(WidgetTester t, Viewport v) async {
  await loadSnapshotFont();
  final pixelRatio = 375 / v.size.width;
  t.view.devicePixelRatio = pixelRatio;
  t.view.physicalSize =
      Size(v.size.width * pixelRatio, v.size.height * pixelRatio);
  t.platformDispatcher.textScaleFactorTestValue = v.scale;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  prefs = await SharedPreferences.getInstance();
}

Widget capture(Widget child, Viewport v) => RepaintBoundary(
    key: const ValueKey('snapshot-capture'),
    child: MediaQuery(
        data: MediaQueryData(
            size: v.size, textScaler: TextScaler.linear(v.scale)),
        child: Theme(data: snapshotTheme(v), child: child)));
ProviderScope scope({required bool empty, required Widget child}) =>
    ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWith((ref) => prefs),
      categoryListNotifierProvider
          .overrideWith(() => FakeCategories(empty ? const [] : categories)),
      transactionListNotifierProvider.overrideWith(
          () => FakeTransactions(empty ? const [] : transactions)),
      quickSetupStateProvider.overrideWith((ref) => Future.value(
              BudgetStoredState(
                  categories: empty ? const [] : categories,
                  transactions: empty ? const [] : transactions,
                  settings: const {
                'setupCompleted': true,
                'setupStep': 'finish',
                'monthlyIncomeMinor': 2500000,
                'currency': 'EGP',
                'plan': null,
                'draft': null
              }))),
    ], child: child);

Future<void> pumpSetup(WidgetTester t, int step) async {
  final setupSettings = <String, dynamic>{
    'draft': {
      'step': step,
      'planName': '50 / 30 / 20',
      'income': '25000',
      'buckets': [
        {
          'id': 'needs',
          'name': 'Needs',
          'percentage': 50,
          'type': 'spending',
          'categories': [
            {'name': 'Food', 'amountMinor': 1250000}
          ]
        },
        {
          'id': 'wants',
          'name': 'Wants',
          'percentage': 30,
          'type': 'spending',
          'categories': [
            {'name': 'Shopping', 'amountMinor': 750000}
          ]
        },
        {
          'id': 'savings',
          'name': 'Savings',
          'percentage': 20,
          'type': 'saving',
          'categories': [
            {'name': 'Savings', 'amountMinor': 500000}
          ]
        },
      ]
    }
  };
  await t.pumpWidget(capture(
    ProviderScope(
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: QuickSetupPage(settings: setupSettings),
      ),
    ),
    activeViewport,
  ));
}

Future<void> pumpShell(WidgetTester t, bool empty, int tab) async {
  await t.pumpWidget(capture(
      scope(
          empty: empty,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport), home: const HomeShell())),
      activeViewport));
  await t.pumpAndSettle();
  if (tab > 0) {
    final labels = activeViewport.size.width >= 900
        ? ['Overview', 'Transactions', 'Budgets', 'Analysis']
        : ['Home', 'Activity', 'Budgets', 'Analysis'];
    final f = find.text(labels[tab]);
    if (f.evaluate().isNotEmpty) await t.tap(f.last);
    await t.pumpAndSettle();
  }
}

Future<void> pumpAdd(WidgetTester t) async {
  await t.pumpWidget(capture(
      scope(
          empty: false,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport),
              home: Builder(
                  builder: (c) => Scaffold(
                      body: FilledButton(
                          onPressed: () => AddTransactionDialog.show(c),
                          child: const Text('Open add transaction')))))),
      activeViewport));
  await t.tap(find.text('Open add transaction'));
  await t.pumpAndSettle();
}

Future<void> pumpBackup(WidgetTester t) async {
  await t.pumpWidget(capture(
      scope(
          empty: false,
          child: MaterialApp(
              theme: snapshotTheme(activeViewport),
              home: Builder(
                  builder: (c) => Scaffold(
                      body: FilledButton(
                          onPressed: () => BackupDialog.show(c),
                          child: const Text('Open backup')))))),
      activeViewport));
  await t.tap(find.text('Open backup'));
  await t.pumpAndSettle();
}

Future<void> pumpBackupRestore(WidgetTester t) async {
  await pumpBackup(t);
  await t.tap(find.text('Restore Backup'));
  await t.pumpAndSettle();
}

Future<void> pumpAbout(WidgetTester t) async {
  await t.pumpWidget(capture(
      MaterialApp(
          theme: snapshotTheme(activeViewport),
          home: Builder(
              builder: (c) => Scaffold(
                  body: FilledButton(
                      onPressed: () => AboutScreen.show(c),
                      child: const Text('Open about'))))),
      activeViewport));
  await t.tap(find.text('Open about'));
  await t.pumpAndSettle();
}

Future<void> pumpMenu(WidgetTester t) async {
  await t.pumpWidget(capture(
    scope(
      empty: false,
      child: MaterialApp(
        theme: snapshotTheme(activeViewport),
        home: const HomeShell(),
      ),
    ),
    activeViewport,
  ));
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Profile and menu'));
  await t.pumpAndSettle();
}

String? _textLabelFromWidget(Widget? widget) {
  if (widget is Text) {
    return widget.data ?? widget.textSpan?.toPlainText();
  }
  return null;
}

String? _firstTextInSubtree(Element element) {
  String? label;
  void visit(Element child) {
    if (label != null) return;
    final text = _textLabelFromWidget(child.widget);
    if (text != null && text.trim().isNotEmpty) {
      label = text;
      return;
    }
    child.visitChildElements(visit);
  }

  element.visitChildElements(visit);
  return label;
}

Map<String, Size> _controlRenderSizes(WidgetTester tester) {
  final sizes = <String, List<Size>>{};
  for (final element in tester.allElements) {
    final widget = element.widget;
    String? label;
    if (widget is TextField) {
      label = widget.decoration?.labelText;
    } else if (widget is IconButton) {
      label = widget.tooltip;
    } else if (widget is NavigationDestination) {
      label = widget.label;
    } else if (widget is ListTile) {
      label = _textLabelFromWidget(widget.title);
    } else if (widget is FilterChip ||
        widget is ChoiceChip ||
        widget is RawChip) {
      label = _firstTextInSubtree(element);
    } else if (widget is FilledButton ||
        widget is ElevatedButton ||
        widget is OutlinedButton ||
        widget is TextButton) {
      label = _firstTextInSubtree(element);
    }

    if (label == null || label.trim().isEmpty) continue;
    final render = element.findRenderObject();
    if (render is RenderBox && render.attached && render.hasSize) {
      sizes.putIfAbsent(label, () => <Size>[]).add(render.size);
    }
  }

  return {
    for (final entry in sizes.entries)
      entry.key: Size(
        entry.value.map((size) => size.width).reduce(math.min),
        entry.value.map((size) => size.height).reduce(math.min),
      ),
  };
}

String buildReport(WidgetTester t, Viewport v, String scenario,
    List<FlutterErrorDetails> errors) {
  final b = StringBuffer()
    ..writeln('MIZAN UI SNAPSHOT AUDIT')
    ..writeln('Scenario: $scenario')
    ..writeln('Configuration: ${v.name}')
    ..writeln(
        'Viewport: ${v.size.width.toInt()} × ${v.size.height.toInt()} logical px')
    ..writeln('Brightness: ${v.dark ? 'dark' : 'light'}')
    ..writeln('Text scale: ${v.scale}\n')
    ..writeln('VISIBLE TEXT (widget traversal order)');
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    final s = w.data ?? w.textSpan?.toPlainText();
    if (s != null && s.trim().isNotEmpty) b.writeln('- $s');
  }
  b.writeln(
      '\nSEMANTICS TREE (label / role / actions / semantics and control bounds)');
  final controlRenderSizes = _controlRenderSizes(t);
  final root = t.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    b.writeln('[No semantics tree produced]');
  } else {
    void walk(SemanticsNode n, int d) {
      final x = n.getSemanticsData();
      final role = x.hasFlag(SemanticsFlag.isButton)
          ? 'button'
          : x.hasFlag(SemanticsFlag.isTextField)
              ? 'text field'
              : x.hasFlag(SemanticsFlag.isHeader)
                  ? 'header'
                  : x.hasFlag(SemanticsFlag.isLink)
                      ? 'link'
                      : 'node';
      final isInteractive = x.hasAction(SemanticsAction.tap) ||
          x.hasAction(SemanticsAction.longPress);
      final label = x.label.isNotEmpty ? x.label : x.tooltip;
      final renderSize = controlRenderSizes[label];
      final targetWidth = renderSize?.width ?? n.rect.width;
      final targetHeight = renderSize?.height ?? n.rect.height;
      final isSmallTarget =
          isInteractive && (targetWidth < 48 || targetHeight < 48);
      final semanticsBounds =
          '${n.rect.width.toStringAsFixed(1)}×${n.rect.height.toStringAsFixed(1)}';
      final controlBounds = renderSize == null
          ? 'control=unmatched'
          : 'control=${renderSize.width.toStringAsFixed(1)}×${renderSize.height.toStringAsFixed(1)}';
      b.writeln(
        '${'  ' * d}- ${label.isEmpty ? '(no label)' : label} | $role | ${x.hasAction(SemanticsAction.tap) ? 'tap ' : ''}${x.hasAction(SemanticsAction.longPress) ? 'longPress' : ''} | semantics=$semanticsBounds | $controlBounds${isSmallTarget ? ' [FLAG: rendered control below 48×48]' : ''}',
      );
      n.visitChildren((c) {
        walk(c, d + 1);
        return true;
      });
    }

    walk(root, 0);
  }
  b.writeln(
      '\nDECORATIVE ELEMENTS (not independent controls; excluded from tap-target scoring)');
  for (final e in find.byType(Icon).evaluate()) {
    final render = e.findRenderObject();
    if (render is RenderBox &&
        render.hasSize &&
        (render.size.width < 48 || render.size.height < 48)) {
      final icon = e.widget as Icon;
      b.writeln(
        '- Icon glyph codePoint=${icon.icon?.codePoint ?? 'unknown'}: ${render.size.width.toStringAsFixed(1)}×${render.size.height.toStringAsFixed(1)} (decorative glyph; actionable parent, if any, is measured in the semantics tree)',
      );
    }
  }
  b.writeln(
      'Only labeled tap/long-press semantics nodes are scored; target dimensions use the matching interactive widget RenderBox, while semantic bounds remain visible for diagnostics.');
  final theme = Theme.of(t.element(find.byType(Scaffold).first));
  final c = theme.colorScheme;
  b.writeln('\nKEY COLORS AND CONTRAST');
  contrast(b, 'onSurface / surface', c.onSurface, c.surface);
  contrast(b, 'onSurfaceVariant / surface', c.onSurfaceVariant, c.surface);
  contrast(b, 'onPrimary / primary', c.onPrimary, c.primary);
  contrast(b, 'onSecondary / secondary', c.onSecondary, c.secondary);
  b.writeln(
      'Text widget foregrounds against their nearest Material background:');
  final textThresholds = <String, double>{};
  final textColors = <String, Color>{};
  final textBackgrounds = <String, Color>{};
  final textDescriptions = <String, Set<String>>{};
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final foreground = style.color ?? c.onSurface;
    final textValue = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    final backgrounds = resolvePaintedBackgrounds(
      element,
      Theme.of(element).scaffoldBackgroundColor,
    );
    final fontSize = style.fontSize ?? 14;
    final isLarge = fontSize >= 24 ||
        (fontSize >= 18.66 &&
            (style.fontWeight ?? FontWeight.normal).index >=
                FontWeight.w700.index);
    final threshold = isLarge ? 3.0 : 4.5;
    for (final background in backgrounds) {
      final key = '${hex(foreground)}/${hex(background)}';
      textThresholds[key] = math.max(textThresholds[key] ?? 0, threshold);
      textColors[key] = foreground;
      textBackgrounds[key] = background;
      textDescriptions.putIfAbsent(key, () => <String>{}).add(textValue);
    }
  }
  for (final key in textThresholds.keys) {
    final foreground = textColors[key]!;
    final background = textBackgrounds[key]!;
    final ratio = contrastRatio(foreground, background);
    final threshold = textThresholds[key]!;
    final samples = (textDescriptions[key] ?? const <String>{})
        .where((value) => value.trim().isNotEmpty)
        .take(3)
        .join(' | ');
    b.writeln(
      '- text="${samples.replaceAll('"', '\\"')}" fg=${hex(foreground)} bg=${hex(background)} ratio=${ratio.toStringAsFixed(2)}:1 threshold=${threshold.toStringAsFixed(1)}:1${ratio < threshold ? ' [FLAG: below WCAG AA]' : ''}',
    );
  }
  b.writeln('\nLAYOUT OVERFLOW / CLIPPING EXCEPTIONS');
  if (errors.isEmpty) {
    b.writeln('None captured during pump.');
  } else {
    for (final e in errors) {
      b.writeln('[FLAG] ${e.exception}');
      if (e.context != null) {
        b.writeln('  Context: ${e.context!.toDescription()}');
      }
      final details = e.toString().split('\n');
      for (final line in details.skip(1).take(24)) {
        if (line.trim().isNotEmpty) b.writeln('  $line');
      }
    }
  }
  if (scenario.startsWith('dashboard_') && v.size.width == 375) {
    b.writeln(
        '\nDASHBOARD HEADER FIT DIAGNOSTIC (375 logical px; no layout changes)');
    final previousMonth = find.byTooltip('Previous month');
    final headerRows = find.ancestor(
      of: previousMonth,
      matching: find.byType(Row),
    );
    if (headerRows.evaluate().isNotEmpty) {
      final headerRow = headerRows.first;
      final rowRect = t.getRect(headerRow);
      b.writeln(
          '- Header Row: ${rowRect.width.toStringAsFixed(1)}×${rowRect.height.toStringAsFixed(1)}; right edge=${rowRect.right.toStringAsFixed(1)}');
      final monthLabel =
          find.text(DateFormat('MMM yyyy').format(DateTime.now()));
      final widgets = <String, Finder>{
        'brand title Text (mizan)': find.text('mizan'),
        'previous month IconButton': previousMonth,
        'month selector Text': monthLabel,
        'next month IconButton': find.byTooltip('Next month'),
        'profile/menu IconButton': find.byTooltip('Profile and menu'),
      };
      for (final entry in widgets.entries) {
        if (entry.value.evaluate().isEmpty) continue;
        final rect = t.getRect(entry.value.first);
        final left = math.max(0.0, rowRect.left - rect.left);
        final right = math.max(0.0, rect.right - rowRect.right);
        b.writeln(
          '- ${entry.key}: rect=(${rect.left.toStringAsFixed(1)}, ${rect.top.toStringAsFixed(1)}, ${rect.width.toStringAsFixed(1)}×${rect.height.toStringAsFixed(1)}); outside header row left=${left.toStringAsFixed(1)} right=${right.toStringAsFixed(1)}${left > 0 || right > 0 ? ' [FLAG: child extends beyond header Row]' : ''}',
        );
      }
    } else {
      b.writeln('[Header Row not found from Previous month control]');
    }
  }

  final homeShell = find.byType(HomeShell);
  final setupPage = find.byType(QuickSetupPage);
  final dialog = find.byType(Dialog);
  final rootElement = homeShell.evaluate().isNotEmpty
      ? t.element(homeShell.first)
      : setupPage.evaluate().isNotEmpty
          ? t.element(setupPage.first)
          : dialog.evaluate().isNotEmpty
              ? t.element(dialog.first)
              : t.element(find.byType(Scaffold).first);
  const frameworkWrappers = <String>{
    'MediaQuery',
    'Theme',
    'ScrollNotificationObserver',
    'AnimatedPhysicalModel',
    'PhysicalModel',
    'Viewport',
    'SliverPadding',
    'SliverFillRemaining',
    'CustomScrollView',
    'Scrollable',
    'ScrollView',
    'RawGestureDetector',
    'MouseRegion',
    'RepaintBoundary',
    'ClipRect',
    'ClipPath',
    'DefaultSelectionStyle',
    'ProviderScope',
    'UncontrolledProviderScope',
    'HeroControllerScope',
    'RootRestorationScope',
    'InheritedProviderScope',
    'FocusTraversalGroup',
    'Actions',
    'Shortcuts',
    'RestorationScope',
    'InheritedTheme',
    'InheritedWidget',
    'InheritedModel',
    'AnimatedBuilder',
    'StatefulBuilder',
    'CupertinoTheme',
    'InheritedCupertinoTheme',
    'IconTheme',
    'MaterialApp',
    'WidgetsApp',
    'Builder',
    'Directionality',
    'Localizations',
    'DefaultTextStyle',
    'Focus',
    'Semantics',
    'SafeArea',
    'Scaffold',
    'Material',
    'InkWell',
    'Padding',
    'Container',
    'Column',
    'Row',
    'Stack',
    'Positioned',
    'Align',
    'Center',
    'Expanded',
    'Flexible',
    'SizedBox',
    'ConstrainedBox',
    'DecoratedBox',
    'ClipRRect',
    'Card',
    'ListView',
    'SingleChildScrollView',
    'Wrap',
    'Text',
    'Icon',
    'Image',
    'Divider',
    'Spacer',
    'LayoutBuilder',
    'CustomPaint',
    'GestureDetector',
    'Listener',
    'IgnorePointer',
    'Opacity',
    'AnimatedContainer',
    'AnimatedPadding',
    'AnimatedSwitcher',
    'AnimatedSize',
    'IntrinsicHeight',
    'IntrinsicWidth',
    'AspectRatio',
    'FractionallySizedBox',
    'OverflowBox',
    'LimitedBox',
    'Transform',
    'Tooltip',
    'Hero',
    'Navigator',
    'Overlay',
    'OverlayEntry',
    'SliverToBoxAdapter',
    'SliverList',
    'ScrollConfiguration',
    'Scrollbar',
    'PrimaryScrollController',
    'InputDecorator',
    'TextFormField',
    'Form',
    'Radio',
    'Checkbox',
    'Switch',
    'Slider',
    'DropdownButton',
    'PopupMenuButton',
    'NavigationBar',
    'NavigationDestination',
  };
  void outline(Element e, int d) {
    if (d > 5) return;
    final name = e.widget.runtimeType.toString();
    final isFrameworkInternal = name.startsWith('_') ||
        name.startsWith('NotificationListener<') ||
        name.contains('RenderObject') ||
        frameworkWrappers.contains(name);
    if (!isFrameworkInternal) {
      b.writeln('${'  ' * d}- $name');
    }
    e.visitChildren(
      (child) => outline(child, d + (isFrameworkInternal ? 0 : 1)),
    );
  }

  outline(rootElement, 0);
  return b.toString();
}

List<List<Color>> _paintLayers(Element element) {
  final layers = <List<Color>>[];
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    List<Color>? colors;
    if (widget is Material) {
      if (widget.color != null) {
        colors = [widget.color!];
      } else if (widget.type != MaterialType.transparency) {
        colors = [Theme.of(ancestor).colorScheme.surface];
      }
    } else if (widget is FilledButton ||
        widget is ElevatedButton ||
        widget is OutlinedButton ||
        widget is TextButton) {
      final background = _buttonBackgroundColor(widget, Theme.of(ancestor));
      if (background != null) colors = [background];
    } else if (widget is RawChip && widget.selected) {
      colors = [
        widget.selectedColor ??
            Theme.of(ancestor).colorScheme.secondaryContainer,
      ];
    } else if (widget is FilterChip && widget.selected) {
      colors = [
        widget.selectedColor ??
            Theme.of(ancestor).colorScheme.secondaryContainer,
      ];
    } else if (widget is ChoiceChip && widget.selected) {
      colors = [
        widget.selectedColor ??
            Theme.of(ancestor).colorScheme.secondaryContainer,
      ];
    } else if (widget is ColoredBox) {
      colors = [widget.color];
    } else if (widget is DecoratedBox) {
      colors = _decorationColors(widget.decoration);
    } else if (widget is Ink) {
      colors = _decorationColors(widget.decoration);
    }
    if (colors != null && colors.isNotEmpty) {
      layers.add(colors.where((color) => color.alpha > 0).toList());
    }
    return true;
  });
  return layers.where((layer) => layer.isNotEmpty).toList();
}

Color? _buttonBackgroundColor(Widget widget, ThemeData theme) {
  ButtonStyle? style;
  if (widget is FilledButton) {
    style = widget.style ?? theme.filledButtonTheme.style;
  } else if (widget is ElevatedButton) {
    style = widget.style ?? theme.elevatedButtonTheme.style;
  } else if (widget is OutlinedButton) {
    style = widget.style ?? theme.outlinedButtonTheme.style;
  } else if (widget is TextButton) {
    style = widget.style ?? theme.textButtonTheme.style;
  }

  final background = style?.backgroundColor?.resolve(const <MaterialState>{});
  if (background != null && background.alpha > 0) return background;
  if (widget is FilledButton || widget is ElevatedButton) {
    return theme.colorScheme.primary;
  }
  return null;
}

List<Color>? _decorationColors(Decoration? decoration) {
  if (decoration is! BoxDecoration) return null;
  if (decoration.gradient != null) return decoration.gradient!.colors;
  if (decoration.color != null) return [decoration.color!];
  return null;
}

List<Color> resolvePaintedBackgrounds(Element element, Color fallback) {
  var backgrounds = <Color>[fallback];
  final layers = _paintLayers(element);
  for (final layer in layers.reversed) {
    backgrounds = [
      for (final background in backgrounds)
        for (final paint in layer) Color.alphaBlend(paint, background),
    ];
  }
  return backgrounds.isEmpty ? [fallback] : backgrounds;
}

bool _isPhase3AScreen(String scenario) =>
    scenario.startsWith('dashboard_') ||
    scenario == 'add_transaction_sheet' ||
    scenario.startsWith('transactions_') ||
    scenario == 'profile_menu';

List<String> _phase3AAcceptanceFailures(String report) {
  final failures = <String>[];
  final lines = report.split('\n');
  failures.addAll(lines
      .where((line) => line.contains('[FLAG: below WCAG AA]'))
      .map((line) => 'Contrast: $line'));
  failures.addAll(lines
      .where((line) =>
          line.contains('[FLAG: interactive semantics target below 48×48]'))
      .map((line) => 'Small control: $line'));
  failures.addAll(lines
      .where((line) =>
          line.contains('(no label) |') &&
          (line.contains('| tap') || line.contains('| longPress')))
      .map((line) => 'Unlabeled button: $line'));
  final overflowPattern = RegExp(
    r'RenderFlex overflowed|overflowed by|RenderBox was not laid out|BoxConstraints forces an infinite|overflow',
    caseSensitive: false,
  );
  failures.addAll(lines
      .where(
          (line) => line.startsWith('[FLAG]') && overflowPattern.hasMatch(line))
      .map((line) => 'Layout overflow: $line'));
  return failures;
}

void contrast(StringBuffer b, String label, Color fg, Color bg) {
  final ratio = contrastRatio(fg, bg);
  b.writeln(
      '- $label: fg=${hex(fg)} bg=${hex(bg)} ratio=${ratio.toStringAsFixed(2)}:1${ratio < 4.5 ? ' [FLAG: below WCAG AA 4.5:1]' : ''}');
}

double contrastRatio(Color a, Color b) {
  final x = luminance(a), y = luminance(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

double luminance(Color c) {
  double f(int v) {
    final x = v / 255;
    return x <= .04045
        ? x / 12.92
        : math.pow((x + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * f(c.red) + .7152 * f(c.green) + .0722 * f(c.blue);
}

String hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

void writeSummary() {
  final root = Directory('docs/ui_snapshots');
  final reports = root.existsSync()
      ? root
          .listSync()
          .whereType<File>()
          .where(
            (file) => file.path.endsWith('.txt'),
          )
          .toList()
      : <File>[];

  final tapTargets = <String, Set<String>>{};
  final decorativeGlyphs = <String, Set<String>>{};
  final contrastPairs = <String, Set<String>>{};
  final layoutIssues = <String, Set<String>>{};

  String screenName(String scenario) {
    if (scenario.startsWith('setup_step_')) return 'setup wizard';
    if (scenario == 'add_transaction_sheet') return 'add transaction';
    if (scenario == 'profile_menu') return 'profile menu';
    if (scenario == 'backup_restore') return 'backup restore';
    return scenario.replaceAll('_empty', '').replaceAll('_populated', '');
  }

  for (final file in reports) {
    final name = file.uri.pathSegments.last;
    final scenario = name.split('__').first;
    final screen = screenName(scenario);
    tapTargets.putIfAbsent(screen, () => <String>{});
    decorativeGlyphs.putIfAbsent(screen, () => <String>{});
    contrastPairs.putIfAbsent(screen, () => <String>{});
    layoutIssues.putIfAbsent(screen, () => <String>{});

    for (final line in file.readAsLinesSync()) {
      if (line.contains('[FLAG: interactive semantics target below 48×48]')) {
        final parts = line.trim().replaceFirst(RegExp(r'^- '), '').split(' | ');
        final label = parts.isNotEmpty ? parts[0] : 'unlabelled control';
        final role = parts.length > 1 ? parts[1] : 'control';
        tapTargets[screen]!.add('$label ($role)');
      } else if (line.trim().startsWith('- Icon glyph codePoint=')) {
        decorativeGlyphs[screen]!.add(line.trim().split(':').first);
      } else if (line.contains('[FLAG: below WCAG AA]')) {
        final fg = RegExp(r'fg=(#[0-9A-Fa-f]+)').firstMatch(line)?.group(1);
        final bg = RegExp(r'bg=(#[0-9A-Fa-f]+)').firstMatch(line)?.group(1);
        if (fg != null && bg != null) {
          contrastPairs[screen]!.add('$fg on $bg');
        }
      } else if (line.contains('[FLAG: child extends beyond header Row]')) {
        final widget =
            line.trim().replaceFirst(RegExp(r'^- '), '').split(':').first;
        layoutIssues[screen]!.add('Dashboard header child overflow: $widget');
      } else if (line.trim().startsWith('Context:')) {
        final context = line
            .trim()
            .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '#')
            .replaceAll(RegExp(r'\s+'), ' ');
        if (context != 'Context: during layout') {
          layoutIssues[screen]!.add(context);
        }
      } else if (line.startsWith('[FLAG]')) {
        final normalized = line
            .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '#')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        layoutIssues[screen]!.add(normalized);
      }
    }
  }

  final screens = <String>{
    ...tapTargets.keys,
    ...decorativeGlyphs.keys,
    ...contrastPairs.keys,
    ...layoutIssues.keys,
  }.toList()
    ..sort();
  final commitResult = Process.runSync('git', ['rev-parse', 'HEAD']);
  final commitSha = (commitResult.stdout as String).trim();
  final generatedDate = DateTime.now().toIso8601String().split('T').first;
  final output = StringBuffer()
    ..writeln('# UI snapshot audit summary')
    ..writeln()
    ..writeln('- Commit: $commitSha')
    ..writeln('- Date: $generatedDate')
    ..writeln(
        '- IBM Plex Sans: ${snapshotFontLoaded ? 'loaded' : 'NOT LOADED'}')
    ..writeln(
        '- Material icon font: ${snapshotIconFontLoaded ? 'loaded' : 'NOT LOADED'}')
    ..writeln()
    ..writeln('Generated from ${reports.length} viewport reports.')
    ..writeln('Findings are deduplicated across viewport/theme configurations.')
    ..writeln(
        'Tap-target scoring includes real actionable semantics nodes only; decorative icon glyphs are listed separately in each report.')
    ..writeln()
    ..writeln('## Unique findings by screen')
    ..writeln()
    ..writeln(
        '| Screen | Small actionable controls | Decorative glyphs (not controls) | WCAG AA color pairs | Layout signatures |')
    ..writeln('|---|---:|---:|---:|---:|');

  for (final screen in screens) {
    output.writeln(
      '| $screen | ${tapTargets[screen]?.length ?? 0} | ${decorativeGlyphs[screen]?.length ?? 0} | ${contrastPairs[screen]?.length ?? 0} | ${layoutIssues[screen]?.length ?? 0} |',
    );
  }

  void section(String title, Map<String, Set<String>> values) {
    output.writeln();
    output.writeln('## $title');
    output.writeln();
    for (final screen in screens) {
      final items = values[screen] ?? const <String>{};
      if (items.isEmpty) continue;
      output.writeln('### $screen');
      for (final item in items.toList()..sort()) {
        output.writeln('- $item');
      }
      output.writeln();
    }
  }

  section('Small real controls (unique labels/roles)', tapTargets);
  section('WCAG AA contrast failures (unique foreground/background pairs)',
      contrastPairs);
  section('Layout overflow signatures (deduplicated)', layoutIssues);

  File('docs/ui_snapshots/SUMMARY.md').writeAsStringSync(output.toString());
}
