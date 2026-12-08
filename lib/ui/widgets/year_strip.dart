import 'package:material_ui/material_ui.dart';

import '../../domain/date_math.dart';
import '../../domain/event_occurrence.dart';
import '../app_theme.dart';

class YearStrip extends StatelessWidget {
  const YearStrip({super.key, required this.progress, this.compact = false});

  final YearProgress progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      label:
          '${progress.year} 年度进度，已过 ${progress.dayNumber} 天，'
          '共 ${progress.totalDays} 天，${progress.percentLabel}',
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: compact ? 6 : 8,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var month = 0; month < 12; month++) ...[
                      if (month > 0) const SizedBox(width: 3),
                      Expanded(
                        flex: daysInMonth(progress.year, month + 1),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(color: palette.rule),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  heightFactor: 1,
                                  widthFactor:
                                      (progress.monthProgress[month] * value)
                                          .clamp(0.0, 1.0),
                                  child: ColoredBox(
                                    color: month + 1 == progress.currentMonth
                                        ? palette.accent
                                        : palette.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: compact ? 7 : 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '第 ${progress.dayNumber} / ${progress.totalDays} 天',
                      style: TextStyle(
                        color: palette.mutedInk,
                        fontSize: compact ? 11 : 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    progress.percentLabel,
                    style: TextStyle(
                      color: palette.mutedInk,
                      fontSize: compact ? 11 : 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
