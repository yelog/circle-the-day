import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/compact_agenda_selection.dart';
import '../../data/event_repository.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/widget_background.dart';
import '../../platform/home_widget.dart';
import '../../platform/widget_photo_picker.dart';
import '../app_theme.dart';
import 'agenda_card.dart';
import 'day_card.dart';
import 'widget_background_choices.dart';

const _compactPreviewSide = 158.0;

Future<void> showWidgetPreview(
  BuildContext context, {
  required EventRepository repository,
  required DateTime today,
  String? eventId,
  Future<WidgetBackground?> Function() pickPhoto = pickWidgetPhoto,
}) => showDialog<void>(
  context: context,
  builder: (context) => _WidgetPreview(
    repository: repository,
    today: today,
    eventId: eventId,
    pickPhoto: pickPhoto,
  ),
);

class _WidgetPreview extends StatefulWidget {
  const _WidgetPreview({
    required this.repository,
    required this.today,
    required this.pickPhoto,
    this.eventId,
  });

  final EventRepository repository;
  final DateTime today;
  final String? eventId;
  final Future<WidgetBackground?> Function() pickPhoto;

  @override
  State<_WidgetPreview> createState() => _WidgetPreviewState();
}

class _WidgetPreviewState extends State<_WidgetPreview> {
  bool _agenda = false;
  _AgendaPreviewSize _agendaSize = _AgendaPreviewSize.medium;
  bool _busy = false;
  String? _error;
  late Future<Set<String>> _windowsSelection = readCompactAgendaSelection();

  String get _instructions {
    final name = _agenda ? '清单' : '主卡';
    if (kIsWeb) {
      return '网页版只提供界面预览，没有真实的系统小组件；预览使用主界面背景。';
    }
    final choice = _agenda
        ? '勾选想看的日子。取消全部勾选后，清单会从全部日子中自动显示。'
        : '选择想在这张主卡上显示的日子。';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS =>
        '长按主屏上的“圈个日子 · $name”，点“编辑小组件”。$choice 每个小组件可单独选择背景，这里的预览跟随主界面。',
      TargetPlatform.macOS =>
        '右键点按桌面上的“圈个日子 · $name”，或按住 Control 键点按，选择菜单中的编辑项。$choice 每个小组件可单独选择背景，这里的预览跟随主界面。',
      TargetPlatform.android => '长按主屏空白处，从小组件列表添加“圈个日子”。如需重新配置，可长按已添加的小组件，使用本机桌面提供的编辑选项。每个小组件可单独选择背景，这里的预览跟随主界面。',
      TargetPlatform.windows =>
        '打开置顶小窗，切换到清单，点「编辑清单」选择日子。小窗只有一处，可在下方设置背景或跟随主界面。',
      _ => '此平台没有真实的系统小组件；预览使用主界面背景。',
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.repository,
    builder: (context, _) => _buildDialog(context),
  );

