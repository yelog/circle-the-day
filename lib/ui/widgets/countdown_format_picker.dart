import 'package:material_ui/material_ui.dart';

import '../../data/event_repository.dart';
import '../../domain/countdown_format.dart';
import '../../domain/date_math.dart';
import '../app_theme.dart';

const automaticFormatLabel = '自动';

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
  String value(CountdownFormat? format) {
    if (delta == 0 && !annual) return '今天';
    return countdownParts(
      start,
      end,
      format: format,
      dueDate: dueDate,
    ).compactValue;
  }

  String preview(CountdownFormat? format) {
    final result = value(format);
    if (result == '今天' || global) return result;
    return '${delta < 0 ? '已过' : '还剩'} $result';
  }

  String description(CountdownFormat? format) {
    if (format == null) {
      return global
          ? '默认按天显示，已有预产期优先用周'
          : '使用默认格式 · ${defaultFormat?.label ?? automaticFormatLabel}';
    }
    return switch (format) {
      CountdownFormat.days => '最直接，一眼看到总天数',
      CountdownFormat.weeks => '适合孕期和中期计划',
      CountdownFormat.months => '跨度较长时更容易估算',
    };
  }

  return showDialog<({CountdownFormat? format})>(
    context: context,
    builder: (context) {
      final palette = AppPalette.of(context);
      return Dialog(
        backgroundColor: modalSurface(context),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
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
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    global
                        ? '点选后立即应用，并更新所有跟随默认的日子。右侧是同一段日期的实际读数。'
                        : '点选后立即应用，只影响这个日子；也可以继续跟随默认。',
                    style: TextStyle(
                      color: palette.mutedInk,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
                for (final option in <CountdownFormat?>[
                  null,
                  ...CountdownFormat.values,
                ]) ...[
                  _FormatChoice(
                    title:
                        option?.label ??
                        (global ? automaticFormatLabel : '跟随默认'),
                    detail: description(option),
                    preview: preview(option),
                    selected: selected == option,
                    onTap: () => Navigator.pop(context, (format: option)),
                  ),
                  if (option != CountdownFormat.values.last)
                    const SizedBox(height: 8),
                ],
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
    required this.preview,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String detail;
  final String preview;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final radius = BorderRadius.circular(14);
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: BorderSide(
        color: selected ? palette.accent : palette.rule,
        width: selected ? 1.4 : 1,
      ),
    );
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected
            ? palette.accentSoft.withValues(alpha: 0.55)
            : palette.sheet,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: palette.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: selected ? palette.accent : palette.faintInk,
                      size: 19,
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        detail,
                        style: TextStyle(
                          color: palette.mutedInk,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          color: selected ? palette.accent : palette.ink,
                          fontSize: 14,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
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
