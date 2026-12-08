const _dayMilliseconds = 24 * 60 * 60 * 1000;

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

int daySerial(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day).millisecondsSinceEpoch ~/
    _dayMilliseconds;

int daysBetween(DateTime from, DateTime to) => daySerial(to) - daySerial(from);

bool isSameDate(DateTime first, DateTime second) =>
    daySerial(first) == daySerial(second);

bool isLeapYear(int year) =>
    (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

int daysInYear(int year) => isLeapYear(year) ? 366 : 365;

int dayOfYear(DateTime date) => daysBetween(DateTime(date.year), date) + 1;

DateTime clampToMonth(int year, int month, int day) {
  final lastDay = daysInMonth(year, month);
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatIsoDate(DateTime date) =>
    '${date.year}-${twoDigits(date.month)}-${twoDigits(date.day)}';

String formatChineseDate(DateTime date, {bool includeWeekday = false}) {
  final base = '${date.year} 年 ${date.month} 月 ${date.day} 日';
  return includeWeekday ? '$base · ${weekdayName(date)}' : base;
}

String formatMonthDay(DateTime date) => '${date.month} 月 ${date.day} 日';

String weekdayName(DateTime date) {
  const weekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  return weekdays[date.weekday - 1];
}
