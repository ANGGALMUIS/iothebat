import 'package:flutter_test/flutter_test.dart';
import 'package:dripometer/models/eta_prediksi.dart';

void main() {
  group('EtaPrediksi.fromMap', () {
    test('membaca hasil model', () {
      final eta = EtaPrediksi.fromMap({
        'status': 'ok',
        'eta_menit': 12.4,
        'eta_baseline_menit': 10.0,
        'sumber': 'model',
      });

      expect(eta.status, StatusEta.ok);
      expect(eta.berhasil, isTrue);
      expect(eta.teksEta, '12 menit');
      expect(eta.labelSumber, 'Prediksi model ML');
    });

    test('memformat durasi lebih dari satu jam', () {
      final eta = EtaPrediksi.fromMap({
        'status': 'ok',
        'eta_menit': 80.0,
        'sumber': 'baseline',
      });

      expect(eta.teksEta, '1 j 20 mnt');
      expect(eta.labelSumber, 'Estimasi fisik (fallback)');
    });

    test('menangani status tanpa angka', () {
      final eta = EtaPrediksi.fromMap({'status': 'belum_cukup_data'});

      expect(eta.berhasil, isFalse);
      expect(eta.teksEta, 'Menunggu data sensor (± 90 detik)');
    });
  });
}
