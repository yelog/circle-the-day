import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/domain/widget_background.dart';
import 'package:nice_day/ui/detail/day_detail.dart';
import 'package:nice_day/ui/widgets/day_card.dart';
import 'package:nice_day/ui/widgets/event_tile.dart';
import 'package:nice_day/ui/widgets/paper_card.dart';
import 'package:nice_day/ui/widgets/paper_backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 7);
final _moon = WidgetBackground.builtIns.firstWhere(
  (background) => background.id == 'moon',
);
const _homeTooltip = '主界面背景';
const _detailTooltip = '详情页背景';
const _followHomeLabel = '跟随主界面';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('手机首页和详情默认使用月夜，并提供背景设置入口', (tester) async {
    _setSurface(tester, const Size(390, 844));

    final repository = await _pumpApp(tester);

    expect(find.byTooltip(_homeTooltip), findsOneWidget);
    expect(_backdropFor(tester, find.text('我的日子')).background, _moon);
    expect(repository.homeBackground, _moon);
    expect(repository.widgetBackground, _moon);
    expect(
      _assetImagesFor(tester, find.text('我的日子')),
      contains(_portraitAsset(_moon)),
    );

    await _tapVisible(tester, find.byType(DayCard).first);

    expect(find.text('日子详情'), findsOneWidget);
    expect(find.byTooltip(_detailTooltip), findsOneWidget);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, _moon);
    expect(repository.detailBackground, _moon);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320、390、430 宽手机均显示入口、预设和竖版背景', (tester) async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final home = WidgetBackground.builtIns.first;
    await repository.setBackground(BackgroundTarget.home, home);

    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      _setSurface(tester, size);
      await _pumpApp(tester, repository: repository);

      expect(find.byTooltip(_homeTooltip), findsOneWidget);
      expect(_backdropFor(tester, find.text('我的日子')).background, home);
      expect(
        _assetImagesFor(tester, find.text('我的日子')),
        contains(_portraitAsset(home)),
      );

      await _tapVisible(tester, find.byTooltip(_homeTooltip));
      _expectPicker(tester, title: _homeTooltip, hasFollowHome: false);

      await _tapVisible(tester, find.text('关闭'));
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('详情背景独立覆盖，跟随主界面时恢复当前主界面背景', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    final home = WidgetBackground.builtIns[0];
    final detail = WidgetBackground.builtIns[1];
    final nextHome = WidgetBackground.builtIns[2];
    await repository.setBackground(BackgroundTarget.home, home);

    await _pumpApp(tester, repository: repository);
    await _tapVisible(tester, find.byType(DayCard).first);

    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, home);

    await _tapVisible(tester, find.byTooltip(_detailTooltip));
    _expectPicker(tester, title: _detailTooltip, hasFollowHome: true);
    await _tapVisible(tester, find.text(detail.label));

    expect(repository.backgroundOverride(BackgroundTarget.detail), detail);
    expect(repository.detailBackground, detail);
    expect(repository.homeBackground, home);
    expect(repository.widgetBackground, home);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, detail);
    _expectPicker(tester, title: _detailTooltip, hasFollowHome: true);

    final reopened = EventRepository(storage);
    await reopened.load();
    expect(reopened.backgroundOverride(BackgroundTarget.detail), detail);
    expect(reopened.homeBackground, home);
    expect(reopened.detailBackground, detail);
    expect(reopened.widgetBackground, home);

    await _tapVisible(tester, find.text('关闭'));
    await repository.setBackground(BackgroundTarget.home, nextHome);
    await tester.pumpAndSettle();
    expect(repository.homeBackground, nextHome);
    expect(repository.detailBackground, detail);
    expect(repository.widgetBackground, nextHome);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, detail);

    await _tapVisible(tester, find.byTooltip(_detailTooltip));
    await _tapVisible(tester, find.text(_followHomeLabel));
    expect(repository.backgroundOverride(BackgroundTarget.detail), isNull);
    expect(repository.detailBackground, nextHome);
    expect(repository.widgetBackground, nextHome);
    expect(
      _backdropFor(tester, find.byType(DayDetailView)).background,
      nextHome,
    );
    _expectPicker(tester, title: _detailTooltip, hasFollowHome: true);
    await _tapVisible(tester, find.text('关闭'));

    await _tapVisible(tester, find.byTooltip('返回'));
    expect(_backdropFor(tester, find.text('我的日子')).background, nextHome);
    await _tapVisible(tester, find.byType(DayCard).first);
    expect(
      _backdropFor(tester, find.byType(DayDetailView)).background,
      nextHome,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏真实页面分别显示主界面与详情背景', (tester) async {
    _setSurface(tester, const Size(1180, 800));
    final repository = await _pumpApp(tester);
    final home = WidgetBackground.builtIns[0];
    final detail = WidgetBackground.builtIns[2];

    expect(find.byType(DayDetailView), findsOneWidget);
    expect(find.byTooltip(_homeTooltip), findsOneWidget);
    expect(find.byTooltip(_detailTooltip), findsOneWidget);

    await _tapVisible(tester, find.byTooltip(_homeTooltip));
    _expectPicker(tester, title: _homeTooltip, hasFollowHome: false);
    await _tapVisible(tester, find.text(home.label));
    await _tapVisible(tester, find.text('关闭'));

    await _tapVisible(tester, find.byTooltip(_detailTooltip));
    _expectPicker(tester, title: _detailTooltip, hasFollowHome: true);
    await _tapVisible(tester, find.text(detail.label));
    await _tapVisible(tester, find.text('关闭'));

    expect(repository.homeBackground, home);
    expect(repository.detailBackground, detail);
    expect(repository.widgetBackground, home);
    expect(_backdropFor(tester, find.text('我的日子')).background, home);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, detail);
    expect(
      _assetImagesFor(tester, find.text('我的日子')),
      contains(_portraitAsset(home)),
    );
    expect(
      _assetImagesFor(tester, find.byType(DayDetailView)),
      contains(_portraitAsset(detail)),
    );
    expect(find.byTooltip('返回'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('每个日子详情背景独立，未设置时回退全局详情背景', (tester) async {
    _setSurface(tester, const Size(1180, 800));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final global = WidgetBackground.builtIns[0];
    final cover = WidgetBackground.builtIns[1];
    await repository.setBackground(BackgroundTarget.home, _moon);
    await repository.setBackground(BackgroundTarget.detail, global);
    for (final id in ['旅行', '生日']) {
      await repository.saveEvent(
        DayEvent(
          id: id,
          title: id,
          type: DayEventType.countdown,
          createdAt: _today,
          date: DateTime(2026, 12, 25),
        ),
        pinIfFirst: true,
      );
    }
    await repository.setBackground(
      BackgroundTarget.detail,
      cover,
      coverEventId: '旅行',
    );

    await _pumpApp(tester, repository: repository);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, cover);
    expect(tester.widget<DayCard>(find.byType(DayCard).last).background, cover);

    await _tapVisible(tester, find.widgetWithText(EventTile, '生日'));
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, global);
    expect(
      tester.widget<DayCard>(find.byType(DayCard).last).background,
      global,
    );

    await _tapVisible(tester, find.byTooltip('日子背景'));
    _expectPicker(
      tester,
      title: '日子背景',
      hasFollowHome: true,
      followLabel: '跟随页面',
    );
    await _tapVisible(tester, find.text(cover.label));

    expect(repository.eventCover('生日'), cover);
    expect(repository.detailBackground, global);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, cover);

    await _tapVisible(tester, find.text('关闭'));
    await _tapVisible(tester, find.byTooltip('日子背景'));
    await _tapVisible(tester, find.text('跟随页面'));
    expect(repository.eventCover('生日'), isNull);
    expect(_backdropFor(tester, find.byType(DayDetailView)).background, global);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页与详情主卡使用各自的封面背景', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final home = WidgetBackground.builtIns[0];
    final detail = WidgetBackground.builtIns[1];
    await repository.setBackground(BackgroundTarget.home, home);
    await repository.setBackground(BackgroundTarget.detail, detail);

    await _pumpApp(tester, repository: repository);
    final homeCard = tester.widget<PaperCard>(
      find.descendant(
        of: find.byType(DayCard).first,
        matching: find.byType(PaperCard),
      ),
    );
    expect(
      (homeCard.backgroundImage!.image as AssetImage).assetName,
      home.assetPath,
    );

    await _tapVisible(tester, find.byType(DayCard).first);
    final detailCard = tester.widget<PaperCard>(
      find.descendant(
        of: find.byType(DayCard),
        matching: find.byType(PaperCard),
      ),
    );
    expect(
      (detailCard.backgroundImage!.image as AssetImage).assetName,
      detail.assetPath,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('日子封面同步到手机和宽屏首页主卡，取消后各自跟随页面', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final storage = MemoryEventStorage();
    final repository = EventRepository(storage);
    await repository.load();
    final detail = WidgetBackground.builtIns[0];
    final cover = WidgetBackground.builtIns[1];
    await repository.setBackground(BackgroundTarget.detail, detail);
    for (final id in ['旅行', '生日']) {
      await repository.saveEvent(
        DayEvent(
          id: id,
          title: id,
          type: DayEventType.countdown,
          createdAt: _today,
          date: DateTime(2026, 12, 25),
        ),
        pinIfFirst: true,
      );
    }
    await _pumpApp(tester, repository: repository);
    final cards = find.byType(DayCard);
    await _tapVisible(tester, cards);
    await _tapVisible(tester, find.text('日子封面'));
    await _tapVisible(tester, find.text(cover.label));
    await _tapVisible(tester, find.text('关闭'));
    expect(tester.widget<DayCard>(cards).background, cover);
    await _tapVisible(tester, find.byTooltip('返回'));
    expect(tester.widget<DayCard>(cards).background, cover);
    expect(_backdropFor(tester, cards).background, _moon);

    await repository.pin('生日');
    await tester.pumpAndSettle();
    expect(tester.widget<DayCard>(cards).background, _moon);
    await repository.pin('旅行');
    await tester.pumpWidget(const SizedBox.shrink());
    _setSurface(tester, const Size(1180, 800));
    await _pumpApp(tester, repository: EventRepository(storage));
    expect(tester.widgetList<DayCard>(cards).map((card) => card.background), [
      cover,
      cover,
    ]);
    await _tapVisible(tester, find.text('日子封面'));
    await _tapVisible(tester, find.text('跟随页面'));
    await _tapVisible(tester, find.text('关闭'));
    expect(tester.widgetList<DayCard>(cards).map((card) => card.background), [
      _moon,
      detail,
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('背景选择器用真实主卡预览并即时切换封面', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final home = WidgetBackground.builtIns[0];
    final next = WidgetBackground.builtIns[1];
    await repository.setBackground(BackgroundTarget.home, home);
    await repository.saveEvent(
      DayEvent(
        id: 'trip',
        title: '冬日旅行',
        type: DayEventType.countdown,
        createdAt: _today,
        date: DateTime(2026, 12, 20),
      ),
      pinIfFirst: true,
    );

    await _pumpApp(tester, repository: repository);
    await _tapVisible(tester, find.byTooltip(_homeTooltip));
    final dialog = find.byType(Dialog);
    final preview = find.descendant(of: dialog, matching: find.byType(DayCard));
    expect(tester.widget<DayCard>(preview).background, home);
    expect(
      find.descendant(of: dialog, matching: find.text('冬日旅行')),
      findsOneWidget,
    );

    await _tapVisible(
      tester,
      find.descendant(of: dialog, matching: find.text(next.label)),
    );
    expect(tester.widget<DayCard>(preview).background, next);
    expect(tester.takeException(), isNull);
  });

  testWidgets('添加日子预览继承详情封面背景', (tester) async {
    _setSurface(tester, const Size(390, 844));
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final detail = WidgetBackground.builtIns[1];
    await repository.setBackground(BackgroundTarget.home, _moon);
    await repository.setBackground(BackgroundTarget.detail, detail);

    await _pumpApp(tester, repository: repository);
    await _tapVisible(tester, find.byKey(const Key('add-event')));
    expect(tester.widget<DayCard>(find.byType(DayCard)).background, detail);
    expect(tester.takeException(), isNull);
  });

  test('内置页面背景均提供竖版资源', () async {
    for (final preset in WidgetBackground.builtIns) {
      final path = _portraitAsset(preset);
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, greaterThan(0), reason: path);

      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      expect(
        frame.image.width,
        lessThan(frame.image.height),
        reason: '$path 应为竖版',
      );
      frame.image.dispose();
      codec.dispose();
    }
  });
}

void _setSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<EventRepository> _pumpApp(
  WidgetTester tester, {
  EventRepository? repository,
}) async {
  final target = repository ?? EventRepository(MemoryEventStorage());
  if (!target.isLoaded) {
    await target.load();
  }
  await tester.pumpWidget(NiceDayApp(repository: target, now: () => _today));
  await tester.pumpAndSettle();
  return target;
}

PaperBackdrop _backdropFor(WidgetTester tester, Finder target) {
  final element = _backdropElementFor(tester, target);
  return element.widget as PaperBackdrop;
}

Element _backdropElementFor(WidgetTester tester, Finder target) {
  final element = tester.element(target);
  Element? backdrop;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is PaperBackdrop) {
      backdrop = ancestor;
      return false;
    }
    return true;
  });
  expect(backdrop, isNotNull, reason: '未找到目标所属的 PaperBackdrop');
  return backdrop!;
}

