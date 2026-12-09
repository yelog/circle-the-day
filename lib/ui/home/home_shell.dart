import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/compact_agenda_selection.dart';
import '../../data/event_repository.dart';
import '../../domain/date_math.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/widget_background.dart';
import '../../platform/home_widget.dart';
import '../../platform/widget_deep_link.dart';
import '../app_theme.dart';
import '../detail/day_detail.dart';
import '../editor/event_editor.dart';
import '../widgets/agenda_card.dart';
import '../widgets/compact_agenda_editor.dart';
import '../widgets/countdown_format_picker.dart';
import '../widgets/day_card.dart';
import '../widgets/event_tile.dart';
import '../widgets/page_background_picker.dart';
import '../widgets/paper_backdrop.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.repository, required this.now});

  final EventRepository repository;
  final DateTime Function() now;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const _detailRouteName = '/day-detail';

  late final ValueNotifier<DateTime> _day;
  final _publisher = HomeWidgetPublisher();
  DateTime get _today => _day.value;
  bool _compactOpen = false;
  String? _selectedEventId;
  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _day = ValueNotifier(dateOnly(widget.now()));
    _selectedEventId = widget.repository.pinnedId;
    widget.repository.addListener(_publishWidget);
    WidgetDeepLink.listen(_openWidgetEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_consumeWidgetEvent());
    });
    _publishWidget();
    _scheduleMidnight();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.repository.removeListener(_publishWidget);
    WidgetDeepLink.stop();
    _day.dispose();
    _midnightTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDate();
    }
  }

  void _refreshDate() {
    final next = dateOnly(widget.now());
    if (!isSameDate(next, _today)) {
      setState(() => _day.value = next);
    }
    _publishWidget();
    _scheduleMidnight();
  }

  void _publishWidget() => unawaited(
    _publisher.update(
      widget.repository.events,
      widget.repository.pinnedId,
      _today,
      background: widget.repository.homeBackground,
      defaultFormat: widget.repository.defaultFormat,
      yearFormatOverride: widget.repository.yearFormatOverride,
      annualProgressVisible: widget.repository.annualProgressVisible,
    ),
  );

  Future<void> _consumeWidgetEvent() async {
    final eventId = await WidgetDeepLink.takePendingEventId();
    if (!mounted || eventId == null) return;
    _openWidgetEvent(eventId);
  }

  void _openWidgetEvent(String eventId) {
    if (!mounted) return;
    if (eventId == annualProgressEventId) {
      if (!widget.repository.annualProgressVisible) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.maybeOf(context)
              ?.showSnackBar(const SnackBar(content: Text('年度进度已删除')));
        });
        return;
      }
      if (MediaQuery.sizeOf(context).width >= 900) {
        setState(() => _selectedEventId = null);
        return;
      }
      unawaited(_openDetail(null));
      return;
    }
    if (widget.repository.eventById(eventId) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(const SnackBar(content: Text('这个日子已经不存在')));
      });
      return;
    }
    if (MediaQuery.sizeOf(context).width >= 900) {
      if (_selectedEventId == eventId) return;
      setState(() => _selectedEventId = eventId);
      return;
    }
    unawaited(_openDetail(eventId));
  }

  void _chooseDefaultFormat() => changeStoredCountdownFormat(
    context,
    repository: widget.repository,
    today: _today,
  );

  VoidCallback? _compactAction(String? eventId) =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows
      ? () => _openCompact(eventId)
      : null;

  Future<void> _openCompact(String? eventId) async {
    if (_compactOpen) return;
    const channel = MethodChannel('nice_day/window');
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    _compactOpen = true;
    try {
      await channel.invokeMethod<void>('setCompact', true);
      try {
        if (!navigator.mounted) return;
        await navigator.push<void>(
          MaterialPageRoute(
            builder: (context) => _CompactDays(
              repository: widget.repository,
              day: _day,
              eventId: eventId,
            ),
          ),
        );
      } finally {
        await channel.invokeMethod<void>('setCompact', false);
      }
    } on Exception {
      if (messenger.mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('窗口切换失败，请重试')));
      }
    } finally {
      _compactOpen = false;
    }
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = widget.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final delay = tomorrow.difference(now) + const Duration(seconds: 1);
    _midnightTimer = Timer(delay, _refreshDate);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.repository,
      builder: (context, _) {
        if (_selectedEventId != null &&
            widget.repository.eventById(_selectedEventId) == null) {
          _selectedEventId = null;
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            return Scaffold(
              body: wide
                  ? _buildWide(context)
                  : PaperBackdrop(
                      background: widget.repository.homeBackground,
                      child: SafeArea(child: Builder(builder: _buildNarrow)),
                    ),
            );
          },
        );
      },
    );
  }

  Widget _buildWide(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 382,
          child: PaperBackdrop(
            background: widget.repository.homeBackground,
            child: SafeArea(
              right: false,
              child: _Sidebar(
                repository: widget.repository,
                today: _today,
                selectedEventId: _selectedEventId,
                onSelect: (id) => setState(() => _selectedEventId = id),
                onAdd: _addEvent,
                onFormat: _chooseDefaultFormat,
              ),
            ),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: PaperBackdrop(
            background: widget.repository.cardBackground(
              _selectedEventId,
              widget.repository.detailBackground,
            ),
            child: SafeArea(
              left: false,
              child: DayDetailView(
                repository: widget.repository,
                event: widget.repository.eventById(_selectedEventId),
                today: _today,
                embedded: true,
                onCompact: _compactAction(_selectedEventId),
                onDeleted: () => setState(() => _selectedEventId = null),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNarrow(BuildContext context) {
    final palette = AppPalette.of(context);
    final pinned = widget.repository.pinnedEvent;
    final pinnedOccurrence = pinned == null
        ? null
        : resolveEvent(
            pinned,
            _today,
            defaultFormat: widget.repository.defaultFormat,
          );
    final progress = YearProgress.forDate(
      _today,
      format: widget.repository.yearFormat,
    );
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
          sliver: SliverList.list(
            children: [
              _MobileHeader(
                repository: widget.repository,
                today: _today,
                onAdd: _addEvent,
                onFormat: _chooseDefaultFormat,
              ),
              const SizedBox(height: 20),
              if (pinned == null) ...[
                if (widget.repository.annualProgressVisible)
                  DayCard.annual(
                    progress: progress,
                    onTap: () => _openDetail(null),
                    background: widget.repository.homeBackground,
                  ),
              ] else ...[
                DayCard.event(
                  event: pinned,
                  occurrence: pinnedOccurrence!,
                  onTap: () => _openDetail(pinned.id),
                  background: widget.repository.cardBackground(
                    pinned.id,
                    widget.repository.homeBackground,
                  ),
                ),
              ],
              _DateList(
                repository: widget.repository,
                today: _today,
                onSelect: _openDetail,
              ),
              if (widget.repository.events.isEmpty) ...[
                const SectionHeading(title: '从今天开始'),
                EmptyEvents(onAdd: _addEvent),
              ],
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 13,
                    color: palette.faintInk,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '仅保存在本机',
                    style: TextStyle(color: palette.faintInk, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openDetail(String? id) async {
    await Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: _detailRouteName),
        builder: (context) => ValueListenableBuilder<DateTime>(
          valueListenable: _day,
          builder: (context, today, _) => DayDetailPage(
            repository: widget.repository,
            eventId: id,
            today: today,
            onCompact: _compactAction(id),
          ),
        ),
      ),
      (route) => route.settings.name != _detailRouteName,
    );
  }

  Future<void> _addEvent() async {
    final wasEmpty = widget.repository.events.isEmpty;
    final event = await showEventEditor(
      context,
      today: _today,
      defaultFormat: widget.repository.defaultFormat,
      background: widget.repository.detailBackground,
      persist: (day) => widget.repository.saveEvent(day, pinIfFirst: true),
    );
    if (event == null) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _selectedEventId = event.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(wasEmpty ? '已添加，并放到首页主卡' : '已保存“${event.title}”')),
    );
  }
}

class _CompactDays extends StatefulWidget {
  const _CompactDays({
    required this.repository,
    required this.day,
    required this.eventId,
  });

  final EventRepository repository;
  final ValueListenable<DateTime> day;
  final String? eventId;

  @override
  State<_CompactDays> createState() => _CompactDaysState();
}

class _CompactDaysState extends State<_CompactDays> {
  bool _agenda = false;
  Set<String>? _selectedIds;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadSelection();
  }

  Future<void> _loadSelection() async {
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final ids = await readCompactAgendaSelection();
      if (mounted) setState(() => _selectedIds = ids);
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _editSelection() async {
    final ids = await showDialog<Set<String>>(
      context: context,
      builder: (context) => CompactAgendaEditor(
        repository: widget.repository,
        today: widget.day.value,
        selectedIds: _selectedIds!,
      ),
    );
    if (ids != null && mounted) setState(() => _selectedIds = ids);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackdrop(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 4,
              runSpacing: 2,
              children: [
                TextButton.icon(
                  icon: Icon(
                    _agenda ? Icons.crop_portrait : Icons.view_list_outlined,
                    size: 16,
                  ),
                  label: Text(_agenda ? '查看单日' : '查看清单'),
                  onPressed: () => setState(() => _agenda = !_agenda),
                ),
                if (_agenda)
                  TextButton.icon(
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('编辑清单'),
                    onPressed: _selectedIds == null ? null : _editSelection,
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.open_in_full_rounded, size: 16),
                  label: const Text('返回主窗口'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            ListenableBuilder(
              listenable: Listenable.merge([widget.repository, widget.day]),
              builder: (context, _) {
                final today = widget.day.value;
                final background = widget.repository.widgetBackground;
                if (_agenda) {
                  if (_loadFailed) {
                    return TextButton(
                      onPressed: _loadSelection,
                      child: const Text('读取失败，重新加载小窗清单'),
                    );
                  }
                  if (_selectedIds == null) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return AgendaCard(
                    events: widget.repository.events,
                    selectedIds: _selectedIds!,
                    rowLimit: null,
                    today: today,
                    defaultFormat: widget.repository.defaultFormat,
                    emptyHint: '返回主窗口后，点「添加」。',
                    background: background,
                  );
                }
                final event = widget.repository.eventById(widget.eventId);
                return event == null
                    ? DayCard.annual(
                        progress: YearProgress.forDate(
                          today,
                          format: widget.repository.yearFormat,
                        ),
                        compact: true,
                        background: background,
                      )
                    : DayCard.event(
                        event: event,
                        occurrence: resolveEvent(
                          event,
                          today,
                          defaultFormat: widget.repository.defaultFormat,
                        ),
                        compact: true,
                        background: background,
                      );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.repository,
    required this.today,
    required this.onAdd,
    required this.onFormat,
  });

  final EventRepository repository;
  final DateTime today;
  final VoidCallback onAdd;
  final VoidCallback onFormat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: palette.accent, width: 2.2),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              '圈个日子',
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _HeaderDate(date: today),
              ),
            ),
            _HeaderTools(
              repository: repository,
              today: today,
              onFormat: onFormat,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                '我的日子',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            FilledButton.icon(
              key: const Key('add-event'),
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('添加'),
            ),
          ],
        ),
      ],
    );
  }
}

