import 'package:lunar/lunar.dart';

import 'date_math.dart';

const lunarMonthNames = [
  '正月',
  '二月',
  '三月',
  '四月',
  '五月',
  '六月',
  '七月',
  '八月',
  '九月',
  '十月',
  '冬月',
  '腊月',
];

String lunarDayName(int day) => LunarUtil.DAY[day];

String lunarMonthName(int month, {bool leap = false}) =>
    '${leap ? '闰' : ''}${lunarMonthNames[month - 1]}';

String lunarDateLabel({
  required int month,
  required int day,
  bool leap = false,
}) => '农历${lunarMonthName(month, leap: leap)}${lunarDayName(day)}';

int leapMonthOf(int lunarYear) => LunarYear.fromYear(lunarYear).getLeapMonth();

int lunarMonthDayCount(int lunarYear, int month, {bool leap = false}) {
  final signedMonth = leap ? -month : month;
  final lunarMonth = LunarYear.fromYear(lunarYear).getMonth(signedMonth);
  return lunarMonth?.getDayCount() ?? 0;
}

LunarOccurrence? nextLunarOccurrence({
  required int startYear,
  required int month,
  required int day,
  required bool preferLeap,
  required DateTime today,
}) {
  final todayLunarYear = Lunar.fromDate(today).getYear();
  final firstYear = startYear > todayLunarYear ? startYear : todayLunarYear;
  for (var year = firstYear; year <= firstYear + 1; year++) {
    final leapMonth = leapMonthOf(year);
    final useLeap = preferLeap && leapMonth == month;
    final signedMonth = useLeap ? -month : month;
    final lunarMonth = LunarYear.fromYear(year).getMonth(signedMonth);
    if (lunarMonth == null) {
      continue;
    }
    final actualDay = day > lunarMonth.getDayCount()
        ? lunarMonth.getDayCount()
        : day;
    final solar = Lunar.fromYmd(year, signedMonth, actualDay).getSolar();
    final candidate = DateTime(
      solar.getYear(),
      solar.getMonth(),
      solar.getDay(),
    );
    if (daySerial(candidate) >= daySerial(today)) {
      return LunarOccurrence(
        date: candidate,
        lunarYear: year,
        month: month,
        day: actualDay,
        usedLeap: useLeap,
        yearsSinceStart: year - startYear,
      );
    }
  }
  return null;
}

class LunarOccurrence {
  const LunarOccurrence({
    required this.date,
    required this.lunarYear,
    required this.month,
    required this.day,
    required this.usedLeap,
    required this.yearsSinceStart,
  });

  final DateTime date;
  final int lunarYear;
  final int month;
  final int day;
  final bool usedLeap;
  final int yearsSinceStart;

  String get label => lunarDateLabel(month: month, day: day, leap: usedLeap);
}
