import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class C {
  static const ink = Color(0xFF16222B);
  static const navy = Color(0xFF0B2347);
  static const blue = Color(0xFF139E86);
  static const blueTint = Color(0xFFE2F5F0);
  static const blueText = Color(0xFF0B6A59);
  static const aqua = Color(0xFF0B7A8A);
  static const aquaTint = Color(0xFFE0F4F6);
  static const mint = Color(0xFFD3F0E5);
  static const mintDeep = Color(0xFF14735F);
  static const orange = Color(0xFFFF9800);
  static const ice = Color(0xFFFFFFFF);
  static const card = Color(0xFFF5F7F8);
  static const line = Color(0xFFE5EAEC);
  static const track = Color(0xFFE1E8EA);
  static const muted = Color(0xFF62707A);
  static const soft = Color(0xFFB9CCE0);
  static const fluid = Color(0xFF4A9BF5);
  static const alarm = Color(0xFFC62828);
  static const alarmTint = Color(0xFFFDECEC);
  static const alarmText = Color(0xFF8E1B1B);
  static const warn = Color(0xFFF2B705);
  static const warnTint = Color(0xFFFFF6D6);
  static const warnText = Color(0xFF6B4A00);
  static const ok = Color(0xFF2BB673);
  static const okTint = Color(0xFFDDF6EC);
  static const okText = Color(0xFF0A6446);
  static const info = Color(0xFF546E7A);
  static const infoTint = Color(0xFFEDF1F3);
  static const infoText = Color(0xFF37474F);
}

TextStyle ts(double size, FontWeight weight,
        [Color color = C.ink, double? height, double? spacing]) =>
    TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: spacing);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: C.blue,
    scaffoldBackgroundColor: Colors.white,
  );
  return base.copyWith(
    dividerColor: C.line,
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
        .apply(bodyColor: C.ink, displayColor: C.ink),
  );
}