class _HeaderDate extends StatelessWidget {
  const _HeaderDate({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fullLabel = formatChineseDate(date, includeWeekday: true);
    return Semantics(
      label: fullLabel,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = constraints.maxWidth < 72
              ? '${date.month}/${date.day}'
              : constraints.maxWidth < 146
              ? formatChineseDate(date)
              : fullLabel;
          return Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: palette.faintInk,
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeaderTools extends StatelessWidget {
  const _HeaderTools({
    required this.repository,
    required this.today,
    required this.onFormat,
  });

  final EventRepository repository;
  final DateTime today;
  final VoidCallback onFormat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.sheet.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.rule.withValues(alpha: 0.72)),
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.16),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PageBackgroundButton(
            repository: repository,
            target: BackgroundTarget.home,
            today: today,
          ),
          Container(
            width: 1,
            height: 20,
            color: palette.rule.withValues(alpha: 0.72),
          ),
          _FormatButton(onPressed: onFormat),
        ],
      ),
    );
  }
}

class _FormatButton extends StatelessWidget {
  const _FormatButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '默认倒计时格式',
    onPressed: onPressed,
    icon: const Icon(Icons.tune_rounded, size: 20),
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.repository,
    required this.today,
    required this.selectedEventId,
    required this.onSelect,
    required this.onAdd,
    required this.onFormat,
  });

  final EventRepository repository;
  final DateTime today;
  final String? selectedEventId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;
  final VoidCallback onFormat;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final pinned = repository.pinnedEvent;
    final pinnedOccurrence = pinned == null
        ? null
        : resolveEvent(pinned, today, defaultFormat: repository.defaultFormat);
    final progress = YearProgress.forDate(today, format: repository.yearFormat);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.accent, width: 2.5),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '圈个日子',
                style: TextStyle(
                  color: palette.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
              Expanded(
                child: Text(
                  '${today.year}.${twoDigits(today.month)}.${twoDigits(today.day)}',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: palette.faintInk,
                    fontSize: 11,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              _HeaderTools(
                repository: repository,
                today: today,
                onFormat: onFormat,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  '我的日子',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
              ),
              IconButton.filled(
                key: const Key('add-event'),
                onPressed: onAdd,
                tooltip: '添加日子',
                icon: const Icon(
                  Icons.add_rounded,
                  size: 20,
                  semanticLabel: '添加日子',
                ),
                style: IconButton.styleFrom(
                  backgroundColor: palette.ink,
                  foregroundColor: palette.paper,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (pinned == null && repository.annualProgressVisible) ...[
            DayCard.annual(
              progress: progress,
              compact: true,
              onTap: () => onSelect(null),
              background: repository.homeBackground,
            ),
          ] else if (pinned != null) ...[
            DayCard.event(
              event: pinned,
              occurrence: pinnedOccurrence!,
              compact: true,
              onTap: () => onSelect(pinned.id),
              background: repository.cardBackground(
                pinned.id,
                repository.homeBackground,
              ),
            ),
          ],
          _DateList(
            repository: repository,
            today: today,
            onSelect: onSelect,
            highlight: true,
            selectedId: selectedEventId,
          ),
          if (repository.events.isEmpty) ...[
            const SectionHeading(title: '从今天开始', topPadding: 24),
            EmptyEvents(onAdd: onAdd),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 12,
                color: palette.faintInk,
              ),
              const SizedBox(width: 5),
              Text(
                '仅保存在本机',
                style: TextStyle(color: palette.faintInk, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DateList extends StatelessWidget {
  const _DateList({
    required this.repository,
    required this.today,
    required this.onSelect,
    this.highlight = false,
    this.selectedId,
  });

  final EventRepository repository;
  final DateTime today;
  final ValueChanged<String?> onSelect;
  final bool highlight;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    final upcoming = <(int, Widget)>[];
    final past = <(int, Widget)>[];
    if (repository.pinnedId != null && repository.annualProgressVisible) {
      final year = YearProgress.forDate(today, format: repository.yearFormat);
      upcoming.add((
        year.daysLeft,
        AnnualTile(
          progress: year,
          selected: highlight && selectedId == null,
          onTap: () => onSelect(null),
        ),
      ));
    }
    for (final event in repository.events) {
      if (event.id == repository.pinnedId) continue;
      final occurrence = resolveEvent(
        event,
        today,
        defaultFormat: repository.defaultFormat,
      );
      (occurrence.isPast ? past : upcoming).add((
        occurrence.dayDelta,
        EventTile(
          event: event,
          occurrence: occurrence,
          selected: highlight && selectedId == event.id,
          onTap: () => onSelect(event.id),
        ),
      ));
    }
    upcoming.sort((first, second) => first.$1.compareTo(second.$1));
    past.sort((first, second) => second.$1.compareTo(first.$1));
    return Column(
      children: [
        if (upcoming.isNotEmpty) const SectionHeading(title: '接下来的日子'),
        for (final item in upcoming) item.$2,
        if (past.isNotEmpty) const SectionHeading(title: '已经过去'),
        for (final item in past) item.$2,
      ],
    );
  }
}
