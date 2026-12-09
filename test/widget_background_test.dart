import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/widget_background.dart';
import 'package:nice_day/platform/widget_photo_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('没有旧选择时默认月夜，每个内置背景都能从离线安装包解码', () async {
    final store = MemoryEventStorage('{"version":1,"events":[]}');
    final repository = EventRepository(store);
    await repository.load();
    expect(repository.homeBackground, WidgetBackground.moon);
    expect(repository.detailBackground, WidgetBackground.moon);
    expect(repository.widgetBackground, WidgetBackground.moon);
    expect(repository.backgroundOverride(BackgroundTarget.home), isNull);
    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(repository.backgroundOverride(BackgroundTarget.widget), isNull);
    for (final background in WidgetBackground.builtIns) {
      final data = await rootBundle.load(background.assetPath!);
      final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(400));
      expect(frame.image.width, lessThanOrEqualTo(1024));
      final pixels = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      expect(
        _minimumAccentContrast(Uint8List.sublistView(pixels!), background),
        greaterThanOrEqualTo(4.5),
        reason: background.label,
      );
      frame.image.dispose();
      codec.dispose();
      await repository.setBackground(BackgroundTarget.widget, background);
      final reopened = EventRepository(store);
      await reopened.load();
      expect(reopened.widgetBackground, background);
      expect(reopened.homeBackground, WidgetBackground.moon);
    }
  }, testOn: 'vm');

  test('换背景仅修改背景字段，保留旧日期的原始内容与附加字段', () async {
    final original = {
      'version': 1,
      'pinnedId': 'first',
      'events': [
        {
          'id': 'first',
          'title': '旅行',
          'type': 'countdown',
          'createdAt': '2026-12-07T10:00:00+08:00',
          'date': '2027-01-01',
          'note': '旧版备注',
        },
        {'id': 'other', 'type': 'unknown'},
      ],
      'extra': true,
    };
    final storage = MemoryEventStorage(jsonEncode(original));
    final repository = EventRepository(storage);
    await repository.load();
    expect(repository.pinnedEvent?.title, '旅行');
    for (final choice in [
      WidgetBackground.builtIns.first,
      WidgetBackground.paper,
    ]) {
      await repository.setWidgetBackground(choice);
      final saved = jsonDecode(storage.value!) as Map;
      expect(
        saved.remove('widgetBackgroundOverride'),
        choice.toJson(includePaper: true),
      );
      expect(saved, original);
    }
  });

  test('大照片缩小保存，重启后可读取，切回纸色移除本地副本', () async {
    final photo = await prepareWidgetPhoto(
      await _solidPng(1800, 1200, const ui.Color(0xff202c38)),
    );
    expect(photo.isDark, isTrue);
    expect(photo.isCustom, isTrue);
    final codec = await ui.instantiateImageCodec(photo.photoBytes!);
    final frame = await codec.getNextFrame();
    expect(frame.image.width, lessThanOrEqualTo(1024));
    expect(frame.image.width / frame.image.height, closeTo(1.5, .01));
    frame.image.dispose();
    codec.dispose();
    final store = MemoryEventStorage();
    final repository = EventRepository(store);
    await repository.load();
    await repository.setWidgetBackground(photo);
    expect(store.value, isNot(contains(base64Encode(photo.photoBytes!))));
    final reopened = EventRepository(store);
    await reopened.load();
    expect(
      reopened.widgetBackground.photoBytes,
      orderedEquals(photo.photoBytes!),
    );
    expect(reopened.homeBackground, WidgetBackground.moon);
    await reopened.setWidgetBackground(WidgetBackground.paper);
    expect(await store.readPhoto(photo.id), isNull);
    await reopened.load();
    expect(reopened.widgetBackground.isPaper, isTrue);
  });

  test('选图失败或保存被中断时保留旧选择，坏图不会影响日期读取', () async {
    await expectLater(prepareWidgetPhoto(Uint8List(8)), throwsA(anything));
    final photo = await prepareWidgetPhoto(
      await _solidPng(32, 32, const ui.Color(0xffddd8cf)),
    );
    expect(photo.isDark, isFalse);
    final store = _FallibleStorage();
    final repository = EventRepository(store);
    await repository.load();
    final preset = WidgetBackground.builtIns.first;
    await repository.setWidgetBackground(preset);
    store.failNext = true;
    await expectLater(repository.setWidgetBackground(photo), throwsStateError);
    expect(repository.widgetBackground, preset);
    expect(await store.readPhoto(photo.id), isNull);
    await repository.setWidgetBackground(photo);
    await store.writePhoto(photo.id, Uint8List.fromList([1, 2, 3]));
    await repository.load();
    expect(repository.widgetBackground, WidgetBackground.moon);
    expect(repository.isLoaded, isTrue);
  });

  test('旧 widgetBackground 仅在无新 home 记录时迁移为主界面背景', () async {
    final legacy = WidgetBackground.builtIns.first;
    final store = MemoryEventStorage(
      jsonEncode({
        'version': 1,
        'events': [],
        'widgetBackground': legacy.toJson(),
      }),
    );
    final repository = EventRepository(store);
    await repository.load();
    expect(repository.homeBackground, legacy);
    expect(repository.detailBackground, legacy);
    expect(repository.widgetBackground, legacy);
    expect(repository.backgroundOverride(BackgroundTarget.home), legacy);
    expect(repository.backgroundOverride(BackgroundTarget.widget), isNull);
    final migrated = jsonDecode(store.value!) as Map;
    expect(migrated['homeBackground'], legacy.toJson());
    expect(migrated.containsKey('widgetBackground'), isFalse);

    await repository.setBackground(
      BackgroundTarget.widget,
      WidgetBackground.moon,
    );
    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.homeBackground, legacy);
    expect(reopened.detailBackground, legacy);
    expect(reopened.widgetBackground, WidgetBackground.moon);
    final saved = jsonDecode(store.value!) as Map;
    expect(saved['widgetBackgroundOverride'], WidgetBackground.moon.toJson());
    expect(saved.containsKey('widgetBackground'), isFalse);
  });

  test('已有新 home 记录时忽略旧键，清除 home 后不会重新迁移', () async {
    final legacy = WidgetBackground.builtIns.first;
    final home = WidgetBackground.builtIns[2];
    final store = MemoryEventStorage(
      jsonEncode({
        'version': 1,
        'events': [],
        'homeBackground': home.toJson(),
        'widgetBackground': legacy.toJson(),
      }),
    );
    final repository = EventRepository(store);
    await repository.load();
    expect(repository.homeBackground, home);
    expect(repository.detailBackground, home);
    expect(repository.widgetBackground, home);
    expect(repository.backgroundOverride(BackgroundTarget.home), home);
    expect(repository.backgroundOverride(BackgroundTarget.widget), isNull);

    await repository.setBackground(BackgroundTarget.home, null);
    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.homeBackground, WidgetBackground.moon);
    expect(reopened.detailBackground, WidgetBackground.moon);
    expect(reopened.widgetBackground, WidgetBackground.moon);
    expect(reopened.backgroundOverride(BackgroundTarget.home), isNull);
  });

  test('home/detail/widget 可分别保留显式值，null 清除后继续跟随 home', () async {
    final store = MemoryEventStorage();
    final repository = EventRepository(store);
    await repository.load();
    final coast = WidgetBackground.builtIns[1];
    final dune = WidgetBackground.builtIns[2];
    final mist = WidgetBackground.builtIns.first;

    await repository.setBackground(
      BackgroundTarget.home,
      WidgetBackground.paper,
    );
    expect(repository.homeBackground, WidgetBackground.paper);
    expect(repository.detailBackground, WidgetBackground.paper);
    expect(repository.widgetBackground, WidgetBackground.paper);
    expect(
      repository.backgroundOverride(BackgroundTarget.home),
      WidgetBackground.paper,
    );
    expect((jsonDecode(store.value!) as Map)['homeBackground'], {
      'id': 'paper',
    });

    await repository.setBackground(BackgroundTarget.detail, mist);
    await repository.setBackground(BackgroundTarget.widget, dune);
    await repository.setBackground(BackgroundTarget.home, coast);
    expect(repository.homeBackground, coast);
    expect(repository.detailBackground, mist);
    expect(repository.widgetBackground, dune);

    await repository.setBackground(BackgroundTarget.detail, null);
    await repository.setBackground(BackgroundTarget.widget, null);
    expect(repository.detailBackground, coast);
    expect(repository.widgetBackground, coast);
    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(repository.backgroundOverride(BackgroundTarget.widget), isNull);

    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.homeBackground, coast);
    expect(reopened.backgroundOverride(BackgroundTarget.home), coast);

    await reopened.setBackground(BackgroundTarget.home, null);
    expect(reopened.homeBackground, WidgetBackground.moon);
    expect(reopened.detailBackground, WidgetBackground.moon);
    expect(reopened.widgetBackground, WidgetBackground.moon);
  });

  test('多个目标的自选照片互不误删，切换后只清理无引用副本', () async {
    final first = WidgetBackground.photo(
      Uint8List.fromList([1, 2, 3]),
      isDark: true,
      scrim: 90,
    );
    final second = WidgetBackground.photo(
      Uint8List.fromList([4, 5, 6]),
      isDark: false,
      scrim: 64,
    );
    final store = MemoryEventStorage();
    final repository = EventRepository(store);
    await repository.load();

    await repository.setBackground(BackgroundTarget.home, first);
    await repository.setBackground(BackgroundTarget.detail, second);
    expect(await store.readPhoto(first.id), isNotNull);
    expect(await store.readPhoto(second.id), isNotNull);

    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.homeBackground, first);
    expect(reopened.detailBackground, second);
    expect(reopened.widgetBackground, first);

    await reopened.setBackground(BackgroundTarget.home, WidgetBackground.paper);
    expect(await store.readPhoto(first.id), isNull);
    expect(await store.readPhoto(second.id), isNotNull);
    expect(reopened.detailBackground, second);
    expect(reopened.widgetBackground, WidgetBackground.paper);

    await reopened.setBackground(BackgroundTarget.detail, null);
    expect(await store.readPhoto(second.id), isNull);
    expect(reopened.detailBackground, WidgetBackground.paper);
  });

  test('读照片暂时失败时保留磁盘引用，后续保存也不会误删', () async {
    final photo = WidgetBackground.photo(
      Uint8List.fromList([13, 14, 15]),
      isDark: true,
      scrim: 88,
    );
    final store = _ReadFailStorage();
    final repository = EventRepository(store);
    await repository.load();
    await repository.setBackground(BackgroundTarget.home, photo);

    store.failRead = true;
    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.homeBackground, WidgetBackground.moon);

    await reopened.setBackground(
      BackgroundTarget.detail,
      WidgetBackground.paper,
    );
    store.failRead = false;
    expect(await store.readPhoto(photo.id), isNotNull);

    final recovered = EventRepository(store);
    await recovered.load();
    expect(recovered.homeBackground, photo);
    expect(recovered.detailBackground, WidgetBackground.paper);
  });

  test('选图取消不改背景，保存失败保留旧选择并清理新照片', () async {
    final store = _FallibleStorage();
    final repository = EventRepository(store);
    await repository.load();
    final preset = WidgetBackground.builtIns.first;
    await repository.setBackground(BackgroundTarget.home, preset);

    await repository.pickBackgroundPhoto(
      BackgroundTarget.detail,
      () async => null,
    );
    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(repository.detailBackground, preset);
    expect(store.pendingTarget, isNull);

    final photo = WidgetBackground.photo(
      Uint8List.fromList([7, 8, 9]),
      isDark: true,
      scrim: 120,
    );
    store.failNext = true;
    await expectLater(
      repository.pickBackgroundPhoto(
        BackgroundTarget.detail,
        () async => photo,
      ),
      throwsStateError,
    );
    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(repository.detailBackground, preset);
    expect(await store.readPhoto(photo.id), isNull);
    expect(store.pendingTarget, isNull);

    await repository.pickBackgroundPhoto(
      BackgroundTarget.detail,
      () async => photo,
    );
    expect(repository.detailBackground, photo);
    expect(repository.homeBackground, preset);
    expect(store.pendingTarget, isNull);
  });

  test('日子照片恢复到原日子，多个日子共用时保留到最后一个删除', () async {
    final store = MemoryEventStorage(
      jsonEncode({
        'events': [
          for (final id in ['a', 'b'])
            {'id': id, 'title': id, 'date': '2026-12-25'},
        ],
      }),
    );
    final repository = EventRepository(store);
    await repository.load();
    final photo = WidgetBackground.photo(
      Uint8List.fromList([1, 2, 3]),
      isDark: true,
      scrim: 65,
    );
    final interrupted = Completer<WidgetBackground?>();
    final picking = repository.pickBackgroundPhoto(
      BackgroundTarget.detail,
      () => interrupted.future,
      coverEventId: 'a',
    );
    await Future<void>.delayed(Duration.zero);
    final restored = EventRepository(store);
    await restored.load();
    expect(restored.pendingCoverEventId, 'a');
    interrupted.complete(null);
    await picking;
    await restored.pickBackgroundPhoto(
      restored.pendingBackgroundTarget!,
      () async => photo,
      coverEventId: restored.pendingCoverEventId,
    );
    expect(restored.detailBackground, WidgetBackground.moon);
    expect(restored.eventCover('a'), photo);
    expect(restored.eventCover('b'), isNull);
    await restored.setBackground(
      BackgroundTarget.detail,
      photo,
      coverEventId: 'b',
    );
    await restored.deleteEvent('a');
    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.eventCover('b'), photo);
    await reopened.deleteEvent('b');
    expect(await store.readPhoto(photo.id), isNull);
  });

  test('Android 丢失选图后按原目标恢复', () async {
    final store = MemoryEventStorage();
    final repository = EventRepository(store);
    await repository.load();
    final preset = WidgetBackground.builtIns.first;
    await repository.setBackground(BackgroundTarget.home, preset);

    final interrupted = Completer<WidgetBackground?>();
    final stalePick = repository.pickBackgroundPhoto(
      BackgroundTarget.detail,
      () => interrupted.future,
    );
    await Future<void>.delayed(Duration.zero);
    expect(store.pendingTarget, BackgroundTarget.detail.name);

    final restarted = EventRepository(store);
    await restarted.load();
    expect(restarted.pendingBackgroundTarget, BackgroundTarget.detail);
    interrupted.complete(null);
    await stalePick;

    final photo = WidgetBackground.photo(
      Uint8List.fromList([10, 11, 12]),
      isDark: false,
      scrim: 70,
    );
    await restarted.pickBackgroundPhoto(
      restarted.pendingBackgroundTarget!,
      () async => photo,
    );
    expect(restarted.homeBackground, preset);
    expect(restarted.detailBackground, photo);
    expect(restarted.widgetBackground, preset);
    expect(store.pendingTarget, isNull);
  });

  test('高反差照片上的清单强调文字也能读清，透明处按白底处理', () async {
    for (final dark in [true, false]) {
      final base = dark
          ? const ui.Color(0xff000000)
          : const ui.Color(0xffffffff);
      final spot = dark
          ? const ui.Color(0xffffffff)
          : const ui.Color(0xff000000);
      final photo = await prepareWidgetPhoto(
        await _solidPng(80, 80, base, spot: spot),
      );
      expect(photo.isDark, dark);
      final mixedPixels = Uint8List.fromList([
        0,
        0,
        0,
        255,
        255,
        255,
        255,
        255,
      ]);
      expect(
        _minimumAccentContrast(mixedPixels, photo),
        greaterThanOrEqualTo(4.5),
      );
    }
    final transparent = await prepareWidgetPhoto(
      await _solidPng(8, 8, const ui.Color(0x00000000)),
    );
    expect(transparent.isDark, isFalse);
  });
}

