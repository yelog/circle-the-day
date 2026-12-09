import 'package:flutter/foundation.dart';

import 'countdown_format.dart';
import 'lunar_dates.dart';

enum DayEventType { countdown, dueDate, anniversary, monthly }

enum AnniversaryKind { birthday, milestone, yearly }

enum CalendarSystem { solar, lunar }

const annualProgressEventId = 'annual-progress';

@immutable
class DayEvent {
  const DayEvent({
    required this.id,
    required this.title,
    required this.type,
    required this.createdAt,
    this.date,
    this.calendar = CalendarSystem.solar,
    this.anniversaryKind = AnniversaryKind.milestone,
    this.lunarYear,
    this.lunarMonth,
    this.lunarDay,
    this.lunarLeap = false,
    this.format,
  });

  final String id;
  final String title;
  final DayEventType type;
  final DateTime createdAt;

  /// Gregorian date for countdowns, due dates and solar anniversaries.
  final DateTime? date;
  final CalendarSystem calendar;
  final AnniversaryKind anniversaryKind;
  final int? lunarYear;
  final int? lunarMonth;
  final int? lunarDay;
  final bool lunarLeap;
  final CountdownFormat? format;

  bool get isLunar => calendar == CalendarSystem.lunar;

  bool get repeatsAnnually => type == DayEventType.anniversary;

  DateTime? get actualSolarDate {
    if (!isLunar) {
      return date;
    }
    final year = lunarYear;
    final month = lunarMonth;
    final day = lunarDay;
    if (year != null && month != null && day != null) {
      return lunarToSolarDate(year, month, day, leap: lunarLeap);
    }
    return date;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'type': type.name,
    'createdAt': createdAt.toIso8601String(),
    'date': date == null ? null : _formatIsoDate(date!),
    'calendar': calendar.name,
    'anniversaryKind': anniversaryKind.name,
    'lunarYear': lunarYear,
    'lunarMonth': lunarMonth,
    'lunarDay': lunarDay,
    'lunarLeap': lunarLeap,
    if (format != null) 'format': format!.name,
  };

  factory DayEvent.fromJson(Map<String, Object?> json) {
    final type = DayEventType.values.byName(
      json['type'] as String? ?? 'countdown',
    );
    final calendar = CalendarSystem.values.byName(
      json['calendar'] as String? ?? 'solar',
    );
    final anniversaryKind = AnniversaryKind.values.byName(
      json['anniversaryKind'] as String? ?? 'milestone',
    );
    final rawDate = json['date'] as String?;
    final event = DayEvent(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      type: type,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      date: rawDate == null ? null : DateTime.parse(rawDate),
      calendar: calendar,
      anniversaryKind: anniversaryKind,
      lunarYear: (json['lunarYear'] as num?)?.toInt(),
      lunarMonth: (json['lunarMonth'] as num?)?.toInt(),
      lunarDay: (json['lunarDay'] as num?)?.toInt(),
      lunarLeap: json['lunarLeap'] as bool? ?? false,
      format: CountdownFormat.fromJson(json['format']),
    );
    final validDate = event.isLunar
        ? (event.lunarYear ?? 0) >= 1900 &&
              (event.lunarYear ?? 0) <= 2200 &&
              (event.lunarMonth ?? 0) >= 1 &&
              (event.lunarMonth ?? 0) <= 12 &&
              (event.lunarDay ?? 0) >= 1 &&
              (event.lunarDay ?? 0) <= 30
        : event.date != null &&
              event.date!.year >= 1900 &&
              event.date!.year <= 2200 &&
              _formatIsoDate(event.date!) == rawDate;
    if (event.id.isEmpty || event.title.trim().isEmpty || !validDate) {
      throw const FormatException('无效的日子');
    }
    return event;
  }

  static String _formatIsoDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}

DayEvent annualProgressWidgetEvent(DateTime today) => DayEvent(
  id: annualProgressEventId,
  title: '${today.year} 年度进度',
  type: DayEventType.countdown,
  createdAt: DateTime(today.year),
  date: DateTime(today.year, 12, 31),
);
