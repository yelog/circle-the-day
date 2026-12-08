import 'date_math.dart';

enum CountdownFormat {
  days('天数'),
  weeks('周和天'),
  months('月和天');

  const CountdownFormat(this.label);

  final String label;

  static CountdownFormat? fromJson(Object? raw) =>
      values.where((format) => format.name == raw).firstOrNull;
}

class MetricPart {
  const MetricPart(this.value, this.unit);

  final int value;
  final String unit;
}

extension MetricPartsLabel on List<MetricPart> {
  String get compactValue =>
      map((part) => '${part.value} ${part.unit}').join(' ');
}

List<MetricPart> countdownParts(
  DateTime from,
  DateTime target, {
  CountdownFormat? format,
  bool dueDate = false,
}) {
  final delta = daysBetween(from, target);
  final days = delta.abs();
  final effective =
      format ??
      (dueDate && delta >= 7 ? CountdownFormat.weeks : CountdownFormat.days);
  switch (effective) {
    case CountdownFormat.days:
      return [MetricPart(days, '天')];
    case CountdownFormat.weeks:
      return _parts(days ~/ 7, '周', days % 7);
    case CountdownFormat.months:
      final start = delta < 0 ? target : from;
      final end = delta < 0 ? from : target;
      var months = (end.year - start.year) * 12 + end.month - start.month;
      DateTime anchor(int count) =>
          clampToMonth(start.year, start.month + count, start.day);
      var remainder = daysBetween(anchor(months), end);
      if (remainder < 0) {
        months--;
        remainder = daysBetween(anchor(months), end);
      }
      return _parts(months, '个月', remainder);
  }
}

List<MetricPart> _parts(int count, String unit, int remainingDays) => [
  if (count > 0) MetricPart(count, unit),
  if (remainingDays > 0 || count == 0) MetricPart(remainingDays, '天'),
];
