import 'package:flutter_test/flutter_test.dart';
import 'package:lunar/lunar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nice_day/ui/editor/lunar_date_picker.dart';

class _PickerResult {
  Lunar? value;
}

Future<_PickerResult> _openPicker(
  WidgetTester tester, {
  required Lunar initial,
  required DateTime today,
  Size size = const Size(800, 900),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final result = _PickerResult();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result.value = await showDialog<Lunar>(
              context: context,
              builder: (context) =>
                  LunarDatePicker(initialDate: initial, today: today),
            );
          },
          child: const Text('打开'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('打开'));
  await tester.pumpAndSettle();
  return result;
}

Future<void> _openLeapSecondMonth(WidgetTester tester) async {
  await tester.tap(find.text('2023 年 · 二月'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('2023'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('闰二月'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('显示中文农历日期与对应公历，确认返回选中的 Lunar', (tester) async {
    final initial = Lunar.fromYmd(2023, -2, 29);
    final result = await _openPicker(
      tester,
      initial: initial,
      today: DateTime(2023, 3, 22),
    );

    expect(find.text('2023 年 · 农历闰二月廿九'), findsOneWidget);
    expect(find.text('公历 2023 年 4 月 19 日'), findsOneWidget);
    expect(find.textContaining('闰二月'), findsWidgets);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.getYear(), 2023);
    expect(result.value!.getMonth(), -2);
    expect(result.value!.getDay(), 29);
  });

  testWidgets('月份网格清楚区分闰月，闰月只有 29 天', (tester) async {
    final result = await _openPicker(
      tester,
      initial: Lunar.fromYmd(2023, 2, 1),
      today: DateTime(2023, 3, 22),
    );

    expect(find.text('三十'), findsOneWidget);
    await _openLeapSecondMonth(tester);

    expect(find.text('2023 年 · 闰二月'), findsOneWidget);
    expect(find.text('三十'), findsNothing);
    expect(find.text('廿九'), findsOneWidget);

    await tester.tap(find.text('廿九'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(result.value, isNotNull);
    expect(result.value!.getMonth(), -2);
    expect(result.value!.getDay(), 29);
  });

  testWidgets('取消返回 null', (tester) async {
    final result = await _openPicker(
      tester,
      initial: Lunar.fromYmd(2024, 1, 1),
      today: DateTime(2024, 2, 10),
    );

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(result.value, isNull);
    expect(find.byType(LunarDatePicker), findsNothing);
  });

  testWidgets('小屏大字体可跳到远年份 2200 并选择日期', (tester) async {
    final result = await _openPicker(
      tester,
      initial: Lunar.fromYmd(2023, 2, 1),
      today: DateTime(2023, 3, 22),
      size: const Size(320, 640),
      textScale: 2,
    );

    await tester.tap(find.text('2023 年 · 二月'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('2200'),
      5000,
      scrollable: find.descendant(
        of: find.byType(YearPicker),
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 30,
    );
    await tester.tap(find.text('2200'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('正月'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('初一'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result.value, isNotNull);
    expect(result.value!.getYear(), 2200);
    expect(result.value!.getMonth(), 1);
    expect(result.value!.getDay(), 1);
  });
}
