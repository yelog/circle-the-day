import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/countdown_format.dart';
import '../../domain/date_math.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/widget_background.dart';
import '../app_theme.dart';
import 'widget_card_background.dart';

typedef _AgendaItem = ({int order, String title, EventOccurrence occurrence});

const _cardPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
const _titleText = TextStyle(
  fontWeight: FontWeight.w600,
  fontSize: 15,
  height: 1.25,
);
const _subtitleText = TextStyle(fontSize: 12, height: 1.3);
const _overflowText = TextStyle(fontSize: 12, height: 1.2);
const _compactPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 4);
const _compactTitleText = TextStyle(
  fontWeight: FontWeight.w600,
  fontSize: 15,
  height: 1.12,
);
const _compactStatusText = TextStyle(fontSize: 11, height: 1.1);
const _compactNumberSize = 20.0;
const _compactUnitSize = 10.5;
const _compactMaxRows = 4;

String _agendaDateLine(EventOccurrence occurrence, DateTime today) {
  final date = occurrence.targetDate;
  final dateLabel = date.year == today.year
      ? '${twoDigits(date.month)}/${twoDigits(date.day)}'
      : '${date.year}/${twoDigits(date.month)}/${twoDigits(date.day)}';
  if (occurrence.isToday) return dateLabel;
  return '$dateLabel · ${occurrence.isPast ? '已过' : '还有'}';
}

List<_AgendaItem> _agendaRows({
  required List<DayEvent> events,
  required DateTime today,
  required Set<String> selectedIds,
  required CountdownFormat? defaultFormat,
}) {
  final rows = <_AgendaItem>[
    for (final (index, event) in events.indexed)
      if (selectedIds.isEmpty || selectedIds.contains(event.id))
        (
          order: index,
          title: event.title,
          occurrence: resolveEvent(event, today, defaultFormat: defaultFormat),
        ),
  ]..removeWhere((row) => !row.occurrence.isValid);
  rows.sort((first, second) {
    if (first.occurrence.isPast != second.occurrence.isPast) {
      return first.occurrence.isPast ? 1 : -1;
    }
    if (first.occurrence.isPast) {
      final byDate = second.occurrence.dayDelta.compareTo(
        first.occurrence.dayDelta,
      );
      return byDate == 0 ? first.order.compareTo(second.order) : byDate;
    }
    final byDate = first.occurrence.dayDelta.compareTo(
      second.occurrence.dayDelta,
    );
    return byDate == 0 ? first.order.compareTo(second.order) : byDate;
  });
  return rows;
}

class AgendaCard extends StatelessWidget {
  const AgendaCard({
    super.key,
    required this.events,
    required this.today,
    this.rowLimit = 3,
    this.selectedIds = const {},
    this.emptyHint = '打开圈个日子，添加一个日子',
    this.background = WidgetBackground.paper,
    this.defaultFormat,
    this.yearFormatOverride,
  });

  final List<DayEvent> events;
  final DateTime today;
  final int? rowLimit;
  final Set<String> selectedIds;
  final String emptyHint;
  final WidgetBackground background;
  final CountdownFormat? defaultFormat;
  final CountdownFormat? yearFormatOverride;

  @override
  Widget build(BuildContext context) =>
      WidgetCardBackground(background: background, builder: _buildCard);

  Widget _buildCard(BuildContext context, DecorationImage? image) {
    final rows = _agendaRows(
      events: events,
      today: today,
      selectedIds: selectedIds,
      defaultFormat: defaultFormat,
    );
    return _content(context, image, rows, rowLimit ?? rows.length);
  }

