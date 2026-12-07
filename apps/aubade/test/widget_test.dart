import 'package:aubade/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('le thème Aubade se construit en clair et en sombre', (t) async {
    for (final b in Brightness.values) {
      await t.pumpWidget(MaterialApp(theme: aubadeTheme(b), home: const Scaffold()));
      expect(find.byType(Scaffold), findsOneWidget);
    }
  });
}
