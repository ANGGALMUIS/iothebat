import 'package:flutter/material.dart';
import '../theme.dart';

class BagPainter extends CustomPainter {
  final double fill;
  final Color stroke;
  final Color body;
  final Color fluid;

  const BagPainter(this.fill, this.stroke, this.body, this.fluid);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final top = h * 0.19;
    final sw = (w * 0.055).clamp(1.5, 3.0).toDouble();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..color = stroke;
    canvas.drawCircle(Offset(w / 2, top * 0.42), top * 0.28, line);

    final r = w * 0.16;
    final rect = RRect.fromRectAndCorners(
      Rect.fromLTWH(sw / 2, top, w - sw, h - top - sw / 2),
      topLeft: Radius.circular(r * 0.3),
      topRight: Radius.circular(r * 0.3),
      bottomLeft: Radius.circular(r),
      bottomRight: Radius.circular(r),
    );
    canvas.drawRRect(rect, Paint()..color = body);

    canvas.save();
    canvas.clipRRect(rect);
    final y = rect.bottom - rect.height * fill.clamp(0.0, 1.0);
    final step = w / 4;
    final amp = h * 0.04;
    final path = Path()..moveTo(0, y);
    for (var i = 0; i < 4; i++) {
      path.quadraticBezierTo(step * i + step / 4, y - amp, step * i + step / 2, y);
      path.quadraticBezierTo(step * i + step * 0.75, y + amp, step * (i + 1), y);
    }
    path
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path, Paint()..color = fluid);
    canvas.restore();

    canvas.drawRRect(rect, line);
  }

  @override
  bool shouldRepaint(BagPainter old) =>
      old.fill != fill || old.stroke != stroke || old.body != body || old.fluid != fluid;
}

class BagIcon extends StatelessWidget {
  final double fill;
  final double width;
  final double height;
  final Color stroke;
  final Color body;
  final Color fluid;

  const BagIcon({
    super.key,
    required this.fill,
    this.width = 26,
    this.height = 42,
    this.stroke = const Color(0xFF8FA3C4),
    this.body = Colors.white,
    this.fluid = C.fluid,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width, height),
        painter: BagPainter(fill, stroke, body, fluid),
      );
}

class DripPainter extends CustomPainter {
  final double fill;
  final double t;

  const DripPainter(this.fill, this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final cx = w / 2;
    final bagH = h * 0.56;
    const tube = Color(0xFF8FA3C4);

    BagPainter(fill, tube, Colors.white, C.fluid).paint(canvas, Size(w, bagH));

    final stroke = Paint()
      ..color = tube
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx, bagH), Offset(cx, h * 0.69), stroke);

    final chamber = RRect.fromLTRBR(cx - w * 0.13, h * 0.69, cx + w * 0.13, h * 0.88, const Radius.circular(8));
    canvas.drawRRect(chamber, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipRRect(chamber);
    canvas.drawRect(Rect.fromLTRB(cx - w * 0.13, h * 0.83, cx + w * 0.13, h * 0.88), Paint()..color = C.fluid);
    canvas.restore();
    canvas.drawRRect(
      chamber,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = tube,
    );

    final opacity = t < 0.1 ? t * 10 : (t > 0.75 ? ((1 - t) * 4).clamp(0.0, 1.0).toDouble() : 1.0);
    final dy = h * 0.71 + (t.clamp(0.0, 0.75) / 0.75) * h * 0.1;
    canvas.drawCircle(Offset(cx, dy), 3, Paint()..color = C.blue.withOpacity(opacity));

    canvas.drawLine(Offset(cx, h * 0.88), Offset(cx, h), stroke);
    canvas.drawRRect(
      RRect.fromLTRBR(cx - w * 0.07, h * 0.93, cx + w * 0.07, h * 0.965, const Radius.circular(3)),
      Paint()..color = C.blue,
    );
  }

  @override
  bool shouldRepaint(DripPainter old) => old.fill != fill || old.t != t;
}

class DripIllustration extends StatefulWidget {
  final double fill;
  final double width;

  const DripIllustration({super.key, required this.fill, this.width = 72});

  @override
  State<DripIllustration> createState() => _DripIllustrationState();
}

class _DripIllustrationState extends State<DripIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          size: Size(widget.width, widget.width * 2.6),
          painter: DripPainter(widget.fill, _c.value),
        ),
      );
}
