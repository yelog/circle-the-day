import 'package:material_ui/material_ui.dart';

import '../../domain/date_math.dart';

enum _Step { day, year, month, input }

class EventDatePicker extends StatefulWidget {
  const EventDatePicker({
    super.key,
    required this.initialDate,
    required this.today,
    required this.title,
  });

  final DateTime initialDate;
  final DateTime today;
  final String title;

  @override
  State<EventDatePicker> createState() => _EventDatePickerState();
}

class _EventDatePickerState extends State<EventDatePicker> {
  static final _first = DateTime(1900);
  static final _last = DateTime(2200, 12, 31);
  final _form = GlobalKey<FormState>();
  late DateTime _selected = widget.initialDate;
  late DateTime _visible = DateTime(_selected.year, _selected.month);
  late final _pages = PageController(initialPage: _pageOf(_visible));
  _Step _step = _Step.day;

  int _pageOf(DateTime date) => (date.year - _first.year) * 12 + date.month - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _showDays(DateTime month) {
    setState(() {
      _visible = month;
      _step = _Step.day;
    });
    _pages.jumpToPage(_pageOf(month));
  }

  void _toggleInput() {
    if (_step != _Step.input) {
      setState(() => _step = _Step.input);
      return;
    }
    if (_form.currentState!.validate()) {
      _form.currentState!.save();
    }
    _showDays(DateTime(_selected.year, _selected.month));
  }

  void _confirm() {
    if (_step == _Step.input) {
      if (!_form.currentState!.validate()) return;
      _form.currentState!.save();
    }
    Navigator.pop(context, _selected);
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final page = _pageOf(_visible);
    final input = _step == _Step.input;
    final showDays = _step == _Step.day;
    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      title: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title),
                if (!input)
                  Text(
                    formatChineseDate(_selected),
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: input ? '切换到日历' : '输入日期',
            icon: Icon(
              input ? Icons.calendar_today_outlined : Icons.edit_outlined,
            ),
            onPressed: _toggleInput,
          ),
        ],
      ),
      content: SizedBox(
        width: 336,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!input)
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => setState(() {
                          _step = _step == _Step.year
                              ? _Step.month
                              : _Step.year;
                        }),
                        label: Text(
                          showDays
                              ? localizations.formatMonthYear(_visible)
                              : _step == _Step.year
                              ? '选择年份'
                              : '${_visible.year} 年 · 选择月份',
                        ),
                        icon: const Icon(Icons.arrow_drop_down),
                        iconAlignment: IconAlignment.end,
                      ),
                    ),
                  ),
                  if (showDays) ...[
                    IconButton(
                      tooltip: localizations.previousMonthTooltip,
                      onPressed: page == 0
                          ? null
                          : () => _pages.jumpToPage(page - 1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: localizations.nextMonthTooltip,
                      onPressed: page == _pageOf(_last)
                          ? null
                          : () => _pages.jumpToPage(page + 1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ],
              ),
            if (input)
              Form(
                key: _form,
                child: InputDatePickerFormField(
                  initialDate: _selected,
                  firstDate: _first,
                  lastDate: _last,
                  autofocus: true,
                  onDateSaved: (value) => _selected = value,
                  onDateSubmitted: (value) => Navigator.pop(context, value),
                ),
              ),
            Offstage(
              offstage: input,
              child: SizedBox(
                height: 308,
                child: Stack(
                  children: [
                    Offstage(
                      offstage: !showDays,
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _pageOf(_last) + 1,
                        onPageChanged: (index) => setState(() {
                          _visible = DateTime(_first.year, index + 1);
                        }),
                        itemBuilder: (context, index) => _DayGrid(
                          month: DateTime(_first.year, index + 1),
                          today: widget.today,
                          selected: _selected,
                          onChanged: (value) =>
                              setState(() => _selected = value),
                        ),
                      ),
                    ),
                    if (_step == _Step.year)
                      YearPicker(
                        currentDate: widget.today,
                        firstDate: _first,
                        lastDate: _last,
                        selectedDate: _visible,
                        onChanged: (value) => setState(() {
                          _visible = DateTime(value.year, _visible.month);
                          _step = _Step.month;
                        }),
                      ),
                    if (_step == _Step.month)
                      GridView.count(
                        crossAxisCount: 3,
                        mainAxisSpacing: 4,
                        mainAxisExtent: 56,
                        children: [
                          for (var month = 1; month <= 12; month++)
                            TextButton(
                              style: month == _visible.month
                                  ? TextButton.styleFrom(
                                      backgroundColor:
                                          theme.colorScheme.secondaryContainer,
                                    )
                                  : null,
                              onPressed: () {
                                _selected = clampToMonth(
                                  _visible.year,
                                  month,
                                  _selected.day,
                                );
                                _showDays(DateTime(_visible.year, month));
                              },
                              child: Text('$month 月'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: showDays || input ? _confirm : null,
          child: const Text('确定'),
        ),
      ],
    );
  }
}

class _DayGrid extends StatelessWidget {
  const _DayGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.onChanged,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final offset = DateUtils.firstDayOffset(
      month.year,
      month.month,
      localizations,
    );
    return GridView.count(
      crossAxisCount: 7,
      mainAxisExtent: 44,
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        for (var index = 0; index < 7; index++)
          Center(
            child: Text(
              localizations.narrowWeekdays[(localizations.firstDayOfWeekIndex +
                      index) %
                  7],
            ),
          ),
        for (var index = 0; index < offset; index++) const SizedBox.shrink(),
        for (var day = 1; day <= daysInMonth(month.year, month.month); day++)
          Builder(
            builder: (context) {
              final date = DateTime(month.year, month.month, day);
              final active = isSameDate(date, selected);
              final isToday = isSameDate(date, today);
              return Semantics(
                selected: active,
                label:
                    '${localizations.formatFullDate(date)}${isToday ? '，今天' : ''}',
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: active
                        ? colors.onPrimary
                        : colors.onSurface,
                    backgroundColor: active ? colors.primary : null,
                    shape: CircleBorder(
                      side: isToday
                          ? BorderSide(color: colors.primary)
                          : BorderSide.none,
                    ),
                  ),
                  onPressed: () => onChanged(date),
                  child: ExcludeSemantics(child: Text('$day')),
                ),
              );
            },
          ),
      ],
    );
  }
}
