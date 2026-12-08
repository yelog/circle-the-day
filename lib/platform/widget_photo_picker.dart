import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../domain/widget_background.dart';

const _maxEdge = 960;
const _maxInputBytes = 64 * 1024 * 1024;

Future<WidgetBackground?> pickWidgetPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: _maxEdge.toDouble(),
    maxHeight: _maxEdge.toDouble(),
    requestFullMetadata: false,
  );
  return file == null ? null : _readPickedPhoto(file);
}

Future<WidgetBackground?> recoverWidgetPhoto() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final result = await ImagePicker().retrieveLostData();
  if (result.exception case final error?) throw error;
  final file = result.files?.firstOrNull;
  return file == null ? null : _readPickedPhoto(file);
}

Future<WidgetBackground> _readPickedPhoto(XFile file) async {
  if (await file.length() > _maxInputBytes) {
    throw const FormatException('图片过大，请选择一张较小的图片');
  }
  return prepareWidgetPhoto(await file.readAsBytes());
}

Future<WidgetBackground> prepareWidgetPhoto(Uint8List encoded) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      final scale = math.min(1.0, _maxEdge / math.max(width, height));
      return ui.TargetImageSize(
        width: math.max(1, (width * scale).round()),
        height: math.max(1, (height * scale).round()),
      );
    },
  );
  final ui.Image decoded;
  try {
    decoded = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
    ..drawImage(decoded, ui.Offset.zero, ui.Paint());
  final picture = recorder.endRecording();
  final ui.Image opaque;
  try {
    opaque = await picture.toImage(decoded.width, decoded.height);
  } finally {
    picture.dispose();
    decoded.dispose();
  }
  try {
    final pixels = await opaque.toByteData(format: ui.ImageByteFormat.rawRgba);
    final png = await opaque.toByteData(format: ui.ImageByteFormat.png);
    if (pixels == null || png == null) throw const FormatException('图片无法读取');
    final tone = await compute(_photoTone, Uint8List.sublistView(pixels));
    return WidgetBackground.photo(
      Uint8List.sublistView(png),
      isDark: tone.dark,
      scrim: tone.scrim,
    );
  } finally {
    opaque.dispose();
  }
}

({bool dark, int scrim}) _photoTone(Uint8List rgba) {
  var sum = 0;
  var lowestLuma = 255;
  var highestChannel = 0;
  for (var pixel = 0; pixel < rgba.length; pixel += 4) {
    final red = rgba[pixel];
    final green = rgba[pixel + 1];
    final blue = rgba[pixel + 2];
    final luma = (54 * red + 183 * green + 19 * blue) >> 8;
    sum += luma;
    lowestLuma = math.min(lowestLuma, luma);
    highestChannel = math.max(
      highestChannel,
      math.max(red, math.max(green, blue)),
    );
  }
  final dark = sum < (rgba.length ~/ 4) * 134;
  final double opacity;
  if (dark) {
    opacity = highestChannel <= 100 ? 0 : 1 - 100 / highestChannel;
  } else {
    opacity = lowestLuma >= 183 ? 0 : (183 - lowestLuma) / (255 - lowestLuma);
  }
  return (dark: dark, scrim: math.max(32, (255 * opacity).ceil()));
}