Set<String> _assetImagesFor(WidgetTester tester, Finder target) {
  final root = _backdropElementFor(tester, target);
  final assets = <String>{};

  void addProvider(ImageProvider? provider) {
    if (provider is AssetImage) {
      assets.add(provider.assetName);
    } else if (provider is ResizeImage) {
      addProvider(provider.imageProvider);
    }
  }

  void addDecoration(Decoration? decoration) {
    if (decoration is BoxDecoration) {
      addProvider(decoration.image?.image);
    }
  }

  void visit(Element element) {
    final widget = element.widget;
    if (widget is Image) addProvider(widget.image);
    if (widget is DecoratedBox) addDecoration(widget.decoration);
    if (widget is Container) addDecoration(widget.decoration);
    if (widget is Ink) addDecoration(widget.decoration);
    element.visitChildren(visit);
  }

  visit(root);
  return assets;
}

void _expectPicker(
  WidgetTester tester, {
  required String title,
  required bool hasFollowHome,
  String followLabel = _followHomeLabel,
}) {
  final dialog = find.byType(Dialog);
  expect(dialog, findsOneWidget);
  expect(
    find.descendant(of: dialog, matching: find.text(title)),
    findsOneWidget,
  );
  expect(
    find.descendant(of: dialog, matching: find.text(followLabel)),
    hasFollowHome ? findsOneWidget : findsNothing,
  );
  for (final preset in [WidgetBackground.paper, ...WidgetBackground.builtIns]) {
    expect(
      find.descendant(of: dialog, matching: find.text(preset.label)),
      findsOneWidget,
    );
  }
  expect(
    find.descendant(of: dialog, matching: find.text('关闭')),
    findsOneWidget,
  );
}

String _portraitAsset(WidgetBackground background) =>
    'assets/backgrounds/${background.id}_portrait.jpg';

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
