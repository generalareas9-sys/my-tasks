import 'package:material_ui/material_ui.dart';

import '../models/section_appearance.dart';

class SectionBackground extends StatelessWidget {
  const SectionBackground({
    required this.section,
    required this.style,
    required this.child,
    super.key,
  });

  final AppSection section;
  final SectionBackgroundStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = switch (section) {
      AppSection.home => scheme.primary,
      AppSection.tasks => scheme.tertiary,
      AppSection.notes => scheme.secondary,
      AppSection.calendar => scheme.primary,
    };
    final dark = Theme.of(context).brightness == Brightness.dark;
    final decoration = switch (style) {
      SectionBackgroundStyle.solid => BoxDecoration(color: scheme.surface),
      SectionBackgroundStyle.gradient => BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              accent.withValues(alpha: dark ? .12 : .08),
              scheme.surface,
            ),
            scheme.surface,
            Color.alphaBlend(
              scheme.tertiary.withValues(alpha: dark ? .06 : .04),
              scheme.surface,
            ),
          ],
        ),
      ),
      SectionBackgroundStyle.pattern ||
      SectionBackgroundStyle.image => BoxDecoration(color: scheme.surface),
    };
    return DecoratedBox(
      decoration: decoration,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (style == SectionBackgroundStyle.pattern)
            CustomPaint(painter: _PatternPainter(accent, dark)),
          if (style == SectionBackgroundStyle.image)
            Positioned(
              right: -44,
              bottom: 24,
              child: IgnorePointer(
                child: Opacity(
                  opacity: dark ? .055 : .045,
                  child: Image.asset(
                    'assets/brand/my_tasks_logo.png',
                    width: 280,
                    height: 280,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter(this.accent, this.dark);

  final Color accent;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = accent.withValues(alpha: dark ? .055 : .045)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(size.width * .94, size.height * .08), 92, paint);
    canvas.drawCircle(Offset(size.width * .02, size.height * .88), 120, paint);
    paint
      ..color = accent.withValues(alpha: dark ? .06 : .05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var index = 1; index <= 3; index++) {
      canvas.drawCircle(
        Offset(size.width * .94, size.height * .08),
        60 + index * 24,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.dark != dark;
}
