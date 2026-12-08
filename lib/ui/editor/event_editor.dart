import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lunar/lunar.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/countdown_format.dart';
import '../../domain/date_math.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/lunar_dates.dart';
import '../../domain/widget_background.dart';
import '../app_theme.dart';
import '../widgets/countdown_format_picker.dart';
import '../widgets/day_card.dart';
import '../widgets/paper_backdrop.dart';
import 'event_date_picker.dart';

Future<DayEvent?> showEventEditor(
  BuildContext context, {
  required DateTime today,
  required Future<void> Function(DayEvent) persist,
  DayEvent? event,
  CountdownFormat? defaultFormat,
  WidgetBackground background = WidgetBackground.paper,
}) async {
  final size = MediaQuery.sizeOf(context);
  final wide = size.width >= 760;
  if (!wide) {
    return Navigator.of(context).push<DayEvent>(
      MaterialPageRoute(
        builder: (context) => EventEditorPage(
          today: today,
          event: event,
          persist: persist,
          defaultFormat: defaultFormat,
          background: background,
        ),
      ),
    );
  }
  return showDialog<DayEvent>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 790),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Material(
            color: AppPalette.of(context).paper,
            child: EventEditorPage(
              today: today,
              event: event,
              embedded: true,
              persist: persist,
              defaultFormat: defaultFormat,
              background: background,
            ),
          ),
        ),
      ),
    ),
  );
}

class EventEditorPage extends StatefulWidget {
  const EventEditorPage({
    super.key,
    required this.today,
    required this.persist,
    this.event,
    this.defaultFormat,
    this.embedded = false,
    this.background = WidgetBackground.paper,
  });

  final DateTime today;
  final Future<void> Function(DayEvent) persist;
  final DayEvent? event;
  final CountdownFormat? defaultFormat;
  final bool embedded;
  final WidgetBackground background;

  @override
  State<EventEditorPage> createState() => _EventEditorPageState();
}

class _EventEditorPageState extends State<EventEditorPage> {
  late final TextEditingController _titleController;
  late DayEventType _type;
  late AnniversaryKind _anniversaryKind;
  late CalendarSystem _calendar;
  late DateTime _solarDate;
  late int _lunarYear;
  late int _lunarMonth;
  late int _lunarDay;
  late bool _lunarLeap;
  CountdownFormat? _format;
  String? _error;
  bool _saving = false;
  late final String _id = widget.event?.id ?? _newId();
  late final DateTime _createdAt = widget.event?.createdAt ?? DateTime.now();

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final todayLunar = Lunar.fromDate(widget.today);
    _type = event?.type ?? DayEventType.countdown;
    _anniversaryKind = event?.anniversaryKind ?? AnniversaryKind.milestone;
    _calendar = event?.calendar ?? CalendarSystem.solar;
    _format = event?.format;
    _solarDate = event?.date ?? dateOnly(widget.today);
    _lunarYear = event?.lunarYear ?? todayLunar.getYear();
    _lunarMonth = event?.lunarMonth ?? todayLunar.getMonth().abs();
    _lunarDay = event?.lunarDay ?? todayLunar.getDay();
    _lunarLeap = event?.isLunar == true
        ? event!.lunarLeap
        : todayLunar.getMonth() < 0;
    _titleController = TextEditingController(text: event?.title ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _setType(DayEventType type) {
    setState(() {
      _type =
          type == DayEventType.countdown &&
              widget.event?.type == DayEventType.dueDate
          ? DayEventType.dueDate
          : type;
      if (type != DayEventType.anniversary) {
        _calendar = CalendarSystem.solar;
      }
      _error = null;
    });
  }

  Future<void> _pickSolarDate() async {
    final selected = await showDialog<DateTime>(
      context: context,
      builder: (context) => EventDatePicker(
        initialDate: _solarDate,
        today: widget.today,
        title: _type == DayEventType.dueDate ? '选择预产日期' : '选择日期',
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _solarDate = dateOnly(selected);
        _error = null;
      });
    }
  }

  DayEvent _draft() => DayEvent(
    id: _id,
    title: _titleController.text.trim(),
    type: _type,
    createdAt: _createdAt,
    date: _calendar == CalendarSystem.solar ? _solarDate : null,
    calendar: _calendar,
    anniversaryKind: _anniversaryKind,
    lunarYear: _calendar == CalendarSystem.lunar ? _lunarYear : null,
    lunarMonth: _calendar == CalendarSystem.lunar ? _lunarMonth : null,
    lunarDay: _calendar == CalendarSystem.lunar ? _lunarDay : null,
    lunarLeap: _calendar == CalendarSystem.lunar && _lunarLeap,
    format: _format,
  );

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${math.Random().nextInt(999).toString().padLeft(3, '0')}';

