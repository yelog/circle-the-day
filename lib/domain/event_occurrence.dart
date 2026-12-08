import 'countdown_format.dart';
import 'date_math.dart';
import 'day_event.dart';
import 'lunar_dates.dart';

class EventOccurrence {
  const EventOccurrence({
    required this.targetDate,
    required this.dayDelta,
    required this.parts,
    required this.lead,
    required this.note,
    this.isValid = true,
    this.years,
    this.lunarLabel,
  });

  final DateTime targetDate;
  final int dayDelta;
  final List<MetricPart> parts;
  final String lead;
  final String note;
  final bool isValid;
  final int? years;
  final String? lunarLabel;

  bool get isToday => dayDelta == 0;

  bool get isPast => dayDelta < 0;

  String get compactValue => parts.compactValue;

  String get accessibleValue => isToday ? '今天' : '$lead$compactValue';
}

class YearProgress {
  const YearProgress({
    required this.year,
    required this.daysLeft,
    required this.parts,
    required this.dayNumber,
    required this.totalDays,
    required this.progress,
    required this.monthProgress,
    required this.currentMonth,
  });

  final int year;
  final int daysLeft;
  final List<MetricPart> parts;
  String get compactValue => parts.compactValue;
  final int dayNumber;
  final int totalDays;
  final double progress;
  final List<double> monthProgress;
  final int currentMonth;

  factory YearProgress.forDate(DateTime today, {CountdownFormat? format}) {
    final date = dateOnly(today);
    final end = DateTime(date.year, 12, 31);
    final total = daysInYear(date.year);
    final day = dayOfYear(date);
    final months = List<double>.generate(12, (index) {
      final monthStart = DateTime(date.year, index + 1);
      final monthDays = daysInMonth(date.year, index + 1);
      if (index + 1 < date.month) {
        return 1;
      }
      if (index + 1 > date.month) {
        return 0;
      }
      return (daysBetween(monthStart, date) + 1) / monthDays;
    });
    return YearProgress(
      year: date.year,
      daysLeft: daysBetween(date, end),
      parts: countdownParts(date, end, format: format),
      dayNumber: day,
      totalDays: total,
      progress: day / total,
      monthProgress: months,
      currentMonth: date.month,
    );
  }

  String get percentLabel => '${dayNumber * 100 ~/ totalDays}%';
}

EventOccurrence resolveEvent(
  DayEvent event,
  DateTime today, {
  CountdownFormat? defaultFormat,
}) {
  final current = dateOnly(today);
  final format = event.format ?? defaultFormat;
  if (event.type == DayEventType.anniversary) {
    if (event.calendar == CalendarSystem.lunar) {
      final startYear = event.lunarYear;
      final month = event.lunarMonth;
      final day = event.lunarDay;
      if (startYear == null || month == null || day == null) {
        return _invalidOccurrence(current);
      }
      final lunar = nextLunarOccurrence(
        startYear: startYear,
        month: month,
        day: day,
        preferLeap: event.lunarLeap,
        today: current,
      );
      if (lunar == null) {
        return _invalidOccurrence(current);
      }
      return _anniversaryOccurrence(
        target: lunar.date,
        years: lunar.yearsSinceStart,
        kind: event.anniversaryKind,
        lunarLabel: lunar.label,
        today: current,
        format: format,
      );
    }
    final original = event.date;
    if (original == null) {
      return _invalidOccurrence(current);
    }
    var year = current.year < original.year ? original.year : current.year;
    var target = clampToMonth(year, original.month, original.day);
    if (target.isBefore(current)) {
      year += 1;
      target = clampToMonth(year, original.month, original.day);
    }
    return _anniversaryOccurrence(
      target: target,
      years: year - original.year,
      kind: event.anniversaryKind,
      today: current,
      format: format,
    );
  }

  if (event.type == DayEventType.monthly && event.isLunar) {
    final startYear = event.lunarYear;
    final month = event.lunarMonth;
    final day = event.lunarDay;
    if (startYear == null || month == null || day == null) {
      return _invalidOccurrence(current);
    }
    final lunar = nextLunarMonthlyOccurrence(
      startYear: startYear,
      month: month,
      day: day,
      preferLeap: event.lunarLeap,
      today: current,
    );
    if (lunar == null) {
      return _invalidOccurrence(current);
    }
    final delta = daysBetween(current, lunar.date);
    return EventOccurrence(
      targetDate: lunar.date,
      dayDelta: delta,
      parts: countdownParts(current, lunar.date, format: format),
      lead: delta == 0 ? '就是' : (delta > 0 ? '还有' : '已过'),
      note: '每月农历${lunarDayName(day)}',
      lunarLabel: lunar.label,
    );
  }

  final target = event.actualSolarDate;
  if (target == null) {
    return _invalidOccurrence(current);
  }
  var normalizedTarget = dateOnly(target);
  final monthly = event.type == DayEventType.monthly;
  if (monthly && normalizedTarget.isBefore(current)) {
    normalizedTarget = clampToMonth(current.year, current.month, target.day);
    if (normalizedTarget.isBefore(current)) {
      normalizedTarget = clampToMonth(
        current.year,
        current.month + 1,
        target.day,
      );
    }
  }
  final delta = daysBetween(current, normalizedTarget);
  final lead = delta == 0 ? '就是' : (delta > 0 ? '还有' : '已过');
  final note = switch (event.type) {
    DayEventType.monthly => '每月 ${target.day} 日',
    DayEventType.dueDate => '预产日期',
    _ => '目标日期',
  };
  final lunarLabel =
      event.isLunar && event.lunarMonth != null && event.lunarDay != null
      ? lunarDateLabel(
          month: event.lunarMonth!,
          day: event.lunarDay!,
          leap: event.lunarLeap,
        )
      : null;
  return EventOccurrence(
    targetDate: normalizedTarget,
    dayDelta: delta,
    parts: countdownParts(
      current,
      normalizedTarget,
      format: format,
      dueDate: event.type == DayEventType.dueDate,
    ),
    lead: lead,
    note: note,
    lunarLabel: lunarLabel,
  );
}

EventOccurrence _anniversaryOccurrence({
  required DateTime target,
  required int years,
  required AnniversaryKind kind,
  required DateTime today,
  required CountdownFormat? format,
  String? lunarLabel,
}) {
  final delta = daysBetween(today, target);
  final note = switch (kind) {
    AnniversaryKind.yearly => '每年重复',
    AnniversaryKind.birthday => years > 0 ? '满 $years 岁' : '生日',
    AnniversaryKind.milestone => years > 0 ? '$years 周年' : '起点',
  };
  return EventOccurrence(
    targetDate: target,
    dayDelta: delta,
    parts: countdownParts(today, target, format: format),
    lead: delta == 0 ? '就是' : (delta > 0 ? '还有' : '已过'),
    note: note,
    years: kind == AnniversaryKind.yearly ? null : years,
    lunarLabel: lunarLabel,
  );
}

EventOccurrence _invalidOccurrence(DateTime today) => EventOccurrence(
  targetDate: today,
  dayDelta: 0,
  parts: const [MetricPart(0, '天')],
  lead: '待完善',
  note: '日期无效',
  isValid: false,
);
