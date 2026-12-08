import 'package:shared_preferences/shared_preferences.dart';

const _key = 'nice_day_compact_agenda_selection_v1';

Future<Set<String>> readCompactAgendaSelection() async {
  final preferences = await SharedPreferences.getInstance();
  return preferences.getStringList(_key)?.toSet() ?? <String>{};
}

Future<void> saveCompactAgendaSelection(Set<String> ids) async {
  final preferences = await SharedPreferences.getInstance();
  try {
    final saved = ids.isEmpty
        ? await preferences.remove(_key)
        : await preferences.setStringList(_key, ids.toList());
    if (!saved) throw StateError('小窗勾选保存失败');
  } catch (_) {
    await preferences.reload();
    rethrow;
  }
}
