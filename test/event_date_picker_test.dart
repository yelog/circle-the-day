import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/app.dart';
import 'package:nice_day/data/event_repository.dart';
import 'package:nice_day/data/event_storage.dart';
import 'package:nice_day/domain/date_math.dart';
import 'package:nice_day/ui/editor/event_date_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('新增日子可从年份跳到月份，确认闰日并保存', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = EventRepository(MemoryEventStorage());
    await repository.load();
    final today = DateTime(2026, 12, 31);
    await tester.pumpWidget(
      NiceDayApp(repository: repository, now: () => today),
    );
    await tester.tap(find.byKey(const Key('add-event')));
    await tester.pumpAndSettle();
    final field = find.text(formatChineseDate(today)).first;
    await tester.ensureVisible(field);
    await tester.tap(field);
    await tester.pumpAndSettle();
    final picker = find.byType(EventDatePicker);
    final localizations = MaterialLocalizations.of(tester.element(picker));
    await tester.tap(find.text(localizations.formatMonthYear(today)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(localizations.formatYear(DateTime(2024))));
    await tester.pumpAndSettle();
    expect(find.text('2024 年 · 选择月份'), findsOneWidget);
    expect(find.text('12 月'), findsOneWidget);
    await tester.tap(find.text('2 月'));
    await tester.pumpAndSettle();
    expect(find.text('30'), findsNothing);
    await tester.tap(find.text('29'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text(formatChineseDate(DateTime(2024, 2, 29))), findsWidgets);
    await tester.enterText(find.byKey(const Key('event-title')), '闰日');
    await tester.tap(find.byKey(const Key('save-event')));
    await tester.pumpAndSettle();
    expect(repository.events.single.date, DateTime(2024, 2, 29));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('当年也先选月份，取消后保留原日期', (tester) async {
    final original = DateTime(2025, 1, 31);
    DateTime? result = original;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                result = await showDialog<DateTime>(
                  context: context,
                  builder: (context) => EventDatePicker(
                    initialDate: original,
                    today: original,
                    title: '选择日期',
                  ),
                );
              },
              child: const Text('打开'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('January 2025'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 月'));
    await tester.pumpAndSettle();
    expect(find.text('February 2025'), findsOneWidget);
    expect(find.text('29'), findsNothing);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
