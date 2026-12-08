import 'dart:typed_data';

import 'package:crypto/crypto.dart';

enum BackgroundTarget { home, detail, widget }

class WidgetBackground {
  const WidgetBackground._(
    this.id,
    this.label, {
    this.isDark = false,
    this.scrim = 0,
    this.photoBytes,
  });

  static const paper = WidgetBackground._('paper', '纸色');
  static const moon = WidgetBackground._('moon', '月夜', isDark: true, scrim: 65);
  static const builtIns = [
    WidgetBackground._('mist', '雾山', scrim: 104),
    WidgetBackground._('coast', '潮汐', scrim: 74),
    WidgetBackground._('dune', '沙丘', scrim: 77),
    moon,
  ];
  static final _photoId = RegExp(r'^photo-[0-9a-f]{64}$');

  final String id;
  final String label;
  final bool isDark;
  final int scrim;
  final Uint8List? photoBytes;

  bool get isPaper => id == paper.id;
  bool get isCustom => photoBytes != null;
  String? get assetPath =>
      isPaper || isCustom ? null : 'assets/backgrounds/$id.jpg';

  static bool isPhotoId(String id) => _photoId.hasMatch(id);

  static WidgetBackground photo(
    Uint8List png, {
    required bool isDark,
    required int scrim,
  }) => WidgetBackground._(
    'photo-${sha256.convert(png)}',
    '我的照片',
    photoBytes: Uint8List.fromList(png),
    isDark: isDark,
    scrim: scrim,
  );

  Map<String, Object>? toJson({bool includePaper = false}) {
    if (isPaper) return includePaper ? const {'id': 'paper'} : null;
    return {'id': id, 'tone': isDark ? 'dark' : 'light', 'scrim': scrim};
  }

  static Future<WidgetBackground> restore(
    Object? json,
    Future<Uint8List?> Function(String id) readPhoto,
  ) async => await restoreOverride(json, readPhoto) ?? paper;

  static Future<WidgetBackground?> restoreOverride(
    Object? json,
    Future<Uint8List?> Function(String id) readPhoto,
  ) async {
    if (json is! Map || json['id'] is! String) return null;
    final id = json['id'] as String;
    if (id == paper.id) return paper;
    for (final preset in builtIns) {
      if (preset.id == id) return preset;
    }
    final tone = json['tone'];
    final scrim = json['scrim'];
    if (!isPhotoId(id) ||
        (tone != 'dark' && tone != 'light') ||
        scrim is! int ||
        scrim < 0 ||
        scrim > 255) {
      return null;
    }
    final bytes = await readPhoto(id);
    if (bytes == null || bytes.isEmpty) return null;
    final restored = photo(bytes, isDark: tone == 'dark', scrim: scrim);
    return restored.id == id ? restored : null;
  }

  @override
  bool operator ==(Object other) =>
      other is WidgetBackground &&
      other.id == id &&
      other.isDark == isDark &&
      other.scrim == scrim;

  @override
  int get hashCode => Object.hash(id, isDark, scrim);
}
