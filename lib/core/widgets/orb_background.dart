import 'package:flutter/material.dart';

class GlowingOrb extends StatelessWidget {
  const GlowingOrb({
    super.key,
    required this.color,
    required this.size,
  });

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: .16),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: .18),
              blurRadius: 90,
              spreadRadius: 25,
            ),
          ],
        ),
      ),
    );
  }
}
