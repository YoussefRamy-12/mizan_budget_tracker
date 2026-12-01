import 'package:flutter/material.dart';

/// Lightweight About surface shown from the app bar.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const String appVersion = '1.0.0+1';

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => const AboutScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.auto_graph_rounded),
          SizedBox(width: 10),
          Text('About Mizan'),
        ],
      ),
      content: const SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mizan — Budget Tracker',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            SizedBox(height: 6),
            Text('Version $appVersion'),
            SizedBox(height: 18),
            Text(
              'All data stays on your device.',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6),
            Text(
              'Your budget is stored locally in this browser profile. '
              'Mizan does not sync your financial records to a server or '
              'between devices. Export a backup regularly: clearing this '
              'site’s browser data can permanently erase your local records.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
