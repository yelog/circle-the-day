import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/countdown_format.dart';
import '../domain/date_math.dart';
import '../domain/day_event.dart';
import '../domain/lunar_dates.dart';
import '../domain/widget_background.dart';

bool get hasSystemWidget =>
    !kIsWeb &&
    const {
      TargetPlatform.iOS,
      TargetPlatform.android,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);

typedef _WidgetDates = ({
  List<DayEvent> events,
  String? pinnedId,
  DateTime today,
});

String widgetPayload(
  ({List<DayEvent> events, String? pinnedId, DateTime today}) input, {
  WidgetBackground background = WidgetBackground.paper,
  CountdownFormat? defaultFormat,
  CountdownFormat? yearFormatOverride,
  bool annualProgressVisible = true,
}) => _encodeSnapshot((
  dates: input,
  background: background.toJson(),
  defaultFormat: defaultFormat,
  yearFormat: yearFormatOverride ?? defaultFormat,
  annualProgressVisible: annualProgressVisible,
));

String _encodeSnapshot(
  ({
    _WidgetDates dates,
    Map<String, Object>? background,
    CountdownFormat? defaultFormat,
    CountdownFormat? yearFormat,
    bool annualProgressVisible,
  })
  request,
) {
  final input = request.dates;
  Map<String, Object?> main = {'kind': 'year'};
  final agenda = <Map<String, Object?>>[];
  var mainResolved = false;
  for (final event in input.events) {
    final entry = _encodeEvent(event, input.today);
    final format = event.format ?? request.defaultFormat;
    if (format != null) entry['format'] = format.name;
    if (event.id == input.pinnedId) {
      main = entry;
      mainResolved = true;
    }
    agenda.add(entry);
  }
  final firstEvent = agenda.isEmpty ? null : agenda.first;
  if (request.annualProgressVisible) {
    final annual = annualProgressWidgetEvent(input.today);
    final entry = _encodeEvent(annual, input.today);
    if (request.yearFormat != null) entry['format'] = request.yearFormat!.name;
    agenda.add(entry);
  }
  if (input.pinnedId == null) {
    if (!request.annualProgressVisible) {
      main = firstEvent ?? {'kind': 'empty'};
    }
  } else if (!mainResolved) {
    main =
        firstEvent ??
        (request.annualProgressVisible ? {'kind': 'year'} : {'kind': 'empty'});
  }
  return jsonEncode({
    'version': 2,
    'main': main,
    'agenda': agenda,
    if (request.yearFormat != null) 'yearFormat': request.yearFormat!.name,
    if (request.background != null) 'background': request.background,
  });
}

Map<String, Object?> _encodeEvent(DayEvent event, DateTime today) {
  if (event.isLunar) {
    if (event.type == DayEventType.countdown ||
        event.type == DayEventType.dueDate) {
      final date = event.actualSolarDate;
      return {
        'id': event.id,
        'kind': event.type == DayEventType.dueDate ? 'due' : 'countdown',
        'title': event.title,
        if (date != null) 'date': formatIsoDate(date),
      };
    }
    return {
      'id': event.id,
      'kind': 'lunar',
      'title': event.title,
      if (event.type == DayEventType.monthly) 'monthly': true,
      'dates': _lunarSnapshotDates(event, today),
    };
  }
  return {
    'id': event.id,
    'kind': event.type == DayEventType.dueDate ? 'due' : event.type.name,
    'title': event.title,
    'date': formatIsoDate(event.date!),
  };
}

List<String> _lunarSnapshotDates(DayEvent event, DateTime today) {
  var from = DateTime(today.year, today.month, today.day - 2);
  final dates = <String>[];
  var futureCount = 0;
  while (futureCount < 32) {
    final next = event.type == DayEventType.monthly
        ? nextLunarMonthlyOccurrence(
            startYear: event.lunarYear!,
            month: event.lunarMonth!,
            day: event.lunarDay!,
            preferLeap: event.lunarLeap,
            today: from,
          )
        : nextLunarOccurrence(
            startYear: event.lunarYear!,
            month: event.lunarMonth!,
            day: event.lunarDay!,
            preferLeap: event.lunarLeap,
            today: from,
          );
    if (next == null) break;
    final date = next.date;
    dates.add(formatIsoDate(date));
    if (daysBetween(today, date) >= 0) futureCount++;
    from = DateTime(date.year, date.month, date.day + 1);
  }
  return dates;
}

class HomeWidgetPublisher {
  static const _channel = MethodChannel('nice_day/widget');
  ({
    List<DayEvent> events,
    String? pinnedId,
    int lunarDay,
    WidgetBackground background,
    CountdownFormat? defaultFormat,
    CountdownFormat? yearFormat,
    bool annualProgressVisible,
  })?
  _requested;

  Future<void> update(
    List<DayEvent> events,
    String? pinnedId,
    DateTime today, {
    WidgetBackground background = WidgetBackground.paper,
    CountdownFormat? defaultFormat,
    CountdownFormat? yearFormatOverride,
    bool annualProgressVisible = true,
  }) async {
    if (!hasSystemWidget) return;
    final hasLunar = events.any((event) => event.isLunar);
    final lunarDay = hasLunar ? daySerial(today) : 0;
    final previous = _requested;
    final yearFormat = yearFormatOverride ?? defaultFormat;
    if (previous != null &&
        previous.pinnedId == pinnedId &&
        previous.defaultFormat == defaultFormat &&
        previous.yearFormat == yearFormat &&
        previous.background == background &&
        previous.lunarDay == lunarDay &&
        previous.annualProgressVisible == annualProgressVisible &&
        listEquals(previous.events, events)) {
      return;
    }
    final request = (
      events: List<DayEvent>.unmodifiable(events),
      pinnedId: pinnedId,
      lunarDay: lunarDay,
      background: background,
      defaultFormat: defaultFormat,
      yearFormat: yearFormat,
      annualProgressVisible: annualProgressVisible,
    );
    _requested = request;
    try {
      final dates = (events: request.events, pinnedId: pinnedId, today: today);
      final input = (
        dates: dates,
        background: background.toJson(),
        defaultFormat: defaultFormat,
        yearFormat: yearFormat,
        annualProgressVisible: annualProgressVisible,
      );
      final payload = hasLunar
          ? await compute(_encodeSnapshot, input)
          : _encodeSnapshot(input);
      Uint8List? image = background.photoBytes;
      if (background.assetPath case final path?) {
        image = Uint8List.sublistView(await rootBundle.load(path));
      }
      if (_requested == request) {
        await _channel.invokeMethod<void>(
          'update',
          image == null ? payload : {'json': payload, 'image': image},
        );
      }
    } on PlatformException {
      if (_requested == request) _requested = null;
    } on MissingPluginException {
      if (_requested == request) _requested = null;
    } catch (_) {
      if (_requested == request) _requested = null;
      rethrow;
    }
  }
}
