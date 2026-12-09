import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class WidgetDeepLink {
  static const _channel = MethodChannel('nice_day/deeplink');

  static Future<String?> takePendingEventId() async {
    if (kIsWeb) return null;
    try {
      return _normalize(
        await _channel.invokeMethod<String>('consumePendingEvent'),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  static void listen(ValueChanged<String> onEvent) {
    if (kIsWeb) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'openEvent') return null;
      final eventId = _normalize(call.arguments);
      if (eventId == null) return null;
      onEvent(eventId);
      unawaited(_clearPending());
      return null;
    });
  }

  static void stop() {
    if (kIsWeb) return;
    _channel.setMethodCallHandler(null);
  }

  static Future<void> _clearPending() async {
    try {
      await _channel.invokeMethod<void>('consumePendingEvent');
    } catch (_) {
      return;
    }
  }

  static String? _normalize(Object? value) {
    if (value is! String) return null;
    final id = value.trim();
    return id.isEmpty ? null : id;
  }
}
