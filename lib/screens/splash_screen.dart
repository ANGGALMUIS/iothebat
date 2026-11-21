import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/transitions.dart';
import 'masuk_screen.dart';

Path dropPath(Offset c, double r) {
  final p = Path()..moveTo(c.dx, c.dy - r * 1.7);
  p.cubicTo(c.dx + r * 0.25, c.dy - r * 1.0, c.dx + r, c.dy - r * 0.45, c.dx + r, c.dy + r * 0.2);
  p.arcToPoint(Offset(c.dx - r, c.dy + r * 0.2), radius: Radius.circular(r), clockwise: true);
  p.cubicTo(c.dx - r, c.dy - r * 0.45, c.dx - r * 0.25, c.dy - r * 1.0, c.dx, c.dy - r * 1.7);
  return p..close();
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() async {
      await Future.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.pushReplacement(context, fadeRoute(const MasukScreen()));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b, Curve curve) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [C.mint, Colors.white],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final cy = box.maxHeight * 0.42;
              return AnimatedBuilder(
                animation: _c,
                builder: (_, __) {
                  final t = _c.value;
                  final title = _seg(t, 0.6, 0.9, Curves.easeOut);
                  final tag = _seg(t, 0.75, 1.0, Curves.easeOut);
                  return Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: _SplashPainter(t, cy))),
                    Positioned(
                      top: cy + 92,
                      left: 0,
                      right: 0,
                      child: Opacity(
                        opacity: title,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - title)),
                          child: Text('DripOMeter', textAlign: TextAlign.center, style: ts(28, FontWeight.w800, C.ink, null, -0.5)),
                        ),
                      ),
                    ),
                    Positioned(
                      top: cy + 134,
                      left: 0,
                      right: 0,
                      child: Opacity(
                        opacity: tag,
                        child: Text(
                          'Pantau infus pasien, tenang dan akurat',
                          textAlign: TextAlign.center,
                          style: ts(13, FontWeight.w500, C.muted),
                        ),
                      ),
                    ),
                  ]);
                },
              );
            },
          ),
        ),
      );
}

class _SplashPainter extends CustomPainter {
  final double t;
  final double cy;

  const _SplashPainter(this.t, this.cy);

  double _seg(double a, double b, Curve c) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width / 2;
    const ringR = 56.0;
    const dropR = 14.0;
    final fall = _seg(0.0, 0.4, Curves.easeIn);
    final land = _seg(0.4, 0.75, Curves.elasticOut);

    for (var k = 0; k < 3; k++) {
      final p = _seg(0.4 + 0.08 * k, 0.95, Curves.easeOut);
      if (p <= 0 || p >= 1) continue;
      canvas.drawCircle(
        Offset(cx, cy),
        ringR * 0.7 + p * ringR * 1.9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = C.blue.withOpacity((1 - p) * 0.35),
      );
    }

    if (land > 0) {
      final r = ringR * land;
      canvas.drawCircle(
        Offset(cx, cy + 6),
        r,
        Paint()
          ..color = C.mintDeep.withOpacity(0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
      canvas.drawCircle(Offset(cx, cy), r, Paint()..color = Colors.white);
      canvas.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = C.mint,
      );
      final sweep = _seg(0.45, 1.0, Curves.easeInOut) * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = C.blue,
      );
    }

    final dy = -40 + (cy + 4 + 40) * fall;
    final scale = 1 + 0.7 * land.clamp(0.0, 1.0);
    canvas.drawPath(dropPath(Offset(cx, dy), dropR * scale), Paint()..color = C.blue);
    if (land > 0.2) {
      canvas.drawCircle(
        Offset(cx - dropR * scale * 0.35, dy - dropR * scale * 0.05),
        dropR * scale * 0.18,
        Paint()..color = Colors.white.withOpacity(0.6),
      );
    }
  }

  @override
  bool shouldRepaint(_SplashPainter old) => old.t != t || old.cy != cy;
}