  Widget _content(
    BuildContext context,
    DecorationImage? image,
    List<_AgendaItem> rows,
    int limit,
  ) {
    final palette = AppPalette.of(context);
    final large = (rowLimit ?? 0) > 3;
    final missing =
        selectedIds.isNotEmpty &&
        !events.any((event) => selectedIds.contains(event.id));
    final visible = rows.take(limit);
    final hidden = rows.length - visible.length;
    final minHeight = large ? 268.0 : 150.0;
    final balanced = visible.length <= 2;
    return Container(
      alignment: balanced ? Alignment.center : Alignment.topCenter,
      constraints: BoxConstraints(minHeight: minHeight),
      padding: _cardPadding,
      decoration: BoxDecoration(
        color: palette.sheet,
        image: image,
        border: Border.all(color: palette.rule),
        borderRadius: BorderRadius.circular(20),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (rows.isEmpty) ...[
              Text(
                missing
                    ? '所选日子已不存在'
                    : events.isEmpty
                    ? '还没有日子'
                    : '已保存 ${events.length} 个日子',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                missing
                    ? '点小窗的「编辑清单」重新选择或恢复全部。'
                    : events.isEmpty
                    ? emptyHint
                    : '暂无可显示的日期',
                style: TextStyle(fontSize: 13, color: palette.mutedInk),
              ),
            ] else ...[
              for (final (index, row) in visible.indexed) ...[
                if (index > 0)
                  Divider(height: 1, thickness: 0.6, color: palette.rule),
                _AgendaRow(
                  title: row.title,
                  occurrence: row.occurrence,
                  today: today,
                  large: large,
                ),
              ],
              if (hidden > 0) ...[
                Divider(height: 1, thickness: 0.6, color: palette.rule),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      '另 $hidden 项',
                      style: _overflowText.copyWith(color: palette.mutedInk),
                    ),
                  ),
                ),
              ],
              if (large) ...[
                Divider(height: 1, thickness: 0.6, color: palette.rule),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '今年还剩 ${countdownParts(today, DateTime(today.year, 12, 31), format: yearFormatOverride ?? defaultFormat).compactValue}',
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, color: palette.mutedInk),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class CompactAgendaCard extends StatelessWidget {
  const CompactAgendaCard({
    super.key,
    required this.events,
    required this.today,
    this.selectedIds = const {},
    this.emptyHint = '打开圈个日子，添加一个日子',
    this.background = WidgetBackground.paper,
    this.defaultFormat,
  });

  final List<DayEvent> events;
  final DateTime today;
  final Set<String> selectedIds;
  final String emptyHint;
  final WidgetBackground background;
  final CountdownFormat? defaultFormat;

  @override
  Widget build(BuildContext context) =>
      WidgetCardBackground(background: background, builder: _buildCard);

  Widget _buildCard(BuildContext context, DecorationImage? image) {
    final palette = AppPalette.of(context);
    final rows = _agendaRows(
      events: events,
      today: today,
      selectedIds: selectedIds,
      defaultFormat: defaultFormat,
    );
    final missing =
        selectedIds.isNotEmpty &&
        !events.any((event) => selectedIds.contains(event.id));
    final emptyTitle = missing
        ? '所选日子已不存在'
        : events.isEmpty
        ? '还没有日子'
        : '暂无可显示的日期';
    final emptyMessage = missing
        ? '点小窗的「编辑清单」重新选择或恢复全部。'
        : events.isEmpty
        ? emptyHint
        : '稍后再试。';

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(
          constraints.hasBoundedWidth ? constraints.maxWidth : 158.0,
          constraints.hasBoundedHeight ? constraints.maxHeight : 158.0,
        );
        final availableHeight = math.max(0.0, side - _compactPadding.vertical);
        final visibleCount = _compactVisibleCount(
          context,
          availableHeight,
          rows.length,
        );
        final visible = rows.take(visibleCount).toList(growable: false);
        final hidden = rows.length - visible.length;
        final semanticsLabel = rows.isEmpty
            ? '$emptyTitle，$emptyMessage'
            : [
                for (final row in visible)
                  '${row.title}，${row.occurrence.accessibleValue}，'
                      '${formatChineseDate(row.occurrence.targetDate)}',
                if (hidden > 0) '另 $hidden 项',
              ].join('；');

        return Center(
          child: SizedBox.square(
            dimension: side,
            child: Semantics(
              container: true,
              excludeSemantics: true,
              label: semanticsLabel,
              child: Container(
                padding: _compactPadding,
                decoration: BoxDecoration(
                  color: palette.sheet,
                  image: image,
                  border: Border.all(color: palette.rule),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: rows.isEmpty
                    ? _CompactAgendaEmpty(
                        title: emptyTitle,
                        message: emptyMessage,
                      )
                    : _CompactAgendaRows(rows: visible),
              ),
            ),
          ),
        );
      },
    );
  }
}

int _compactVisibleCount(
  BuildContext context,
  double availableHeight,
  int rowCount,
) {
  var count = math.min(_compactMaxRows, rowCount);
  final scale = MediaQuery.textScalerOf(context);
  final minimumRowHeight = scale.scale(_compactNumberSize) * 0.8 * 2;
  while (count > 1 && count * minimumRowHeight > availableHeight) {
    count--;
  }
  return count;
}

class _CompactAgendaRows extends StatelessWidget {
  const _CompactAgendaRows({required this.rows});

