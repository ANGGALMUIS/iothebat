import 'package:flutter_test/flutter_test.dart';
import 'package:dripometer/main.dart';

void main() {
  testWidgets('menampilkan daftar pasien', (tester) async {
    await tester.pumpWidget(const DripApp());
    expect(find.text('Pantauan Pasien'), findsOneWidget);
  });
}