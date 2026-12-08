import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/compact_agenda_selection.dart';
import '../../data/event_repository.dart';
import '../../domain/date_math.dart';
import '../../domain/event_occurrence.dart';
import '../app_theme.dart';

class CompactAgendaEditor extends StatefulWidget {
  const CompactAgendaEditor({
    super.key,
    required this.repository,
    required this.today,
    required this.selectedIds,
  });

  final EventRepository repository;
  final DateTime today;
  final Set<String> selectedIds;

  @override
  State<CompactAgendaEditor> createState() => _CompactAgendaEditorState();
}

class _CompactAgendaEditorState extends State<CompactAgendaEditor> {
  late final _draft = Set.of(widget.selectedIds);
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (!setEquals(_draft, widget.selectedIds)) {
        await saveCompactAgendaSelection(_draft);
      }
      if (mounted) Navigator.pop(context, _draft);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  void _toggle(String id, bool checked) {
    setState(() {
      _draft.removeWhere((id) => widget.repository.eventById(id) == null);
      if (checked) {
        _draft.add(id);
      } else {
        _draft.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        insetPadding: const EdgeInsets.all(8),
        backgroundColor: palette.paper,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380, maxHeight: 420),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '编辑小窗清单',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: '取消',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Flexible(
                  child: ListenableBuilder(
                    listenable: widget.repository,
                    builder: (context, _) {
                      final events = widget.repository.events;
                      final count = events
                          .where((event) => _draft.contains(event.id))
                          .length;
                      final status = _draft.isEmpty
                          ? '从全部日子中自动显示。勾选可指定日子。'
                          : count == 0
                          ? '所选日子已不存在。重新勾选，或点「恢复全部」。'
                          : '已勾选 $count 项。取消全部勾选即可恢复自动显示。';
                      return ListView.builder(
                        shrinkWrap: true,
                        itemCount: events.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Semantics(
                              liveRegion: true,
                              child: Text(
                                events.isEmpty && _draft.isEmpty
                                    ? '还没有日子。在主窗口添加后，小窗会自动显示。'
                                    : status,
                                style: TextStyle(color: palette.mutedInk),
                              ),
                            );
                          }
                          final event = events[index - 1];
                          final occurrence = resolveEvent(event, widget.today);
                          return CheckboxListTile(
                            key: ValueKey(event.id),
                            value: _draft.contains(event.id),
                            onChanged: _saving
                                ? null
                                : (value) => _toggle(event.id, value!),
                            controlAffinity: ListTileControlAffinity.leading,
                            contentPadding: EdgeInsets.zero,
                            title: Text(event.title),
                            subtitle: Text(
                              formatChineseDate(occurrence.targetDate),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                if (_failed)
                  Text('保存失败，请重试。', style: TextStyle(color: palette.accent)),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton(
                      onPressed: _saving || _draft.isEmpty
                          ? null
                          : () => setState(_draft.clear),
                      child: const Text('恢复全部'),
                    ),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? '保存中…' : '保存'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
