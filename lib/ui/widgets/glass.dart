import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';

/// "Glass" without live blur: a translucent vertical gradient, a hairline
/// highlight border and (in light mode) the card shadow. It reads as frosted
/// glass over the ambient background but costs a plain decoration — no
/// BackdropFilter, so scrolling stays smooth on mid-range phones.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.padding = EdgeInsets.zero, this.radius = 18, this.clip = true});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = BorderRadius.circular(radius);
    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: p.isDark
            ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x14FFFFFF), Color(0x08FFFFFF)])
            : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFFBFCFD)]),
        border: Border.all(color: p.isDark ? const Color(0x17FFFFFF) : MallyColors.slate200.withValues(alpha: 0.8)),
        boxShadow: p.isDark ? null : p.cardShadow,
      ),
      child: Padding(padding: padding, child: child),
    );
    return clip ? ClipRRect(borderRadius: shape, child: box) : box;
  }
}

/// The balance card's surface: deep brand glass with a soft light at its top
/// corner (painted once; its own repaint layer).
class HeroSurface extends StatelessWidget {
  const HeroSurface({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = BorderRadius.circular(24);
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: p.isDark
              ? const [BoxShadow(color: Color(0x5905120F), blurRadius: 32, offset: Offset(0, 16))]
              : const [BoxShadow(color: Color(0x1F0A8168), blurRadius: 30, spreadRadius: -8, offset: Offset(0, 14))],
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: p.isDark ? const [Color(0xFF123A30), Color(0xFF0C1C18), Color(0xFF0A1210)] : const [Colors.white, Color(0xFFF2FBF8), Color(0xFFE6F7F1)],
              ),
              border: Border.all(color: p.isDark ? MallyColors.brand400.withValues(alpha: 0.18) : MallyColors.brand100),
              borderRadius: shape,
            ),
            child: Stack(
              children: [
                // Light from the top corner, behind the content.
                PositionedDirectional(
                  top: -120,
                  end: -90,
                  child: IgnorePointer(
                    child: Container(
                      width: 280,
                      height: 280,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [MallyColors.brand400.withValues(alpha: p.isDark ? 0.22 : 0.16), MallyColors.brand400.withValues(alpha: 0)]),
                      ),
                    ),
                  ),
                ),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two soft glows behind a screen — the depth glass needs to read as glass.
/// Static: painted once into its own layer and never repainted while scrolling.
class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.palette.isDark;
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _AmbientPainter(dark: dark, rtl: Directionality.of(context) == TextDirection.rtl), isComplex: true),
          ),
        ),
        child,
      ],
    );
  }
}

class _AmbientPainter extends CustomPainter {
  const _AmbientPainter({required this.dark, required this.rtl});

  final bool dark;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset center, double radius, Color color) {
      canvas.drawCircle(center, radius, Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: center, radius: radius)));
    }

    final startX = rtl ? size.width : 0.0;
    final endX = rtl ? 0.0 : size.width;
    glow(Offset(endX - size.width * 0.1, -size.width * 0.15), size.width * 0.95, MallyColors.brand500.withValues(alpha: dark ? 0.20 : 0.12));
    glow(Offset(startX, size.height * 0.55), size.width * 0.8, (dark ? const Color(0xFF3B5BDB) : MallyColors.brand300).withValues(alpha: dark ? 0.07 : 0.08));
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.dark != dark || old.rtl != rtl;
}
