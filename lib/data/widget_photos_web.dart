import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

const _prefix = 'nice_day_widget_image_';

Future<Uint8List?> readWidgetPhoto(String id) async {
  final raw = (await SharedPreferences.getInstance()).getString('$_prefix$id');
  return raw == null ? null : base64Decode(raw);
}

Future<void> writeWidgetPhoto(String id, Uint8List bytes) async {
  final preferences = await SharedPreferences.getInstance();
  try {
    if (!await preferences.setString('$_prefix$id', base64Encode(bytes))) {
      throw StateError('背景图片保存失败');
    }
  } catch (_) {
    await preferences.reload();
    rethrow;
  }
}

Future<void> pruneWidgetPhotos(Set<String> keepIds) async {
  final preferences = await SharedPreferences.getInstance();
  for (final key in preferences.getKeys()) {
    if (key.startsWith(_prefix) &&
        !keepIds.contains(key.substring(_prefix.length))) {
      await preferences.remove(key);
    }
  }
}
