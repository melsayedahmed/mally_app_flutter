import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/palette.dart';
import '../../core/theme/tokens.dart';

/// The mark of «عم فلوس», the assistant: the four-pointed star people know as the sign of an AI, its arms swept a
/// little to one side, with a small second star. In one colour (as the bar's other icons), or in its own: the brand's
/// green, the small star gold.
class UncleStar extends StatelessWidget {
  const UncleStar({super.key, this.size = 24, this.color});

  final double size;

  /// Null: its own colours.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = context.palette.isDark;
    final c = color;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _StarPainter(
          from: c ?? (dark ? MallyColors.brand300 : MallyColors.brand500),
          to: c ?? (dark ? MallyColors.brand500 : MallyColors.brand700),
          spark: c ?? (dark ? MallyColors.amber400 : MallyColors.amber500),
        ),
      ),
    );
  }
}

/// [UncleStar] on a soft tile: the face of «عم فلوس» on his page.
class UncleAvatar extends StatelessWidget {
  const UncleAvatar({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.palette.brandSoft, borderRadius: BorderRadius.circular(size * 0.32)),
        child: UncleStar(size: size * 0.62),
      );
}

class _StarPainter extends CustomPainter {
  const _StarPainter({required this.from, required this.to, required this.spark});

  final Color from;
  final Color to;
  final Color spark;

  /// Four arms of length [r] round [c]. [waist]: how full the body is; [sweep] bends every side the same way round.
  static Path _star(Offset c, double r, {required double waist, double sweep = 0}) {
    Offset at(int arm, double along, double across) {
      final a = (arm - 1) * math.pi / 2;
      final out = Offset(math.cos(a), math.sin(a));
      return c + (out * along + Offset(-out.dy, out.dx) * across) * r;
    }

    final top = at(0, 1, 0);
    final path = Path()..moveTo(top.dx, top.dy);
    for (var arm = 0; arm < 4; arm++) {
      final leave = at(arm, waist, sweep);
      final arrive = at(arm + 1, waist, sweep);
      final tip = at(arm + 1, 1, 0);
      path.cubicTo(leave.dx, leave.dy, arrive.dx, arrive.dy, tip.dx, tip.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width;
    // Filled, with a thin line round it so the tips end rounded, like the other icons'.
    void draw(Path path, Paint Function() paint, double line) => canvas
      ..drawPath(path, paint())
      ..drawPath(path, paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line
        ..strokeJoin = StrokeJoin.round);

    final shader = LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [from, to]).createShader(Offset.zero & size);
    draw(_star(Offset(u * 0.45, u * 0.55), u * 0.42, waist: 0.4, sweep: 0.24), () => Paint()..shader = shader, u * 0.045);
    draw(_star(Offset(u * 0.85, u * 0.17), u * 0.14, waist: 0.26), () => Paint()..color = spark, u * 0.03);
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.from != from || old.to != to || old.spark != spark;
}
