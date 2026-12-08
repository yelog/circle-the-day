import 'package:material_ui/material_ui.dart';

import '../../domain/date_math.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/lunar_dates.dart';
import '../../domain/widget_background.dart';
import '../app_theme.dart';
import 'metric_text.dart';
import 'paper_card.dart';
import 'widget_card_background.dart';
import 'year_strip.dart';

class DayCard extends StatelessWidget {
  const DayCard.annual({
    super.key,
    required this.progress,
    this.onTap,
    this.compact = false,
    this.background = WidgetBackground.paper,
  }) : event = null,
       occurrence = null;

  const DayCard.event({
    super.key,
    required this.event,
    required this.occurrence,
    this.onTap,
    this.compact = false,
    this.background = WidgetBackground.paper,
  }) : progress = null;

  final YearProgress? progress;
  final DayEvent? event;
  final EventOccurrence? occurrence;
  final VoidCallback? onTap;
  final bool compact;
  final WidgetBackground background;

  @override
  Widget build(BuildContext context) =>
      WidgetCardBackground(background: background, builder: _buildCard);

  Widget _buildCard(BuildContext context, DecorationImage? image) {
    final palette = AppPalette.of(context);
    final annual = progress != null;
    final current = event;
    final status = occurrence;
    final title = annual
        ? '${progress!.year} 年度进度'
        : (current!.title.isEmpty ? '日子名称' : current.title);
    final eyebrow = annual
        ? '今年还剩'
        : status!.isToday
        ? _eventTypeLabel(current!)
        : status.lead;
    final footerLeft = annual ? null : formatChineseDate(status!.targetDate);
    final footerRight = annual
        ? null
        : current!.isLunar && status!.lunarLabel != null
        ? status.lunarLabel
        : status!.note;
    final semantic = annual
        ? '${progress!.year} 年度进度，今年还剩 ${progress!.compactValue}，第 ${progress!.dayNumber} 天，${progress!.percentLabel}'
        : '$title，${status!.accessibleValue}，$footerLeft，$footerRight';
    return PaperCard(
      onTap: onTap,
      semanticLabel: semantic,
      backgroundImage: image,
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 22,
        compact ? 15 : 20,
        compact ? 16 : 22,
        compact ? 13 : 17,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.ink,
                    fontSize: compact ? 13 : 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 1),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: compact ? 14 : 16,
                    color: palette.faintInk,
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 11 : 16),
          Text(
            eyebrow,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: compact ? 11 : 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: compact ? 4 : 7),
          if (annual)
            MetricText(parts: progress!.parts, compact: compact)
          else
            MetricText(
              parts: status!.parts,
              today: status.isToday,
              compact: compact,
            ),
          SizedBox(height: compact ? 10 : 14),
          if (annual)
            YearStrip(progress: progress!, compact: compact)
          else if (compact)
            Text(
              current!.repeatsAnnually ? footerRight! : footerLeft!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: 11,
                height: 1.35,
              ),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    footerLeft!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.mutedInk,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                if (footerRight != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    footerRight,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  static String _eventTypeLabel(DayEvent event) => switch (event.type) {
    DayEventType.dueDate => '预产日期',
    DayEventType.anniversary => event.isLunar ? '农历纪念日' : '纪念日',
    DayEventType.countdown => '目标日期',
  };
}

String eventSubtitle(DayEvent event, EventOccurrence occurrence) {
  if (event.isLunar && occurrence.lunarLabel != null) {
    return occurrence.lunarLabel!;
  }
  if (event.type == DayEventType.anniversary) {
    return occurrence.note;
  }
  return event.type == DayEventType.dueDate ? '预产期' : '倒数日';
}

String lunarRuleNote(DayEvent event) {
  if (!event.isLunar) {
    return '';
  }
  final month = event.lunarMonth ?? 1;
  final day = event.lunarDay ?? 1;
  return '${lunarMonthName(month, leap: event.lunarLeap)}${lunarDayName(day)}';
}
