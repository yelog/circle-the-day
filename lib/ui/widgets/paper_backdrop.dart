import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/widget_background.dart';
import '../app_theme.dart';
import 'widget_card_background.dart';

class PaperBackdrop extends StatelessWidget {
  const PaperBackdrop({
    super.key,
    this.child,
    this.background = WidgetBackground.paper,
  });

  final Widget? child;
  final WidgetBackground background;

  static final _darkPhotoTheme = _photoTheme(AppTheme.dark());
  static final _lightPhotoTheme = _photoTheme(AppTheme.light());

  static ThemeData _photoTheme(ThemeData theme) {
    final palette = theme.extension<AppPalette>()!;
    final secondaryInk = theme.brightness == Brightness.dark
        ? const Color(0xFFF5F0E5)
        : const Color(0xFF343A32);
    final tertiaryInk = theme.brightness == Brightness.dark
        ? const Color(0xFFC9C5B7)
        : const Color(0xFF586054);
    return theme.copyWith(
      extensions: [
        palette.copyWith(
          sheet: palette.sheet.withAlpha(110),
          shadow: palette.shadow.withAlpha(18),
          mutedInk: secondaryInk,
          faintInk: tertiaryInk,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!background.isPaper) {
      final dark = background.isDark;
      final theme = dark ? _darkPhotoTheme : _lightPhotoTheme;
      final palette = theme.extension<AppPalette>()!;
      final scrim = dark ? Colors.black : Colors.white;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Theme(
          data: theme,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final provider = widgetBackgroundProvider(
                background,
                portrait: constraints.maxWidth < constraints.maxHeight,
              );
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF0D1020)
                      : const Color(0xFFF3EFE5),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (provider != null)
                      ClipRect(
                        child: ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(
                            sigmaX: 30,
                            sigmaY: 30,
                          ),
                          child: Transform.scale(
                            scale: 1.08,
                            child: Image(
                              image: provider,
                              fit: BoxFit.cover,
                              color: scrim.withValues(
                                alpha:
                                    (background.scrim + 118).clamp(0, 255) /
                                    255,
                              ),
                              colorBlendMode: BlendMode.srcOver,
                            ),
                          ),
                        ),
                      ),
                    DefaultTextStyle.merge(
                      style: TextStyle(color: palette.ink),
                      child: child ?? const SizedBox.expand(),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
    }
    final palette = AppPalette.of(context);
    return ColoredBox(
      color: palette.paper,
      child: CustomPaint(
        painter: _PaperBackdropPainter(
          line: palette.rule.withValues(alpha: 0.32),
          glow: palette.accent.withValues(alpha: 0.035),
        ),
        child: child,
      ),
    );
  }
}

class _PaperBackdropPainter extends CustomPainter {
  const _PaperBackdropPainter({required this.line, required this.glow});

  final Color line;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final glowPaint = Paint()
      ..shader = RadialGradient(colors: [glow, glow.withValues(alpha: 0)])
          .createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.78, size.height * 0.08),
              radius: size.width * 0.55,
            ),
          );
    canvas.drawRect(Offset.zero & size, glowPaint);

    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 0.6;
    const gap = 28.0;
    for (var x = gap / 2; x < size.width; x += gap) {
      for (var y = gap / 2; y < size.height; y += gap) {
        canvas.drawCircle(Offset(x, y), 0.55, linePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PaperBackdropPainter oldDelegate) =>
      oldDelegate.line != line || oldDelegate.glow != glow;
}
