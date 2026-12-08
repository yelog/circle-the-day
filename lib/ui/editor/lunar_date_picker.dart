import 'package:lunar/lunar.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/date_math.dart';
import '../../domain/lunar_dates.dart';

enum _Step { day, year, month }

class LunarDatePicker extends StatefulWidget {
  const LunarDatePicker({
    super.key,
    required this.initialDate,
    required this.today,
  });

  final Lunar initialDate;
  final DateTime today;

  @override
  State<LunarDatePicker> createState() => _LunarDatePickerState();
}

class _LunarDatePickerState extends State<LunarDatePicker> {
  static const _firstYear = 1900;
  static const _lastYear = 2200;

  late int _year;
  late int _month;
  late bool _leap;
  late int _day;
  late final Lunar _today;
  _Step _step = _Step.day;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate;
    _year = initial.getYear().clamp(_firstYear, _lastYear);
    _month = initial.getMonth().abs();
    _leap = initial.getMonth() < 0;
    _normalizeMonth();
    _day = initial.getDay();
    _clampDay();
    _today = Lunar.fromDate(widget.today);
  }

  int get _signedMonth => _leap ? -_month : _month;

  LunarMonth? get _currentMonth => LunarMonth.fromYm(_year, _signedMonth);

  Lunar get _selectedLunar => Lunar.fromYmd(_year, _signedMonth, _day);

  DateTime get _selectedSolar =>
      lunarToSolarDate(_year, _month, _day, leap: _leap);

  int get _dayCount => _currentMonth?.getDayCount() ?? 0;

  void _normalizeMonth() {
    if (_month < 1 || _month > 12) _month = 1;
    if (_leap && LunarMonth.fromYm(_year, -_month) == null) _leap = false;
    if (_currentMonth == null) {
      _leap = false;
      if (LunarMonth.fromYm(_year, _month) == null) _month = 1;
    }
  }

  void _clampDay() {
    final count = _dayCount;
    if (count <= 0) return;
    if (_day < 1) _day = 1;
    if (_day > count) _day = count;
  }

  bool _isToday(int day) =>
      _today.getYear() == _year &&
      _today.getMonth() == _signedMonth &&
      _today.getDay() == day;

  void _toggleYear() {
    setState(() {
      _step = _step == _Step.year ? _Step.month : _Step.year;
    });
  }

  void _selectYear(int year) {
    setState(() {
      _year = year.clamp(_firstYear, _lastYear);
      _normalizeMonth();
      _clampDay();
      _step = _Step.month;
    });
  }

  void _selectMonth(LunarMonth month) {
    setState(() {
      _year = month.getYear();
      _month = month.getMonth().abs();
      _leap = month.isLeap();
      _clampDay();
      _step = _Step.day;
    });
  }

  void _moveMonth(int delta) {
    final target = _currentMonth?.next(delta);
    if (target == null ||
        target.getYear() < _firstYear ||
        target.getYear() > _lastYear) {
      return;
    }
    _selectMonth(target);
  }

  bool _canMoveMonth(int delta) {
    final target = _currentMonth?.next(delta);
    return target != null &&
        target.getYear() >= _firstYear &&
        target.getYear() <= _lastYear;
  }

  void _goToday() {
    setState(() {
      _year = _today.getYear().clamp(_firstYear, _lastYear);
      _month = _today.getMonth().abs();
      _leap = _today.getMonth() < 0;
      _normalizeMonth();
      _day = _today.getDay();
      _clampDay();
      _step = _Step.day;
    });
  }

  void _confirm() {
    Navigator.pop<Lunar>(context, _selectedLunar);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final showDays = _step == _Step.day;
    final months = LunarYear.fromYear(_year).getMonthsInYear();
    final firstSolar = lunarToSolarDate(_year, _month, 1, leap: _leap);
    final firstWeekday = localizations.firstDayOfWeekIndex;
    final leadingDays = (firstSolar.weekday - firstWeekday) % 7;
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
                const Text('选择农历日期'),
                Text(
                  '$_year 年 · ${lunarDateLabel(month: _month, day: _day, leap: _leap)}',
                  style: theme.textTheme.bodyMedium,
                ),
                Text(
                  '公历 ${formatChineseDate(_selectedSolar)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '回到今天',
            onPressed: _goToday,
            icon: const Icon(Icons.today_outlined),
          ),
        ],
      ),
      content: SizedBox(
        width: 336,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: _toggleYear,
                      label: Text(
                        _step == _Step.year
                            ? '选择年份'
                            : _step == _Step.month
                            ? '$_year 年 · 选择月份'
                            : '$_year 年 · ${lunarMonthName(_month, leap: _leap)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      icon: const Icon(Icons.arrow_drop_down),
                      iconAlignment: IconAlignment.end,
                    ),
                  ),
                ),
                if (showDays) ...[
                  IconButton(
                    tooltip: '上一个月',
                    onPressed: _canMoveMonth(-1) ? () => _moveMonth(-1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  IconButton(
                    tooltip: '下一个月',
                    onPressed: _canMoveMonth(1) ? () => _moveMonth(1) : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ],
            ),
            if (_step == _Step.year)
              SizedBox(
                height: 308,
                child: YearPicker(
                  currentDate: DateTime(_today.getYear()),
                  firstDate: DateTime(_firstYear),
                  lastDate: DateTime(_lastYear, 12, 31),
                  selectedDate: DateTime(_year),
                  onChanged: (value) => _selectYear(value.year),
                ),
              ),
            if (_step == _Step.month)
              SizedBox(
                height: _monthGridHeight(months.length),
                child: GridView.count(
                  crossAxisCount: 3,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  mainAxisExtent: 52,
                  children: [
                    for (final month in months)
                      Builder(
                        builder: (context) {
                          final selected = month.getMonth() == _signedMonth;
                          final leap = month.isLeap();
                          return Semantics(
                            selected: selected,
                            label: lunarMonthName(
                              month.getMonth().abs(),
                              leap: leap,
                            ),
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                backgroundColor: selected
                                    ? theme.colorScheme.secondaryContainer
                                    : null,
                                foregroundColor: leap && !selected
                                    ? theme.colorScheme.tertiary
                                    : null,
                              ),
                              onPressed: () => _selectMonth(month),
                              child: ExcludeSemantics(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    lunarMonthName(
                                      month.getMonth().abs(),
                                      leap: leap,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            if (showDays)
              SizedBox(
                height: _dayGridHeight(7 + leadingDays + _dayCount),
                child: GridView.count(
                  crossAxisCount: 7,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 2,
                  mainAxisExtent: 48,
                  children: [
                    for (var index = 0; index < 7; index++)
                      Center(
                        child: Text(
                          localizations.narrowWeekdays[(firstWeekday + index) %
                              7],
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    for (var index = 0; index < leadingDays; index++)
                      const SizedBox.shrink(),
                    for (var day = 1; day <= _dayCount; day++)
                      Builder(
                        builder: (context) {
                          final active = day == _day;
                          final today = _isToday(day);
                          final solar = DateTime(
                            firstSolar.year,
                            firstSolar.month,
                            firstSolar.day + day - 1,
                          );
                          return Semantics(
                            selected: active,
                            label:
                                '${lunarDateLabel(month: _month, day: day, leap: _leap)}，公历 ${formatChineseDate(solar)}${today ? '，今天' : ''}',
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(36, 36),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                foregroundColor: active
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onSurface,
                                backgroundColor: active
                                    ? theme.colorScheme.primary
                                    : null,
                                shape: CircleBorder(
                                  side: today
                                      ? BorderSide(
                                          color: theme.colorScheme.primary,
                                        )
                                      : BorderSide.none,
                                ),
                              ),
                              onPressed: () => setState(() => _day = day),
                              child: ExcludeSemantics(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(lunarDayName(day)),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop<Lunar>(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: showDays ? _confirm : null,
          child: const Text('确定'),
        ),
      ],
    );
  }

  double _monthGridHeight(int count) {
    final rows = (count + 2) ~/ 3;
    return rows * 52 + (rows - 1) * 4;
  }

  double _dayGridHeight(int count) {
    final rows = (count + 6) ~/ 7;
    return rows * 48 + (rows - 1) * 2;
  }
}
