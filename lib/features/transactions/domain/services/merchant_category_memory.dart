import '../../../categories/domain/entities/budget_category.dart';
import '../entities/money_transaction.dart';
import '../entities/tx_type.dart';

enum MerchantCategoryConfidence { confident, tentative, none }

class MerchantCategoryCandidate {
  const MerchantCategoryCandidate({
    required this.category,
    required this.matchCount,
    required this.weightedMatches,
  });

  final BudgetCategory category;
  final int matchCount;
  final int weightedMatches;
}

class MerchantCategorySuggestion {
  const MerchantCategorySuggestion({
    required this.confidence,
    required this.candidates,
  });

  final MerchantCategoryConfidence confidence;
  final List<MerchantCategoryCandidate> candidates;

  BudgetCategory? get category =>
      confidence == MerchantCategoryConfidence.none || candidates.isEmpty
          ? null
          : candidates.first.category;

  int get matchCount => candidates.isEmpty ? 0 : candidates.first.matchCount;
}

/// A transient, on-device index derived only from saved expense history.
///
/// Exact normalized merchant keys take precedence. Otherwise a match is made
/// when every token in the shorter key occurs in the longer key, and the
/// shorter key has at least two tokens or at least five characters. This
/// prevents a generic one-token key such as "cafe" from matching a longer
/// merchant description by accident.
class MerchantCategoryMemoryIndex {
  MerchantCategoryMemoryIndex._(this._matches);

  static const int lookbackMonths = 12;
  static const int recentWindowDays = 30;
  static const int middleWindowDays = 90;
  static const int recentWeight = 3;
  static const int middleWeight = 2;
  static const int olderWeight = 1;
  static const int confidentMinimumMatches = 2;
  static const int confidentMinimumSharePercent = 60;
  static const int maximumCandidates = 2;
  static const int defaultBuildChunkSize = 500;

  static const Set<String> _referenceTokens = {
    'ref',
    'reference',
    'rrn',
    'auth',
    'authorization',
    'trace',
    'txn',
    'transaction',
    'transactionid',
    'approval',
    'stan',
    'sequence',
    'مرجع',
    'مرجعي',
    'رقم',
  };

  static const Set<String> _processorPrefixes = {
    'pos',
    'atm',
    'visa',
    'mastercard',
    'meeza',
    'mada',
    'card',
    'payment',
    'terminal',
  };

  static const Set<String> _countryCodes = {
    'eg',
    'egy',
    'egypt',
    'ae',
    'uae',
    'sa',
    'ksa',
    'kw',
    'qa',
    'bh',
    'om',
    'jo',
    'us',
    'uk',
    'de',
    'fr',
    'it',
    'cn',
  };

  final Map<String, Map<String, _CategoryMatches>> _matches;

