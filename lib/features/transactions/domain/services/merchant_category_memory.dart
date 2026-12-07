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
  MerchantCategoryMemoryIndex._(
    this._matches,
    this._categoriesById,
    this._keysByToken,
  );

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
  final Map<String, BudgetCategory> _categoriesById;
  final Map<String, Set<String>> _keysByToken;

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
    final firstDay = _subtractCalendarMonths(today, lookbackMonths);
    final index = <String, Map<String, _CategoryMatches>>{};
    final keysByToken = <String, Set<String>>{};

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

        final source = transaction.note.trim().isNotEmpty
            ? transaction.note
            : transaction.title;
        final key = normalizeMerchant(source);
        if (key.length < 3) continue;

        final ageDays = today.difference(date).inDays;
        final weight = ageDays <= recentWindowDays
            ? recentWeight
            : ageDays <= middleWindowDays
                ? middleWeight
                : olderWeight;
        var byCategory = index[key];
        if (byCategory == null) {
          byCategory = <String, _CategoryMatches>{};
          index[key] = byCategory;
          for (final token in key.split(' ').toSet()) {
            keysByToken.putIfAbsent(token, () => <String>{}).add(key);
          }
        }
        final aggregate = byCategory.putIfAbsent(
          transaction.categoryId,
          () => _CategoryMatches(),
        );
        aggregate.matchCount += 1;
        aggregate.weightedMatches += weight;
      }

      if (end < transactions.length) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return MerchantCategoryMemoryIndex._(index, activeCategories, keysByToken);
  }

  static DateTime _subtractCalendarMonths(DateTime value, int months) {
    final absoluteMonth = value.year * 12 + value.month - 1 - months;
    final year = absoluteMonth ~/ 12;
    final month = absoluteMonth % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(
      year,
      month,
      value.day > lastDay ? lastDay : value.day,
    );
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

    normalized = normalized.replaceAll(
      RegExp(
        r'\b(?:ref(?:erence)?|rrn|auth(?:orization)?|trace|txn|stan)\s*[:#-]?\s*[a-z0-9]+',
        caseSensitive: false,
      ),
      ' ',
    );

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
        .where((token) => token.isNotEmpty && !_referenceTokens.contains(token))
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
      final possibleKeys = <String>{};
      for (final token in query.split(' ')) {
        possibleKeys.addAll(_keysByToken[token] ?? const <String>{});
      }
      for (final key in possibleKeys) {
        if (!_matchesByTokens(query, key)) continue;
        for (final categoryEntry in _matches[key]!.entries) {
          final aggregate = matching.putIfAbsent(
            categoryEntry.key,
            () => _CategoryMatches(),
          );
          aggregate.matchCount += categoryEntry.value.matchCount;
          aggregate.weightedMatches += categoryEntry.value.weightedMatches;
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
        final weightOrder = b.weightedMatches.compareTo(a.weightedMatches);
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

  BudgetCategory _categoryForId(String id) => _categoriesById[id]!;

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