  final List<_AgendaItem> rows;

  @override
  Widget build(BuildContext context) {
    final centered = rows.length <= 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: centered
          ? MainAxisAlignment.center
          : MainAxisAlignment.start,
      children: [
        for (final row in rows)
          if (centered)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 0.5),
              child: _CompactAgendaRow(
                title: row.title,
                occurrence: row.occurrence,
              ),
            )
          else
            Expanded(
              child: _CompactAgendaRow(
                title: row.title,
                occurrence: row.occurrence,
              ),
            ),
      ],
    );
  }
}

class _CompactAgendaRow extends StatelessWidget {
  const _CompactAgendaRow({required this.title, required this.occurrence});

  final String title;
  final EventOccurrence occurrence;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final status = occurrence.isToday
        ? null
        : occurrence.isPast
        ? '已过'
        : '还有';
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final gap = math.min(6.0, width * 0.04);
        final maximumMetricWidth = math.max(0.0, width * 0.46);
        final naturalMetricWidth = _compactMetricWidth(context, occurrence);
        final metricWidth = math.min(
          maximumMetricWidth,
          math.max(
            naturalMetricWidth,
            math.min(maximumMetricWidth, width * 0.22),
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _compactTitleText.copyWith(color: palette.ink),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      status,
                      maxLines: 1,
                      style: _compactStatusText.copyWith(
                        color: palette.mutedInk,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: gap),
            SizedBox(
              width: metricWidth,
              child: _CompactAgendaMetric(occurrence: occurrence),
            ),
          ],
        );
      },
    );
  }
}

class _CompactAgendaMetric extends StatelessWidget {
  const _CompactAgendaMetric({required this.occurrence});

  final EventOccurrence occurrence;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final color = occurrence.isToday ? palette.accent : palette.ink;
    if (occurrence.isToday) {
      return Align(
        alignment: Alignment.centerRight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            '今天',
            maxLines: 1,
            style: TextStyle(
              color: color,
              fontSize: _compactNumberSize,
              height: 0.95,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
    }

    final numberStyle = numeralStyle(
      context,
      size: _compactNumberSize,
      color: color,
      letterSpacing: -0.7,
    ).copyWith(height: 0.8);
    final unitStyle = TextStyle(
      color: color,
      fontSize: _compactUnitSize,
      height: 1,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 0,
        children: [
          for (final part in occurrence.parts)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${part.value}', style: numberStyle),
                    TextSpan(text: ' ${part.unit}', style: unitStyle),
                  ],
                ),
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.end,
              ),
            ),
        ],
      ),
    );
  }
}

