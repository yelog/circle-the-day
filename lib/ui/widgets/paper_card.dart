import 'package:material_ui/material_ui.dart';

import '../app_theme.dart';

class PaperCard extends StatefulWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.fromLTRB(22, 20, 22, 18),
    this.semanticLabel,
    this.backgroundImage,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final String? semanticLabel;
  final DecorationImage? backgroundImage;

  @override
  State<PaperCard> createState() => _PaperCardState();
}

class _PaperCardState extends State<PaperCard> {
  var _hovered = false;
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final interactive = widget.onTap != null;
    final hasImage = widget.backgroundImage != null;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final offset = reducedMotion
        ? 0.0
        : (_pressed ? 1.0 : (_hovered ? -2.0 : 0.0));
    final radius = hasImage
        ? BorderRadius.circular(18)
        : BorderRadius.circular(5);
    final shape = hasImage
        ? radius
        : const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(15),
          );
    final darkCover = Theme.of(context).brightness == Brightness.dark;
    final scrim = darkCover ? Colors.black : Colors.white;
    return Semantics(
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onTap,
      button: interactive,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: interactive ? (_) => setState(() => _hovered = true) : null,
        onExit: interactive ? (_) => setState(() => _hovered = false) : null,
        child: AnimatedContainer(
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, offset, 0),
          decoration: BoxDecoration(
            color: palette.sheet,
            image: widget.backgroundImage,
            border: hasImage
                ? Border.all(
                    color: (darkCover ? Colors.white : Colors.black).withValues(
                      alpha: darkCover ? 0.12 : 0.08,
                    ),
                  )
                : Border.all(color: palette.rule.withValues(alpha: 0.9)),
            borderRadius: shape,
            boxShadow: [
              BoxShadow(
                color: hasImage
                    ? palette.shadow.withValues(alpha: 0.42)
                    : palette.shadow,
                blurRadius: hasImage
                    ? (_hovered ? 26 : 20)
                    : (_hovered ? 22 : 14),
                offset: Offset(0, hasImage ? (_hovered ? 12 : 9) : 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: shape,
            child: Stack(
              children: [
                if (hasImage) ...[
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              scrim.withValues(alpha: 0.42),
                              scrim.withValues(alpha: 0.12),
                              scrim.withValues(alpha: 0),
                            ],
                            stops: const [0, 0.55, 0.9],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              scrim.withValues(alpha: 0),
                              scrim.withValues(alpha: 0.24),
                            ],
                            stops: const [0.48, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(-0.72, 0.12),
                            radius: 1.05,
                            colors: [
                              scrim.withValues(alpha: 0.16),
                              scrim.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(height: 3, color: palette.ink),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: CustomPaint(
                        size: const Size(18, 18),
                        painter: _FoldPainter(
                          background: palette.paper,
                          line: palette.rule,
                        ),
                      ),
                    ),
                  ),
                ],
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onTap,
                    onHighlightChanged: interactive
                        ? (value) => setState(() => _pressed = value)
                        : null,
                    borderRadius: radius,
                    splashColor: palette.accentSoft.withValues(alpha: 0.3),
                    highlightColor: palette.accentSoft.withValues(alpha: 0.12),
                    child: Padding(
                      padding: widget.padding.add(
                        const EdgeInsets.only(top: 3),
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoldPainter extends CustomPainter {
  const _FoldPainter({required this.background, required this.line});

  final Color background;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final fold = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(fold, Paint()..color = background);
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, 0),
      Paint()
        ..color = line
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant _FoldPainter oldDelegate) =>
      oldDelegate.background != background || oldDelegate.line != line;
}
