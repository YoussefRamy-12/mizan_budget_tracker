import 'package:flutter/material.dart';
import '../theme/app_design_tokens.dart';
import '../theme/app_typography.dart';

class CountUpText extends StatefulWidget {
  const CountUpText({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.semanticLabel,
  });

  final num value;
  final String Function(num value) format;
  final TextStyle? style;
  final String? semanticLabel;

  @override
  State<CountUpText> createState() => _CountUpTextState();
}

class _CountUpTextState extends State<CountUpText> {
  late num _fromValue;

  @override
  void initState() {
    super.initState();
    _fromValue = widget.value;
  }

  @override
  void didUpdateWidget(covariant CountUpText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _fromValue = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final begin = reduceMotion ? widget.value : _fromValue;
    return Semantics(
      label: widget.semanticLabel,
      value: widget.format(widget.value),
      child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(widget.value),
          tween: Tween<double>(
            begin: begin.toDouble(),
            end: widget.value.toDouble(),
          ),
          duration: reduceMotion
              ? Duration.zero
              : AppDesignTokens.durationCountUp,
          curve: AppDesignTokens.curveStandard,
          builder: (context, value, _) => Text(
            widget.format(value),
            style: widget.style ?? AppTypography.numeric(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
