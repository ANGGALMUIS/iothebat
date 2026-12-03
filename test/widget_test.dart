import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dripometer/widgets/common.dart';

void main() {
  testWidgets('menampilkan judul halaman', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: PageTitle('Pantauan Pasien'))),
    );

    expect(find.text('Pantauan Pasien'), findsOneWidget);
  });
}
