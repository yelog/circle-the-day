import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/domain/widget_background.dart';
import 'package:nice_day/ui/app_theme.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';

final _today = DateTime(2026, 12, 7);

void main() {
  testWidgets('小号默认四行，沿用排序与选择并只在语义中报告余量', (tester) async {
    final events = [
      _event('past', '上周出发', DateTime(2026, 12, 1)),
      _event('day-10', '第十天', DateTime(2026, 12, 17)),
      _event('today', '今天的事', _today),
      _event('day-8', '第八天', DateTime(2026, 12, 15)),
      _event('day-9', '第九天', DateTime(2026, 12, 16)),
      _event('day-11', '第十一天', DateTime(2026, 12, 18)),
    ];
    await _pumpCompact(
      tester,
      events,
      selectedIds: {'past', 'today', 'day-8', 'day-9', 'day-11'},
    );

    final card = tester.getRect(find.byType(CompactAgendaCard));
    expect(card.width, inInclusiveRange(158, 172));
    expect(card.height, card.width);
    expect(_compactText('今天的事'), findsOneWidget);
    expect(_compactText('第八天'), findsOneWidget);
    expect(_compactText('第九天'), findsOneWidget);
    expect(_compactText('第十一天'), findsOneWidget);
    expect(_compactText('第十天'), findsNothing);
    expect(_compactText('上周出发'), findsNothing);
    expect(_compactText('另 1 项'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('另 1 项')), findsOneWidget);
    expect(
      tester.getCenter(_compactText('今天的事')).dy,
      lessThan(tester.getCenter(_compactText('第八天')).dy),
    );
    expect(
      tester.getCenter(_compactText('第八天')).dy,
      lessThan(tester.getCenter(_compactText('第九天')).dy),
    );
    expect(
      tester.getCenter(_compactText('第九天')).dy,
      lessThan(tester.getCenter(_compactText('第十一天')).dy),
    );
    expect(
      find.descendant(
        of: find.byType(CompactAgendaCard),
        matching: find.byType(Divider),
      ),
      findsNothing,
    );
    expect(find.textContaining('今年还剩'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('名称单行省略，左侧显示还有和已过，今天只出现在右侧', (tester) async {
    const longTitle = '这是一个很长的名字需要在小号里保持单行省略';
    final events = [
      _event('today', longTitle, _today),
      _event('future', '下周见', DateTime(2026, 12, 14)),
      _event('past', '上周见', DateTime(2026, 12, 1)),
      _event('later', '下个月见', DateTime(2027, 1, 7)),
    ];
    await _pumpCompact(tester, events, side: 158);

    final title = tester.widget<Text>(_compactText(longTitle));
    final status = tester.widget<Text>(_compactText('还有').first);
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    expect(_compactText('还有'), findsNWidgets(2));
    expect(_compactText('已过'), findsOneWidget);
    expect(_compactText('今天'), findsOneWidget);
    expect(status.style!.fontSize, lessThan(title.style!.fontSize!));
    final card = tester.getRect(find.byType(CompactAgendaCard));
    expect(
      tester.getCenter(_compactText('今天')).dx,
      greaterThan(card.center.dx),
    );
    expect(
      tester.getCenter(_compactText(longTitle)).dx,
      lessThan(tester.getCenter(_compactText('今天')).dx),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('周和天、月和天及不同单项单位都完整可见并对齐卡片边界', (tester) async {
    final events = [
      _event('today', '今天事件', _today),
      _event(
        'weeks',
        '按周计算',
        DateTime(2026, 12, 17),
        format: CountdownFormat.weeks,
      ),
      _event(
        'months',
        '按月计算',
        DateTime(2027, 2, 3),
        format: CountdownFormat.months,
      ),
      _event(
        'days',
        '按天计算',
        DateTime(2026, 12, 22),
        format: CountdownFormat.days,
      ),
    ];
    for (final side in [141.0, 158.0, 170.0]) {
      await _pumpCompact(tester, events, side: side);

      final card = tester.getRect(find.byType(CompactAgendaCard));
      for (final label in ['今天', '1 周', '3 天', '1 个月', '27 天', '15 天']) {
        final finder = _compactText(label);
        expect(
          finder,
          findsOneWidget,
          reason: '$label should be visible at $side',
        );
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(card.left - 0.1));
        expect(rect.top, greaterThanOrEqualTo(card.top - 0.1));
        expect(rect.right, lessThanOrEqualTo(card.right + 0.1));
        expect(rect.bottom, lessThanOrEqualTo(card.bottom + 0.1));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('大字号按可用空间显示 4、3、2、1 行', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final events = [
      _event('one', '第一项', DateTime(2026, 12, 8)),
      _event('two', '第二项', DateTime(2026, 12, 9)),
      _event('three', '第三项', DateTime(2026, 12, 10)),
      _event('four', '第四项', DateTime(2026, 12, 11)),
    ];

    for (final (scale, visible, hidden) in [
      (1.0, 4, 0),
      (1.3, 3, 1),
      (2.0, 2, 2),
      (2.5, 1, 3),
    ]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await _pumpCompact(tester, events);
      expect(
        _visibleCount(events),
        visible,
        reason: 'text scale $scale should show $visible rows',
      );
      if (hidden > 0) {
        expect(find.bySemanticsLabel(RegExp('另 $hidden 项')), findsOneWidget);
        expect(_compactText('另 $hidden 项'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Apple 小号 141、158、170 点默认四行，双倍字号约两行且复合值可见', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final events = [
      _event(
        'weeks',
        '周复合',
        DateTime(2027, 1, 20),
        format: CountdownFormat.weeks,
      ),
      _event(
        'months',
        '月复合',
        DateTime(2027, 2, 3),
        format: CountdownFormat.months,
      ),
      _event('days', '天单项', DateTime(2027, 3, 1), format: CountdownFormat.days),
      _event(
        'later',
        '第四项',
        DateTime(2027, 4, 1),
        format: CountdownFormat.days,
      ),
    ];

    for (final side in [141.0, 158.0, 170.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      await _pumpCompact(tester, events, side: side);
      expect(_visibleCount(events), 4, reason: '$side should show 4 rows');

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await _pumpCompact(tester, events, side: side);
      expect(_visibleCount(events), 2, reason: '$side should show 2 rows');
      expect(find.bySemanticsLabel(RegExp('另 2 项')), findsOneWidget);
      final card = tester.getRect(find.byType(CompactAgendaCard));
      for (final label in ['6 周', '2 天', '1 个月', '27 天']) {
        final finder = _compactText(label);
        expect(finder, findsOneWidget, reason: '$label should be visible');
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(card.left - 0.1));
        expect(rect.top, greaterThanOrEqualTo(card.top - 0.1));
        expect(rect.right, lessThanOrEqualTo(card.right + 0.1));
        expect(rect.bottom, lessThanOrEqualTo(card.bottom + 0.1));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('一到两项在固定小方卡中居中', (tester) async {
    final two = [_event('am', '上午安排', _today), _event('pm', '下午安排', _today)];
    await _pumpCompact(tester, two);
    final card = tester.getRect(find.byType(CompactAgendaCard));
    final first = tester.getCenter(_compactText('上午安排')).dy;
    final second = tester.getCenter(_compactText('下午安排')).dy;
    expect((first + second) / 2, closeTo(card.center.dy, 1));

    await _pumpCompact(tester, [two.first]);
    final singleCard = tester.getRect(find.byType(CompactAgendaCard));
    expect(
      tester.getCenter(_compactText('上午安排')).dy,
      closeTo(singleCard.center.dy, 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('纸张与自选照片背景沿用同一条卡片路径', (tester) async {
    final event = _event('only', '唯一的日子', DateTime(2026, 12, 18));
    await _pumpCompact(tester, [event]);
    expect(_cardImage(tester), isNull);

    final preset = WidgetBackground.builtIns.first;
    await _pumpCompact(tester, [event], background: preset);
    final presetImage = _cardImage(tester)!;
    expect((presetImage.image as AssetImage).assetName, preset.assetPath);
    expect(presetImage.fit, BoxFit.cover);

    final photo = WidgetBackground.photo(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAIAAAB7QOjdAAAAD0lEQVR4nGOQM9DIaZsIAAUsAfqGrShmAAAAAElFTkSuQmCC',
      ),
      isDark: true,
      scrim: 132,
    );
    await _pumpCompact(tester, [event], background: photo);
    final photoImage = _cardImage(tester)!;
    expect((photoImage.image as MemoryImage).bytes, photo.photoBytes);
    expect(
      photoImage.colorFilter,
      ColorFilter.mode(Colors.black.withAlpha(132), BlendMode.srcOver),
    );
    expect(tester.takeException(), isNull);
  });
}

DayEvent _event(
  String id,
  String title,
  DateTime date, {
  CountdownFormat? format,
}) => DayEvent(
  id: id,
  title: title,
  type: DayEventType.countdown,
  createdAt: _today,
  date: date,
  format: format,
);

Future<void> _pumpCompact(
  WidgetTester tester,
  List<DayEvent> events, {
  Set<String> selectedIds = const {},
  double side = 158,
  WidgetBackground background = WidgetBackground.paper,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: side,
            child: CompactAgendaCard(
              events: events,
              selectedIds: selectedIds,
              today: _today,
              background: background,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _compactText(String text) => find.descendant(
  of: find.byType(CompactAgendaCard),
  matching: find.text(text),
);

int _visibleCount(List<DayEvent> events) => events
    .where((event) => _compactText(event.title).evaluate().isNotEmpty)
    .length;

DecorationImage? _cardImage(WidgetTester tester) {
  final container = find
      .descendant(
        of: find.byType(CompactAgendaCard),
        matching: find.byType(Container),
      )
      .first;
  return (tester.widget<Container>(container).decoration as BoxDecoration)
      .image;
}
