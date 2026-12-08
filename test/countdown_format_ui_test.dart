import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';
import 'package:nice_day/ui/widgets/day_card.dart';

void main() {
  final today = DateTime(2027, 1, 31);

  Future<void> tap(WidgetTester tester, Finder found) async {
    await tester.ensureVisible(found);
    await tester.tap(found);
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String name) => tap(
    tester,
    find.descendant(of: find.byType(Dialog).last, matching: find.text(name)),
  );

  Future<void> openEditor(WidgetTester tester) async {
    await tap(tester, find.text('编辑'));
    await tap(tester, find.byKey(const Key('event-format')));
  }

  testWidgets('修改单个日子、取消、再次跟随默认，主卡和多日组件一同更新', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    for (final title in ['出发', '交稿']) {
      await repository.saveEvent(
        DayEvent(
          id: title,
          title: title,
          type: DayEventType.countdown,
          createdAt: today,
          date: DateTime(2027, 3, 30),
        ),
        pinIfFirst: true,
      );
    }
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('默认倒计时格式'));
    expect(find.text('6 周 3 天'), findsOneWidget);
    expect(find.text('1 个月 14 天'), findsOneWidget);
    await choose(tester, '周和天');
    expect(
      tester.widget<DayCard>(find.byType(DayCard)).occurrence!.compactValue,
      '8 周 2 天',
    );
    expect(find.text('8 周 2 天'), findsOneWidget);
    await tap(tester, find.byType(DayCard));
    await openEditor(tester);
    await choose(tester, '月和天');
    expect(
      tester.widget<DayCard>(find.byType(DayCard)).occurrence!.compactValue,
      '1 个月 30 天',
    );
    await tap(tester, find.text('取消'));
    expect(repository.pinnedEvent!.format, isNull);
    await openEditor(tester);
    await choose(tester, '月和天');
    await tap(tester, find.byKey(const Key('save-event')));
    expect(repository.pinnedEvent!.format, CountdownFormat.months);
    await tap(tester, find.byTooltip('返回'));
    await tap(tester, find.byTooltip('默认倒计时格式'));
    await choose(tester, '天数');
    expect(
      tester.widget<DayCard>(find.byType(DayCard)).occurrence!.compactValue,
      '1 个月 30 天',
    );
    expect(find.text('58 天'), findsOneWidget);
    await tap(tester, find.byType(DayCard));
    await tap(tester, find.text('小组件预览'));
    await tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    for (final value in ['1 个月 30 天', '58 天']) {
      expect(
        find.descendant(
          of: find.byType(AgendaCard),
          matching: find.text(value),
        ),
        findsOneWidget,
      );
    }
    await tap(tester, find.byTooltip('关闭'));
    await openEditor(tester);
    await choose(tester, '跟随默认');
    await tap(tester, find.byKey(const Key('save-event')));
    expect(repository.pinnedEvent!.format, isNull);
    expect(
      tester.widget<DayCard>(find.byType(DayCard)).occurrence!.compactValue,
      '58 天',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('宽屏年度格式可单独指定并恢复，年度清单页脚显示同一结果', (tester) async {
    tester.view.physicalSize = const Size(1150, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(
      DayEvent(
        id: 'meeting',
        title: '聚会',
        type: DayEventType.countdown,
        createdAt: today,
        date: DateTime(2027, 2, 28),
      ),
    );
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('默认倒计时格式'));
    await choose(tester, '周和天');
    await tap(tester, find.text('年度进度格式'));
    await choose(tester, '月和天');
    expect(
      tester.widget<DayCard>(find.byType(DayCard).first).progress!.compactValue,
      '11 个月',
    );
    await tap(tester, find.text('小组件预览'));
    await tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    await tap(tester, find.text('大号'));
    expect(find.text('今年还剩 11 个月'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AgendaCard), matching: find.text('4 周')),
      findsOneWidget,
    );
    await tap(tester, find.byTooltip('关闭'));
    await tap(tester, find.text('年度进度格式'));
    await choose(tester, '跟随默认');
    expect(repository.yearFormatOverride, isNull);
    expect(
      tester.widget<DayCard>(find.byType(DayCard).last).progress!.compactValue,
      '47 周 5 天',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('窄屏大字号可以阅读跨多年的月数并创建单独设置的日子', (tester) async {
    tester.view.physicalSize = const Size(320, 680);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.setDefaultFormat(CountdownFormat.months);
    await repository.saveEvent(
      DayEvent(
        id: 'past',
        title: '百年纪念',
        type: DayEventType.countdown,
        createdAt: today,
        date: DateTime(1900, 1, 1),
      ),
    );
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('已过 1524 个月 30 天'), 180);
    expect(tester.takeException(), isNull);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 600),
      1800,
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('add-event')));
    await tester.enterText(find.byKey(const Key('event-title')), '新日子');
    await tap(tester, find.byKey(const Key('event-format')));
    await choose(tester, '天数');
    await tap(tester, find.byKey(const Key('save-event')));
    expect(repository.events.last.format, CountdownFormat.days);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
