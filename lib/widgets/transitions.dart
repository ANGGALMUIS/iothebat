import 'package:flutter/material.dart';

Route<T> fadeRoute<T>(Widget page, {int ms = 600}) => PageRouteBuilder<T>(
      transitionDuration: Duration(milliseconds: ms),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: child,
      ),
    );
