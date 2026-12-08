import 'package:material_ui/material_ui.dart';

import '../../data/event_repository.dart';
import '../../domain/countdown_format.dart';
import '../../domain/date_math.dart';
import '../app_theme.dart';

const automaticFormatLabel = '按日子类型';

Future<void> changeStoredCountdownFormat(
  BuildContext context, {
  required EventRepository repository,
  required DateTime today,
  bool annual = false,
}) async {
  final choice = await showCountdownFormatPicker(
    context,
    title: annual ? '年度进度格式' : '默认倒计时格式',
    selected: annual ? repository.yearFormatOverride : repository.defaultFormat,
    defaultFormat: repository.defaultFormat,
    today: today,
    target: annual ? DateTime(today.year, 12, 31) : null,
    annual: annual,
  );
  if (choice == null) return;
  try {
    if (annual) {
      await repository.setYearFormat(choice.format);
    } else {
      await repository.setDefaultFormat(choice.format);
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('格式保存失败，请重试')));
    }
  }
}

Future<({CountdownFormat? format})?> showCountdownFormatPicker(
  BuildContext context, {
  required String title,
  required CountdownFormat? selected,
  required CountdownFormat? defaultFormat,
  required DateTime today,
  DateTime? target,
  bool dueDate = false,
  bool annual = false,
}) {
  final global = target == null;
  final start = global ? DateTime(2027, 3, 1) : today;
  final end = target ?? DateTime(2027, 4, 15);
  final delta = daysBetween(start, end);
  String example(CountdownFormat? format) {
    if (delta == 0 && !annual) return '今天';
    final value = countdownParts(
      start,
      end,
      format: format,
      dueDate: dueDate,
    ).compactValue;
    if (global) return '例如 $value';
    return '${delta < 0 ? '已过' : '还剩'} $value';
  }

  return showDialog<({CountdownFormat? format})>(
    context: context,
    builder: (context) {
      final palette = AppPalette.of(context);
      return Dialog(
        backgroundColor: palette.paper,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                if (global)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '跟随默认的日子会一起更新。',
                      style: TextStyle(color: palette.mutedInk),
                    ),
                  ),
                for (final option in <CountdownFormat?>[
                  null,
                  ...CountdownFormat.values,
                ])
                  _FormatChoice(
                    title:
                        option?.label ??
                        (global ? automaticFormatLabel : '跟随默认'),
                    detail: option != null
                        ? example(option)
                        : global
                        ? '预产期优先用周，其余用天数'
                        : '${defaultFormat?.label ?? automaticFormatLabel} · ${example(defaultFormat)}',
                    selected: selected == option,
                    onTap: () => Navigator.pop(context, (format: option)),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _FormatChoice extends StatelessWidget {
  const _FormatChoice({
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final radius = BorderRadius.circular(10);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? palette.accentSoft : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: palette.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        detail,
                        style: TextStyle(color: palette.mutedInk, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? palette.accent : palette.faintInk,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
