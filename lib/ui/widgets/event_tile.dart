import 'package:material_ui/material_ui.dart';

import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../app_theme.dart';
import 'day_card.dart';
import 'metric_text.dart';

class EventTile extends StatelessWidget {
  const EventTile({
    super.key,
    required this.event,
    required this.occurrence,
    required this.onTap,
    this.selected = false,
  });

  final DayEvent event;
  final EventOccurrence occurrence;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final target = occurrence.targetDate;
    final subtitle = eventSubtitle(event, occurrence);
    return Semantics(
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      selected: selected,
      label:
          '${event.title}，${occurrence.accessibleValue}，$subtitle，'
          '${target.month} 月 ${target.day} 日',
      child: Material(
        color: selected
            ? palette.accentSoft.withValues(alpha: 0.48)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          splashColor: palette.accentSoft.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: 43,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${target.month} 月',
                        style: TextStyle(
                          color: palette.mutedInk,
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '${target.day}',
                        style: numeralStyle(
                          context,
                          size: 22,
                          color: palette.ink,
                          letterSpacing: -0.7,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _TileSummary(
                    title: event.title,
                    subtitle: subtitle,
                    metric: InlineMetric(occurrence: occurrence),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TileSummary extends StatelessWidget {
  const _TileSummary({
    required this.title,
    required this.subtitle,
    required this.metric,
  });

  final String title;
  final String subtitle;
  final Widget metric;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.ink,
            fontSize: 15,
            height: 1.35,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: palette.mutedInk, fontSize: 11, height: 1.35),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(155)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [labels, const SizedBox(height: 4), metric],
          );
        }
        return Row(
          children: [
            Expanded(child: labels),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.56,
              ),
              child: metric,
            ),
          ],
        );
      },
    );
  }
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    super.key,
    required this.title,
    this.trailing,
    this.topPadding = 22,
  });

  final String title;
  final Widget? trailing;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(top: topPadding, bottom: 4),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.ink,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyEvents extends StatelessWidget {
  const EmptyEvents({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        border: Border.all(color: palette.rule),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '把下一个重要日子放进来',
            style: TextStyle(
              color: palette.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '记一个生日、纪念日，或正在期待的日期。',
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 13,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 13),
          TextButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('添加第一个日子'),
          ),
        ],
      ),
    );
  }
}

class AnnualTile extends StatelessWidget {
  const AnnualTile({
    super.key,
    required this.progress,
    required this.onTap,
    this.selected = false,
  });

  final YearProgress progress;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '年度进度，今年还剩 ${progress.compactValue}，'
          '第 ${progress.dayNumber} / ${progress.totalDays} 天',
      child: Material(
        color: selected
            ? palette.accentSoft.withValues(alpha: 0.48)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
            child: Row(
              children: [
                SizedBox(
                  width: 43,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '12 月',
                        style: TextStyle(
                          color: palette.mutedInk,
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '31',
                        style: numeralStyle(
                          context,
                          size: 22,
                          color: palette.ink,
                          letterSpacing: -0.7,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _TileSummary(
                    title: '年度进度',
                    subtitle:
                        '第 ${progress.dayNumber} / ${progress.totalDays} 天 · ${progress.percentLabel}',
                    metric: Text(
                      progress.compactValue,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
