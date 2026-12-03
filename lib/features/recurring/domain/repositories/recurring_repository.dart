import '../entities/recurring_rule.dart';

abstract class RecurringRepository {
  Future<List<RecurringRule>> getRules();
  Future<void> saveRule(RecurringRule rule);
  Future<void> setPaused(String id, bool paused, {required DateTime today});
  Future<void> deleteRule(String id, {bool deletePostedTransactions = false});
  Future<void> processDue({required DateTime today});
}