  String? _validate() {
    if (_titleController.text.trim().isEmpty) {
      return '给这个日子起一个名字。';
    }
    if (_calendar == CalendarSystem.lunar) {
      final leap = leapMonthOf(_lunarYear);
      final useLeap = _lunarLeap && leap == _lunarMonth;
      final days = lunarMonthDayCount(_lunarYear, _lunarMonth, leap: useLeap);
      if (days == 0) {
        return '这个农历月份不存在，请重新选择。';
      }
      if (_lunarDay > days) {
        return '这个农历月只有 $days 天，请把日期改小。';
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _error = _validate();
      _saving = _error == null;
    });
    if (_error != null) {
      HapticFeedback.mediumImpact();
      return;
    }
    final saved = _draft();
    try {
      await widget.persist(saved);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '保存失败，填写的内容已保留。请重试。';
        });
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft();
    final occurrence = resolveEvent(
      draft,
      widget.today,
      defaultFormat: widget.defaultFormat,
    );
    final content = _EditorContent(
      embedded: widget.embedded,
      editing: _isEditing,
      titleController: _titleController,
      onTitleChanged: (_) => setState(() => _error = null),
      type: _type,
      onTypeChanged: _setType,
      anniversaryKind: _anniversaryKind,
      onAnniversaryKindChanged: (value) {
        setState(() => _anniversaryKind = value);
      },
      calendar: _calendar,
      onCalendarChanged: (value) {
        setState(() {
          _calendar = value;
          _error = null;
        });
      },
      solarDate: _solarDate,
      onPickSolarDate: _pickSolarDate,
      lunarYear: _lunarYear,
      lunarMonth: _lunarMonth,
      lunarDay: _lunarDay,
      lunarLeap: _lunarLeap,
      onLunarYearChanged: (value) {
        setState(() {
          _lunarYear = value;
          final leap = leapMonthOf(value);
          if (_lunarLeap && leap != _lunarMonth) {
            _lunarLeap = false;
          }
          _clampLunarDay();
          _error = null;
        });
      },
      onLunarMonthChanged: (value) {
        setState(() {
          _lunarMonth = value;
          if (leapMonthOf(_lunarYear) != value) {
            _lunarLeap = false;
          }
          final days = lunarMonthDayCount(_lunarYear, value, leap: _lunarLeap);
          if (days > 0 && _lunarDay > days) {
            _lunarDay = days;
          }
          _error = null;
        });
      },
      onLunarDayChanged: (value) {
        setState(() {
          _lunarDay = value;
          _error = null;
        });
      },
      onLunarLeapChanged: (value) {
        setState(() {
          _lunarLeap = value;
          _clampLunarDay();
          _error = null;
        });
      },
      formatLabel:
          _format?.label ??
          '跟随默认 · ${widget.defaultFormat?.label ?? automaticFormatLabel}',
      onChooseFormat: () async {
        final choice = await showCountdownFormatPicker(
          context,
          title: '这个日子的格式',
          selected: _format,
          defaultFormat: widget.defaultFormat,
          today: widget.today,
          target: occurrence.targetDate,
          dueDate: _type == DayEventType.dueDate,
        );
        if (choice != null && mounted) setState(() => _format = choice.format);
      },
      preview: DayCard.event(
        event: draft,
        occurrence: occurrence,
        compact: true,
        background: widget.background,
      ),
      error: _error,
      saving: _saving,
      onCancel: () => Navigator.of(context).pop(),
      onSave: _save,
    );
    if (widget.embedded) {
      return PopScope(
        canPop: !_saving,
        child: AbsorbPointer(absorbing: _saving, child: content),
      );
    }
    return Scaffold(
      body: PopScope(
        canPop: !_saving,
        child: PaperBackdrop(
          child: SafeArea(
            child: AbsorbPointer(absorbing: _saving, child: content),
          ),
        ),
      ),
    );
  }

  void _clampLunarDay() {
    final count = lunarMonthDayCount(_lunarYear, _lunarMonth, leap: _lunarLeap);
    if (count > 0 && _lunarDay > count) _lunarDay = count;
  }
}

