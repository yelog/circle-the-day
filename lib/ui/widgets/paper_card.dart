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
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final offset = reducedMotion
        ? 0.0
        : (_pressed ? 1.0 : (_hovered ? -2.0 : 0.0));
    final radius = BorderRadius.circular(5);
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
            border: Border.all(
              color: widget.backgroundImage == null
                  ? palette.rule.withValues(alpha: 0.9)
                  : palette.rule,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(15),
            ),
            boxShadow: [
              BoxShadow(
                color: palette.shadow,
                blurRadius: _hovered ? 22 : 14,
                offset: Offset(0, _hovered ? 9 : 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(15),
            ),
            child: Stack(
              children: [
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
