import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/strings/app_strings.dart';

import '../providers/data_protection_providers.dart';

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
    final showReminder = protection.shouldShowBackupReminder(
      transactionCount: transactionCount,
      now: DateTime.now(),
    );
    final showFirstLaunch = !protection.firstLaunchDismissed && !showReminder;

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
              title: AppStrings.dataProtectionBannerTitle,
              message: AppStrings.dataProtectionBannerMessage,
              actionLabel: AppStrings.dataProtectionBackupAction,
              onAction: onOpenBackup,
              onDismiss: controller.dismissFirstLaunchBanner,
              accent: Theme.of(context).colorScheme.primary,
            ),
          if (showReminder)
            _ProtectionBanner(
              icon: Icons.backup_outlined,
              title: AppStrings.dataProtectionReminderTitle,
              message: protection.lastBackupAt == null
                  ? AppStrings.dataProtectionReminderNoBackup
                  : AppStrings.dataProtectionReminderAfterBackup.replaceFirst(
                      '{date}',
                      DateFormat('d MMM yyyy')
                          .format(protection.lastBackupAt!)),
              actionLabel: AppStrings.dataProtectionReminderAction,
              onAction: onOpenBackup,
              onDismiss: controller.snoozeBackupReminder,
              dismissLabel: AppStrings.dataProtectionSnoozeAction,
              accent: Theme.of(context).colorScheme.error,
            ),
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
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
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
                    Semantics(
                      container: true,
                      explicitChildNodes: true,
                      button: true,
                      label: actionLabel,
                      onTap: onAction,
                      child: ExcludeSemantics(
                        child: SizedBox(
                          height: 48,
                          child: FilledButton(
                            onPressed: onAction,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                            ),
                            child: Text(actionLabel),
                          ),
                        ),
                      ),
                    ),
                    if (dismissLabel != null)
                      Semantics(
                        container: true,
                        explicitChildNodes: true,
                        button: true,
                        label: dismissLabel!,
                        onTap: onDismiss,
                        child: ExcludeSemantics(
                          child: SizedBox(
                            height: 48,
                            child: TextButton(
                              onPressed: onDismiss,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              child: Text(dismissLabel!),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: AppStrings.dismiss,
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }
}
