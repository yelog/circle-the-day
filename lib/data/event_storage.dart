import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'widget_photos_web.dart'
    if (dart.library.io) 'widget_photos_io.dart'
    as photos;

abstract interface class EventStorage {
  Future<String?> read();

  Future<void> write(String value);

  Future<String?> readPendingTarget();
  Future<void> writePendingTarget(String? target);

  Future<Uint8List?> readPhoto(String id);
  Future<void> writePhoto(String id, Uint8List bytes);
  Future<void> prunePhotos(Set<String> keepIds);
}

class SharedPreferencesEventStorage implements EventStorage {
  static const _key = 'nice_day_state_v1';
  static const _pendingTargetKey = 'nice_day_pending_background_target_v1';

  @override
  Future<Uint8List?> readPhoto(String id) => photos.readWidgetPhoto(id);

  @override
  Future<void> writePhoto(String id, Uint8List bytes) =>
      photos.writeWidgetPhoto(id, bytes);

  @override
  Future<void> prunePhotos(Set<String> keepIds) =>
      photos.pruneWidgetPhotos(keepIds);

  @override
  Future<String?> read() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_key);
  }

  @override
  Future<void> write(String value) async {
    final preferences = await SharedPreferences.getInstance();
    try {
      if (!await preferences.setString(_key, value)) {
        throw StateError('写入本机存储失败');
      }
    } catch (_) {
      await preferences.reload();
      rethrow;
    }
  }

  @override
  Future<String?> readPendingTarget() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_pendingTargetKey);
  }

  @override
  Future<void> writePendingTarget(String? target) async {
    final preferences = await SharedPreferences.getInstance();
    try {
      final saved = target == null
          ? await preferences.remove(_pendingTargetKey)
          : await preferences.setString(_pendingTargetKey, target);
      if (!saved) {
        throw StateError('写入选图目标失败');
      }
    } catch (_) {
      await preferences.reload();
      rethrow;
    }
  }
}

class MemoryEventStorage implements EventStorage {
  MemoryEventStorage([this.value]);

  String? value;
  String? pendingTarget;
  final _photos = <String, Uint8List>{};

  @override
  Future<Uint8List?> readPhoto(String id) async => _photos[id];

  @override
  Future<void> writePhoto(String id, Uint8List bytes) async =>
      _photos[id] = bytes;

  @override
  Future<void> prunePhotos(Set<String> keepIds) async =>
      _photos.removeWhere((id, _) => !keepIds.contains(id));

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }

  @override
  Future<String?> readPendingTarget() async => pendingTarget;

  @override
  Future<void> writePendingTarget(String? target) async {
    pendingTarget = target;
  }
}
