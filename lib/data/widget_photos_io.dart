import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../domain/widget_background.dart';

Future<Directory> _directory() async {
  final support = await getApplicationSupportDirectory();
  return Directory.fromUri(support.uri.resolve('picked-widget-photos/'));
}

Future<Uint8List?> readWidgetPhoto(String id) async {
  if (!WidgetBackground.isPhotoId(id)) return null;
  final file = File.fromUri((await _directory()).uri.resolve('$id.png'));
  return await file.exists() ? file.readAsBytes() : null;
}

Future<void> writeWidgetPhoto(String id, Uint8List bytes) async {
  if (!WidgetBackground.isPhotoId(id)) throw ArgumentError.value(id);
  final directory = await (await _directory()).create(recursive: true);
  final temporary = await directory.createTemp('import-');
  try {
    final file = File.fromUri(temporary.uri.resolve('image.png'));
    await file.writeAsBytes(bytes, flush: true);
    await file.rename(File.fromUri(directory.uri.resolve('$id.png')).path);
  } finally {
    await temporary.delete(recursive: true);
  }
}

Future<void> pruneWidgetPhotos(Set<String> keepIds) async {
  final directory = await _directory();
  if (!await directory.exists()) return;
  await for (final entry in directory.list(followLinks: false)) {
    final name = entry.uri.pathSegments.last;
    if (entry is File && name.endsWith('.png')) {
      final id = name.substring(0, name.length - 4);
      if (!keepIds.contains(id) && WidgetBackground.isPhotoId(id)) {
        await entry.delete();
      }
    }
  }
}
