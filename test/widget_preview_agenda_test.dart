import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/ui/app_theme.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';
import 'package:nice_day/ui/widgets/widget_preview_dialog.dart';

final _today = DateTime(2026, 12, 7);

void main() {
  testWidgets('清单预览同时显示过去和未来，并沿用本机格式', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.setDefaultFormat(CountdownFormat.weeks);
    await repository.saveEvent(
      DayEvent(
        id: 'past',
        title: '上周',
        type: DayEventType.countdown,
        createdAt: _today,
        date: DateTime(2026, 12, 1),
      ),
    );
    await repository.saveEvent(
      DayEvent(
        id: 'future',
        title: '下周',
        type: DayEventType.countdown,
        createdAt: _today,
        date: DateTime(2026, 12, 14),
      ),
    );
    await _openPreview(tester, repository);
    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));

    Finder row(String label) => find.descendant(
      of: find.byType(AgendaCard),
      matching: find.text(label),
    );
    expect(row('下周'), findsOneWidget);
    expect(row('1 周'), findsOneWidget);
    expect(row('12/14 · 还有'), findsOneWidget);
    expect(row('上周'), findsOneWidget);
    expect(row('6 天'), findsOneWidget);
    expect(row('12/01 · 已过'), findsOneWidget);
    expect(row('日子'), findsNothing);
    expect(row('共 2 项'), findsNothing);
  });

  testWidgets('清单预览小号四行、中号 3 项、大号 6 项，大字号按空间减少', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    for (var index = 0; index < 7; index++) {
      await repository.saveEvent(
        DayEvent(
          id: 'day-$index',
          title: '日子 ${index + 1}',
          type: DayEventType.countdown,
          createdAt: _today,
          date: DateTime(2026, 12, 7 + index),
        ),
      );
    }
    await _openPreview(tester, repository);
    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));

    Finder row(String label) => find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is AgendaCard || widget is CompactAgendaCard,
      ),
      matching: find.text(label),
    );
    expect(row('日子 3'), findsOneWidget);
    expect(row('日子 4'), findsNothing);
    expect(row('另 4 项'), findsOneWidget);
    expect(row('共 7 项'), findsNothing);

    await _tap(tester, find.text('小号'));
    expect(row('日子 4'), findsOneWidget);
    expect(row('日子 5'), findsNothing);
    expect(row('另 3 项'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('另 3 项')), findsOneWidget);
    expect(find.text('最多 4 项，字号较大时会减少行数。'), findsOneWidget);
    expect(find.textContaining('读屏'), findsNothing);
    final compactRect = tester.getRect(
      find.byKey(const Key('agenda-preview-card')),
    );
    expect(compactRect.width, 158);
    expect(compactRect.height, 158);

    await _tap(tester, find.text('大号'));
    expect(row('日子 6'), findsOneWidget);
    expect(row('日子 7'), findsNothing);
    expect(row('另 1 项'), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await _tap(tester, find.text('小号'));
    expect(row('日子 2'), findsOneWidget);
    expect(row('日子 3'), findsNothing);
    expect(row('另 5 项'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('另 5 项')), findsOneWidget);
    expect(find.text('最多 4 项，字号较大时会减少行数。'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('跨年日期与混合格式在双倍字号下不碰撞', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final events = [
      DayEvent(
        id: 'past',
        title: '很久以前',
        type: DayEventType.countdown,
        createdAt: _today,
        date: DateTime(1900, 1, 1),
        format: CountdownFormat.months,
      ),
      DayEvent(
        id: 'future',
        title: '跨年约定',
        type: DayEventType.countdown,
        createdAt: _today,
        date: DateTime(2027, 2, 3),
        format: CountdownFormat.months,
      ),
      DayEvent(
        id: 'today',
        title: '今天的事',
        type: DayEventType.countdown,
        createdAt: _today,
        date: _today,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: AgendaCard(events: events, today: _today, rowLimit: 3),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder row(String label) => find.descendant(
      of: find.byType(AgendaCard),
      matching: find.text(label),
    );
    expect(row('1900/01/01 · 已过'), findsOneWidget);
    expect(row('2027/02/03 · 还有'), findsOneWidget);
    expect(row('今天的事'), findsOneWidget);
    expect(row('1523 个月 6 天'), findsOneWidget);
    expect(row('1 个月 27 天'), findsOneWidget);
    expect(row('共 3 项'), findsNothing);
    expect(
      tester.getRect(row('很久以前')).overlaps(tester.getRect(row('1523 个月 6 天'))),
      isFalse,
    );
    expect(
      tester
          .getRect(row('2027/02/03 · 还有'))
          .overlaps(tester.getRect(row('1 个月 27 天'))),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('单条清单在固定卡片高度内均衡舒展', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final event = DayEvent(
      id: 'only',
      title: '唯一的日子',
      type: DayEventType.countdown,
      createdAt: _today,
      date: DateTime(2026, 12, 18),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 240,
              child: AgendaCard(events: [event], today: _today, rowLimit: 3),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byType(AgendaCard));
    final title = tester.getRect(find.text('唯一的日子'));
    expect(title.top - card.top, greaterThan(40));
    expect(card.bottom - title.bottom, greaterThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Apple 清单预览提示长按并编辑小组件', (tester) async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await _openPreview(tester, repository);
    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    expect(find.textContaining('长按主屏'), findsOneWidget);
    expect(find.textContaining('编辑小组件'), findsOneWidget);
    expect(find.textContaining('勾选想看的日子'), findsOneWidget);
    expect(find.textContaining('每个小组件可单独选择背景'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android 清单预览提示重新配置', (tester) async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await _openPreview(tester, repository);
    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    expect(find.textContaining('重新配置'), findsOneWidget);
    expect(find.textContaining('编辑'), findsOneWidget);
    expect(find.textContaining('每个小组件可单独选择背景'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}

Future<void> _openPreview(
  WidgetTester tester,
  EventRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showWidgetPreview(
              context,
              repository: repository,
              today: _today,
            ),
            child: const Text('预览'),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, find.text('预览'));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
