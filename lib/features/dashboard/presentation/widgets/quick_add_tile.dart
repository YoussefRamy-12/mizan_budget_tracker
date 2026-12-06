import 'package:flutter/material.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../categories/domain/entities/budget_category.dart';
import '../../../transactions/presentation/dialogs/quick_add_sheet.dart';

class QuickAddTile extends StatelessWidget {
  const QuickAddTile({
    super.key,
    required this.category,
    required this.dark,
  });

  final BudgetCategory category;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => QuickAddSheet.show(
        context,
        preferredCategoryId: category.id,
      ),
      borderRadius: BorderRadius.circular(20),
      child: GlassCard(
        dark: dark,
        padding: const EdgeInsets.all(12),
        borderRadius: 20,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: category.color.withValues(alpha: .17),
                borderRadius: BorderRadius.circular(15),
              ),
              child: Icon(category.icon, color: category.color, size: 22),
            ),
            const SizedBox(height: 9),
            Text(
              category.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            const SizedBox(height: 3),
            Text(
              '+ Add',
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
