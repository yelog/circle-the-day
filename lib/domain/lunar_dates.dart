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

DateTime lunarToSolarDate(int year, int month, int day, {bool leap = false}) {
  final normalizedMonth = month < 1 ? 1 : (month > 12 ? 12 : month);
  var useLeap = leap && leapMonthOf(year) == normalizedMonth;
  var dayCount = lunarMonthDayCount(year, normalizedMonth, leap: useLeap);
  if (dayCount <= 0 && useLeap) {
    useLeap = false;
    dayCount = lunarMonthDayCount(year, normalizedMonth);
  }
  final actualDay = day < 1
      ? 1
      : (dayCount > 0 && day > dayCount ? dayCount : day);
  final solar = Lunar.fromYmd(
    year,
    useLeap ? -normalizedMonth : normalizedMonth,
    actualDay,
  ).getSolar();
  return DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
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

LunarOccurrence? nextLunarMonthlyOccurrence({
  required int startYear,
  required int month,
  required int day,
  required bool preferLeap,
  required DateTime today,
}) {
  if (month < 1 || month > 12 || day < 1) {
    return null;
  }
  final current = dateOnly(today);
  final start = lunarToSolarDate(startYear, month, day, leap: preferLeap);
  final anchor = daySerial(start) > daySerial(current) ? start : current;
  final anchorLunar = Lunar.fromDate(anchor);
  var lunarMonth = LunarMonth.fromYm(
    anchorLunar.getYear(),
    anchorLunar.getMonth(),
  );
  if (lunarMonth == null) {
    return null;
  }

  LunarOccurrence occurrenceOf(LunarMonth value) {
    final actualDay = day > value.getDayCount() ? value.getDayCount() : day;
    final solar = Lunar.fromYmd(
      value.getYear(),
      value.getMonth(),
      actualDay,
    ).getSolar();
    final date = DateTime(solar.getYear(), solar.getMonth(), solar.getDay());
    return LunarOccurrence(
      date: date,
      lunarYear: value.getYear(),
      month: value.getMonth().abs(),
      day: actualDay,
      usedLeap: value.isLeap(),
      yearsSinceStart: value.getYear() - startYear,
    );
  }

  var occurrence = occurrenceOf(lunarMonth);
  if (daySerial(occurrence.date) < daySerial(current)) {
    occurrence = occurrenceOf(lunarMonth.next(1));
  }
  return occurrence;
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
