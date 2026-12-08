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
import '../widgets/segmented_control.dart';
import 'event_date_picker.dart';
import 'lunar_date_picker.dart';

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
      _error = null;
    });
  }

  DateTime get _lunarAsSolar =>
      lunarToSolarDate(_lunarYear, _lunarMonth, _lunarDay, leap: _lunarLeap);

  void _setLunar(Lunar date) {
    _lunarYear = date.getYear();
    _lunarMonth = date.getMonth().abs();
    _lunarDay = date.getDay();
    _lunarLeap = date.getMonth() < 0;
  }

  void _changeCalendar(CalendarSystem value) {
    if (value == _calendar) return;
    setState(() {
      if (value == CalendarSystem.lunar) {
        final lunar = Lunar.fromDate(_solarDate);
        if (lunar.getYear() < 1900 || lunar.getYear() > 2200) {
          _error = '这一天超出了可选农历年份（1900–2200）。';
          return;
        }
        _setLunar(lunar);
      } else {
        final solar = _lunarAsSolar;
        if (solar.year < 1900 || solar.year > 2200) {
          _error = '这一天超出了可选公历年份（1900–2200）。';
          return;
        }
        _solarDate = solar;
      }
      _calendar = value;
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    if (_calendar == CalendarSystem.lunar) {
      final selected = await showDialog<Lunar>(
        context: context,
        builder: (_) => LunarDatePicker(
          initialDate: Lunar.fromDate(_lunarAsSolar),
          today: widget.today,
        ),
      );
      if (selected != null && mounted) {
        setState(() {
          _setLunar(selected);
          _error = null;
        });
      }
      return;
    }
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
    anniversaryKind:
        _type == DayEventType.anniversary &&
            widget.event?.repeatsAnnually != true
        ? AnniversaryKind.yearly
        : widget.event?.anniversaryKind ?? AnniversaryKind.milestone,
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
      calendar: _calendar,
      onCalendarChanged: _changeCalendar,
      dateLabel: _calendar == CalendarSystem.solar
          ? formatChineseDate(_solarDate)
          : '$_lunarYear 年 ${lunarMonthName(_lunarMonth, leap: _lunarLeap)}${lunarDayName(_lunarDay)}',
      monthlyHint: _type != DayEventType.monthly
          ? null
          : _calendar == CalendarSystem.lunar
          ? (_lunarDay == 30 ? '小月按廿九，闰月也重复' : '闰月也重复')
          : (_solarDate.day > 28 ? '当月没有这一天时，按月末计算' : null),
      onPickDate: _pickDate,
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
    required this.calendar,
    required this.onCalendarChanged,
    required this.dateLabel,
    required this.monthlyHint,
    required this.onPickDate,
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
  final CalendarSystem calendar;
  final ValueChanged<CalendarSystem> onCalendarChanged;
  final String dateLabel;
  final String? monthlyHint;
  final VoidCallback onPickDate;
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
                    SegmentedControl<DayEventType>(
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
                    const SizedBox(height: 20),
                    _FieldLabel(
                      label: '名字',
                      hint: switch (type) {
                        DayEventType.dueDate => '例如：小满的到来',
                        DayEventType.countdown => '例如：冬日旅行',
                        DayEventType.monthly => '例如：发薪日',
                        DayEventType.anniversary => '例如：结婚纪念日',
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
                    const SizedBox(height: 20),
                    _FieldLabel(
                      label: switch (type) {
                        DayEventType.anniversary ||
                        DayEventType.monthly => '起始日期',
                        DayEventType.dueDate => '预产日期',
                        DayEventType.countdown => '目标日期',
                      },
                      hint: monthlyHint,
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Expanded(
                          child: _EditorFieldButton(
                            key: const Key('event-date'),
                            label: dateLabel,
                            semanticLabel:
                                '选择${calendar == CalendarSystem.solar ? '公历' : '农历'}日期，当前 $dateLabel',
                            icon: Icons.calendar_today_outlined,
                            onTap: onPickDate,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width:
                              (MediaQuery.textScalerOf(context).scale(26) * 2 +
                                      36)
                                  .clamp(100, 144),
                          child: SegmentedControl<CalendarSystem>(
                            value: calendar,
                            options: const {
                              CalendarSystem.solar: '公历',
                              CalendarSystem.lunar: '农历',
                            },
                            onChanged: onCalendarChanged,
                          ),
                        ),
                      ],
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
