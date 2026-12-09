import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/domain/widget_background.dart';
import 'package:nice_day/platform/home_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 7);
  final due = DayEvent(
    id: 'due',
    title: '预产期',
    type: DayEventType.dueDate,
    createdAt: today,
    date: DateTime(2027, 2, 3),
  );
  final birthday = DayEvent(
    id: 'birthday',
    title: '生日',
    type: DayEventType.anniversary,
    createdAt: today,
    calendar: CalendarSystem.lunar,
    lunarYear: 1966,
    lunarMonth: 11,
    lunarDay: 1,
  );
  final lunarMonthly = DayEvent(
    id: 'lunar-monthly',
    title: '农历每月',
    type: DayEventType.monthly,
    createdAt: today,
    calendar: CalendarSystem.lunar,
    lunarYear: 2025,
    lunarMonth: 6,
    lunarDay: 30,
  );
  final lunarDue = DayEvent(
    id: 'lunar-due',
    title: '农历预产期',
    type: DayEventType.dueDate,
    createdAt: today,
    calendar: CalendarSystem.lunar,
    lunarYear: 2027,
    lunarMonth: 2,
    lunarDay: 3,
  );
  final lunarCountdown = DayEvent(
    id: 'lunar-countdown',
    title: '农历倒数',
    type: DayEventType.countdown,
    createdAt: today,
    calendar: CalendarSystem.lunar,
    lunarYear: 2027,
    lunarMonth: 2,
    lunarDay: 3,
  );

  test('一次发布主卡和全部事件，以本地录入顺序传递组件所需字段', () {
    final input = (events: [due, birthday], pinnedId: 'due', today: today);
    final snapshot = jsonDecode(widgetPayload(input));
    expect(snapshot['version'], 2);
    expect(snapshot['main'], {
      'id': 'due',
      'kind': 'due',
      'title': '预产期',
      'date': '2027-02-03',
    });
    expect(snapshot['agenda'][0], snapshot['main']);
    expect(snapshot['agenda'][1]['kind'], 'lunar');
    expect(snapshot['agenda'][1].containsKey('monthly'), isFalse);
    expect(
      snapshot['agenda'][1].keys,
      unorderedEquals(['id', 'kind', 'title', 'dates']),
    );
    final empty = jsonDecode(
      widgetPayload((events: [], pinnedId: null, today: today)),
    );
    expect(empty['version'], 2);
    expect(empty['main'], {'kind': 'year'});
    expect(empty['agenda'], [
      {
        'id': annualProgressEventId,
        'kind': 'countdown',
        'title': '2026 年度进度',
        'date': '2026-12-31',
      },
    ]);
  });

  test('农历提供32次未来日期并为跨时区回到前一天保留近期日期', () {
    List<String> lunarDates(int day) {
      final snapshot = jsonDecode(
        widgetPayload((
          events: [birthday],
          pinnedId: null,
          today: DateTime(2026, 12, day),
        )),
      );
      return List<String>.from(snapshot['agenda'][0]['dates'] as List);
    }

    final dates = lunarDates(9);
    expect(dates.first, '2026-12-09');
    expect(dates, hasLength(32));
    expect(dates.toSet().length, dates.length);
    expect(dates, orderedEquals([...dates]..sort()));
    final tomorrow = lunarDates(10);
    expect(tomorrow, hasLength(33));
    expect(tomorrow.take(32), orderedEquals(dates));
    expect(lunarDates(12).first, dates[1]);
  });

  test('农历按月输出月度标记和快照范围，单次与预产期换算公历日期', () {
    List<String> monthlyDates(int day) {
      final snapshot = jsonDecode(
        widgetPayload((
          events: [lunarMonthly],
          pinnedId: null,
          today: DateTime(2025, 7, day),
        )),
      );
      return List<String>.from(snapshot['agenda'][0]['dates'] as List);
    }

    final monthlySnapshot = jsonDecode(
      widgetPayload((
        events: [lunarMonthly],
        pinnedId: null,
        today: DateTime(2025, 7, 24),
      )),
    );
    final monthly = monthlySnapshot['agenda'][0];
    expect(monthly['kind'], 'lunar');
    expect(monthly['monthly'], isTrue);
    expect(
      monthly.keys,
      unorderedEquals(['id', 'kind', 'title', 'monthly', 'dates']),
    );
    final dates = monthlyDates(24);
    expect(
      dates.take(4),
      orderedEquals(['2025-07-24', '2025-08-22', '2025-09-21', '2025-10-20']),
    );
    expect(dates, hasLength(32));
    expect(dates.toSet().length, dates.length);
    expect(dates, orderedEquals([...dates]..sort()));
    final tomorrow = monthlyDates(25);
    expect(tomorrow, hasLength(33));
    expect(tomorrow.take(32), orderedEquals(dates));

    for (final (event, kind) in [
      (lunarDue, 'due'),
      (lunarCountdown, 'countdown'),
    ]) {
      final snapshot = jsonDecode(
        widgetPayload((events: [event], pinnedId: null, today: today)),
      );
      expect(snapshot['agenda'][0], {
        'id': event.id,
        'kind': kind,
        'title': event.title,
        'date': '2027-03-10',
      });
    }
  });

  test('主卡和清单携带各自的有效格式，年度在个人日子置顶时也能单独设置', () {
    final fixed = DayEvent.fromJson({...due.toJson(), 'format': 'days'});
    final input = (events: [fixed, birthday], pinnedId: fixed.id, today: today);
    final doc = jsonDecode(
      widgetPayload(
        input,
        defaultFormat: CountdownFormat.weeks,
        yearFormatOverride: CountdownFormat.months,
      ),
    );
    expect(doc['main']['format'], 'days');
    expect(doc['agenda'][0], doc['main']);
    expect(doc['agenda'][1]['format'], 'weeks');
    expect(doc['yearFormat'], 'months');
    final year = jsonDecode(
      widgetPayload((
        events: [birthday],
        pinnedId: null,
        today: today,
      ), defaultFormat: CountdownFormat.weeks),
    );
    expect(year['main'], {'kind': 'year'});
    expect(year['yearFormat'], 'weeks');
  });

  test('未置顶事件的增改删都会发布，内容相同的刷新只投递一次', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('nice_day/widget');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final snapshots = <Map<String, dynamic>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'update');
      snapshots.add(
        jsonDecode(call.arguments as String) as Map<String, dynamic>,
      );
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    DayEvent other(String title) => DayEvent(
      id: 'other',
      title: title,
      type: DayEventType.countdown,
      createdAt: today,
      date: today,
    );
    final publisher = HomeWidgetPublisher();
    final original = other('出发');
    await publisher.update([due], due.id, today);
    await publisher.update([due, original], due.id, today);
    await publisher.update([due, original], due.id, DateTime(2026, 12, 8));
    await publisher.update([due, other('旅行')], due.id, today);
    await publisher.update([due], due.id, today);
    await publisher.update([due], null, today);
    await publisher.update(
      [due],
      null,
      today,
      defaultFormat: CountdownFormat.days,
    );
    await publisher.update(
      [due],
      null,
      today,
      defaultFormat: CountdownFormat.days,
    );
    await publisher.update(
      [due],
      null,
      today,
      defaultFormat: CountdownFormat.days,
      yearFormatOverride: CountdownFormat.months,
    );
    expect(snapshots.length, 7);
    expect(snapshots[2]['agenda'][1]['title'], '旅行');
    expect(snapshots[3]['agenda'], hasLength(2));
    expect(snapshots[3]['agenda'].last['id'], annualProgressEventId);
    expect(snapshots[0]['main'], snapshots[3]['main']);
    expect(snapshots.last['main'], {'kind': 'year'});
    expect(snapshots[5]['agenda'][0]['format'], 'days');
    expect(snapshots[5]['yearFormat'], 'days');
    expect(snapshots[6]['yearFormat'], 'months');
  });

  test('新事件先于农历换算完成时只写最新版本，写入失败可以重试', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('nice_day/widget');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final delivered = <String>[];
    var attempts = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      attempts++;
      if (attempts == 1) throw PlatformException(code: 'temporary');
      final snapshot = jsonDecode(call.arguments as String);
      delivered.add(snapshot['main']['kind'] as String);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final publisher = HomeWidgetPublisher();
    final pending = publisher.update([birthday], birthday.id, today);
    await publisher.update([due], due.id, today);
    await publisher.update([due], due.id, today);
    await pending;
    expect(attempts, 2);
    expect(delivered, ['due']);
  });

  test('只换背景也更新两种组件，图片与快照一起发送，切回纸色时释放图片', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    const channel = MethodChannel('nice_day/widget');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final sent = <Object?>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final publisher = HomeWidgetPublisher();
    final preset = WidgetBackground.builtIns.last;
    await publisher.update([due], due.id, today, background: preset);
    await publisher.update([due], due.id, today, background: preset);
    final pending = publisher.update(
      [birthday],
      null,
      today,
      background: preset,
    );
    await publisher.update([due], due.id, today);
    await pending;
    expect(sent, hasLength(2));
    final packet = sent.first as Map;
    final snapshot = jsonDecode(packet['json'] as String);
    expect(snapshot['background'], preset.toJson());
    expect(snapshot['main'], snapshot['agenda'].first);
    final bytes = await rootBundle.load(preset.assetPath!);
    expect(packet['image'], orderedEquals(Uint8List.sublistView(bytes)));
    expect(jsonDecode(sent.last as String), isNot(contains('background')));
  });

  test('年度进度可作为小组件条目，删除后主卡回退并显示空状态', () {
    final visible = jsonDecode(
      widgetPayload((events: [due], pinnedId: null, today: today)),
    );
    expect(visible['main'], {'kind': 'year'});
    expect(visible['agenda'].last, {
      'id': annualProgressEventId,
      'kind': 'countdown',
      'title': '2026 年度进度',
      'date': '2026-12-31',
    });

    final hidden = jsonDecode(
      widgetPayload((
        events: [due],
        pinnedId: null,
        today: today,
      ), annualProgressVisible: false),
    );
    expect(hidden['main']['id'], due.id);
    expect(hidden['agenda'], [visible['agenda'][0]]);

    final empty = jsonDecode(
      widgetPayload((
        events: [],
        pinnedId: null,
        today: today,
      ), annualProgressVisible: false),
    );
    expect(empty['main'], {'kind': 'empty'});
    expect(empty['agenda'], isEmpty);
  });
}
