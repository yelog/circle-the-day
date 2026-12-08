import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/event_repository.dart';
import 'data/event_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    final font = FontLoader('Noto Sans SC')
      ..addFont(rootBundle.load('offline_fonts/NotoSansSC-Regular.otf'));
    await font.load();
  }
  final repository = EventRepository(SharedPreferencesEventStorage());
  runApp(NiceDayApp(repository: repository));
}
