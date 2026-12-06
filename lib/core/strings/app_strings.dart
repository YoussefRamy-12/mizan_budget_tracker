abstract final class AppStrings {
  static const amountInEgp = 'Amount in EGP';
  static const egpPrefix = 'EGP ';
  static const deleteLastDigit = 'Delete last digit';
  static const loadingContent = 'Loading content';

  static const safeToSpendToday = 'Safe to spend today';
  static const spendingBudgetFullyUsed = 'Your spending budget is fully used';
  static const spendingBudgetExceeded =
      'You have gone over this spending budget';
  static const setSpendingBudget =
      'Set a spending budget to see your daily guide';
  static const viewingPastMonth = 'You are viewing a past month';
  static const viewingFutureMonth = 'You are viewing a future month';
  static const exportCsv = 'Export CSV';
  static const csvExportTitle = 'Export transactions';
  static const csvDateRange = 'Date range';
  static const csvAllTime = 'All time';
  static const csvThisMonth = 'This month';
  static const csvLastThreeMonths = 'Last 3 months';
  static const csvCustomRange = 'Custom date range';
  static const csvChooseStartDate = 'Choose start date';
  static const csvChooseEndDate = 'Choose end date';
  static const csvDownload = 'Download CSV';
  static const csvCancel = 'Cancel';
  static const csvNoTransactions = 'No transactions match this date range.';
  static const csvInvalidRange = 'Choose a valid date range.';
  static const csvExportStarted = 'CSV export started.';
  static const csvExportFailed = 'Could not export CSV. Please try again.';
  static const neverBackedUp = 'Never backed up';
  static String lastBackupLabel(String date) => 'Last backup: $date';
  static String backupReminderLastExported(String date) =>
      'Your last successful backup was $date. Export a fresh copy to protect recent changes.';

  static const safeToSpendSetupPrompt =
      'Set a spending budget to get your daily guide';
  static const safeToSpendNoBudgetDescription =
      'Choose a plan with at least one spending bucket to calculate what is safe to spend.';
  static const safeToSpendNoBudgetStatus = 'Budget setup needed';
  static const safeToSpendOnTrack = 'On track';
  static const safeToSpendTight = 'Tight';
  static const safeToSpendOverspent = 'Overspent';
  static String safeToSpendHeadline(String amount) =>
      '$amount safe to spend today';
  static String safeToSpendSummary(String daily, int days, String bills) =>
      '$daily/day for $days days, after $bills in upcoming bills';
  static const safeToSpendBreakdown = 'Safe to spend breakdown';
  static const safeToSpendPool = 'Spending pool';
  static const safeToSpendSpentSoFar = 'Spent so far';
  static const safeToSpendUpcomingBills = 'Upcoming bills';
  static const safeToSpendDaysLeft = 'Days left';
  static const safeToSpendBucketRemaining = 'Bucket remaining';
  static const safeToSpendUpcomingBillList = 'Upcoming bill details';
  static const safeToSpendNoUpcomingBills = 'No upcoming bills this period.';
}
