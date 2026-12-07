import 'package:flutter/material.dart';

/// Jetons de la charte Aubade (voir design/tokens.json).
class AubadeColors {
  static const indigo = Color(0xFF2B2F77);
  static const dawn = Color(0xFFFF7A59);
  static const sand = Color(0xFFFBF7F2);
  static const ink = Color(0xFF14152B);
}

ThemeData aubadeTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AubadeColors.indigo,
    secondary: AubadeColors.dawn,
    brightness: b,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        b == Brightness.light ? AubadeColors.sand : AubadeColors.ink,
    appBarTheme: const AppBarTheme(centerTitle: false),
    listTileTheme: const ListTileThemeData(minVerticalPadding: 10),
  );
}
