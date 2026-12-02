import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../money/money_units.dart';
import '../strings/app_strings.dart';
import '../theme/app_design_tokens.dart';

class MoneyAmountInputFormatter extends TextInputFormatter {
  const MoneyAmountInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(',', '.');
    final output = StringBuffer();
    var decimalSeen = false;
    var fractionDigits = 0;

    for (var index = 0; index < text.length; index++) {
      final character = text[index];
      if (character == '.' && !decimalSeen) {
        decimalSeen = true;
        output.write('.');
      } else if (character.codeUnitAt(0) >= 48 &&
          character.codeUnitAt(0) <= 57) {
        if (!decimalSeen || fractionDigits < 2) {
          output.write(character);
          if (decimalSeen) fractionDigits++;
        }
      }
    }

    var normalized = output.toString();
    if (normalized.startsWith('.')) {
      normalized = '0$normalized';
    }
    return TextEditingValue(
      text: normalized,
      selection: TextSelection.collapsed(offset: normalized.length),
      composing: TextRange.empty,
    );
  }
}

class AmountKeypad extends StatefulWidget {
  const AmountKeypad({
    super.key,
    required this.controller,
    this.onAmountChanged,
    this.label = AppStrings.amountInEgp,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final ValueChanged<int?>? onAmountChanged;
  final String label;
  final bool autofocus;

  @override
  State<AmountKeypad> createState() => _AmountKeypadState();
}

class _AmountKeypadState extends State<AmountKeypad> {
  static const _keys = <String>[
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '.',
    '0',
    'backspace',
  ];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_notifyAmount);
  }

  @override
  void didUpdateWidget(covariant AmountKeypad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_notifyAmount);
      widget.controller.addListener(_notifyAmount);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_notifyAmount);
    super.dispose();
  }

  void _notifyAmount() {
    final value = widget.controller.text;
    if (value.isEmpty || value == '.') {
      widget.onAmountChanged?.call(null);
      return;
    }
    try {
      widget.onAmountChanged?.call(MoneyUnits.parseEgp(value));
    } on FormatException {
      widget.onAmountChanged?.call(null);
    } on RangeError {
      widget.onAmountChanged?.call(null);
    }
  }

  void _insert(String key) {
    final controller = widget.controller;
    final current = controller.text;
    if (key == 'backspace') {
      if (current.isNotEmpty) {
        controller.text = current.substring(0, current.length - 1);
      }
      return;
    }
    if (key == '.') {
      if (current.contains('.')) return;
      controller.text = current.isEmpty ? '0.' : '$current.';
      return;
    }

    if (current.contains('.') && current.split('.').last.length >= 2) {
      return;
    }
    controller.text = '$current$key';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 420.0;
        final keypadWidth = availableWidth > 420 ? 420.0 : availableWidth;

        return Center(
          child: SizedBox(
            width: keypadWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: widget.controller,
                  autofocus: widget.autofocus,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: const [MoneyAmountInputFormatter()],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    labelText: widget.label,
                    prefixText: AppStrings.egpPrefix,
                  ),
                  onChanged: (_) => _notifyAmount(),
                ),
                const SizedBox(height: AppDesignTokens.space3),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _keys.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: AppDesignTokens.space2,
                    crossAxisSpacing: AppDesignTokens.space2,
                    childAspectRatio: 1.7,
                  ),
                  itemBuilder: (context, index) {
                    final key = _keys[index];
                    final backspace = key == 'backspace';
                    return Semantics(
                      button: true,
                      label: backspace ? AppStrings.deleteLastDigit : key,
                      onTap: () => _insert(key),
                      child: ExcludeSemantics(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: () => _insert(key),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              foregroundColor: scheme.onSurface,
                              backgroundColor: scheme.surfaceContainerHighest,
                              side: BorderSide(
                                color: scheme.outline.withValues(alpha: .25),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppDesignTokens.radiusMedium,
                                ),
                              ),
                            ),
                            child: backspace
                                ? const Icon(Icons.backspace_outlined)
                                : Text(
                                    key,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
