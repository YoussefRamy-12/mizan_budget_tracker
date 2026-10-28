import 'package:flutter/material.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/domain/entities/money_transaction.dart';
import '../../../transactions/domain/entities/tx_type.dart';

abstract final class DefaultSeedData {
  static List<BudgetCategory> createDefaultCategories() => [
        BudgetCategory(
          id: 'food',
          name: 'Food & Drinks',
          iconCode: Icons.restaurant.codePoint,
          colorValue: const Color(0xFFFF9F68).toARGB32(),
          monthlyLimit: 3000,
        ),
        BudgetCategory(
          id: 'transport',
          name: 'Transport',
          iconCode: Icons.directions_bus.codePoint,
          colorValue: const Color(0xFF66B8F0).toARGB32(),
          monthlyLimit: 1500,
        ),
        BudgetCategory(
          id: 'shopping',
          name: 'Shopping',
          iconCode: Icons.shopping_bag.codePoint,
          colorValue: const Color(0xFFB19CFF).toARGB32(),
          monthlyLimit: 2000,
        ),
        BudgetCategory(
          id: 'bills',
          name: 'Bills',
          iconCode: Icons.receipt_long.codePoint,
          colorValue: const Color(0xFFFF7C85).toARGB32(),
          monthlyLimit: 1800,
        ),
        BudgetCategory(
          id: 'health',
          name: 'Health',
          iconCode: Icons.favorite.codePoint,
          colorValue: const Color(0xFF45C7A5).toARGB32(),
          monthlyLimit: 800,
        ),
        BudgetCategory(
          id: 'fun',
          name: 'Fun',
          iconCode: Icons.sports_esports.codePoint,
          colorValue: const Color(0xFFF2C45D).toARGB32(),
          monthlyLimit: 700,
        ),
        BudgetCategory(
          id: 'other',
          name: 'Other',
          iconCode: Icons.more_horiz.codePoint,
          colorValue: const Color(0xFF9AA4B8).toARGB32(),
          monthlyLimit: 1000,
        ),
      ];

  static List<MoneyTransaction> createDefaultTransactions(
      [DateTime? baseDate]) {
    final now = baseDate ?? DateTime.now();
    return [
      MoneyTransaction(
        id: 'demo1',
        title: 'Coffee',
        categoryId: 'food',
        amount: 85,
        type: TxType.expense,
        date: DateTime(now.year, now.month, now.day, 9, 20),
      ),
      MoneyTransaction(
        id: 'demo2',
        title: 'Metro & ride',
        categoryId: 'transport',
        amount: 45,
        type: TxType.expense,
        date: DateTime(now.year, now.month, now.day - 1, 17, 10),
      ),
      MoneyTransaction(
        id: 'demo3',
        title: 'Monthly salary',
        categoryId: 'income',
        amount: 10000,
        type: TxType.income,
        date: DateTime(now.year, now.month, 1),
      ),
      MoneyTransaction(
        id: 'demo4',
        title: 'Groceries',
        categoryId: 'food',
        amount: 430,
        type: TxType.expense,
        date: DateTime(now.year, now.month, now.day - 2),
      ),
    ];
  }
}
