import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/domain/widget_background.dart';
import 'package:nice_day/ui/app_theme.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';
import 'package:nice_day/ui/widgets/paper_card.dart';
import 'package:nice_day/ui/widgets/widget_preview_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 7);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('320 宽双倍字号可保存背景、滚动六行清单并恢复纸色', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = MemoryEventStorage();
    final repository = EventRepository(store);
    await repository.load();
    for (var index = 0; index < 6; index++) {
      await repository.saveEvent(
        DayEvent(
          id: '$index',
          title: '日子 ${index + 1}',
          createdAt: _today,
          date: DateTime(2026, 12, 7 + index),
          type: DayEventType.countdown,
        ),
      );
    }
    await _openPreview(tester, repository);
    final preset = WidgetBackground.builtIns.firstWhere((item) => !item.isDark);
    await _tap(tester, find.text(preset.label));
    final reopened = EventRepository(store);
    await reopened.load();
    expect(reopened.widgetBackground, preset);
    expect(_selected(tester, preset.label), isTrue);
    final image = tester
        .widget<PaperCard>(find.byType(PaperCard))
        .backgroundImage!;
    expect((image.image as AssetImage).assetName, preset.assetPath);
    expect(image.alignment, Alignment.center);
    expect(image.fit, BoxFit.cover);
    expect(
      image.colorFilter,
      ColorFilter.mode(Colors.white.withAlpha(preset.scrim), BlendMode.srcOver),
    );
    expect(
      tester.widget<Text>(find.text('今年还剩')).style?.color,
      const Color(0xFF343A32),
    );

    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    expect(_agendaImage(tester), image);
    await _tap(tester, find.text('大号'));
    await tester.ensureVisible(find.text('日子 6'));
    expect(find.text('今年还剩 24 天'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('今天')).style?.color,
      const Color(0xFF772F23),
    );
    await _tap(tester, find.text(WidgetBackground.paper.label));
    expect(repository.widgetBackground.isPaper, isTrue);
    expect(_agendaImage(tester), isNull);
    expect(find.text('完成').hitTestable(), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('个人主卡可重试失败的预设，保存背景与置顶互相独立', (tester) async {
    final store = _FallibleStorage();
    final repository = EventRepository(store);
    await repository.load();
    final event = DayEvent(
      id: 'expo',
      title: '周末看展',
      createdAt: _today,
      date: DateTime(2026, 12, 12),
      type: DayEventType.countdown,
    );
    await repository.saveEvent(event);
    await _openPreview(tester, repository, eventId: event.id);
    final preset = WidgetBackground.builtIns.first;
    store.failNext = true;
    await _tap(tester, find.text(preset.label));
    expect(find.text('背景保存失败，请重试。'), findsOneWidget);
    expect(_selected(tester, WidgetBackground.paper.label), isTrue);
    await _tap(tester, find.text(preset.label));
    expect(find.text('背景保存失败，请重试。'), findsNothing);
    expect(repository.widgetBackground, preset);
    expect(repository.pinnedId, isNull);
    expect(
      tester.widget<Text>(find.text(event.title)).style?.color,
      const Color(0xFF20241F),
    );
    await _tap(tester, find.widgetWithText(FilledButton, '设为主卡'));
    expect(repository.pinnedId, event.id);
    expect(repository.widgetBackground, preset);
    expect(find.text('完成').hitTestable(), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('选图和换图支持取消、失败重试，等待时只提交一次', (tester) async {
    final store = _FallibleStorage();
    final repository = EventRepository(store);
    await repository.load();
    final preset = WidgetBackground.builtIns.first;
    await repository.setWidgetBackground(preset);
    late Completer<WidgetBackground?> picker;
    var picks = 0;
    await _openPreview(
      tester,
      repository,
      pickPhoto: () {
        picks++;
        picker = Completer<WidgetBackground?>();
        return picker.future;
      },
    );
    final pick = find.text('选图');
    await tester.ensureVisible(pick);
    await tester.tap(pick);
    await tester.tap(pick);
    await tester.pump();
    expect(picks, 1);
    final flags = tester
        .getSemantics(find.bySemanticsLabel('从本机选图'))
        .flagsCollection;
    expect(flags.isEnabled.toBoolOrNull(), isFalse);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text(WidgetBackground.paper.label));
    picker.complete(null);
    await tester.pumpAndSettle();
    expect(repository.widgetBackground, preset);
    expect(_selected(tester, preset.label), isTrue);

    await _tap(tester, pick);
    picker.completeError(const FormatException('图片损坏'));
    await tester.pumpAndSettle();
    expect(find.text('照片设置失败，请重新选图。'), findsOneWidget);
    expect(repository.widgetBackground, preset);

    final photo = WidgetBackground.photo(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAIAAAB7QOjdAAAAD0lEQVR4nGOQM9DIaZsIAAUsAfqGrShmAAAAAElFTkSuQmCC',
      ),
      isDark: true,
      scrim: 132,
    );
    await _tap(tester, pick);
    picker.complete(photo);
    await tester.pumpAndSettle();
    expect(_selected(tester, '自选照片，换图'), isTrue);
    expect(find.text('照片设置失败，请重新选图。'), findsNothing);
    final image = tester
        .widget<PaperCard>(find.byType(PaperCard))
        .backgroundImage!;
    expect((image.image as MemoryImage).bytes, photo.photoBytes);
    expect(
      image.colorFilter,
      ColorFilter.mode(Colors.black.withAlpha(132), BlendMode.srcOver),
    );
    final replacement = WidgetBackground.photo(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAIAAAB7QOjdAAAAD0lEQVR4nGPYdXbf57cPABDvBQaVOG/VAAAAAElFTkSuQmCC',
      ),
      isDark: false,
      scrim: 75,
    );
    store.failNext = true;
    await _tap(tester, find.text('换图'));
    picker.complete(replacement);
    await tester.pumpAndSettle();
    expect(repository.widgetBackground, photo);
    expect(find.text('照片设置失败，请重新选图。'), findsOneWidget);
    await _tap(tester, find.text('换图'));
    picker.complete(replacement);
    await tester.pumpAndSettle();
    expect(repository.widgetBackground, replacement);
    expect(find.text('照片设置失败，请重新选图。'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Windows 详情可设置深色背景，小窗两种卡共用，详情仍用纸色', (tester) async {
    tester.view.physicalSize = const Size(1180, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('nice_day/window');
    final binding = tester.binding.defaultBinaryMessenger;
    binding.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => binding.setMockMethodCallHandler(channel, null));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => _today),
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('小窗背景'));
    final dark = WidgetBackground.builtIns.firstWhere((item) => item.isDark);
    await _tap(tester, find.text(dark.label));
    await _tap(tester, find.text('完成'));
    final paperCards = tester.widgetList<PaperCard>(find.byType(PaperCard));
    expect(paperCards, isNotEmpty);
    expect(paperCards.every((card) => card.backgroundImage == null), isTrue);
    await _tap(tester, find.text('打开置顶小窗'));
    tester.view.physicalSize = const Size(360, 270);
    await tester.pumpAndSettle();
    final card = find.byType(PaperCard);
    final image = tester.widget<PaperCard>(card).backgroundImage!;
    expect((image.image as AssetImage).assetName, dark.assetPath);
    final colors = AppPalette.of(tester.element(card));
    expect(colors.ink, const Color(0xFFFFFCF3));
    expect(colors.mutedInk, const Color(0xFFF5F0E5));
    expect(colors.accent, const Color(0xFFFFEBCB));
    await _tap(tester, find.text('查看清单'));
    expect(_agendaImage(tester), image);
    await repository.setWidgetBackground(WidgetBackground.paper);
    await tester.pumpAndSettle();
    expect(_agendaImage(tester), isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}

Future<void> _openPreview(
  WidgetTester tester,
  EventRepository repository, {
  String? eventId,
  Future<WidgetBackground?> Function()? pickPhoto,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showWidgetPreview(
              context,
              repository: repository,
              today: _today,
              eventId: eventId,
              pickPhoto: pickPhoto ?? () async => null,
            ),
            child: const Text('预览'),
          ),
        ),
      ),
    ),
  );
  await _tap(tester, find.text('预览'));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

bool? _selected(WidgetTester tester, String label) => tester
    .getSemantics(find.bySemanticsLabel(label))
    .flagsCollection
    .isSelected
    .toBoolOrNull();

DecorationImage? _agendaImage(WidgetTester tester) {
  final card = find
      .descendant(of: find.byType(AgendaCard), matching: find.byType(Container))
      .first;
  return (tester.widget<Container>(card).decoration as BoxDecoration).image;
}

class _FallibleStorage extends MemoryEventStorage {
  bool failNext = false;

  @override
  Future<void> write(String value) async {
    if (failNext) {
      failNext = false;
      throw StateError('写入失败');
    }
    await super.write(value);
  }
}
