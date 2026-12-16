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

  test('langsung memberi estimasi fisik saat history belum 90 detik', () async {
    final hasil = await EtaLokalService().prediksi(
      history: const [],
      faktorTetes: 20,
      massaG: 120, // 20 mL setelah tara 100 g
      lajuTetesPerMenit: 40, // 2 mL/menit
    );

    expect(hasil.status, StatusEta.ok);
    expect(hasil.etaMenit, closeTo(10, 0.1));
    expect(hasil.etaBaselineMenit, closeTo(10, 0.1));
    expect(hasil.sumber, 'awal');
  });

  test('estimasi awal bisa memakai laju dari dua sampel history', () async {
    final dasar = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    final history = [
      InfusionHistory(
        timestampMs: dasar,
        irVolumeMl: 10,
        weightVolumeMl: 100,
      ),
      InfusionHistory(
        timestampMs: dasar + 10000,
        irVolumeMl: 10.5, // 0.5 mL / 10 detik = 3 mL/menit
        weightVolumeMl: 99.5,
      ),
    ];

    final hasil = await EtaLokalService().prediksi(
      history: history,
      faktorTetes: 20,
    );

    expect(hasil.status, StatusEta.ok);
    expect(hasil.sumber, 'awal');
    expect(hasil.etaMenit, closeTo(99.5 / 3, 0.1));
  });

  test('tanpa volume dan laju tetap menunggu data sensor', () async {
    final hasil = await EtaLokalService().prediksi(
      history: const [],
      faktorTetes: 20,
    );

    expect(hasil.status, StatusEta.belumCukupData);
    expect(hasil.berhasil, isFalse);
  });

  test(
      'history skema monitoring LDR + load cell menghasilkan baseline dari berat',
      () async {
    final dasar = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    // 60 sampel tiap 2 detik, laju 40 tetes/menit (=2 mL/menit), berat tetap
    // 140 g sehingga sisa volume = 40 mL setelah tara 100 g.
    final history = List.generate(60, (i) {
      final tetes = 200 + (i * 40 / 60 * 2).round();
      return InfusionHistory.fromMap({
        'timestamp_ms': dasar + i * 2000,
        'drop_count': tetes,
        'drop_factor': 20,
        'weight': 140.0,
      });
    });

    expect(
        history.last.irVolumeMl, closeTo(history.last.dropCount! / 20, 1e-9));
    expect(history.last.massaG, 140.0);

    final hasil = await EtaLokalService().prediksi(
      history: history,
      faktorTetes: 20,
      tsMulai: dasar / 1000.0,
      dropCount: history.last.dropCount,
      massaG: 140.0,
    );

    expect(hasil.status, StatusEta.ok);
    expect(hasil.etaBaselineMenit, closeTo(20.0, 0.2));
    expect(hasil.etaMenit, greaterThan(10));
  });

  test('lonjakan berat load cell sesaat tidak membuat ETA jatuh ke nol',
      () async {
    final dasar = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    InfusionHistory sampel(int i, {required bool spike}) {
      final tetes = 1000 + (i * 40 / 60 * 2).round();
      final sisaMl = 50.0 - i * (4.0 / 59.0);
      return InfusionHistory(
        timestampMs: dasar + i * 2000,
        irVolumeMl: tetes / 20,
        weightVolumeMl: sisaMl,
        massaG: spike ? 40.0 : 100.0 + sisaMl,
        dropCount: tetes,
      );
    }

    final bersih = List.generate(60, (i) => sampel(i, spike: false));
    final berisik = List.generate(
      60,
      (i) => sampel(i, spike: i == 20 || i == 40),
    );

    final layanan = EtaLokalService();
    final hasilBersih = await layanan.prediksi(
      history: bersih,
      faktorTetes: 20,
      tsMulai: dasar / 1000.0,
      dropCount: bersih.last.dropCount,
      massaG: bersih.last.massaG,
    );
    final hasilBerisik = await layanan.prediksi(
      history: berisik,
      faktorTetes: 20,
      tsMulai: dasar / 1000.0,
      dropCount: berisik.last.dropCount,
      massaG: berisik.last.massaG,
    );

    expect(hasilBersih.status, StatusEta.ok);
    expect(hasilBerisik.status, StatusEta.ok);
    expect(hasilBersih.etaBaselineMenit, closeTo(23.0, 0.2));
    expect(hasilBerisik.etaBaselineMenit, closeTo(23.0, 0.2));
    expect(hasilBerisik.etaMenit, closeTo(hasilBersih.etaMenit!, 0.2));
    expect(hasilBerisik.etaMenit, greaterThan(10));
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

  test('model linear membatasi fitur ekstrem agar koreksi tidak liar', () {
    final model = EtaModel.fromJson({
      'tipe_model': 'linear',
      'nama_fitur': ['a'],
      'konstanta': _konstanta(),
      'linear': {
        'mean': [0.0],
        'scale': [1.0],
        'coef': [2.0],
        'intercept': 1.0,
      },
    });

    // z dibatasi di [-4, 4], jadi koreksi maksimum 1 + 2*4 = 9.
    expect(model.prediksi([1000.0]), closeTo(9.0, 1e-9));
    expect(model.prediksi([-1000.0]), closeTo(-7.0, 1e-9));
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
