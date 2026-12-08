import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class PaperBackdrop extends StatelessWidget {
  const PaperBackdrop({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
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
