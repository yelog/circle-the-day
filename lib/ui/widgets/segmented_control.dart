import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final entries = options.entries.toList(growable: false);
    final selectedIndex = entries.indexWhere((entry) => entry.key == value);
    final alignment = entries.length == 1
        ? Alignment.center
        : Alignment(
            -1 +
                (selectedIndex.clamp(0, entries.length - 1) * 2) /
                    (entries.length - 1),
            0,
          );
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: TextStyle(
              color: palette.mutedInk,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 7),
        ],
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.paperDeep,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.rule.withValues(alpha: 0.72)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedAlign(
                    alignment: alignment,
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 1 / entries.length,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.ink,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: palette.shadow.withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (final entry in entries)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: entry.key == value,
                          inMutuallyExclusiveGroup: true,
                          label: entry.value,
                          onTap: () => onChanged(entry.key),
                          child: ExcludeSemantics(
                            child: InkWell(
                              onTap: () => onChanged(entry.key),
                              borderRadius: BorderRadius.circular(8),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 44,
                                ),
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
              ],
            ),
          ),
        ),
      ],
    );
  }
}
