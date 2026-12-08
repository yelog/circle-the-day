import 'package:flutter_test/flutter_test.dart';
import 'package:nice_day/domain/countdown_format.dart';
import 'package:nice_day/domain/day_event.dart';
import 'package:nice_day/domain/event_occurrence.dart';
import 'package:nice_day/domain/lunar_dates.dart';

void main() {
  final today = DateTime(2026, 12, 6);

  DayEvent event({
    required DayEventType type,
    DateTime? date,
    CalendarSystem calendar = CalendarSystem.solar,
    AnniversaryKind anniversaryKind = AnniversaryKind.milestone,
    int? lunarYear,
    int? lunarMonth,
    int? lunarDay,
    bool lunarLeap = false,
    CountdownFormat? format,
  }) => DayEvent(
    id: 'test',
    title: '测试日子',
    type: type,
    createdAt: DateTime(2026),
    date: date,
    calendar: calendar,
    anniversaryKind: anniversaryKind,
    lunarYear: lunarYear,
    lunarMonth: lunarMonth,
    lunarDay: lunarDay,
    lunarLeap: lunarLeap,
    format: format,
  );

  test('按月重复始于所选日期，短月只调整当次日期', () {
    final payday = event(
      type: DayEventType.monthly,
      date: DateTime(2027, 1, 31),
    );
    final restored = DayEvent.fromJson(payday.toJson());
    for (final (now, next) in [
      (DateTime(2026, 10, 1), DateTime(2027, 1, 31)),
      (DateTime(2027, 2, 1), DateTime(2027, 2, 28)),
      (DateTime(2027, 2, 28), DateTime(2027, 2, 28)),
      (DateTime(2027, 3, 1), DateTime(2027, 3, 31)),
      (DateTime(2028, 2, 1), DateTime(2028, 2, 29)),
    ]) {
      final occurrence = resolveEvent(restored, now);
      expect(occurrence.targetDate, next);
      expect(occurrence.isToday, next == now);
    }
    final midMonth = event(
      type: DayEventType.monthly,
      date: DateTime(2026, 1, 15),
    );
    expect(
      resolveEvent(midMonth, DateTime(2026, 12, 16)).targetDate,
      DateTime(2027, 1, 15),
    );
  });

  test('农历按月按真实月份顺序包含闰月，小月夹取后在大月恢复', () {
    final monthly = event(
      type: DayEventType.monthly,
      calendar: CalendarSystem.lunar,
      lunarYear: 2025,
      lunarMonth: 6,
      lunarDay: 30,
    );
    for (final (now, expected) in [
      (DateTime(2025, 7, 1), DateTime(2025, 7, 24)),
      (DateTime(2025, 7, 24), DateTime(2025, 7, 24)),
      (DateTime(2025, 7, 25), DateTime(2025, 8, 22)),
      (DateTime(2025, 8, 22), DateTime(2025, 8, 22)),
      (DateTime(2025, 8, 23), DateTime(2025, 9, 21)),
      (DateTime(2025, 9, 22), DateTime(2025, 10, 20)),
      (DateTime(2025, 10, 21), DateTime(2025, 11, 19)),
      (DateTime(2026, 2, 17), DateTime(2026, 3, 18)),
    ]) {
      final occurrence = resolveEvent(monthly, now);
      expect(occurrence.targetDate, expected);
    }
    expect(resolveEvent(monthly, DateTime(2025, 7, 25)).lunarLabel, '农历闰六月廿九');
    expect(resolveEvent(monthly, DateTime(2025, 8, 23)).lunarLabel, '农历七月三十');
  });

  test('未来的农历按月记录从起始月开始', () {
    final monthly = event(
      type: DayEventType.monthly,
      calendar: CalendarSystem.lunar,
      lunarYear: 2040,
      lunarMonth: 1,
      lunarDay: 1,
    );
    expect(resolveEvent(monthly, today).targetDate, DateTime(2040, 2, 12));
  });

  group('显示格式', () {
    test('天数、整周、周余天及过去日期使用同一规则', () {
      final due = event(type: DayEventType.dueDate, date: DateTime(2027, 2, 3));
      expect(
        resolveEvent(
          due,
          today,
          defaultFormat: CountdownFormat.days,
        ).compactValue,
        '59 天',
      );
      for (final (delta, expected) in [
        (0, '0 天'),
        (5, '5 天'),
        (7, '1 周'),
        (-15, '2 周 1 天'),
      ]) {
        final day = event(
          type: DayEventType.countdown,
          date: DateTime(2026, 12, 6 + delta),
        );
        final result = resolveEvent(
          day,
          today,
          defaultFormat: CountdownFormat.weeks,
        );
        expect(result.compactValue, expected);
        if (delta == 0) expect(result.accessibleValue, '今天');
        if (delta < 0) expect(result.accessibleValue, '已过$expected');
      }
    });

    test('月份从较早的一天整月推进，月末夹取，正反向相同', () {
      for (final (start, end, expected) in [
        (DateTime(2027, 1, 31), DateTime(2027, 2, 27), '27 天'),
        (DateTime(2027, 1, 31), DateTime(2027, 2, 28), '1 个月'),
        (DateTime(2027, 1, 31), DateTime(2027, 3, 30), '1 个月 30 天'),
        (DateTime(2027, 1, 31), DateTime(2027, 3, 31), '2 个月'),
        (DateTime(2027, 12, 31), DateTime(2028, 3, 1), '2 个月 1 天'),
        (DateTime(2028, 2, 29), DateTime(2029, 2, 28), '12 个月'),
      ]) {
        for (final (from, to) in [(start, end), (end, start)]) {
          final day = event(
            type: DayEventType.countdown,
            date: to,
            format: CountdownFormat.months,
          );
          expect(
            resolveEvent(
              day,
              from,
              defaultFormat: CountdownFormat.weeks,
            ).compactValue,
            expected,
          );
        }
      }
    });

    test('周年先取当次日期，年度末保留零天', () {
      final birthday = event(
        type: DayEventType.anniversary,
        date: DateTime(2020, 2, 29),
      );
      final result = resolveEvent(
        birthday,
        DateTime(2027, 1, 31),
        defaultFormat: CountdownFormat.months,
      );
      expect(result.compactValue, '1 个月');
      expect(result.note, '7 周年');
      expect(
        YearProgress.forDate(today, format: CountdownFormat.weeks).compactValue,
        '3 周 4 天',
      );
      expect(
        YearProgress.forDate(
          DateTime(2026, 12, 31),
          format: CountdownFormat.months,
        ).compactValue,
        '0 天',
      );
    });

    test('农历生日以换算后的下次公历日期显示月份和年龄', () {
      final birth = event(
        type: DayEventType.anniversary,
        anniversaryKind: AnniversaryKind.birthday,
        calendar: CalendarSystem.lunar,
        lunarYear: 1990,
        lunarMonth: 11,
        lunarDay: 1,
        format: CountdownFormat.months,
      );
      final result = resolveEvent(
        birth,
        DateTime(2026, 10, 31),
        defaultFormat: CountdownFormat.days,
      );
      expect(result.targetDate, DateTime(2026, 12, 9));
      expect(result.compactValue, '1 个月 9 天');
      expect(result.note, '满 36 岁');
    });
  });

  group('年度进度', () {
    test('12 月 6 日剩余 25 天', () {
      final progress = YearProgress.forDate(today);
      expect(progress.daysLeft, 25);
      expect(progress.dayNumber, 340);
      expect(progress.totalDays, 365);
      expect(progress.percentLabel, '93%');
    });

    test('闰年有 366 天', () {
      final progress = YearProgress.forDate(DateTime(2028, 1, 1));
      expect(progress.totalDays, 366);
      expect(progress.daysLeft, 365);
    });
  });

  group('普通倒数', () {
    test('预产期 59 天显示为 8 周 3 天', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.dueDate, date: DateTime(2027, 2, 3)),
        today,
      );
      expect(occurrence.dayDelta, 59);
      expect(occurrence.compactValue, '8 周 3 天');
      expect(occurrence.lead, '还有');
    });

    test('正好 7 天只显示 1 周', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.dueDate, date: DateTime(2026, 12, 13)),
        today,
      );
      expect(occurrence.compactValue, '1 周');
    });

    test('过去的日期保留已过状态', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.countdown, date: DateTime(2026, 12, 1)),
        today,
      );
      expect(occurrence.dayDelta, -5);
      expect(occurrence.lead, '已过');
      expect(occurrence.compactValue, '5 天');
    });
  });

  group('年度重复', () {
    test('下一次公历纪念日与周年数', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.anniversary, date: DateTime(2021, 12, 18)),
        today,
      );
      expect(occurrence.targetDate, DateTime(2026, 12, 18));
      expect(occurrence.dayDelta, 12);
      expect(occurrence.years, 5);
      expect(occurrence.note, '5 周年');
    });

    test('当天纪念日显示今天', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.anniversary, date: DateTime(2021, 12, 6)),
        today,
      );
      expect(occurrence.isToday, isTrue);
      expect(occurrence.years, 5);
    });

    test('2 月 29 日在平年按 2 月 28 日计算', () {
      final occurrence = resolveEvent(
        event(type: DayEventType.anniversary, date: DateTime(2020, 2, 29)),
        today,
      );
      expect(occurrence.targetDate, DateTime(2027, 2, 28));
      expect(occurrence.years, 7);
    });

    test('生日使用满几岁，不使用几周年', () {
      final occurrence = resolveEvent(
        event(
          type: DayEventType.anniversary,
          anniversaryKind: AnniversaryKind.birthday,
          date: DateTime(1990, 12, 20),
        ),
        today,
      );
      expect(occurrence.note, '满 36 岁');
    });

    test('通用按年记录只显示每年重复，不返回年龄或周年', () {
      final yearly = event(
        type: DayEventType.anniversary,
        anniversaryKind: AnniversaryKind.yearly,
        date: DateTime(2021, 12, 18),
      );
      final occurrence = resolveEvent(yearly, today);
      expect(occurrence.targetDate, DateTime(2026, 12, 18));
      expect(occurrence.note, '每年重复');
      expect(occurrence.years, isNull);
    });

    test('旧记录缺省仍是里程碑，通用按年记录可序列化往返', () {
      final legacy = DayEvent.fromJson({
        'id': 'legacy',
        'title': '旧记录',
        'type': 'anniversary',
        'createdAt': '2026-01-01T00:00:00.000',
        'date': '2021-12-18',
      });
      expect(legacy.anniversaryKind, AnniversaryKind.milestone);
      final defaulted = event(
        type: DayEventType.anniversary,
        date: DateTime(2021, 12, 18),
      );
      expect(defaulted.anniversaryKind, AnniversaryKind.milestone);
      final yearly = event(
        type: DayEventType.anniversary,
        anniversaryKind: AnniversaryKind.yearly,
        date: DateTime(2021, 12, 18),
      );
      expect(yearly.toJson()['anniversaryKind'], 'yearly');
      expect(
        DayEvent.fromJson(yearly.toJson()).anniversaryKind,
        AnniversaryKind.yearly,
      );
    });
  });

  group('农历', () {
    test('农历换算无效闰月回落普通月并夹取小月日期', () {
      expect(lunarToSolarDate(2024, 1, 30), DateTime(2024, 3, 9));
      expect(lunarToSolarDate(2025, 6, 30, leap: true), DateTime(2025, 8, 22));
      expect(lunarToSolarDate(2024, 6, 1, leap: true), DateTime(2024, 7, 6));
      expect(lunarToSolarDate(2024, 1, 0), DateTime(2024, 2, 10));
    });

    test('农历三十可输入，遇到小月取廿九', () {
      expect(lunarDayName(30), '三十');
      final next = nextLunarOccurrence(
        startYear: 2000,
        month: 1,
        day: 30,
        preferLeap: false,
        today: DateTime(2024, 2, 10),
      )!;
      expect(next.date, DateTime(2024, 3, 9));
      expect(next.label, '农历正月廿九');
    });

    test('未来的农历纪念日从起始年开始', () {
      final next = nextLunarOccurrence(
        startYear: 2040,
        month: 1,
        day: 1,
        preferLeap: false,
        today: today,
      )!;
      expect(next.lunarYear, 2040);
      expect(next.yearsSinceStart, 0);
    });

    test('农历十一月初一换算到下一次公历日期', () {
      final occurrence = nextLunarOccurrence(
        startYear: 1990,
        month: 11,
        day: 1,
        preferLeap: false,
        today: today,
      );
      expect(occurrence, isNotNull);
      expect(occurrence!.date, DateTime(2026, 12, 9));
      expect(occurrence.label, '农历冬月初一');
    });

    test('农历生日按农历年计算年龄', () {
      final occurrence = resolveEvent(
        event(
          type: DayEventType.anniversary,
          anniversaryKind: AnniversaryKind.birthday,
          calendar: CalendarSystem.lunar,
          lunarYear: 1990,
          lunarMonth: 11,
          lunarDay: 1,
        ),
        today,
      );
      expect(occurrence.targetDate, DateTime(2026, 12, 9));
      expect(occurrence.note, '满 36 岁');
      expect(occurrence.lunarLabel, '农历冬月初一');
    });

    test('没有同名闰月时回落到普通月', () {
      final occurrence = nextLunarOccurrence(
        startYear: 1990,
        month: 6,
        day: 1,
        preferLeap: true,
        today: today,
      );
      expect(occurrence, isNotNull);
      expect(occurrence!.usedLeap, isFalse);
    });

    test('农历单次和预产期固定换算为实际公历日期', () {
      for (final type in [DayEventType.countdown, DayEventType.dueDate]) {
        final fixed = event(
          type: type,
          calendar: CalendarSystem.lunar,
          lunarYear: 2027,
          lunarMonth: 2,
          lunarDay: 3,
        );
        final occurrence = resolveEvent(fixed, today);
        expect(occurrence.targetDate, DateTime(2027, 3, 10));
        expect(occurrence.lunarLabel, '农历二月初三');
        expect(
          resolveEvent(fixed, DateTime(2027, 3, 11)).targetDate,
          DateTime(2027, 3, 10),
        );
      }
    });

    test('农历按月与预产记录可无公历日期保存并恢复农历字段', () {
      for (final type in [
        DayEventType.monthly,
        DayEventType.dueDate,
        DayEventType.countdown,
      ]) {
        final lunar = event(
          type: type,
          calendar: CalendarSystem.lunar,
          lunarYear: 2025,
          lunarMonth: 6,
          lunarDay: 30,
        );
        final json = lunar.toJson();
        expect(json['date'], isNull);
        expect(json['lunarYear'], 2025);
        expect(json['lunarMonth'], 6);
        expect(json['lunarDay'], 30);
        expect(json['lunarLeap'], isFalse);
        final restored = DayEvent.fromJson(json);
        expect(restored.date, isNull);
        expect(restored.calendar, CalendarSystem.lunar);
        expect(restored.lunarYear, 2025);
        expect(restored.lunarMonth, 6);
        expect(restored.lunarDay, 30);
        expect(restored.lunarLeap, isFalse);
      }
      final leap = event(
        type: DayEventType.monthly,
        calendar: CalendarSystem.lunar,
        lunarYear: 2025,
        lunarMonth: 6,
        lunarDay: 30,
        lunarLeap: true,
      );
      expect(DayEvent.fromJson(leap.toJson()).lunarLeap, isTrue);
    });

    test('农历通用按年记录仍换算下一次日期并显示每年重复', () {
      final yearly = event(
        type: DayEventType.anniversary,
        anniversaryKind: AnniversaryKind.yearly,
        calendar: CalendarSystem.lunar,
        lunarYear: 1990,
        lunarMonth: 11,
        lunarDay: 1,
      );
      final occurrence = resolveEvent(yearly, today);
      expect(occurrence.targetDate, DateTime(2026, 12, 9));
      expect(occurrence.note, '每年重复');
      expect(occurrence.years, isNull);
    });
  });
}
