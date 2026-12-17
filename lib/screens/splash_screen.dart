import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/transitions.dart';
import 'auth_gate.dart';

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
      Navigator.pushReplacement(context, fadeRoute(const AuthGate()));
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
                  final logo = _seg(t, 0.1, 0.55, Curves.easeOut);
                  final title = _seg(t, 0.6, 0.9, Curves.easeOut);
                  final tag = _seg(t, 0.75, 1.0, Curves.easeOut);
                  return Stack(children: [
                    Positioned.fill(child: CustomPaint(painter: _SplashPainter(t, cy))),
                    Positioned(
                      top: cy - 115,
                      left: 0,
                      right: 0,
                      child: Opacity(
                        opacity: logo,
                        child: Transform.scale(
                          scale: 0.8 + 0.2 * logo,
                          child: Image.asset(
                            'assets/icon-dripometer.png',
                            width: 230,
                            height: 230,
                          ),
                        ),
                      ),
                    ),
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
  }

  @override
  bool shouldRepaint(_SplashPainter old) => old.t != t || old.cy != cy;
}
