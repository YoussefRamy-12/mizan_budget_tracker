import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../features/onboarding/presentation/pages/quick_setup_gate.dart';
import 'theme_provider.dart';

class BudgetGlassApp extends ConsumerWidget {
  const BudgetGlassApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mizan — Budget Tracker',
      themeMode: mode,
      theme: AppTheme.buildTheme(Brightness.light),
      darkTheme: AppTheme.buildTheme(Brightness.dark),
      home: const QuickSetupGate(),
    );
  }
}
