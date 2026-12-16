import 'package:dripometer/config/app_config.dart';
import 'package:dripometer/screens/demo_ml_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('menampilkan kontrol simulasi ETA lengkap tanpa overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(home: DemoMlScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jalankan semua simulasi ETA'), findsOneWidget);
    expect(find.text('Sesi normal'), findsNWidgets(2));
    expect(find.text('Hampir habis'), findsOneWidget);

    if (AppConfig.useFirebaseDatabaseEmulator) {
      for (var i = 0;
          i < 12 && find.text('Mulai simulator real-time').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(find.text('Mulai simulator real-time'), findsOneWidget);

      for (var i = 0;
          i < 12 && find.text('Uji status Normal di Home').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(find.text('Uji status Normal di Home'), findsOneWidget);

      for (var i = 0;
          i < 12 &&
              find
                  .text('Uji Alarm + riwayat + notifikasi lokal')
                  .evaluate()
                  .isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(find.text('Uji status Peringatan di Home'), findsOneWidget);
      expect(
        find.text('Uji Alarm + riwayat + notifikasi lokal'),
        findsOneWidget,
      );

      for (var i = 0;
          i < 12 &&
              find.text('Tampilkan notifikasi lokal contoh').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
    } else {
      for (var i = 0;
          i < 12 &&
              find
                  .textContaining('Simulator real-time hanya aktif')
                  .evaluate()
                  .isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(
        find.textContaining('Simulator real-time hanya aktif'),
        findsOneWidget,
      );
      for (var i = 0;
          i < 12 &&
              find.text('Tampilkan notifikasi lokal contoh').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      expect(
        find.textContaining('Aktifkan Firebase Database Emulator'),
        findsOneWidget,
      );
    }

    expect(find.text('Tampilkan notifikasi lokal contoh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
