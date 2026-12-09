import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'data/event_repository.dart';
import 'platform/widget_photo_picker.dart';
import 'ui/app_theme.dart';
import 'ui/home/home_shell.dart';

class NiceDayApp extends StatelessWidget {
  const NiceDayApp({
    super.key,
    required this.repository,
    this.now = DateTime.now,
  });

  final EventRepository repository;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '圈个日子',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: repository.isLoaded
          ? HomeShell(repository: repository, now: now)
          : _OpenLocalDates(repository: repository, now: now),
    );
  }
}

class _OpenLocalDates extends StatefulWidget {
  const _OpenLocalDates({required this.repository, required this.now});
  final EventRepository repository;
  final DateTime Function() now;

  @override
  State<_OpenLocalDates> createState() => _OpenLocalDatesState();
}

class _OpenLocalDatesState extends State<_OpenLocalDates> {
  late Future<void> _load = _open();

  Future<void> _open() async {
    await widget.repository.load();
    final target = widget.repository.pendingBackgroundTarget;
    if (target == null) return;
    try {
      await widget.repository.pickBackgroundPhoto(
        target,
        recoverWidgetPhoto,
        coverEventId: widget.repository.pendingCoverEventId,
      );
    } catch (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('照片未能恢复，请在背景设置中重新选择')));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, result) {
      if (result.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('本机日期记录读取失败'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => setState(() => _load = _open()),
                  child: const Text('重新读取'),
                ),
              ],
            ),
          ),
        );
      }
      if (result.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return HomeShell(repository: widget.repository, now: widget.now);
    },
  );
}
