import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Fresh installations default to the product's dark-first appearance.
// Existing installations receive an explicit initial value from main().
final themeModeProvider =
    StateProvider<ThemeMode>((ref) => ThemeMode.dark);
