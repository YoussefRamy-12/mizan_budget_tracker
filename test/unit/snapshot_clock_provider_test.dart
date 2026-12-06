import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:budget_glass/features/dashboard/presentation/providers/safe_to_spend_providers.dart';
import 'package:budget_glass/features/recurring/presentation/providers/recurring_providers.dart';

void main() {
  test('the shared clock provider defaults to the real local date', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(recurringClockProvider, same(safeToSpendClockProvider));

    final today = DateUtils.dateOnly(DateTime.now());
    final providedToday =
        DateUtils.dateOnly(container.read(safeToSpendClockProvider)());

    expect(providedToday, today);
  });
}
