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
  WidgetBackground? _homeBackground;
  WidgetBackground? _detailBackground;
  WidgetBackground? _widgetBackground;
  bool _annualProgressHidden = false;
  final _eventCovers = <String, WidgetBackground>{};
  String? _pendingCoverEventId;
  BackgroundTarget? _pendingBackgroundTarget;
  bool _isLoaded = false;
  Future<void> _pending = Future.value();

  List<DayEvent> get events => List.unmodifiable(_events.values);
  bool get isLoaded => _isLoaded;
  String? get pinnedId => _pinnedId;
  CountdownFormat? get defaultFormat => _defaultFormat;
  CountdownFormat? get yearFormatOverride => _yearFormatOverride;
  CountdownFormat? get yearFormat => _yearFormatOverride ?? _defaultFormat;
  WidgetBackground get homeBackground =>
      _homeBackground ?? WidgetBackground.moon;
  WidgetBackground get detailBackground => _detailBackground ?? homeBackground;
  WidgetBackground get widgetBackground => _widgetBackground ?? homeBackground;
  bool get annualProgressVisible => !_annualProgressHidden;
  BackgroundTarget? get pendingBackgroundTarget => _pendingBackgroundTarget;
  String? get pendingCoverEventId => _pendingCoverEventId;
  WidgetBackground? eventCover(String? id) => _eventCovers[id];
  WidgetBackground cardBackground(
    String? id,
    WidgetBackground pageBackground,
  ) => eventCover(id) ?? pageBackground;
  DayEvent? get pinnedEvent => _events[_pinnedId];
  DayEvent? eventById(String? id) => _events[id];

  WidgetBackground? backgroundOverride(BackgroundTarget target) =>
      switch (target) {
        BackgroundTarget.home => _homeBackground,
        BackgroundTarget.detail => _detailBackground,
        BackgroundTarget.widget => _widgetBackground,
      };

  String _stateKey(BackgroundTarget target) => switch (target) {
    BackgroundTarget.home => 'homeBackground',
    BackgroundTarget.detail => 'detailBackground',
    BackgroundTarget.widget => 'widgetBackgroundOverride',
  };

  static BackgroundTarget? _targetFromName(Object? name) => switch (name) {
    'home' => BackgroundTarget.home,
    'detail' => BackgroundTarget.detail,
    'widget' => BackgroundTarget.widget,
    _ => null,
  };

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
    _eventCovers.clear();
    for (final item in data['events'] as List) {
      final event = _decodeEvent(item);
      if (event != null) {
        restored[event.id] = event;
        final cover = await _restoreOverride(item['cover']);
        if (cover == null) {
          _eventCovers.remove(event.id);
        } else {
          _eventCovers[event.id] = cover;
        }
      }
    }
    final home = data.containsKey('homeBackground')
        ? await _restoreOverride(data['homeBackground'])
        : await _migrateLegacyHome(data);
    _homeBackground = home;
    _detailBackground = await _restoreOverride(data['detailBackground']);
    _widgetBackground = await _restoreOverride(
      data['widgetBackgroundOverride'],
    );
    _annualProgressHidden = data['annualProgressHidden'] == true;
    _events = restored;
    _pinnedId = restored[data['pinnedId']]?.id;
    _defaultFormat = CountdownFormat.fromJson(data['defaultFormat']);
    _yearFormatOverride = CountdownFormat.fromJson(data['yearFormat']);
    try {
      final pending = await _storage.readPendingTarget();
      _pendingCoverEventId = pending != null && pending.startsWith('event:')
          ? pending.substring('event:'.length)
          : null;
      _pendingBackgroundTarget = _pendingCoverEventId == null
          ? _targetFromName(pending)
          : BackgroundTarget.detail;
    } on Exception {
      _pendingCoverEventId = null;
      _pendingBackgroundTarget = null;
    }
    _isLoaded = true;
    notifyListeners();
    await _prunePhotos();
  });

  Future<WidgetBackground?> _restoreOverride(Object? json) async {
    if (json == null) return null;
    try {
      return await WidgetBackground.restoreOverride(json, _storage.readPhoto);
    } on Exception {
      return null;
    }
  }

  Future<WidgetBackground?> _migrateLegacyHome(
    Map<String, dynamic> state,
  ) async {
    final legacy = state['widgetBackground'];
    if (legacy == null) return null;
    final background = await _restoreOverride(legacy);
    if (background == null) return null;
    state['homeBackground'] = background.toJson(includePaper: true);
    state.remove('widgetBackground');
    try {
      await _storage.write(jsonEncode(state));
    } catch (_) {
      return background;
    }
    return background;
  }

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

  Future<void> setBackground(
    BackgroundTarget target,
    WidgetBackground? background, {
    String? coverEventId,
  }) => _queue(() async {
    final bytes = background?.photoBytes;
    try {
      final state = await _readState();
      if (bytes != null) await _storage.writePhoto(background!.id, bytes);
      if (target == BackgroundTarget.home) {
        state.remove('widgetBackground');
      }
      final Map record = coverEventId == null
          ? state
          : (state['events'] as List).whereType<Map>().lastWhere(
              (item) =>
                  item['id'] == coverEventId && _decodeEvent(item) != null,
            );
      final key = coverEventId == null ? _stateKey(target) : 'cover';
      if (background == null) {
        record.remove(key);
      } else {
        record[key] = background.toJson(includePaper: true);
      }
      await _storage.write(jsonEncode(state));
      if (coverEventId != null) {
        if (background == null) {
          _eventCovers.remove(coverEventId);
        } else {
          _eventCovers[coverEventId] = background;
        }
      } else {
        switch (target) {
          case BackgroundTarget.home:
            _homeBackground = background;
          case BackgroundTarget.detail:
            _detailBackground = background;
          case BackgroundTarget.widget:
            _widgetBackground = background;
        }
      }
      notifyListeners();
    } finally {
      await _prunePhotos();
    }
  });

  Future<void> setWidgetBackground(WidgetBackground background) =>
      setBackground(BackgroundTarget.widget, background);

  Future<void> deleteAnnualProgress() => _queue(() async {
    if (_annualProgressHidden) return;
    final state = await _readState();
    state['annualProgressHidden'] = true;
    await _storage.write(jsonEncode(state));
    _annualProgressHidden = true;
    notifyListeners();
  });

  Future<void> pickBackgroundPhoto(
    BackgroundTarget target,
    Future<WidgetBackground?> Function() picker, {
    String? coverEventId,
  }) async {
    await _storage.writePendingTarget(
      coverEventId == null ? target.name : 'event:$coverEventId',
    );
    _pendingCoverEventId = coverEventId;
    _pendingBackgroundTarget = target;
    try {
      final background = await picker();
      if (background != null) {
        await setBackground(target, background, coverEventId: coverEventId);
      }
    } finally {
      await _clearPendingTarget();
    }
  }

  Future<void> _clearPendingTarget() async {
    try {
      await _storage.writePendingTarget(null);
      _pendingCoverEventId = null;
      _pendingBackgroundTarget = null;
    } catch (_) {
      return;
    }
  }

  Set<String> get _photoIds => {
    for (final background in [
      _homeBackground,
      _detailBackground,
      _widgetBackground,
      ..._eventCovers.values,
    ])
      if (background != null && background.isCustom) background.id,
  };

  Future<void> _prunePhotos() async {
    final keepIds = {..._photoIds};
    try {
      keepIds.addAll(_referencedPhotoIds(await _readState()));
    } on Exception {
      return;
    }
    try {
      await _storage.prunePhotos(keepIds);
    } on Exception {
      return;
    }
  }

  Set<String> _referencedPhotoIds(Map<String, dynamic> state) {
    final home = state.containsKey('homeBackground')
        ? state['homeBackground']
        : state['widgetBackground'];
    return {
      for (final json in [
        home,
        state['detailBackground'],
        state['widgetBackgroundOverride'],
        for (final item in (state['events'] as List).whereType<Map>())
          item['cover'],
      ])
        if (json is Map &&
            json['id'] is String &&
            WidgetBackground.isPhotoId(json['id'] as String))
          json['id'] as String,
    };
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
    if (removedId != null && _eventCovers.remove(removedId)?.isCustom == true) {
      await _prunePhotos();
    }
    notifyListeners();
  }
}
