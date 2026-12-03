import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/strings/app_strings.dart';
import '../providers/data_protection_providers.dart';

class BackupStatusText extends ConsumerWidget {
  const BackupStatusText({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backupAt = ref.watch(dataProtectionControllerProvider).lastBackupAt;
    final label = backupAt == null
        ? AppStrings.neverBackedUp
        : AppStrings.lastBackupLabel(
            DateFormat('d MMM yyyy, HH:mm').format(backupAt),
          );
    return Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
    );
  }
}

class DataProtectionBanners extends ConsumerWidget {
  const DataProtectionBanners({
    super.key,
    required this.transactionCount,
    required this.onOpenBackup,
  });

  final int transactionCount;
  final VoidCallback onOpenBackup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final protection = ref.watch(dataProtectionControllerProvider);
    final controller = ref.read(dataProtectionControllerProvider.notifier);
    final showFirstLaunch = !protection.firstLaunchDismissed;
    final showReminder = protection.shouldShowBackupReminder(
      transactionCount: transactionCount,
      now: DateTime.now(),
    );

    if (!showFirstLaunch && !showReminder) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
      child: Column(
        children: [
          if (showFirstLaunch)
            _ProtectionBanner(
              icon: Icons.shield_outlined,
              title: 'Keep your financial data safe',
              message:
                  'Your data lives only in this browser. Clearing this site’s data can permanently remove your transactions. Create a backup to keep a separate copy.',
              actionLabel: 'Backup & Restore',
              onAction: onOpenBackup,
              onDismiss: controller.dismissFirstLaunchBanner,
              accent: AppColors.violet,
            ),
          if (showReminder) ...[
            if (showFirstLaunch) const SizedBox(height: 8),
            _ProtectionBanner(
              icon: Icons.backup_outlined,
              title: 'It’s time to back up your data',
              message: protection.lastBackupAt == null
                  ? 'You have transactions but have not exported a backup yet.'
                  : AppStrings.backupReminderLastExported(
                      DateFormat('d MMM yyyy').format(protection.lastBackupAt!),
                    ),
              actionLabel: 'Back up now',
              onAction: onOpenBackup,
              onDismiss: controller.snoozeBackupReminder,
              dismissLabel: 'Remind me in 7 days',
              accent: AppColors.coral,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProtectionBanner extends StatelessWidget {
  const _ProtectionBanner({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    required this.onDismiss,
    required this.accent,
    this.dismissLabel,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback onDismiss;
  final Color accent;
  final String? dismissLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? .13 : .08,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: .28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonal(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        foregroundColor: accent,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: Text(actionLabel),
                    ),
                    if (dismissLabel != null)
                      TextButton(
                        onPressed: onDismiss,
                        child: Text(dismissLabel!),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
