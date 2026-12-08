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

  test('旧记录使用纸色，每个内置背景都能从离线安装包解码', () async {
    final store = MemoryEventStorage('{"version":1,"events":[]}');
    final repository = EventRepository(store);
    await repository.load();
    expect(repository.widgetBackground.isPaper, isTrue);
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
      await repository.setWidgetBackground(background);
      final reopened = EventRepository(store);
      await reopened.load();
      expect(reopened.widgetBackground, background);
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
      expect(saved.remove('widgetBackground'), choice.toJson());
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
    expect(repository.widgetBackground.isPaper, isTrue);
    expect(repository.isLoaded, isTrue);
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
