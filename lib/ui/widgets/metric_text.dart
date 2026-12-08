import 'package:material_ui/material_ui.dart';

import '../../domain/countdown_format.dart';
import '../../domain/event_occurrence.dart';
import '../app_theme.dart';

class MetricText extends StatelessWidget {
  const MetricText({
    super.key,
    required this.parts,
    this.today = false,
    this.compact = false,
    this.color,
    this.maxSize,
  });

  final List<MetricPart> parts;
  final bool today;
  final bool compact;
  final Color? color;
  final double? maxSize;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final ink = color ?? palette.ink;
    if (today) {
      return Text(
        '今天',
        style: TextStyle(
          color: ink,
          fontSize: compact ? 36 : 54,
          height: 1.08,
          fontWeight: FontWeight.w700,
          letterSpacing: -2,
        ),
      );
    }
    final baseSize = compact ? 42.0 : 72.0;
    final size = maxSize == null
        ? baseSize
        : baseSize.clamp(0, maxSize!).toDouble();
    return Wrap(
      spacing: compact ? 7 : 11,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: [
        for (final part in parts)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${part.value}',
                  style: numeralStyle(
                    context,
                    size: size,
                    color: ink,
                    letterSpacing: compact ? -1.2 : -2.8,
                  ),
                ),
                TextSpan(
                  text: '\u2009${part.unit}',
                  style: TextStyle(
                    color: ink,
                    fontSize: compact ? 14 : 18,
                    height: 1,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class InlineMetric extends StatelessWidget {
  const InlineMetric({super.key, required this.occurrence, this.color});

  final EventOccurrence occurrence;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final ink = color ?? palette.ink;
    if (occurrence.isToday) {
      return Text(
        '今天',
        style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w700),
      );
    }
    return Text(
      '${occurrence.isPast ? '已过 ' : ''}${occurrence.compactValue}',
      style: TextStyle(
        color: ink,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
