import 'package:material_ui/material_ui.dart';

import '../../data/event_repository.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/widget_background.dart';
import '../../platform/widget_photo_picker.dart';
import '../app_theme.dart';
import 'day_card.dart';
import 'widget_background_choices.dart';

class PageBackgroundButton extends StatelessWidget {
  const PageBackgroundButton({
    super.key,
    required this.repository,
    required this.target,
    required this.today,
    this.previewEventId,
    this.usePinnedPreview = true,
  });

  final EventRepository repository;
  final BackgroundTarget target;
  final DateTime today;
  final String? previewEventId;
  final bool usePinnedPreview;

  @override
  Widget build(BuildContext context) {
    final editsCover =
        target == BackgroundTarget.detail && previewEventId != null;
    final title = switch (target) {
      BackgroundTarget.home => '主界面背景',
      BackgroundTarget.detail => editsCover ? '日子背景' : '详情页背景',
      BackgroundTarget.widget => '小组件背景',
    };
    return IconButton(
      tooltip: title,
      icon: const Icon(Icons.wallpaper_rounded, size: 20),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => _PageBackgroundPicker(
          title: title,
          repository: repository,
          target: target,
          today: today,
          previewEventId: previewEventId,
          usePinnedPreview: usePinnedPreview,
          editingCover: editsCover,
        ),
      ),
    );
  }
}

Future<void> showEventCoverPicker(
  BuildContext context, {
  required EventRepository repository,
  required String eventId,
  required DateTime today,
}) => showDialog<void>(
  context: context,
  builder: (_) => _PageBackgroundPicker(
    title: '日子封面',
    repository: repository,
    target: BackgroundTarget.detail,
    today: today,
    previewEventId: eventId,
    usePinnedPreview: false,
    editingCover: true,
  ),
);

class _PageBackgroundPicker extends StatefulWidget {
  const _PageBackgroundPicker({
    required this.title,
    required this.repository,
    required this.target,
    required this.today,
    required this.previewEventId,
    required this.usePinnedPreview,
    this.editingCover = false,
  });

  final String title;
  final EventRepository repository;
  final BackgroundTarget target;
  final DateTime today;
  final String? previewEventId;
  final bool usePinnedPreview;
  final bool editingCover;

  @override
  State<_PageBackgroundPicker> createState() => _PageBackgroundPickerState();
}

class _PageBackgroundPickerState extends State<_PageBackgroundPicker> {
  bool _saving = false;
  String? _error;

  Future<void> _save(Future<void> Function() change) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await change();
    } catch (_) {
      _error = '未能保存背景，请重试。';
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    final target = widget.target;
    final home = target == BackgroundTarget.home;
    final coverEventId = widget.editingCover ? widget.previewEventId : null;
    final palette = AppPalette.of(context);
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        backgroundColor: modalSurface(context),
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 384),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  widget.editingCover
                      ? '这张背景只用于这个日子，卡片和详情页都会使用它。'
                      : widget.target == BackgroundTarget.detail
                      ? '没有单独设置背景的日子会使用这张详情页背景。'
                      : '选中即应用并保存；关闭后仍保持当前选择。',
                  style: TextStyle(
                    color: palette.mutedInk,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: ListenableBuilder(
                      listenable: repository,
                      builder: (context, _) {
                        final selected = widget.editingCover
                            ? repository.eventCover(coverEventId)
                            : home
                            ? repository.homeBackground
                            : repository.backgroundOverride(target);
                        final inherited = widget.editingCover
                            ? repository.detailBackground
                            : repository.homeBackground;
                        final shown = selected ?? inherited;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '效果预览',
                                    style: TextStyle(
                                      color: palette.mutedInk,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  _saving
                                      ? '保存中…'
                                      : _error == null
                                      ? '已自动保存'
                                      : '未保存',
                                  style: TextStyle(
                                    color: _error == null
                                        ? palette.sage
                                        : palette.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _PagePreview(
                              repository: repository,
                              today: widget.today,
                              background: shown,
                              eventId: widget.previewEventId,
                              usePinned: widget.usePinnedPreview,
                            ),
                            const SizedBox(height: 20),
                            WidgetBackgroundChoices(
                              selected: selected,
                              inherited: home ? null : inherited,
                              inheritedLabel: widget.editingCover
                                  ? '跟随页面'
                                  : '跟随主界面',
                              showHeading: false,
                              onSelected: _saving
                                  ? null
                                  : (value) => _save(
                                      () => repository.setBackground(
                                        target,
                                        value,
                                        coverEventId: coverEventId,
                                      ),
                                    ),
                              onPickPhoto: _saving
                                  ? null
                                  : () => _save(
                                      () => repository.pickBackgroundPhoto(
                                        target,
                                        pickWidgetPhoto,
                                        coverEventId: coverEventId,
                                      ),
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: TextStyle(color: palette.accent),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: Text(_saving ? '保存中…' : '关闭'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PagePreview extends StatelessWidget {
  const _PagePreview({
    required this.repository,
    required this.today,
    required this.background,
    required this.eventId,
    required this.usePinned,
  });

  final EventRepository repository;
  final DateTime today;
  final WidgetBackground background;
  final String? eventId;
  final bool usePinned;

  @override
  Widget build(BuildContext context) {
    final event = eventId != null
        ? repository.eventById(eventId)
        : (usePinned ? repository.pinnedEvent : null);
    if (event == null) {
      return DayCard.annual(
        progress: YearProgress.forDate(today, format: repository.yearFormat),
        compact: true,
        background: background,
      );
    }
    return DayCard.event(
      event: event,
      occurrence: resolveEvent(
        event,
        today,
        defaultFormat: repository.defaultFormat,
      ),
      compact: true,
      background: background,
    );
  }
}
