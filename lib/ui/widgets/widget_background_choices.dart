import 'package:material_ui/material_ui.dart';

import '../../domain/widget_background.dart';
import '../app_theme.dart';
import 'widget_card_background.dart';

class WidgetBackgroundChoices extends StatelessWidget {
  const WidgetBackgroundChoices({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onPickPhoto,
    this.inherited,
    this.inheritedLabel = '跟随主界面',
    this.showHeading = true,
  });

  final WidgetBackground? selected;
  final WidgetBackground? inherited;
  final String inheritedLabel;
  final ValueChanged<WidgetBackground?>? onSelected;
  final VoidCallback? onPickPhoto;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final custom = selected?.isCustom ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeading) ...[
          Text('背景', style: Theme.of(context).textTheme.titleMedium),
          Text(
            '主卡和清单共用背景，选择即保存。',
            style: TextStyle(color: palette.mutedInk, fontSize: 13),
          ),
          const SizedBox(height: 10),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;
            final minWidth = MediaQuery.textScalerOf(context).scale(68);
            final columns = ((constraints.maxWidth + gap) / (minWidth + gap))
                .floor()
                .clamp(1, 3);
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Material(
              type: MaterialType.transparency,
              child: Wrap(
                spacing: gap,
                runSpacing: 12,
                children: [
                  if (inherited != null)
                    _BackgroundChoice(
                      width: width,
                      label: inheritedLabel,
                      background: inherited,
                      selected: selected == null,
                      onTap: onSelected == null
                          ? null
                          : () => onSelected!(null),
                    ),
                  for (final option in [
                    WidgetBackground.paper,
                    ...WidgetBackground.builtIns,
                  ])
                    _BackgroundChoice(
                      width: width,
                      label: option.label,
                      background: option,
                      selected: selected?.id == option.id,
                      onTap: onSelected == null
                          ? null
                          : () => onSelected!(option),
                    ),
                  _BackgroundChoice(
                    width: width,
                    label: custom ? '换图' : '选图',
                    semanticLabel: custom ? '自选照片，换图' : '从本机选图',
                    background: custom ? selected : null,
                    selected: custom,
                    onTap: onPickPhoto,
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _BackgroundChoice extends StatelessWidget {
  const _BackgroundChoice({
    required this.width,
    required this.label,
    required this.background,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  final double width;
  final String label;
  final String? semanticLabel;
  final WidgetBackground? background;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final sample = background;
    final radius = BorderRadius.circular(12);
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: semanticLabel ?? label,
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Column(
            children: [
              Ink(
                height: 62,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: palette.sheet,
                  image: sample == null ? null : widgetBackgroundImage(sample),
                  borderRadius: radius,
                  border: Border.all(
                    color: selected ? palette.accent : palette.rule,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: palette.shadow,
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: selected
                    ? Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: palette.ink,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.paper,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: palette.paper,
                          ),
                        ),
                      )
                    : sample == null
                    ? Icon(
                        Icons.add_photo_alternate_outlined,
                        color: palette.mutedInk,
                        size: 22,
                      )
                    : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? palette.accent : palette.ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
