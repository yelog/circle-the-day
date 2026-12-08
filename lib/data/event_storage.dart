import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'widget_photos_web.dart'
    if (dart.library.io) 'widget_photos_io.dart'
    as photos;

abstract interface class EventStorage {
  Future<String?> read();

  Future<void> write(String value);

  Future<Uint8List?> readPhoto(String id);
  Future<void> writePhoto(String id, Uint8List bytes);
  Future<void> prunePhotos(String? keepId);
}

class SharedPreferencesEventStorage implements EventStorage {
  static const _key = 'nice_day_state_v1';

  @override
  Future<Uint8List?> readPhoto(String id) => photos.readWidgetPhoto(id);

  @override
  Future<void> writePhoto(String id, Uint8List bytes) =>
      photos.writeWidgetPhoto(id, bytes);

  @override
  Future<void> prunePhotos(String? keepId) => photos.pruneWidgetPhotos(keepId);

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
}

class MemoryEventStorage implements EventStorage {
  MemoryEventStorage([this.value]);

  String? value;
  final _photos = <String, Uint8List>{};

  @override
  Future<Uint8List?> readPhoto(String id) async => _photos[id];

  @override
  Future<void> writePhoto(String id, Uint8List bytes) async =>
      _photos[id] = bytes;

  @override
  Future<void> prunePhotos(String? keepId) async =>
      _photos.removeWhere((id, _) => id != keepId);

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}
