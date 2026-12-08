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
    this.badgeLabel,
  }) : event = null,
       occurrence = null;

  const DayCard.event({
    super.key,
    required this.event,
    required this.occurrence,
    this.onTap,
    this.compact = false,
    this.background = WidgetBackground.paper,
    this.badgeLabel,
  }) : progress = null;

  final YearProgress? progress;
  final DayEvent? event;
  final EventOccurrence? occurrence;
  final VoidCallback? onTap;
  final bool compact;
  final WidgetBackground background;
  final String? badgeLabel;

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
    final cover = !background.isPaper;
    return PaperCard(
      onTap: onTap,
      semanticLabel: semantic,
      backgroundImage: image,
      padding: EdgeInsets.fromLTRB(
        compact ? (cover ? 18 : 16) : (cover ? 24 : 22),
        compact ? (cover ? 17 : 15) : (cover ? 23 : 20),
        compact ? (cover ? 18 : 16) : (cover ? 24 : 22),
        compact ? (cover ? 15 : 13) : (cover ? 20 : 17),
      ),
      child: cover
          ? _coverContent(
              palette: palette,
              title: title,
              eyebrow: eyebrow,
              annual: annual,
              current: current,
              status: status,
              footerLeft: footerLeft,
              footerRight: footerRight,
            )
          : _paperContent(
              palette: palette,
              title: title,
              eyebrow: eyebrow,
              annual: annual,
              current: current,
              status: status,
              footerLeft: footerLeft,
              footerRight: footerRight,
            ),
    );
  }

  Widget _coverContent({
    required AppPalette palette,
    required String title,
    required String eyebrow,
    required bool annual,
    required DayEvent? current,
    required EventOccurrence? status,
    required String? footerLeft,
    required String? footerRight,
  }) {
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: compact ? 164 : 226),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _titleRow(palette, title),
          Padding(
            padding: EdgeInsets.only(
              top: compact ? 18 : 28,
              bottom: compact ? 16 : 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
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
                  MetricText(
                    parts: progress!.parts,
                    compact: compact,
                    maxSize: compact ? null : 68,
                  )
                else
                  MetricText(
                    parts: status!.parts,
                    today: status.isToday,
                    compact: compact,
                    maxSize: compact ? null : 68,
                  ),
              ],
            ),
          ),
          _footer(
            palette: palette,
            annual: annual,
            current: current,
            footerLeft: footerLeft,
            footerRight: footerRight,
          ),
        ],
      ),
    );
  }

  Widget _paperContent({
    required AppPalette palette,
    required String title,
    required String eyebrow,
    required bool annual,
    required DayEvent? current,
    required EventOccurrence? status,
    required String? footerLeft,
    required String? footerRight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _titleRow(palette, title),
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
        _footer(
          palette: palette,
          annual: annual,
          current: current,
          footerLeft: footerLeft,
          footerRight: footerRight,
        ),
      ],
    );
  }

  Widget _titleRow(AppPalette palette, String title) {
    return Row(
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
        if (badgeLabel != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 1),
            child: _CardBadge(label: badgeLabel!),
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
    );
  }

  Widget _footer({
    required AppPalette palette,
    required bool annual,
    required DayEvent? current,
    required String? footerLeft,
    required String? footerRight,
  }) {
    if (annual) {
      return YearStrip(progress: progress!, compact: compact);
    }
    if (compact) {
      return Text(
        current!.repeatsAnnually ? footerRight! : footerLeft!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: palette.mutedInk, fontSize: 11, height: 1.35),
      );
    }
    return Row(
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
    );
  }

  static String _eventTypeLabel(DayEvent event) => switch (event.type) {
    DayEventType.dueDate => '预产日期',
    DayEventType.anniversary => switch (event.anniversaryKind) {
      AnniversaryKind.yearly => '每年重复',
      AnniversaryKind.birthday => '生日',
      AnniversaryKind.milestone => event.isLunar ? '农历纪念日' : '纪念日',
    },
    DayEventType.countdown => '目标日期',
    DayEventType.monthly => '每月重复',
  };
}

class _CardBadge extends StatelessWidget {
  const _CardBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      label: '当前首页主卡',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.ink.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: palette.ink.withValues(alpha: 0.14)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.push_pin_rounded, size: 11, color: palette.mutedInk),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: palette.mutedInk,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String eventSubtitle(DayEvent event, EventOccurrence occurrence) {
  if (event.isLunar && occurrence.lunarLabel != null) {
    return occurrence.lunarLabel!;
  }
  if (event.repeatsAnnually || event.type == DayEventType.monthly) {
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
