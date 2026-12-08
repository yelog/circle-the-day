import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../domain/countdown_format.dart';
import '../domain/day_event.dart';
import '../domain/widget_background.dart';
import 'event_storage.dart';

class EventRepository extends ChangeNotifier {
  EventRepository(this._storage);

  final EventStorage _storage;
  Map<String, DayEvent> _events = {};
  String? _pinnedId;
  CountdownFormat? _defaultFormat;
  CountdownFormat? _yearFormatOverride;
  WidgetBackground _widgetBackground = WidgetBackground.paper;
  bool _isLoaded = false;
  Future<void> _pending = Future.value();

  List<DayEvent> get events => List.unmodifiable(_events.values);
  bool get isLoaded => _isLoaded;
  String? get pinnedId => _pinnedId;
  CountdownFormat? get defaultFormat => _defaultFormat;
  CountdownFormat? get yearFormatOverride => _yearFormatOverride;
  CountdownFormat? get yearFormat => _yearFormatOverride ?? _defaultFormat;
  WidgetBackground get widgetBackground => _widgetBackground;
  DayEvent? get pinnedEvent => _events[_pinnedId];
  DayEvent? eventById(String? id) => _events[id];

  Future<Map<String, dynamic>> _readState() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) {
      return {'version': 1, 'events': [], 'pinnedId': null};
    }
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> ||
        data['events'] is! List ||
        (data['version'] ?? 1) != 1) {
      throw const FormatException('无法读取这份日期记录');
    }
    return data;
  }

  DayEvent? _decodeEvent(Object? item) {
    if (item is! Map<String, Object?>) return null;
    try {
      return DayEvent.fromJson(item);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  Future<void> load() => _queue(() async {
    final data = await _readState();
    final restored = <String, DayEvent>{};
    for (final item in data['events'] as List) {
      final event = _decodeEvent(item);
      if (event != null) restored[event.id] = event;
    }
    final appearance = data['widgetBackground'];
    try {
      _widgetBackground = await WidgetBackground.restore(
        appearance,
        _storage.readPhoto,
      );
    } on Exception {
      _widgetBackground = WidgetBackground.paper;
    }
    _events = restored;
    _pinnedId = restored[data['pinnedId']]?.id;
    _defaultFormat = CountdownFormat.fromJson(data['defaultFormat']);
    _yearFormatOverride = CountdownFormat.fromJson(data['yearFormat']);
    _isLoaded = true;
    notifyListeners();
    final savedId = appearance is Map ? appearance['id'] : null;
    await _prunePhotos(savedId is String ? savedId : null);
  });

  Future<void> saveEvent(DayEvent event, {bool pinIfFirst = false}) => _queue(
    () => _persist(
      {..._events, event.id: event},
      pinIfFirst && _events.isEmpty ? event.id : _pinnedId,
      changed: event,
    ),
  );

  Future<void> deleteEvent(String id) => _queue(
    () => _persist(
      Map.of(_events)..remove(id),
      _pinnedId == id ? null : _pinnedId,
      removedId: id,
    ),
  );

  Future<void> pin(String? id) => _queue(() async {
    if (id == _pinnedId || (id != null && !_events.containsKey(id))) return;
    await _persist(_events, id);
  });

  Future<void> setDefaultFormat(CountdownFormat? format) =>
      _setFormat(format, annual: false);

  Future<void> setYearFormat(CountdownFormat? format) =>
      _setFormat(format, annual: true);

  Future<void> _setFormat(CountdownFormat? format, {required bool annual}) =>
      _queue(() async {
        if ((annual ? _yearFormatOverride : _defaultFormat) == format) return;
        final state = await _readState();
        final key = annual ? 'yearFormat' : 'defaultFormat';
        if (format == null) {
          state.remove(key);
        } else {
          state[key] = format.name;
        }
        await _storage.write(jsonEncode(state));
        if (annual) {
          _yearFormatOverride = format;
        } else {
          _defaultFormat = format;
        }
        notifyListeners();
      });

  Future<void> setWidgetBackground(WidgetBackground background) =>
      _queue(() async {
        if (background == _widgetBackground) return;
        final bytes = background.photoBytes;
        try {
          final state = await _readState();
          if (bytes != null) await _storage.writePhoto(background.id, bytes);
          if (background.isPaper) {
            state.remove('widgetBackground');
          } else {
            state['widgetBackground'] = background.toJson();
          }
          await _storage.write(jsonEncode(state));
          _widgetBackground = background;
          notifyListeners();
        } finally {
          await _prunePhotos(
            _widgetBackground.isCustom ? _widgetBackground.id : null,
          );
        }
      });

  Future<void> _prunePhotos(String? keepId) async {
    try {
      await _storage.prunePhotos(keepId);
    } on Exception {
      return;
    }
  }

  Future<void> _queue(Future<void> Function() operation) {
    final next = _pending.then((_) => operation());
    _pending = next.catchError((Object _) {});
    return next;
  }

  Future<void> _persist(
    Map<String, DayEvent> events,
    String? pinned, {
    DayEvent? changed,
    String? removedId,
  }) async {
    final state = await _readState();
    final records = state['events'] as List;
    bool matches(Object? item, String id) =>
        item is Map && item['id'] == id && _decodeEvent(item) != null;
    if (removedId != null) {
      records.removeWhere((item) => matches(item, removedId));
    }
    if (changed != null) {
      final fields = changed.toJson();
      final index = records.lastIndexWhere((item) => matches(item, changed.id));
      if (index == -1) {
        records.add(fields);
      } else {
        final original = records[index] as Map;
        final previous = _events[changed.id]?.toJson();
        for (final entry in fields.entries) {
          if (previous == null || previous[entry.key] != entry.value) {
            original[entry.key] = entry.value;
          }
        }
        if (changed.format == null && previous?['format'] != null) {
          original.remove('format');
        }
      }
    }
    state['pinnedId'] = pinned;
    await _storage.write(jsonEncode(state));
    _events = events;
    _pinnedId = pinned;
    notifyListeners();
  }
}