class _EditorContent extends StatelessWidget {
  const _EditorContent({
    required this.embedded,
    required this.editing,
    required this.titleController,
    required this.onTitleChanged,
    required this.saving,
    required this.type,
    required this.onTypeChanged,
    required this.anniversaryKind,
    required this.onAnniversaryKindChanged,
    required this.calendar,
    required this.onCalendarChanged,
    required this.solarDate,
    required this.onPickSolarDate,
    required this.lunarYear,
    required this.lunarMonth,
    required this.lunarDay,
    required this.lunarLeap,
    required this.onLunarYearChanged,
    required this.onLunarMonthChanged,
    required this.onLunarDayChanged,
    required this.onLunarLeapChanged,
    required this.formatLabel,
    required this.onChooseFormat,
    required this.preview,
    required this.error,
    required this.onCancel,
    required this.onSave,
  });

  final bool embedded;
  final bool editing;
  final TextEditingController titleController;
  final ValueChanged<String> onTitleChanged;
  final bool saving;
  final DayEventType type;
  final ValueChanged<DayEventType> onTypeChanged;
  final AnniversaryKind anniversaryKind;
  final ValueChanged<AnniversaryKind> onAnniversaryKindChanged;
  final CalendarSystem calendar;
  final ValueChanged<CalendarSystem> onCalendarChanged;
  final DateTime solarDate;
  final VoidCallback onPickSolarDate;
  final int lunarYear;
  final int lunarMonth;
  final int lunarDay;
  final bool lunarLeap;
  final ValueChanged<int> onLunarYearChanged;
  final ValueChanged<int> onLunarMonthChanged;
  final ValueChanged<int> onLunarDayChanged;
  final ValueChanged<bool> onLunarLeapChanged;
  final String formatLabel;
  final VoidCallback onChooseFormat;
  final Widget preview;
  final String? error;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(embedded ? 26 : 20, 18, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      editing ? '编辑日子' : '添加日子',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onCancel, child: const Text('取消')),
            ],
          ),
        ),
        Divider(height: 1, color: palette.rule),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              embedded ? 26 : 20,
              18,
              embedded ? 26 : 20,
              26,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SegmentedControl<DayEventType>(
                      label: '重复',
                      value: type == DayEventType.dueDate
                          ? DayEventType.countdown
                          : type,
                      options: const {
                        DayEventType.countdown: '不重复',
                        DayEventType.monthly: '按月重复',
                        DayEventType.anniversary: '按年重复',
                      },
                      onChanged: onTypeChanged,
                    ),
                    if (type == DayEventType.anniversary) ...[
                      const SizedBox(height: 16),
                      _SegmentedControl<AnniversaryKind>(
                        label: '每年的这一天是',
                        value: anniversaryKind,
                        options: const {
                          AnniversaryKind.milestone: '纪念日',
                          AnniversaryKind.birthday: '生日',
                        },
                        onChanged: onAnniversaryKindChanged,
                      ),
                    ],
                    const SizedBox(height: 20),
                    _FieldLabel(
                      label: '名字',
                      hint: switch (type) {
                        DayEventType.dueDate => '例如：小满的到来',
                        DayEventType.countdown => '例如：冬日旅行',
                        DayEventType.monthly => '例如：发薪日',
                        DayEventType.anniversary =>
                          anniversaryKind == AnniversaryKind.birthday
                              ? '例如：妈妈生日'
                              : '例如：结婚纪念日',
                      },
                    ),
                    const SizedBox(height: 7),
                    TextField(
                      key: const Key('event-title'),
                      controller: titleController,
                      onChanged: onTitleChanged,
                      autofocus: false,
                      maxLength: 36,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: '给这个日子起个名字',
                      ),
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (type == DayEventType.anniversary) ...[
                      const SizedBox(height: 18),
                      _SegmentedControl<CalendarSystem>(
                        label: '按哪种历法记',
                        value: calendar,
                        options: const {
                          CalendarSystem.solar: '公历',
                          CalendarSystem.lunar: '农历',
                        },
                        onChanged: onCalendarChanged,
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (calendar == CalendarSystem.solar) ...[
                      _FieldLabel(
                        label: type == DayEventType.anniversary
                            ? (anniversaryKind == AnniversaryKind.birthday
                                  ? '出生日期'
                                  : '起始日期')
                            : type == DayEventType.dueDate
                            ? '预产日期'
                            : type == DayEventType.monthly
                            ? '起始日期'
                            : '目标日期',
                        hint: type == DayEventType.monthly && solarDate.day > 28
                            ? '当月没有这一天时，按月末计算'
                            : null,
                      ),
                      const SizedBox(height: 7),
                      _EditorFieldButton(
                        label: formatChineseDate(solarDate),
                        semanticLabel:
                            '选择日期，当前 ${formatChineseDate(solarDate)}',
                        icon: Icons.calendar_today_outlined,
                        onTap: onPickSolarDate,
                      ),
                    ] else
                      _LunarFields(
                        year: lunarYear,
                        month: lunarMonth,
                        day: lunarDay,
                        leap: lunarLeap,
                        onYearChanged: onLunarYearChanged,
                        onMonthChanged: onLunarMonthChanged,
                        onDayChanged: onLunarDayChanged,
                        onLeapChanged: onLunarLeapChanged,
                      ),
                    const SizedBox(height: 18),
                    const _FieldLabel(label: '倒计时格式'),
                    const SizedBox(height: 7),
                    _EditorFieldButton(
                      key: const Key('event-format'),
                      label: formatLabel,
                      semanticLabel: '倒计时格式，$formatLabel',
                      icon: Icons.tune_rounded,
                      onTap: onChooseFormat,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      '显示预览',
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 9),
                    preview,
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            embedded ? 26 : 20,
            12,
            embedded ? 26 : 20,
            16,
          ),
          decoration: BoxDecoration(
            color: palette.paper,
            border: Border(top: BorderSide(color: palette.rule)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      error!,
                      key: const Key('editor-error'),
                      style: TextStyle(color: palette.accent),
                    ),
                  ),
                ),
              FilledButton(
                key: const Key('save-event'),
                onPressed: saving ? null : onSave,
                child: Text(saving ? '保存中…' : (editing ? '保存修改' : '保存这个日子')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LunarFields extends StatelessWidget {
  const _LunarFields({
    required this.year,
    required this.month,
    required this.day,
    required this.leap,
    required this.onYearChanged,
    required this.onMonthChanged,
    required this.onDayChanged,
    required this.onLeapChanged,
  });

  final int year;
  final int month;
  final int day;
  final bool leap;
  final ValueChanged<int> onYearChanged;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onDayChanged;
  final ValueChanged<bool> onLeapChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final leapMonth = leapMonthOf(year);
    final canUseLeap = leapMonth == month;
    final days = lunarMonthDayCount(year, month, leap: canUseLeap && leap);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FieldLabel(label: '农历日期', hint: '按农历逐年重复'),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              flex: 4,
              child: DropdownButtonFormField<int>(
                key: const Key('lunar-year'),
                initialValue: year,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '年'),
                items: [
                  for (var value = 1900; value <= 2200; value++)
                    DropdownMenuItem(
                      value: value,
                      child: Text('$value 年', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onYearChanged(value);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: DropdownButtonFormField<int>(
                key: const Key('lunar-month'),
                initialValue: month,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '月'),
                items: [
                  for (var value = 1; value <= 12; value++)
                    DropdownMenuItem(
                      value: value,
                      child: Text(
                        lunarMonthName(value, leap: leap && leapMonth == value),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onMonthChanged(value);
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                key: const Key('lunar-day'),
                initialValue: day,
                isExpanded: true,
                decoration: const InputDecoration(labelText: '日'),
                items: [
                  for (var value = 1; value <= days; value++)
                    DropdownMenuItem(
                      value: value,
                      child: Text(
                        lunarDayName(value),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    onDayChanged(value);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            if (canUseLeap)
              Expanded(
                child: CheckboxListTile(
                  value: leap,
                  onChanged: (value) => onLeapChanged(value ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    '过闰$month月',
                    style: TextStyle(color: palette.ink, fontSize: 13),
                  ),
                ),
              )
            else
              Expanded(
                child: Text(
                  '$year 年的${lunarMonthName(month)}共 $days 天。',
                  style: TextStyle(
                    color: palette.faintInk,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ),
            if (days > 0 && day > days)
              Text(
                '本月只有 $days 天',
                style: TextStyle(color: palette.accent, fontSize: 11),
              ),
          ],
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.hint});

  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (hint != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hint!,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.faintInk, fontSize: 11),
            ),
          ),
        ],
      ],
    );
  }
}

class _EditorFieldButton extends StatelessWidget {
  const _EditorFieldButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: palette.sheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: palette.rule),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(icon, size: 18, color: palette.mutedInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: palette.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: palette.mutedInk,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentedControl<T> extends StatelessWidget {
  const _SegmentedControl({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: palette.mutedInk,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 7),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: palette.paperDeep,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            children: [
              for (final entry in options.entries)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: entry.key == value,
                    child: Material(
                      color: entry.key == value
                          ? palette.ink
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: () => onChanged(entry.key),
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 8,
                              ),
                              child: Text(
                                entry.value,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: entry.key == value
                                      ? palette.paper
                                      : palette.ink,
                                  fontSize: 13,
                                  height: 1.25,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