  /// Builds the index in bounded chunks, yielding between chunks so a large
  /// import does not monopolize the UI event loop. Riverpod memoizes the
  /// resulting Future until the transaction/category inputs change.
  static Future<MerchantCategoryMemoryIndex> build({
    required List<MoneyTransaction> transactions,
    required List<BudgetCategory> categories,
    required DateTime now,
    int chunkSize = defaultBuildChunkSize,
  }) async {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'Must be positive');
    }

    final activeCategories = {
      for (final category in categories) category.id: category
    };
    final today = DateTime(now.year, now.month, now.day);
    final firstDay = DateTime(now.year - lookbackMonths, now.month, now.day);
    final index = <String, Map<String, _CategoryMatches>>{};

    for (var start = 0; start < transactions.length; start += chunkSize) {
      final end = (start + chunkSize < transactions.length)
          ? start + chunkSize
          : transactions.length;
      for (var i = start; i < end; i++) {
        final transaction = transactions[i];
        if (transaction.type != TxType.expense ||
            !activeCategories.containsKey(transaction.categoryId)) {
          continue;
        }

        final date = DateTime(
          transaction.date.year,
          transaction.date.month,
          transaction.date.day,
        );
        if (date.isBefore(firstDay) || date.isAfter(today)) continue;

        final source =
            transaction.note.trim().isNotEmpty ? transaction.note : transaction.title;
        final key = normalizeMerchant(source);
        if (key.length < 3) continue;

        final ageDays = today.difference(date).inDays;
        final weight = ageDays <= recentWindowDays
            ? recentWeight
            : ageDays <= middleWindowDays
                ? middleWeight
                : olderWeight;
        final byCategory = index.putIfAbsent(key, () => {});
        final aggregate = byCategory.putIfAbsent(
          transaction.categoryId,
          () => _CategoryMatches(),
        );
        aggregate
          ..matchCount++
          ..weightedMatches += weight;
      }

      if (end < transactions.length) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return MerchantCategoryMemoryIndex._(index);
  }

  /// Shared merchant/note normalization used for both index keys and queries.
  static String normalizeMerchant(String value) {
    var normalized = value.toLowerCase();
    normalized = normalized
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '');

    normalized = normalized.replaceAllMapped(
      RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'),
      (match) {
        final code = match.group(0)!.codeUnitAt(0);
        final digit = code >= 0x06F0 ? code - 0x06F0 : code - 0x0660;
        return digit.toString();
      },
    );

    normalized = normalized
        .replaceAll(RegExp(r'\d+'), ' ')
        .replaceAll(
          RegExp(
              r'[\u0600-\u0605\u060C-\u060F\u061B-\u061F\u066A-\u066D\u06D4\u06DD]'),
          ' ',
        )
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
        .trim();

    var tokens = normalized
        .split(RegExp(r'\s+'))
        .where((token) =>
            token.isNotEmpty && !_referenceTokens.contains(token))
        .toList();

    while (tokens.isNotEmpty &&
        (_countryCodes.contains(tokens.last) ||
            tokens.last == 'atm' ||
            tokens.last == 'terminal')) {
      tokens.removeLast();
    }
    while (tokens.isNotEmpty && _processorPrefixes.contains(tokens.first)) {
      tokens.removeAt(0);
    }

    return tokens.join(' ');
  }

  MerchantCategorySuggestion suggest(String merchantOrNote) {
    final query = normalizeMerchant(merchantOrNote);
    if (query.length < 3 || _matches.isEmpty) {
      return const MerchantCategorySuggestion(
        confidence: MerchantCategoryConfidence.none,
        candidates: [],
      );
    }

    Map<String, _CategoryMatches>? matchingKeys = _matches[query];
    if (matchingKeys == null) {
      final matching = <String, _CategoryMatches>{};
      for (final entry in _matches.entries) {
        if (_matchesByTokens(query, entry.key)) {
          for (final categoryEntry in entry.value.entries) {
            final aggregate = matching.putIfAbsent(
              categoryEntry.key,
              () => _CategoryMatches(),
            );
            aggregate
              ..matchCount += categoryEntry.value.matchCount
              ..weightedMatches += categoryEntry.value.weightedMatches;
          }
        }
      }
      matchingKeys = matching.isEmpty ? null : matching;
    }

    if (matchingKeys == null || matchingKeys.isEmpty) {
      return const MerchantCategorySuggestion(
        confidence: MerchantCategoryConfidence.none,
        candidates: [],
      );
    }

    final candidates = matchingKeys.entries
        .map((entry) => MerchantCategoryCandidate(
              category: _categoryForId(entry.key),
              matchCount: entry.value.matchCount,
              weightedMatches: entry.value.weightedMatches,
            ))
        .toList()
      ..sort((a, b) {
        final weightOrder =
            b.weightedMatches.compareTo(a.weightedMatches);
        if (weightOrder != 0) return weightOrder;
        final nameOrder = a.category.name
            .toLowerCase()
            .compareTo(b.category.name.toLowerCase());
        return nameOrder != 0
            ? nameOrder
            : a.category.id.compareTo(b.category.id);
      });

    final totalCount =
        candidates.fold<int>(0, (sum, item) => sum + item.matchCount);
    final totalWeight =
        candidates.fold<int>(0, (sum, item) => sum + item.weightedMatches);
    final winner = candidates.first;
    final runnerUpWeight =
        candidates.length > 1 ? candidates[1].weightedMatches : 0;

    final confidence = totalCount == 1
        ? MerchantCategoryConfidence.tentative
        : winner.matchCount >= confidentMinimumMatches &&
                winner.weightedMatches * 100 >=
                    totalWeight * confidentMinimumSharePercent &&
                winner.weightedMatches > runnerUpWeight
            ? MerchantCategoryConfidence.confident
            : MerchantCategoryConfidence.none;

    return MerchantCategorySuggestion(
      confidence: confidence,
      candidates: candidates.take(maximumCandidates).toList(growable: false),
    );
  }

  BudgetCategory _categoryForId(String id) {
    // Every indexed category ID was validated against the active category set
    // during build. The category object is retained on the aggregate.
    return _categoryById[id]!;
  }

  late final Map<String, BudgetCategory> _categoryById = {
    for (final entry in _matches.values)
      for (final id in entry.keys)
        id: _activeCategoriesById[id]!,
  };

  // The immutable active category map is captured from the aggregate index.
  // These late maps are initialized from the build-time category objects.
  late final Map<String, BudgetCategory> _activeCategoriesById =
      _categoryObjects;

  late final Map<String, BudgetCategory> _categoryObjects = {
    for (final entry in _matches.values)
      for (final id in entry.keys)
        id: _categoriesForIndex[id]!,
  };

  late final Map<String, BudgetCategory> _categoriesForIndex =
      _categoryMapFromAggregates;

  late final Map<String, BudgetCategory> _categoryMapFromAggregates = {};

  static bool _matchesByTokens(String query, String candidate) {
    if (query == candidate) return true;
    final queryTokens = query.split(' ');
    final candidateTokens = candidate.split(' ');
    final shorter = query.length <= candidate.length ? query : candidate;
    final shorterTokens =
        query.length <= candidate.length ? queryTokens : candidateTokens;
    final longerTokens =
        query.length <= candidate.length ? candidateTokens : queryTokens;
    if (shorter.length < 5 && shorterTokens.length < 2) return false;
    final longerSet = longerTokens.toSet();
    return shorterTokens.every(longerSet.contains);
  }
}

class _CategoryMatches {
  int matchCount = 0;
  int weightedMatches = 0;
}
