import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/ui/editor/event_editor.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';
import 'package:nice_day/ui/widgets/day_card.dart';
import 'package:nice_day/ui/widgets/event_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('手机首页显示年度进度并可添加第一个日子', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 6, 10)),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的日子'), findsOneWidget);
    expect(find.text('今年还剩'), findsOneWidget);
    expect(find.text('第 340 / 365 天'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-event')));
    await tester.pumpAndSettle();
    expect(find.text('添加日子'), findsOneWidget);
    expect(find.text('预产期'), findsNothing);
    expect(find.text('不重复'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('event-title')), '冬日旅行');
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();

    expect(repository.events.single.title, '冬日旅行');
    expect(repository.events.single.type, DayEventType.countdown);
    expect(repository.pinnedId, repository.events.single.id);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('删除年度进度后首页隐藏并在重启后保持', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 6, 10)),
    );
    await tester.pumpAndSettle();

    expect(find.text('今年还剩'), findsOneWidget);
    await tester.tap(find.byType(DayCard).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('删除年度进度'));
    await tester.tap(find.text('删除年度进度'));
    await tester.pumpAndSettle();
    expect(find.text('删除年度进度？'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(repository.annualProgressVisible, isFalse);
    expect(find.text('今年还剩'), findsNothing);
    expect(find.text('从今天开始'), findsOneWidget);

    final reopened = EventRepository(storage);
    await reopened.load();
    expect(reopened.annualProgressVisible, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('添加按月发薪日，编辑时保留重复规则与名字', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 31)),
    );
    await tester.tap(find.byKey(const Key('add-event')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('event-title')), '发薪日');
    await tester.tap(find.text('按月重复'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(repository.pinnedEvent!.type, DayEventType.monthly);
    await tester.tap(find.byType(DayCard));
    await tester.pumpAndSettle();
    expect(find.text('每月 31 日'), findsWidgets);
    await tester.ensureVisible(find.text('编辑'));
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    final preview = tester.widget<DayCard>(find.byType(DayCard));
    expect(preview.event!.type, DayEventType.monthly);
    expect(preview.event!.title, '发薪日');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('宽屏使用侧栏与详情双栏布局', (tester) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 6, 10)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('年度进度'), findsWidgets);
    expect(find.text('今年进度'), findsOneWidget);
    expect(find.text('剩余天数'), findsOneWidget);
    expect(find.bySemanticsLabel('添加日子'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('320 像素下可直接添加按年重复的农历日子并带键盘保存', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 7, 10)),
    );
    await tester.tap(find.byKey(const Key('add-event')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('按年重复'));
    await tester.pumpAndSettle();
    expect(find.text('每年的这一天是'), findsNothing);
    await tester.ensureVisible(find.text('农历'));
    await tester.tap(find.text('农历'));
    await tester.pumpAndSettle();
    final name = find.byKey(const Key('event-title'));
    await tester.ensureVisible(name);
    await tester.enterText(name, '妈妈生日');
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.pumpAndSettle();
    expect(
      tester.widget<DayCard>(find.byType(DayCard).last).event?.title,
      '妈妈生日',
    );
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(repository.pinnedEvent?.calendar, CalendarSystem.lunar);
    expect(repository.pinnedEvent?.anniversaryKind, AnniversaryKind.yearly);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (type, label) in [
    (DayEventType.countdown, '不重复'),
    (DayEventType.monthly, '按月重复'),
    (DayEventType.anniversary, '按年重复'),
  ]) {
    testWidgets('$label 可在日期右侧切换历法，保存后能再次编辑农历日期', (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final storage = MemoryEventStorage();
      final repository = EventRepository(storage);
      await repository.load();
      await tester.pumpWidget(
        NiceDayApp(repository: repository, now: () => DateTime(2024, 2, 10)),
      );
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.byKey(const Key('add-event')));
      final date = find.byKey(const Key('event-date'));
      await tap(find.text('农历'));
      await tap(find.text(label));
      final lunarToggle = tester.getRect(find.text('农历'));
      expect(
        lunarToggle.center.dy,
        inInclusiveRange(tester.getRect(date).top, tester.getRect(date).bottom),
      );
      expect(lunarToggle.left, greaterThan(tester.getRect(date).right));
      expect(find.text('2024 年 正月初一'), findsOneWidget);
      await tap(date);
      await tap(find.text('初三'));
      await tap(find.text('确定'));
      await tap(find.text('公历'));
      expect(find.text('2024 年 2 月 12 日'), findsWidgets);
      await tap(find.text('农历'));
      await tester.enterText(find.byKey(const Key('event-title')), '聚餐');
      await tap(find.byKey(const Key('save-event')));
      final reopened = EventRepository(storage);
      await reopened.load();
      final saved = reopened.events.single;
      expect(saved.type, type);
      expect(saved.isLunar, isTrue);
      expect((saved.lunarYear, saved.lunarMonth, saved.lunarDay), (2024, 1, 3));
      await tap(find.byType(DayCard).first);
      await tap(find.text('编辑'));
      expect(find.text('2024 年 正月初三'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('编辑已保存的生日后保留年龄', (tester) async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(
      DayEvent(
        id: 'birthday',
        title: '妈妈生日',
        type: DayEventType.anniversary,
        anniversaryKind: AnniversaryKind.birthday,
        date: DateTime(1966, 12, 10),
        createdAt: DateTime(2026),
      ),
      pinIfFirst: true,
    );
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 8)),
    );
    await tester.tap(find.byType(DayCard).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('编辑'));
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(repository.pinnedEvent?.anniversaryKind, AnniversaryKind.birthday);
    expect(find.text('满 60 岁'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('从个人主卡切回年度，清单不重复显示主卡', (tester) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(
      DayEvent(
        id: 'birth',
        title: '预产期',
        type: DayEventType.dueDate,
        createdAt: DateTime(2026),
        date: DateTime(2027, 2, 3),
      ),
      pinIfFirst: true,
    );
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 7)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EventTile), findsNothing);
    expect(find.text('当前主卡'), findsOneWidget);
    expect(find.text('恢复年度主卡'), findsOneWidget);
    await tester.tap(find.byType(AnnualTile));
    await tester.pumpAndSettle();
    expect(find.text('当前主卡'), findsNothing);
    expect(find.text('设为主卡'), findsOneWidget);
    await tester.tap(find.text('设为主卡'));
    await tester.pumpAndSettle();
    expect(repository.pinnedId, isNull);
    expect(find.byType(EventTile), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Windows 置顶小窗可在单日和多日间切换，再恢复原窗口', (tester) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('nice_day/window');
    final calls = <Object?>[];
    final binding = tester.binding.defaultBinaryMessenger;
    binding.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'setCompact');
      calls.add(call.arguments);
      return null;
    });
    addTearDown(() => binding.setMockMethodCallHandler(channel, null));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 7)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('打开置顶小窗'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(360, 270);
    await tester.pumpAndSettle();
    expect(find.text('今年还剩'), findsOneWidget);
    await tester.tap(find.text('查看清单'));
    await tester.pumpAndSettle();
    expect(find.text('还没有日子'), findsOneWidget);
    await repository.saveEvent(
      DayEvent(
        id: 'past',
        title: '上周出发',
        type: DayEventType.countdown,
        createdAt: DateTime(2026),
        date: DateTime(2026, 11, 30),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('上周出发'), findsOneWidget);
    expect(find.text('11/30 · 已过'), findsOneWidget);
    expect(find.text('7 天'), findsOneWidget);
    for (final day in [9, 8]) {
      await repository.saveEvent(
        DayEvent(
          id: 'win-$day',
          title: '$day 日出发',
          type: DayEventType.countdown,
          createdAt: DateTime(2026),
          date: DateTime(2026, 12, day),
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('共 3 项'), findsNothing);
    final first = tester.getCenter(find.text('8 日出发'));
    final second = tester.getCenter(find.text('9 日出发'));
    expect(first.dy, lessThan(second.dy));
    await repository.setDefaultFormat(CountdownFormat.weeks);
    await repository.saveEvent(
      DayEvent(
        id: 'long',
        title: '远行',
        type: DayEventType.countdown,
        createdAt: DateTime(2026),
        date: DateTime(2027, 2, 3),
        format: CountdownFormat.months,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 个月 27 天'), findsOneWidget);
    await tester.tap(find.text('查看单日'));
    await tester.pumpAndSettle();
    expect(find.text('今年还剩'), findsOneWidget);
    expect(
      tester.widget<DayCard>(find.byType(DayCard)).progress!.compactValue,
      '3 周 3 天',
    );
    await tester.tap(find.text('返回主窗口'));
    await tester.pumpAndSettle();
    expect(calls, [true, false]);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('窄屏双倍字号下能查看预产期和组件预览', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final today = DateTime(2026, 12, 7);
    await repository.saveEvent(
      DayEvent(
        id: 'due',
        title: '小满的到来',
        type: DayEventType.dueDate,
        createdAt: today,
        date: DateTime(2027, 2, 3),
      ),
      pinIfFirst: true,
    );
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DayCard));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('小组件预览'));
    await tester.tap(find.text('小组件预览'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    await tester.tap(find.text('清单'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AgendaCard),
        matching: find.text('8 周 2 天'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('预览中号和大号使用本机记录，主卡按日期入列，同日保留录入顺序', (tester) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final today = DateTime(2026, 12, 7);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    for (final (title, day) in [
      ('旅行', 11),
      ('过期', 6),
      ('首映', 7),
      ('见朋友', 7),
      ('生日', 8),
      ('读书会', 9),
      ('预产期', 22),
      ('年假', 24),
    ]) {
      await repository.saveEvent(
        DayEvent(
          id: title,
          title: title,
          createdAt: today,
          type: title == '生日'
              ? DayEventType.anniversary
              : title == '预产期'
              ? DayEventType.dueDate
              : DayEventType.countdown,
          date: DateTime(title == '生日' ? 1990 : 2026, 12, day),
        ),
        pinIfFirst: true,
      );
    }
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('小组件预览'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清单'));
    await tester.pumpAndSettle();
    Finder rowText(String label) => find.descendant(
      of: find.byType(AgendaCard),
      matching: find.text(label),
    );
    expect(rowText('另 6 项'), findsOneWidget);
    expect(rowText('共 8 项'), findsNothing);
    expect(rowText('今年还剩 24 天'), findsNothing);
    expect(rowText('今天'), findsNWidgets(2));
    expect(
      tester.getCenter(rowText('首映')).dy,
      lessThan(tester.getCenter(rowText('见朋友')).dy),
    );
    expect(rowText('生日'), findsOneWidget);
    expect(rowText('旅行'), findsNothing);
    await tester.tap(find.text('大号'));
    await tester.pumpAndSettle();
    expect(rowText('旅行'), findsOneWidget);
    expect(rowText('2 周 1 天'), findsOneWidget);
    expect(rowText('另 3 项'), findsOneWidget);
    expect(rowText('今年还剩 24 天'), findsOneWidget);
    expect(rowText('年假'), findsNothing);
    expect(rowText('过期'), findsNothing);
    await repository.deleteEvent('首映');
    await tester.pumpAndSettle();
    expect(rowText('首映'), findsNothing);
    expect(rowText('年假'), findsOneWidget);
    expect(repository.pinnedId, '旅行');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('保存失败仍在编辑，保留名字并可以重试', (tester) async {
    final today = DateTime(2026, 12, 7);
    var attempts = 0;
    DayEvent? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                saved = await showEventEditor(
                  context,
                  today: today,
                  persist: (_) async {
                    attempts++;
                    if (attempts == 1) throw StateError('存储暂不可用');
                  },
                );
              },
              child: const Text('打开编辑'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('event-title')), '冬日旅行');
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('editor-error')), findsOneWidget);
    expect(saved, isNull);
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(saved?.title, '冬日旅行');
    expect(attempts, 2);
  });
}