class _CompactAgendaEmpty extends StatelessWidget {
  const _CompactAgendaEmpty({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 3),
          Text(
            message,
            style: TextStyle(
              fontSize: 10.5,
              height: 1.25,
              color: palette.mutedInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({
    required this.title,
    required this.occurrence,
    required this.today,
    required this.large,
  });

  final String title;
  final EventOccurrence occurrence;
  final DateTime today;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final scale = MediaQuery.textScalerOf(context);
    final titleStyle = _titleText.copyWith(
      color: palette.ink,
      fontSize: large ? 16.5 : _titleText.fontSize,
    );
    final subtitleStyle = _subtitleText.copyWith(
      color: occurrence.isToday ? palette.accent : palette.mutedInk,
      fontSize: large ? 13 : _subtitleText.fontSize,
    );
    final subtitle = _agendaDateLine(occurrence, today);
    final name = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: titleStyle,
    );
    final dateStatus = Text(
      subtitle,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: subtitleStyle,
    );
    final metric = _AgendaMetric(
      parts: occurrence.parts,
      today: occurrence.isToday,
      large: large,
      color: occurrence.isToday ? palette.accent : palette.ink,
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '$title，${occurrence.accessibleValue}，${formatChineseDate(occurrence.targetDate)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stacked = _shouldStack(
              context,
              constraints.maxWidth,
              title,
              titleStyle,
              subtitle,
              subtitleStyle,
              scale,
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  name,
                  const SizedBox(height: 2),
                  dateStatus,
                  const SizedBox(height: 5),
                  Align(alignment: Alignment.centerRight, child: metric),
                ],
              );
            }
            final metricWidth = _metricWidth(context, occurrence, large, scale);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, const SizedBox(height: 2), dateStatus],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(width: metricWidth, child: metric),
              ],
            );
          },
        ),
      ),
    );
  }

  bool _shouldStack(
    BuildContext context,
    double width,
    String title,
    TextStyle titleStyle,
    String subtitle,
    TextStyle subtitleStyle,
    TextScaler scale,
  ) {
    if (width < scale.scale(92)) return true;
    final titleWidth = _measureText(context, title, titleStyle, width).width;
    final subtitleWidth = _measureText(
      context,
      subtitle,
      subtitleStyle,
      width,
    ).width;
    final metricWidth = _metricWidth(context, occurrence, large, scale);
    return math.max(titleWidth, subtitleWidth) + metricWidth + scale.scale(20) >
        width;
  }
}

class _AgendaMetric extends StatelessWidget {
  const _AgendaMetric({
    required this.parts,
    required this.today,
    required this.large,
    required this.color,
  });

  final List<MetricPart> parts;
  final bool today;
  final bool large;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (today) {
      return Text(
        '今天',
        style: TextStyle(
          color: color,
          fontSize: large ? 25 : 22,
          height: 1.05,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
      );
    }
    final numberSize = large ? 30.0 : 25.0;
    final unitSize = large ? 13.0 : 12.0;
    final spans = <InlineSpan>[
      for (final (index, part) in parts.indexed) ...[
        if (index > 0) const TextSpan(text: ' '),
        TextSpan(
          text: '${part.value}',
          style: numeralStyle(
            context,
            size: numberSize,
            color: color,
            letterSpacing: large ? -1.5 : -1.2,
          ),
        ),
        TextSpan(
          text: ' ${part.unit}',
          style: TextStyle(
            color: color,
            fontSize: unitSize,
            height: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ];
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.end,
      maxLines: large ? 3 : 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

Size _measureText(
  BuildContext context,
  String text,
  TextStyle style,
  double width, {
  int? maxLines,
}) {
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  painter.text = TextSpan(
    text: text,
    style: DefaultTextStyle.of(context).style.merge(style),
  );
  painter.maxLines = maxLines;
  painter.layout(maxWidth: width);
  final size = painter.size;
  painter.dispose();
  return size;
}

double _metricWidth(
  BuildContext context,
  EventOccurrence occurrence,
  bool large,
  TextScaler scale,
) {
  if (occurrence.isToday) {
    return _measureText(
      context,
      '今天',
      TextStyle(fontSize: large ? 25 : 22, fontWeight: FontWeight.w700),
      scale.scale(100),
    ).width;
  }
  final numberSize = large ? 30.0 : 25.0;
  var width = 0.0;
  for (final part in occurrence.parts) {
    width += _measureText(
      context,
      '${part.value} ${part.unit}',
      numeralStyle(
        context,
        size: numberSize,
        letterSpacing: large ? -1.5 : -1.2,
      ),
      scale.scale(280),
    ).width;
  }
  width += (occurrence.parts.length - 1) * (large ? 8 : 6);
  return width;
}

double _compactMetricWidth(BuildContext context, EventOccurrence occurrence) {
  if (occurrence.isToday) {
    return _measureText(
      context,
      '今天',
      TextStyle(
        fontSize: _compactNumberSize,
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      1000,
    ).width;
  }
  final numberStyle = TextStyle(
    fontSize: _compactNumberSize,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  final unitStyle = TextStyle(
    fontSize: _compactUnitSize,
    fontWeight: FontWeight.w600,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  var width = 0.0;
  for (final part in occurrence.parts) {
    width +=
        _measureText(context, '${part.value}', numberStyle, 1000).width +
        _measureText(context, ' ${part.unit}', unitStyle, 1000).width;
  }
  return width + (occurrence.parts.length - 1) * 4;
}