double _minimumAccentContrast(Uint8List rgba, WidgetBackground background) {
  double linear(double value) {
    final channel = value / 255;
    return channel <= 0.04045
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  final alpha = background.scrim / 255;
  final veil = background.isDark ? 0 : 255;
  final channels = List.generate(
    256,
    (value) => linear(value * (1 - alpha) + veil * alpha),
  );
  final ink = background.isDark ? [255, 235, 203] : [119, 47, 35];
  final text =
      0.2126 * linear(ink[0].toDouble()) +
      0.7152 * linear(ink[1].toDouble()) +
      0.0722 * linear(ink[2].toDouble());
  var lowest = double.infinity;
  for (var offset = 0; offset < rgba.length; offset += 4) {
    final pixel =
        0.2126 * channels[rgba[offset]] +
        0.7152 * channels[rgba[offset + 1]] +
        0.0722 * channels[rgba[offset + 2]];
    lowest = math.min(
      lowest,
      (math.max(pixel, text) + 0.05) / (math.min(pixel, text) + 0.05),
    );
  }
  return lowest;
}

Future<Uint8List> _solidPng(
  int width,
  int height,
  ui.Color color, {
  ui.Color? spot,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..drawColor(color, ui.BlendMode.src);
  if (spot != null) {
    canvas.drawRect(
      const ui.Rect.fromLTWH(3, 3, 10, 10),
      ui.Paint()..color = spot,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return Uint8List.sublistView(png!);
}

class _FallibleStorage extends MemoryEventStorage {
  bool failNext = false;

  @override
  Future<void> write(String value) async {
    if (failNext) {
      failNext = false;
      throw StateError('无法保存');
    }
    await super.write(value);
  }
}

class _ReadFailStorage extends MemoryEventStorage {
  bool failRead = false;

  @override
  Future<Uint8List?> readPhoto(String id) async {
    if (failRead) throw Exception('暂时无法读取照片');
    return super.readPhoto(id);
  }
}
