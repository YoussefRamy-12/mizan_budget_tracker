/// User-facing copy for Quick Setup and budget-plan management.
/// Keep wizard copy here so a localization layer can replace it centrally.
abstract final class QuickSetupStrings {
  static const brand = 'mizan';
  static const welcomeTitle = 'A clearer picture of your money.';
  static const welcomeBody =
      'Set up your monthly budget in a few simple steps. Your data stays in this browser; Mizan has no account or cloud sync.';
  static const restoreBackup = 'I already have a backup';
  static const currencyTitle = 'Your currency';
  static const egyptianPound = 'Egyptian Pound';
  static const currencyCode = 'EGP — Egyptian Pound';
  static const currencyBody =
      'Mizan currently supports EGP. All amounts are stored precisely in piastres.';
  static const incomeTitle = 'Monthly income';
  static const incomeQuestion =
      'What amount do you want to plan with each month?';
  static const monthlyIncome = 'Monthly income';
  static const choosePlanTitle = 'Choose your plan';
  static const template503020 = '50/30/20';
  static const template503020Description =
      'Needs 50% · Wants 30% · Savings 20%';
  static const templateFive = '50/15/15/15/5';
  static const templateFiveDescription =
      'Needs · Wants · Savings · Investments · Giving';
  static const customPlan = 'Create a custom plan';
  static const importPlan = 'Import plan JSON';
  static const customizeTitle = 'Customize your buckets';
  static const adjustBuckets = 'Adjust bucket names and percentages. Total:';
  static const bucketName = 'Bucket name';
  static const category = 'Category';
  static const removeBucket = 'Remove bucket';
  static const removeCategory = 'Remove category';
  static const addCategory = 'Add category';
  static const addBucket = 'Add bucket';
  static const savingBucket = 'Saving bucket';
  static const reviewTitle = 'Review your limits';
  static const categoryLimit = 'limit (EGP)';
  static const categoryTotal = 'Category total';
  static const reviewBalance =
      'Every bucket must balance exactly. Change category amounts, not the plan total.';
  static const finishTitle = 'Your budget is ready';
  static const finishBody =
      'Finish to save all categories, limits and your plan together. Your dashboard will open after the save succeeds.';
  static const finishBuckets = 'Buckets';
  static const back = 'Back';
  static const continueLabel = 'Continue';
  static const finishSetup = 'Finish setup';
  static const cancel = 'Cancel';
  static const applyPlan = 'Apply plan';
  static const couldNotSaveStep =
      'Could not save this step. Your progress is still on this screen. Please try again.';
  static const invalidIncome = 'Enter a monthly income greater than zero.';
  static const invalidMoney = 'Enter a valid EGP amount.';
  static const invalidCustomize =
      'Every bucket needs a name and at least one category.';
  static const invalidPercentages =
      'Bucket percentages must be whole numbers that total exactly 100%.';
  static const saveFailed =
      'Mizan could not save your budget. Your setup is not complete. Please try again.';
  static const importInvalid = 'This plan file could not be validated:';
  static const importTitle = 'Import';
  static const mergeTitle = 'Merge';
  static const replaceTitle = 'Replace unused categories';
  static const managementTitle = 'Budget plan';
  static const currentPlan = 'Current plan';
  static const existingCategories = 'Existing categories';
  static const savedTransactions = 'Saved transactions';
  static const chooseApplyMode =
      'Choose how to apply your revised plan. A preview of the proposed buckets and limits appears in the setup review step.';
  static const mergeExplanation =
      'Merge keeps existing categories and adds the new plan categories.';
  static const replaceExplanation =
      'Replace removes unused categories, but retains categories referenced by saved transactions as legacy categories. Transactions are never deleted.';
  static const mergePreview =
      'Merge preview: existing categories and transactions remain; the new plan categories are added.';
  static const replacePreview =
      'Replace preview: unused old categories will be removed; categories referenced by saved transactions remain as legacy categories. Transactions are preserved.';
  static const backupExportStarted = 'Budget plan export started';
  static const menuBudgetPlan = 'Budget plan';
  static const exportBudgetPlan = 'Export budget plan';
  static const exportFailed = 'Could not export plan:';
  static const newBucket = 'New bucket';
  static const newCategory = 'New category';
  static const needs = 'Needs';
  static const wants = 'Wants';
  static const savings = 'Savings';
  static const investments = 'Investments';
  static const giving = 'Giving';
  static const selectedPlan = 'Selected';
  static const monthlyIncomeLabel = 'Monthly income';
  static const incomePrefix = 'EGP ';
  static const reviewIncome = 'Income';
  static const percentLabel = '%';
  static const customPlanName = 'Custom';
  static const notSet = 'Not set';
  static const categoryFallback = 'Category';
  static const bucketFallback = 'Bucket';
  static const totalAllocated = 'Total allocated';
  static const remaining = 'Remaining';
  static const recalculateLimits = 'Recalculate limits from plan';
  static const recalculatePreviewTitle = 'Review limit changes';
  static const recalculateDescription =
      'These category limits will be recalculated from your saved plan and monthly income. Nothing changes until you confirm.';
  static const oldLimit = 'Current';
  static const newLimit = 'Proposed';
  static const confirmRecalculate = 'Confirm recalculation';
  static const limitsUpdated = 'Budget limits updated from your plan.';
  static const noPlanToRecalculate =
      'Save a budget plan and monthly income before recalculating limits.';
  static String categoryAmountMismatch(String bucketName, String amount) =>
      '$bucketName: category amounts must total EGP $amount.';

}
