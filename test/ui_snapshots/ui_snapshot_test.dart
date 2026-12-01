@Tags(['ui-snapshot'])
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
  Viewport('tablet_dark', Size(820, 1180), true),
  Viewport('desktop_dark', Size(1280, 800), true),
];
late Viewport activeViewport;
late SharedPreferences prefs;

const snapshotFontFamily = 'IBM Plex Sans';
var snapshotFontLoaded = false;

Future<void> loadSnapshotFont() async {
  if (snapshotFontLoaded) return;
  final fontFile = File('test/ui_snapshots/fonts/IBMPlexSans-Regular.ttf');
  if (!fontFile.existsSync()) {
    throw StateError('Snapshot font is missing. Run scripts/ensure_snapshot_font.ps1 first.');
  }
  final bytes = fontFile.readAsBytesSync();
  final loader = FontLoader(snapshotFontFamily)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  snapshotFontLoaded = true;
}

ThemeData snapshotTheme(Viewport viewport) => AppTheme.buildTheme(
      viewport.dark ? Brightness.dark : Brightness.light,
    ).copyWith(fontFamily: snapshotFontFamily);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
        child: Theme(
            data: snapshotTheme(v),
            child: child)));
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
              theme: snapshotTheme(activeViewport),
              home: const HomeShell())),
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
    MaterialApp(
      theme: snapshotTheme(activeViewport),
      home: Scaffold(
        body: Center(
          child: PopupMenuButton<String>(
            tooltip: 'Appearance and information',
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'system', child: Text('System theme')),
              PopupMenuItem(value: 'light', child: Text('Light theme')),
              PopupMenuItem(value: 'dark', child: Text('Dark theme')),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'budget_plan',
                child: Text('Manage budget plan'),
              ),
              PopupMenuItem(
                value: 'export_plan',
                child: Text('Export budget plan'),
              ),
              PopupMenuItem(value: 'about', child: Text('About Mizan')),
            ],
          ),
        ),
      ),
    ),
    activeViewport,
  ));
  await t.tap(find.byTooltip('Appearance and information'));
  await t.pumpAndSettle();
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
  b.writeln('\nSEMANTICS TREE (label / role / actions)');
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
      final isSmallTarget =
          isInteractive && (n.rect.width < 48 || n.rect.height < 48);
      b.writeln(
        '${'  ' * d}- ${x.label.isEmpty ? '(no label)' : x.label} | $role | ${x.hasAction(SemanticsAction.tap) ? 'tap ' : ''}${x.hasAction(SemanticsAction.longPress) ? 'longPress' : ''} | ${n.rect.width.toStringAsFixed(1)}×${n.rect.height.toStringAsFixed(1)}${isSmallTarget ? ' [FLAG: interactive semantics target below 48×48]' : ''}',
      );
      n.visitChildren((c) {
        walk(c, d + 1);
        return true;
      });
    }

    walk(root, 0);
  }
  b.writeln('\nDECORATIVE ELEMENTS (not independent controls; excluded from tap-target scoring)');
  for (final e in find.byType(Icon).evaluate()) {
    final render = e.findRenderObject();
    if (render is RenderBox && render.hasSize &&
        (render.size.width < 48 || render.size.height < 48)) {
      final icon = e.widget as Icon;
      b.writeln(
        '- Icon glyph codePoint=${icon.icon?.codePoint ?? 'unknown'}: ${render.size.width.toStringAsFixed(1)}×${render.size.height.toStringAsFixed(1)} (decorative glyph; actionable parent, if any, is measured in the semantics tree)',
      );
    }
  }
  b.writeln('Only semantics nodes with tap/long-press actions are treated as real controls.');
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
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final foreground = style.color ?? c.onSurface;
    var background = c.surface;
    element.visitAncestorElements((ancestor) {
      final ancestorWidget = ancestor.widget;
      if (ancestorWidget is Material &&
          ancestorWidget.color != null &&
          ancestorWidget.color!.alpha > 0) {
        background = Color.alphaBlend(ancestorWidget.color!, c.surface);
        return false;
      }
      return true;
    });
    final fontSize = style.fontSize ?? 14;
    final isLarge = fontSize >= 24 ||
        (fontSize >= 18.66 &&
            (style.fontWeight ?? FontWeight.normal).index >=
                FontWeight.w700.index);
    final threshold = isLarge ? 3.0 : 4.5;
    final key = '${hex(foreground)}/${hex(background)}';
    textThresholds[key] = math.max(textThresholds[key] ?? 0, threshold);
    textColors[key] = foreground;
    textBackgrounds[key] = background;
  }
  for (final key in textThresholds.keys) {
    final foreground = textColors[key]!;
    final background = textBackgrounds[key]!;
    final ratio = contrastRatio(foreground, background);
    final threshold = textThresholds[key]!;
    b.writeln(
      '- fg=${hex(foreground)} bg=${hex(background)} ratio=${ratio.toStringAsFixed(2)}:1 threshold=${threshold.toStringAsFixed(1)}:1${ratio < threshold ? ' [FLAG: below WCAG AA]' : ''}',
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
    }
  }
  if (scenario.startsWith('dashboard_') && v.size.width == 375) {
    b.writeln('\nDASHBOARD HEADER FIT DIAGNOSTIC (375 logical px; no layout changes)');
    final previousMonth = find.byTooltip('Previous month');
    final headerRows = find.ancestor(
      of: previousMonth,
      matching: find.byType(Row),
    );
    if (headerRows.evaluate().isNotEmpty) {
      final headerRow = headerRows.first;
      final rowRect = t.getRect(headerRow);
      b.writeln('- Header Row: ${rowRect.width.toStringAsFixed(1)}×${rowRect.height.toStringAsFixed(1)}; right edge=${rowRect.right.toStringAsFixed(1)}');
      final monthLabel = find.byWidgetPredicate(
        (widget) => widget is Text &&
            RegExp(r'^[A-Z][a-z]{2} \\d{4}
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
              (f) => f.path.endsWith('.txt') && !f.path.endsWith('SUMMARY.md'))
          .toList()
      : <File>[];
  final findings = <String>[];
  for (final file in reports) {
    final lines = file.readAsLinesSync();
    final scenario = file.uri.pathSegments.last;
    for (final line in lines) {
      if (line.contains('[FLAG')) findings.add('- $scenario — $line');
    }
  }
  final output = StringBuffer()
    ..writeln('# UI snapshot audit summary')
    ..writeln()
    ..writeln('Generated from ${reports.length} scenario reports.')
    ..writeln()
    ..writeln('## Flagged problems')
    ..writeln();
  if (findings.isEmpty) {
    output.writeln(
        'No flagged small targets, WCAG contrast failures, or captured layout exceptions were found in the generated reports.');
  } else {
    for (final finding in findings) {
      output.writeln(finding);
    }
  }
  File('docs/ui_snapshots/SUMMARY.md').writeAsStringSync(output.toString());
}

bool isInteractiveWidget(Widget widget) {
  if (widget is ElevatedButton) return widget.onPressed != null;
  if (widget is FilledButton) return widget.onPressed != null;
  if (widget is OutlinedButton) return widget.onPressed != null;
  if (widget is TextButton) return widget.onPressed != null;
  if (widget is IconButton) return widget.onPressed != null;
  if (widget is FloatingActionButton) return widget.onPressed != null;
  if (widget is TextField) return true;
  if (widget is Checkbox) return widget.onChanged != null;
  if (widget is Switch) return widget.onChanged != null;
  if (widget is Slider) return widget.onChanged != null;
  if (widget is DropdownButton) return widget.onChanged != null;
  if (widget is PopupMenuButton) return widget.enabled;
  if (widget is NavigationBar) return true;
  return false;
}
).hasMatch(widget.data ?? ''),
      );
      final widgets = <String, Finder>{
        'brand title Text (mizan)': find.text('mizan'),
        'previous month IconButton': previousMonth,
        'month selector Text': monthLabel,
        'next month IconButton': find.byTooltip('Next month'),
        'backup IconButton': find.byTooltip('Backup & Restore'),
        'profile PopupMenuButton': find.byTooltip('Appearance and information'),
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

  b.writeln('\nWIDGET OUTLINE (top 6 levels; framework internals omitted)');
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
              (f) => f.path.endsWith('.txt') && !f.path.endsWith('SUMMARY.md'))
          .toList()
      : <File>[];
  final findings = <String>[];
  for (final file in reports) {
    final lines = file.readAsLinesSync();
    final scenario = file.uri.pathSegments.last;
    for (final line in lines) {
      if (line.contains('[FLAG')) findings.add('- $scenario — $line');
    }
  }
  final output = StringBuffer()
    ..writeln('# UI snapshot audit summary')
    ..writeln()
    ..writeln('Generated from ${reports.length} scenario reports.')
    ..writeln()
    ..writeln('## Flagged problems')
    ..writeln();
  if (findings.isEmpty) {
    output.writeln(
        'No flagged small targets, WCAG contrast failures, or captured layout exceptions were found in the generated reports.');
  } else {
    for (final finding in findings) {
      output.writeln(finding);
    }
  }
  File('docs/ui_snapshots/SUMMARY.md').writeAsStringSync(output.toString());
}

bool isInteractiveWidget(Widget widget) {
  if (widget is ElevatedButton) return widget.onPressed != null;
  if (widget is FilledButton) return widget.onPressed != null;
  if (widget is OutlinedButton) return widget.onPressed != null;
  if (widget is TextButton) return widget.onPressed != null;
  if (widget is IconButton) return widget.onPressed != null;
  if (widget is FloatingActionButton) return widget.onPressed != null;
  if (widget is TextField) return true;
  if (widget is Checkbox) return widget.onChanged != null;
  if (widget is Switch) return widget.onChanged != null;
  if (widget is Slider) return widget.onChanged != null;
  if (widget is DropdownButton) return widget.onChanged != null;
  if (widget is PopupMenuButton) return widget.enabled;
  if (widget is NavigationBar) return true;
  return false;
}
