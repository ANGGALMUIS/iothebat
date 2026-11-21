import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/transitions.dart';
import 'app_shell.dart';

class MasukScreen extends StatefulWidget {
  const MasukScreen({super.key});

  @override
  State<MasukScreen> createState() => _MasukScreenState();
}

class _MasukScreenState extends State<MasukScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  bool _hide = true;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _in(int i, Widget child) {
    final a = CurvedAnimation(
      parent: _c,
      curve: Interval(i * 0.12, (i * 0.12 + 0.5).clamp(0.0, 1.0), curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 24 * (1 - a.value)), child: child),
      ),
      child: child,
    );
  }

  void _enter() => Navigator.pushReplacement(context, fadeRoute(const Shell()));

  Widget _field(IconData icon, String hint, {bool password = false}) => Container(
        height: 52,
        padding: const EdgeInsets.only(left: 14, right: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.line),
        ),
        child: Row(children: [
          Icon(icon, size: 20, color: C.ink),
          const SizedBox(width: 12),
          Container(width: 1, height: 22, color: C.line),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              obscureText: password && _hide,
              style: ts(14, FontWeight.w500),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                hintStyle: ts(14, FontWeight.w500, C.muted),
                isDense: true,
              ),
            ),
          ),
          if (password)
            IconButton(
              onPressed: () => setState(() => _hide = !_hide),
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
              color: C.muted,
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [C.mint, Colors.white],
              stops: [0, 0.4],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
              child: Column(children: [
                _in(
                  0,
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: C.mintDeep.withOpacity(0.18), blurRadius: 18, offset: const Offset(0, 6))],
                    ),
                    child: const Icon(Icons.water_drop, size: 30, color: C.blue),
                  ),
                ),
                const SizedBox(height: 20),
                _in(1, Text('Masuk ke Akun', textAlign: TextAlign.center, style: ts(26, FontWeight.w700, C.ink, 1.2))),
                const SizedBox(height: 8),
                _in(
                  1,
                  Text(
                    'Pantau infus seluruh pasien di bangsal dengan aman dan cepat',
                    textAlign: TextAlign.center,
                    style: ts(13.5, FontWeight.w500, C.muted, 1.4),
                  ),
                ),
                const SizedBox(height: 28),
                _in(
                  2,
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: C.line),
                    ),
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
                        child: Row(children: [
                          Expanded(child: Text('Login', style: ts(15, FontWeight.w700))),
                          Text('Lupa password?', style: ts(13, FontWeight.w600, C.blue)),
                        ]),
                      ),
                      _field(Icons.mail_outline, 'Email atau NIP perawat'),
                      const SizedBox(height: 10),
                      _field(Icons.lock_outline, 'Password', password: true),
                      const SizedBox(height: 12),
                      PillButton('Masuk', onTap: _enter, height: 50),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                _in(
                  3,
                  Row(children: [
                    const Expanded(child: Divider(color: C.line)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text('ATAU', style: ts(11.5, FontWeight.w600, C.muted, null, 0.6)),
                    ),
                    const Expanded(child: Divider(color: C.line)),
                  ]),
                ),
                const SizedBox(height: 22),
                _in(
                  4,
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _enter,
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 30, color: C.ink),
                      label: Text('Masuk dengan Google', style: ts(14, FontWeight.w600)),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: C.card,
                        side: const BorderSide(color: C.line),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                _in(
                  5,
                  Text.rich(
                    TextSpan(style: ts(13, FontWeight.w500), children: [
                      const TextSpan(text: 'Belum punya akun? '),
                      TextSpan(text: 'Daftar', style: ts(13, FontWeight.w700, C.blue)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}
