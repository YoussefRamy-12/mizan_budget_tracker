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

  static const planHealthTitle = 'Plan health';
  static const planHealthHealthy = 'Healthy';
  static const planHealthAttention = 'Needs attention';
  static const planHealthOffTrack = 'Off track';
  static const planHealthHealthyDescription =
      'Your spending is within its expected pace.';
  static const planHealthAttentionDescription =
      'Some categories are moving ahead of their expected pace.';
  static const planHealthOffTrackDescription =
      'Your plan is off track. Review the categories and shared spending balance.';
  static const planHealthCategoriesHeading = 'Categories to review';
  static const planHealthBucketHeading = 'Spending bucket pace';
  static const planHealthSavingsHeading = 'Savings contributions';
  static const planHealthNoDrivers = 'No category needs attention right now.';
  static const planHealthSharedPoolWarning =
      'The shared safe-to-spend pool is overspent.';
  static const planHealthSavingsNoTargetMessage =
      'No contribution target is set for this savings bucket.';
  static const paceOnTrack = 'On track';
  static const paceWatch = 'Watch';
  static const paceOverPace = 'Ahead of pace';
  static const paceExceeded = 'Over budget';
  static const paceNoLimit = 'No limit';
  static const paceExpectedByToday = 'Expected by today';
  static String paceProgressSemantics(String status) =>
      'Category spending pace: $status. The vertical marker shows expected spending by today.';
  static String planHealthAheadDriver(String category, String amount) =>
      '$category is ahead of pace by $amount.';
  static String planHealthExceededDriver(String category, String amount) =>
      '$category is over its limit by $amount.';
  static String planHealthSharedPoolDriver(String category) =>
      '$category is within its category limit; the shared spending pool is overspent.';
  static String planHealthBucketSummary(
    String bucket,
    String status,
    String spent,
    String limit,
  ) =>
      '$bucket: $status — $spent of $limit spent.';
  static String planHealthSavingsSummary(
    String bucket,
    String contributed,
    String target,
  ) =>
      '$bucket: $contributed contributed of $target target.';
  static String planHealthSavingsNoTarget(String bucket) =>
      '$bucket: $planHealthSavingsNoTargetMessage';

  static const quickAddTitle = 'Add expense';
  static const quickAddAmountLabel = 'Amount';
  static const quickAddAmountHint = '0.00';
  static const quickAddSuggestedCategories = 'Suggested categories';
  static const quickAddAllCategories = 'All categories';
  static const quickAddShowSuggested = 'Show suggested';
  static const quickAddNoCategories =
      'Add a category before recording an expense.';
  static const quickAddMore = 'More';
  static const quickAddLess = 'Less';
  static const quickAddNote = 'Note (optional)';
  static const quickAddDate = 'Expense date';
  static const quickAddChangeDate = 'Change date';
  static String quickAddDateValue(String date) => '$quickAddDate: $date';
  static const quickAddOpenFullForm = 'Open full form';
  static const quickAddUndo = 'Undo';
  static const quickAddChooseCategory =
      'Choose a category to save this expense.';
  static const quickAddAmountRequired = 'Enter an amount to continue.';
  static const quickAddInvalidAmount =
      'Enter a positive amount with up to two decimal places.';
  static const quickAddAmountTooLarge =
      'The maximum quick-add amount is EGP 1,000,000.';
  static const quickAddSaveFailed =
      'Could not save this expense. Please try again.';
  static const quickAddUndoFailed =
      'Could not undo this expense. Please try again.';
  static const quickAddPreviewUnavailable =
      'Safe-to-spend preview is unavailable.';
  static String quickAddSaved(String amount, String category) =>
      '$amount added to $category.';
  static String quickAddLeftToday(String amount) =>
      '$amount left today after this.';
  static String quickAddOverAllowance(String amount) =>
      'Over today’s allowance by $amount.';
  static const pasteMessageAction = 'Paste message';
  static const pasteMessageTitle = 'Paste a bank or wallet message';
  static const pasteReviewTitle = 'Review detected transaction';
  static const pasteMessageDescription =
      'Paste a transaction notification. Mizan processes it on this device only; the original message is discarded after parsing.';
  static const pasteMessageField = 'Message text';
  static const pasteFromClipboard = 'Paste from clipboard';
  static const pasteClipboardDenied =
      'Clipboard access was not allowed. You can still paste into the text field.';
  static const pasteClipboardEmpty = 'The clipboard is empty.';
  static const pasteParseAction = 'Parse message';
  static String pasteReviewProgress(int count, int current) =>
      '$count transactions found. Reviewing $current of $count.';
  static const pasteSaveAndContinue = 'Save and continue';
  static const pasteConfirmSaveTransaction = 'Confirm and save transaction';
  static const pasteDiscardTitle = 'Discard remaining transactions?';
  static const pasteKeepReviewing = 'Keep reviewing';
  static const pasteDiscard = 'Discard';
  static String pasteDiscardWarning(int count) =>
      '$count ${count == 1 ? 'transaction remains' : 'transactions remain'} in this paste. If you cancel, they will be discarded. Nothing else will be saved.';
  static String pasteBatchSaved(int count) => '$count transactions saved.';
  static const pasteNothingParsed =
      'We could not identify transaction details. Nothing has been saved. Continue with an empty form and enter the details yourself.';
  static const pasteContinueManually = 'Continue manually';
  static const pasteMerchantNote = 'Merchant / note';
  static const pasteDirection = 'Transaction direction';
  static const pasteExpense = 'Expense';
  static const pasteIncome = 'Income';
  static const pasteContinueIncome = 'Continue to income form';
  static const pasteConfirmSave = 'Confirm and save expense';
  static const pasteDuplicateWarning =
      'A similar expense with the same amount and date already exists. Check it before saving; you can still continue.';
  static String pasteConfidence(String value) =>
      'Parsing confidence: $value. Review every field before saving.';
  static String merchantMemoryConfidentReason(String category, int count) =>
      'You used $category for this merchant $count times.';
  static String merchantMemoryTentativeReason(String category) =>
      'You used $category for this merchant once. Check before saving.';
}
