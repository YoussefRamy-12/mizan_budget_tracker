class BudgetPlanCalculator {
  /// Uses largest remainder allocation so integer piastres always sum exactly.
  static List<int> splitByWeights(int totalMinor, List<int> weights) {
    if (totalMinor < 0 || weights.isEmpty || weights.any((w) => w <= 0)) {
      throw ArgumentError(
          'A non-negative amount and positive weights are required.');
    }
    final weightTotal = BigInt.from(
      weights.fold<int>(0, (sum, value) => sum + value),
    );
    final floors = <int>[];
    final remainders = <BigInt>[];
    for (final weight in weights) {
      final product = BigInt.from(totalMinor) * BigInt.from(weight);
      floors.add((product ~/ weightTotal).toInt());
      remainders.add(product.remainder(weightTotal));
    }
    var remaining = totalMinor - floors.fold<int>(0, (a, b) => a + b);
    final order = List<int>.generate(weights.length, (index) => index)
      ..sort((a, b) {
        final byRemainder = remainders[b].compareTo(remainders[a]);
        return byRemainder != 0 ? byRemainder : a.compareTo(b);
      });
    for (var i = 0; i < remaining; i++) {
      floors[order[i]]++;
    }
    return floors;
  }

  static List<int> allocateBuckets(int incomeMinor, List<int> percentages) {
    if (percentages.fold<int>(0, (a, b) => a + b) != 100) {
      throw ArgumentError('Plan percentages must total exactly 100.');
    }
    return splitByWeights(incomeMinor, percentages);
  }

  static List<int> splitBucketEqually(int bucketMinor, int categoryCount) {
    if (categoryCount <= 0) {
      throw ArgumentError('A bucket must contain at least one category.');
    }
    return splitByWeights(bucketMinor, List<int>.filled(categoryCount, 1));
  }

  /// Applies manual category amounts; they must balance to the bucket exactly.
  static void validateCategoryAmounts(int bucketMinor, List<int> amounts) {
    if (amounts.isEmpty ||
        amounts.any((amount) => amount < 0) ||
        amounts.fold<BigInt>(
                BigInt.zero, (sum, amount) => sum + BigInt.from(amount)) !=
            BigInt.from(bucketMinor)) {
      throw ArgumentError(
          'Category amounts must balance exactly to the bucket.');
    }
  }
}
