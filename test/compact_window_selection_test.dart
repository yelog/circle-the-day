import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/compact_agenda_selection.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/ui/widgets/agenda_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 7);
const _mainWindow = Size(1180, 800);
const _compactWindow = Size(360, 270);
const _channel = MethodChannel('nice_day/window');
final _windows = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('按 ID 保存小窗清单，重开、改名、删除和恢复全部', (tester) async {
    final storage = MemoryEventStorage();
    var repository = EventRepository(storage);
    await repository.load();
    await repository.saveEvent(_event('home', '首页日子', 7), pinIfFirst: true);
    await repository.saveEvent(_event('past', '上周出发', 1));
    await repository.saveEvent(_event('future', '交稿', 9));
    await repository.saveEvent(_event('extra', '聚会', 8));
    final original = storage.value;
    _setUpWindow(tester);
    await _startApp(tester, repository);
    await _openWindow(tester);
    expect(_inCard('上周出发'), findsOneWidget);

    await _tap(tester, find.text('编辑清单'));
    expect(find.textContaining('从全部日子中自动显示'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(_choice('home')).value, isFalse);
    await _tap(tester, _choice('past'));
    await _tap(tester, _choice('future'));
    await _tap(tester, find.text('保存'));
    expect(_inCard('12/01 · 已过'), findsOneWidget);
    expect(_inCard('6 天'), findsOneWidget);
    expect(_inCard('交稿'), findsOneWidget);
    expect(_inCard('首页日子'), findsNothing);
    expect(_inCard('共 2 项'), findsNothing);
    expect(storage.value, original);
    await _tap(tester, find.text('查看单日'));
    expect(find.text('首页日子'), findsOneWidget);
    await _tap(tester, find.text('返回主窗口'));

    await tester.pumpWidget(const SizedBox.shrink());
    await (await SharedPreferences.getInstance()).reload();
    repository = EventRepository(storage);
    await repository.load();
    await _startApp(tester, repository);
    await _tap(tester, find.text('小窗背景'));
    await _tap(tester, find.widgetWithText(ChoiceChip, '清单'));
    expect(_inCard('交稿'), findsOneWidget);
    expect(_inCard('首页日子'), findsNothing);
    await _tap(tester, find.byTooltip('关闭'));
    await _openWindow(tester);
    expect(_inCard('交稿'), findsOneWidget);
    await repository.saveEvent(_event('future', '交终稿', 9));
    await repository.deleteEvent('past');
    await tester.pumpAndSettle();
    expect(_inCard('交终稿'), findsOneWidget);
    expect(_inCard('上周出发'), findsNothing);
    await repository.deleteEvent('future');
    await tester.pumpAndSettle();
    expect(_inCard('所选日子已不存在'), findsOneWidget);
    expect(_inCard('聚会'), findsNothing);
    final afterDeletion = storage.value;

    await _tap(tester, find.text('编辑清单'));
    expect(find.textContaining('所选日子已不存在。'), findsOneWidget);
    await _tap(tester, find.text('恢复全部'));
    await _tap(tester, find.byTooltip('取消'));
    expect(_inCard('所选日子已不存在'), findsOneWidget);
    await _tap(tester, find.text('编辑清单'));
    await _tap(tester, find.text('恢复全部'));
    await _tap(tester, find.text('保存'));
    expect(_inCard('聚会'), findsOneWidget);
    expect(_inCard('首页日子'), findsOneWidget);
    expect(await readCompactAgendaSelection(), isEmpty);
    expect(repository.pinnedId, 'home');
    expect(storage.value, afterDeletion);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _windows);

  testWidgets('双倍字号可指定日子，取消最后一项后自动包括新增日子', (tester) async {
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    await repository.saveEvent(_event('only', '出发', 8));
    _setUpWindow(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _startApp(tester, repository);
    await _openWindow(tester);
    await _tap(tester, find.text('编辑清单'));
    await _tap(tester, _choice('only'));
    await _tap(tester, find.text('保存'));
    await repository.saveEvent(_event('other', '后来添加', 9));
    await tester.pumpAndSettle();
    expect(_inCard('后来添加'), findsNothing);
    expect(_inCard('出发'), findsOneWidget);
    expect(_inCard('共 1 项'), findsNothing);
    await _tap(tester, find.text('编辑清单'));
    expect(tester.widget<CheckboxListTile>(_choice('only')).value, isTrue);
    await _tap(tester, _choice('only'));
    expect(tester.widget<CheckboxListTile>(_choice('only')).value, isFalse);
    await _tap(tester, find.text('保存'));
    expect(_inCard('后来添加'), findsOneWidget);
    expect(_inCard('出发'), findsOneWidget);
    expect(_inCard('共 2 项'), findsNothing);
    await repository.saveEvent(_event('new', '下周见', 14));
    await tester.pumpAndSettle();
    expect(_inCard('下周见'), findsOneWidget);
    expect(_inCard('共 3 项'), findsNothing);
    expect(await readCompactAgendaSelection(), isEmpty);
    await _tap(tester, find.text('编辑清单'));
    expect(tester.widget<CheckboxListTile>(_choice('only')).value, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: _windows);
}

DayEvent _event(String id, String title, int day) => DayEvent(
  id: id,
  title: title,
  type: DayEventType.countdown,
  createdAt: _today,
  date: DateTime(2026, 12, day),
);

Finder _choice(String id) => find.byKey(ValueKey(id));
Finder _inCard(String text) =>
    find.descendant(of: find.byType(AgendaCard), matching: find.text(text));

void _setUpWindow(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final binding = tester.binding.defaultBinaryMessenger;
  binding.setMockMethodCallHandler(_channel, (_) async => null);
  addTearDown(() => binding.setMockMethodCallHandler(_channel, null));
}

Future<void> _startApp(WidgetTester tester, EventRepository repository) async {
  tester.view.physicalSize = _mainWindow;
  await tester.pumpWidget(
    NiceDayApp(repository: repository, now: () => _today),
  );
  await tester.pumpAndSettle();
}

Future<void> _openWindow(WidgetTester tester) async {
  await _tap(tester, find.text('打开置顶小窗'));
  tester.view.physicalSize = _compactWindow;
  await tester.pumpAndSettle();
  await _tap(tester, find.text('查看清单'));
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}
