import 'package:material_ui/material_ui.dart';

import '../../domain/widget_background.dart';
import '../app_theme.dart';

DecorationImage? widgetBackgroundImage(
  WidgetBackground background, {
  bool portrait = false,
}) {
  final image = widgetBackgroundProvider(background, portrait: portrait);
  if (image == null) return null;
  final scrim = background.isDark ? Colors.black : Colors.white;
  return DecorationImage(
    image: image,
    fit: BoxFit.cover,
    alignment: Alignment.center,
    colorFilter: ColorFilter.mode(
      scrim.withAlpha(background.scrim),
      BlendMode.srcOver,
    ),
  );
}

ImageProvider? widgetBackgroundProvider(
  WidgetBackground background, {
  bool portrait = false,
}) {
  if (background.isPaper) return null;
  final bytes = background.photoBytes;
  final asset = background.assetPath;
  if (bytes != null) {
    return MemoryImage(bytes);
  }
  if (asset != null) {
    return AssetImage(
      portrait ? 'assets/backgrounds/${background.id}_portrait.jpg' : asset,
    );
  }
  return null;
}

class WidgetCardBackground extends StatelessWidget {
  const WidgetCardBackground({
    super.key,
    required this.background,
    required this.builder,
  });

  final WidgetBackground background;
  final Widget Function(BuildContext, DecorationImage?) builder;

  @override
  Widget build(BuildContext context) {
    if (background.isPaper) return builder(context, null);

    final dark = background.isDark;
    final primary = dark ? const Color(0xFFFFFCF3) : const Color(0xFF20241F);
    final secondary = dark ? const Color(0xFFF5F0E5) : const Color(0xFF343A32);
    final tertiary = dark ? const Color(0xFFC9C5B7) : const Color(0xFF586054);
    final colors = (dark ? AppPalette.dark : AppPalette.light).copyWith(
      ink: primary,
      mutedInk: secondary,
      faintInk: tertiary,
      accent: dark ? const Color(0xFFFFEBCB) : const Color(0xFF772F23),
      rule: secondary.withAlpha(58),
    );
    final theme = Theme.of(context);
    final image = widgetBackgroundImage(background);
    return Theme(
      data: theme.copyWith(
        extensions: [
          ...theme.extensions.values.where(
            (extension) => extension is! AppPalette,
          ),
          colors,
        ],
        textTheme: theme.textTheme.apply(
          bodyColor: primary,
          displayColor: primary,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: primary),
        child: Builder(builder: (context) => builder(context, image)),
      ),
    );
  }
}