  Widget _buildDialog(BuildContext context) {
    final palette = AppPalette.of(context);
    final windows = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final event = widget.repository.eventById(widget.eventId);
    final homeBackground = widget.repository.homeBackground;
    final widgetBackground = windows
        ? widget.repository.backgroundOverride(BackgroundTarget.widget)
        : null;
    final background = widgetBackground ?? homeBackground;
    final canPin =
        !_agenda && hasSystemWidget && widget.repository.pinnedId != event?.id;
    final actionLabel = canPin ? '设为主卡' : '完成';
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: palette.paper,
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 412),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        windows ? '小窗背景' : '小组件预览',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _busy ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('主卡'),
                            selected: !_agenda,
                            onSelected: (_) => setState(() => _agenda = false),
                          ),
                          ChoiceChip(
                            label: const Text('清单'),
                            selected: _agenda,
                            onSelected: (_) => setState(() => _agenda = true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_agenda && windows)
                        FutureBuilder<Set<String>>(
                          future: _windowsSelection,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return TextButton(
                                onPressed: () => setState(() {
                                  _windowsSelection =
                                      readCompactAgendaSelection();
                                }),
                                child: const Text('读取失败，重新加载小窗清单'),
                              );
                            }
                            if (!snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            return _agendaPreview(
                              background,
                              snapshot.requireData,
                            );
                          },
                        )
                      else if (_agenda)
                        _agendaPreview(background)
                      else
                        _mainCard(event, background),
                      const SizedBox(height: 16),
                      if (windows) ...[
                        WidgetBackgroundChoices(
                          selected: widgetBackground,
                          onSelected: _busy ? null : _selectBackground,
                          onPickPhoto: _busy ? null : _pickBackground,
                          inherited: homeBackground,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!_agenda && hasSystemWidget)
                        Text(canPin ? '可将这张卡设为首页默认主卡。' : '这是当前首页默认主卡。'),
                      Text(
                        _instructions,
                        style: TextStyle(color: palette.mutedInk, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: TextStyle(color: palette.accent),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : canPin
                      ? () => _run(
                          () => widget.repository.pin(event?.id),
                          '主卡保存失败，请重试。',
                        )
                      : () => Navigator.pop(context),
                  child: Text(_busy ? '处理中…' : actionLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mainCard(DayEvent? event, WidgetBackground background) => Center(
    child: SizedBox(
      width: 218 * MediaQuery.textScalerOf(context).scale(14) / 14,
      child: event == null
          ? DayCard.annual(
              progress: YearProgress.forDate(
                widget.today,
                format: widget.repository.yearFormat,
              ),
              compact: true,
              background: background,
            )
          : DayCard.event(
              event: event,
              occurrence: resolveEvent(
                event,
                widget.today,
                defaultFormat: widget.repository.defaultFormat,
              ),
              compact: true,
              background: background,
            ),
    ),
  );

  Widget _agendaPreview(
    WidgetBackground background, [
    Set<String> selectedIds = const {},
  ]) {
    final palette = AppPalette.of(context);
    final small = _agendaSize.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final size in _AgendaPreviewSize.values)
              ChoiceChip(
                label: Text(size.label),
                selected: _agendaSize == size,
                onSelected: (_) => setState(() => _agendaSize = size),
              ),
          ],
        ),
        Text(
          small ? '最多 4 项，字号较大时会减少行数。' : '最多 ${_agendaSize.rows} 项',
          style: TextStyle(color: palette.mutedInk),
        ),
        const SizedBox(height: 12),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: small ? _compactPreviewSide : 360,
            ),
            child: small
                ? SizedBox.square(
                    dimension: _compactPreviewSide,
                    child: CompactAgendaCard(
                      key: const Key('agenda-preview-card'),
                      events: widget.repository.events,
                      selectedIds: selectedIds,
                      today: widget.today,
                      defaultFormat: widget.repository.defaultFormat,
                      background: background,
                    ),
                  )
                : AgendaCard(
                    key: const Key('agenda-preview-card'),
                    events: widget.repository.events,
                    selectedIds: selectedIds,
                    today: widget.today,
                    rowLimit: _agendaSize.rows,
                    defaultFormat: widget.repository.defaultFormat,
                    yearFormatOverride: widget.repository.yearFormatOverride,
                    background: background,
                  ),
          ),
        ),
      ],
    );
  }

  void _selectBackground(WidgetBackground? background) {
    _run(
      () =>
          widget.repository.setBackground(BackgroundTarget.widget, background),
      '背景保存失败，请重试。',
    );
  }

  Future<void> _pickBackground() => _run(() async {
    await widget.repository.pickBackgroundPhoto(
      BackgroundTarget.widget,
      widget.pickPhoto,
    );
  }, '照片设置失败，请重新选图。');

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await action();
    } catch (_) {
      error = failure;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error;
        });
      }
    }
  }
}

enum _AgendaPreviewSize {
  small('小号', 4, compact: true),
  medium('中号', 3),
  large('大号', 6);

  const _AgendaPreviewSize(this.label, this.rows, {this.compact = false});
  final String label;
  final int rows;
  final bool compact;
}
