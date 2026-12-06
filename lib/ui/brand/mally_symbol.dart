import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

/// The Mally symbol (`brand/mally-logo/svg/mally-symbol.svg`): a white «م» on
/// the brand rounded square — drawn from the SVG's own geometry (512 grid).
class MallySymbol extends StatelessWidget {
  const MallySymbol({super.key, this.size = 34, this.semanticLabel});

  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final symbol = CustomPaint(size: Size.square(size), painter: const _SymbolPainter());
    return semanticLabel == null ? ExcludeSemantics(child: symbol) : Semantics(label: semanticLabel, image: true, child: symbol);
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(116 * s)),
      Paint()..color = MallyColors.brand600,
    );
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 64 * s;
    canvas.drawCircle(Offset(294 * s, 210 * s), 78 * s, stroke);
    final tail = Path()
      ..moveTo(294 * s, 288 * s)
      ..lineTo(180 * s, 288 * s)
      ..quadraticBezierTo(140 * s, 288 * s, 140 * s, 328 * s)
      ..lineTo(140 * s, 380 * s);
    canvas.drawPath(tail, stroke..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
