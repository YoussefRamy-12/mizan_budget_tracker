import 'package:flutter/material.dart';

class ExpandedIfWide extends StatelessWidget {
  const ExpandedIfWide({
    super.key,
    required this.wide,
    required this.child,
  });

  final bool wide;
  final Widget child;

  @override
  Widget build(BuildContext context) => wide ? Expanded(child: child) : child;
}
