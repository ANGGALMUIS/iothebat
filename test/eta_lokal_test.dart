import 'package:dripometer/models/eta_prediksi.dart';
import 'package:dripometer/models/infusion_history.dart';
import 'package:dripometer/services/eta_lokal.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _konstanta() => {
      'interval_detik': 2.0,
      'massa_kosong_g': 20.0,
      'kerapatan_g_ml': 1.0,
      'jendela_rata': 15,
      'jendela_kemiringan': 30,
      'jendela_massa': 5,
      'baseline_maks_menit': 600.0,
      'min_baris': 45,
      'maks_baris': 600,
      'jendela_laju_detik': 30.0,
      'ambang_arah': 0.5,
      'laju_min_tetes_per_menit': 1.0,
      'laju_ml_min_per_menit': 0.05,
      'fraksi_min': 1e-6,
      'fallback_faktor': 3.0,
      'fallback_offset_menit': 5.0,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('asset model dapat dimuat dan menghasilkan ETA', () async {
    final dasar = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    final history = List.generate(60, (i) {
      final volume = i * (40 / 20) * (2 / 60);
      return InfusionHistory(
        timestampMs: dasar + i * 2000,
        irVolumeMl: volume,
        weightVolumeMl: 200.0 - volume,
      );
    });

    final hasil = await EtaLokalService().prediksi(
      history: history,
      faktorTetes: 20,
      dropCount: 1200,
      massaG: 200,
    );

    expect(hasil.status, StatusEta.ok);
    expect(hasil.etaMenit, isNotNull);
    expect(hasil.etaMenit, greaterThan(0));
  });

  test('model linear menghitung koreksi dari mean/scale/coef', () {
    final model = EtaModel.fromJson({
      'tipe_model': 'linear',
      'nama_fitur': ['a', 'b'],
      'konstanta': _konstanta(),
      'linear': {
        'mean': [0.0, 0.0],
        'scale': [1.0, 2.0],
        'coef': [2.0, 3.0],
        'intercept': 1.0,
      },
    });

    // 1 + 2*4 + 3*((6-0)/2) = 18
    expect(model.prediksi([4.0, 6.0]), closeTo(18.0, 1e-9));
  });

  test('tree ensemble menjumlahkan pohon dengan learning rate', () {
    final model = EtaModel.fromJson({
      'tipe_model': 'tree_ensemble',
      'nama_fitur': ['a'],
      'konstanta': _konstanta(),
      'tree_ensemble': {
        'init': 2.0,
        'learning_rate': 0.5,
        'trees': [
          {
            'feature': [0, -1, -1],
            'threshold': [0.5, 0.0, 0.0],
            'left': [1, -1, -1],
            'right': [2, -1, -1],
            'value': [0.0, 1.0, 3.0],
          },
        ],
      },
    });

    expect(model.prediksi([0.2]), closeTo(2.0 + 0.5 * 1.0, 1e-9));
    expect(model.prediksi([0.9]), closeTo(2.0 + 0.5 * 3.0, 1e-9));
  });

  test('jumlah fitur harus sama dengan model', () {
    final model = EtaModel.fromJson({
      'tipe_model': 'linear',
      'nama_fitur': ['a', 'b'],
      'konstanta': _konstanta(),
      'linear': {
        'mean': [0.0, 0.0],
        'scale': [1.0, 1.0],
        'coef': [1.0, 1.0],
        'intercept': 0.0,
      },
    });

    expect(() => model.prediksi([1.0]), throwsArgumentError);
  });
}
