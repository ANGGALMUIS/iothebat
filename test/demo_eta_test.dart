import 'package:dripometer/models/eta_prediksi.dart';
import 'package:dripometer/services/demo_eta.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('demo sesi normal menghasilkan ETA model yang wajar', () async {
    final hasil = await DemoEta.jalankan(hampirHabis: false);

    expect(hasil.prediksi.status, StatusEta.ok);
    expect(hasil.prediksi.etaMenit, isNotNull);
    expect(hasil.prediksi.etaMenit!, greaterThan(30));
    expect(hasil.volumeSisa, greaterThan(100));
    expect(
      (hasil.prediksi.etaMenit! - hasil.acuanMenit).abs(),
      lessThan(15),
    );
  });

  test('demo hampir habis menghasilkan ETA di bawah ambang 10 menit',
      () async {
    final hasil = await DemoEta.jalankan(hampirHabis: true);

    expect(hasil.prediksi.status, StatusEta.ok);
    expect(hasil.prediksi.etaMenit, isNotNull);
    expect(hasil.prediksi.etaMenit!, lessThan(10));
    expect(hasil.volumeSisa, lessThan(30));
    expect((hasil.prediksi.etaMenit! - hasil.acuanMenit).abs(), lessThan(5));
  });

  test('hasil Dart sama dengan perhitungan Python untuk data demo', () async {
    // Angka acuan dihitung dari pipeline Python (penyesuai.py -> fitur.py ->
    // model_eta.json) pada sesi sintetis yang sama. Tes ini menjaga agar port
    // Dart tidak menyimpang.
    final normal = await DemoEta.jalankan(hampirHabis: false);
    expect(normal.prediksi.etaMenit, closeTo(74.7, 0.05));
    expect(normal.prediksi.etaBaselineMenit, closeTo(72.1, 0.05));
    expect(normal.prediksi.sumber, 'model');

    final hampir = await DemoEta.jalankan(hampirHabis: true);
    expect(hampir.prediksi.etaMenit, closeTo(9.2, 0.05));
    expect(hampir.prediksi.etaBaselineMenit, closeTo(9.8, 0.05));
    expect(hampir.prediksi.sumber, 'model');
  });
}
