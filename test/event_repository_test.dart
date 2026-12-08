import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';

void main() {
  DayEvent makeEvent(String id, {CountdownFormat? format}) => DayEvent(
    id: id,
    title: '日子 $id',
    type: DayEventType.countdown,
    createdAt: DateTime(2026),
    date: DateTime(2027, 1, 1),
    format: format,
  );

  test('默认格式、单个日子和年度格式独立保存，切回跟随后可重启', () async {
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    await Future.wait([
      repository.setDefaultFormat(CountdownFormat.months),
      repository.saveEvent(makeEvent('a', format: CountdownFormat.days)),
      repository.setYearFormat(CountdownFormat.weeks),
      repository.saveEvent(makeEvent('b'), pinIfFirst: true),
      repository.pin('a'),
    ]);
    final restored = EventRepository(storage);
    await restored.load();
    expect(restored.defaultFormat, CountdownFormat.months);
    expect(restored.yearFormat, CountdownFormat.weeks);
    expect(restored.pinnedEvent!.format, CountdownFormat.days);
    expect(restored.eventById('b')!.format, isNull);
    await restored.setDefaultFormat(CountdownFormat.days);
    await restored.setYearFormat(null);
    await restored.saveEvent(makeEvent('a'));
    await repository.load();
    expect(repository.yearFormat, CountdownFormat.days);
    expect(repository.yearFormatOverride, isNull);
    expect(repository.pinnedEvent!.format, isNull);
    expect(
      (jsonDecode(storage.value!)['events'] as List).first.containsKey(
        'format',
      ),
      false,
    );
  });

  test('改格式偏好能保留未知记录、额外字段及原始时间戳', () async {
    final raw = {
      'version': 1,
      'events': [
        {
          ...makeEvent('a').toJson(),
          'format': 17,
          'createdAt': '2026-01-01T08:00:00+08:00',
          'extra': 9,
        },
        {'type': 'future', 'id': 'b'},
        {'type': 'future', 'id': 'a'},
      ],
      'defaultFormat': 'future',
      'yearFormat': ['future'],
      'extra': 3,
    };
    final storage = MemoryEventStorage(jsonEncode(raw));
    final repository = EventRepository(storage);
    await repository.load();
    expect(repository.defaultFormat, isNull);
    expect(repository.yearFormat, isNull);
    expect(repository.eventById('a')!.format, isNull);
    await repository.setDefaultFormat(CountdownFormat.weeks);
    await repository.setYearFormat(CountdownFormat.months);
    expect(jsonDecode(storage.value!), {
      ...raw,
      'defaultFormat': 'weeks',
      'yearFormat': 'months',
    });
    final original = (raw['events'] as List).first as Map;
    await repository.saveEvent(
      DayEvent.fromJson({
        ...makeEvent('a').toJson(),
        'createdAt': original['createdAt'],
        'format': 'weeks',
      }),
    );
    final after = jsonDecode(storage.value!);
    expect(after['events'], [
      {...original, 'format': 'weeks'},
      {'type': 'future', 'id': 'b'},
      {'type': 'future', 'id': 'a'},
    ]);
    expect(after['extra'], 3);
    expect(after['yearFormat'], 'months');
    await repository.load();
    expect(repository.eventById('a')!.format, CountdownFormat.weeks);
  });

  test('格式保存失败后保留原选择并可重试', () async {
    final storage = _FallibleStorage();
    final repository = EventRepository(storage);
    await repository.load();
    storage.failNext = true;
    await expectLater(
      repository.setDefaultFormat(CountdownFormat.weeks),
      throwsStateError,
    );
    expect(repository.defaultFormat, isNull);
    await repository.setDefaultFormat(CountdownFormat.weeks);
    expect(repository.yearFormat, CountdownFormat.weeks);
  });

  test('保存、置顶并重新载入', () async {
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    await repository.saveEvent(makeEvent('a'));
    await repository.pin('a');

    final restored = EventRepository(storage);
    await restored.load();

    expect(restored.events.single.title, '日子 a');
    expect(restored.pinnedId, 'a');
  });

  test('删除置顶日子后恢复年度主卡', () async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(makeEvent('a'));
    await repository.pin('a');
    await repository.deleteEvent('a');

    expect(repository.events, isEmpty);
    expect(repository.pinnedId, isNull);
  });

  test('损坏的单条记录不会清空其余数据', () async {
    final storage = MemoryEventStorage(
      '{"version":1,"pinnedId":null,"events":['
      '{"title":"bad"},'
      '{"id":"good","title":"保留","type":"countdown",'
      '"createdAt":"2026-01-01T00:00:00.000","date":"2027-01-01"}'
      ']}',
    );
    final repository = EventRepository(storage);
    await repository.load();

    expect(repository.events.single.id, 'good');
  });

  test('并发添加与置顶按发起顺序保存，重复载入不产生副本', () async {
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    await Future.wait([
      repository.saveEvent(makeEvent('a'), pinIfFirst: true),
      repository.saveEvent(makeEvent('b'), pinIfFirst: true),
      repository.pin('b'),
    ]);
    await repository.load();
    expect(repository.events.map((event) => event.id), ['a', 'b']);
    expect(repository.pinnedId, 'b');
  });

  test('写入失败保留原主卡并可再次写入', () async {
    final storage = _FallibleStorage();
    final repository = EventRepository(storage);
    await repository.load();
    await repository.saveEvent(makeEvent('a'), pinIfFirst: true);
    storage.failNext = true;
    await expectLater(repository.deleteEvent('a'), throwsStateError);
    expect(repository.pinnedEvent?.id, 'a');
    await repository.saveEvent(makeEvent('b'));
    await repository.load();
    expect(repository.events.length, 2);
  });
}

class _FallibleStorage extends MemoryEventStorage {
  bool failNext = false;

  @override
  Future<void> write(String value) async {
    if (failNext) {
      failNext = false;
      throw StateError('存储不可用');
    }
    await super.write(value);
  }
}
