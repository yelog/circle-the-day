import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/platform/widget_deep_link.dart';
import 'package:nice_day/ui/detail/day_detail.dart';

void main() {
  const channel = MethodChannel('nice_day/deeplink');

  DayEvent event(String id, String title, DateTime date) => DayEvent(
    id: id,
    title: title,
    type: DayEventType.countdown,
    date: date,
    createdAt: DateTime(2026),
  );

  Future<void> pumpApp(
    WidgetTester tester, {
    String? pendingEventId,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(WidgetDeepLink.stop);

    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(
      event('trip', '旅行出发', DateTime(2026, 12, 20)),
      pinIfFirst: true,
    );
    await repository.saveEvent(
      event('birthday', '妈妈生日', DateTime(2026, 12, 10)),
    );

    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'consumePendingEvent') return null;
      final id = pendingEventId;
      pendingEventId = null;
      return id;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => DateTime(2026, 12, 8)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openFromWidget(WidgetTester tester, String id) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall('openEvent', id)),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  String? detailId(WidgetTester tester) =>
      tester.widget<DayDetailPage>(find.byType(DayDetailPage)).eventId;

  testWidgets('冷启动时消费小组件待打开的日子', (tester) async {
    await pumpApp(tester, pendingEventId: 'birthday');
    expect(detailId(tester), 'birthday');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('连续点击小组件的不同行和同一行后，侧滑一次回到首页', (tester) async {
    await pumpApp(tester);
    expect(find.text('我的日子'), findsOneWidget);

    for (final id in ['trip', 'birthday', 'birthday']) {
      await openFromWidget(tester, id);
      expect(detailId(tester), id);
    }

    await tester.dragFrom(const Offset(1, 350), const Offset(330, 0));
    await tester.pumpAndSettle();
    expect(find.text('我的日子'), findsOneWidget);
    expect(find.byType(DayDetailPage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('编辑新日子时打开小组件，返回后可以继续填写草稿', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('add-event')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('event-title')), '还没写完的日子');

    await openFromWidget(tester, 'trip');
    await openFromWidget(tester, 'birthday');
    expect(detailId(tester), 'birthday');

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    final title = tester.widget<TextField>(
      find.byKey(const Key('event-title')),
    );
    expect(title.controller!.text, '还没写完的日子');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('宽屏时小组件深链切换到对应详情栏', (tester) async {
    await pumpApp(
      tester,
      size: const Size(1180, 800),
      pendingEventId: 'birthday',
    );

    final detail = tester.widget<DayDetailView>(find.byType(DayDetailView));
    expect(detail.event?.id, 'birthday');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
