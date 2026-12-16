import 'dart:convert';

import 'package:dripometer/models/eta_prediksi.dart';
import 'package:dripometer/models/infusion_history.dart';
import 'package:dripometer/services/demo_eta.dart';
import 'package:dripometer/services/eta_lokal.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('demo sesi normal menghasilkan ETA model yang wajar', () async {
    final hasil = await DemoEta.jalankan(hampirHabis: false);

    expect(hasil.prediksi.status, StatusEta.ok);
    expect(hasil.prediksi.etaMenit, isNotNull);
    expect(hasil.prediksi.sumber, 'model');
    expect(hasil.prediksi.etaBaselineMenit, closeTo(72.1, 0.2));
    expect(hasil.prediksi.etaMenit, closeTo(74.7, 0.5));
    expect(hasil.volumeSisa, greaterThan(100));
    expect(
      (hasil.prediksi.etaMenit! - hasil.acuanMenit).abs(),
      lessThan(15),
    );
  });

  test('demo hampir habis menghasilkan ETA di bawah ambang 10 menit', () async {
    final hasil = await DemoEta.jalankan(hampirHabis: true);

    expect(hasil.prediksi.status, StatusEta.ok);
    expect(hasil.prediksi.etaMenit, isNotNull);
    expect(hasil.prediksi.sumber, 'model');
    expect(hasil.prediksi.etaMenit!, lessThan(10));
    expect(hasil.prediksi.etaBaselineMenit, closeTo(9.9, 0.2));
    expect(hasil.volumeSisa, lessThan(30));
    expect((hasil.prediksi.etaMenit! - hasil.acuanMenit).abs(), lessThan(5));
  });

  test('koreksi model di luar batas wajar jatuh ke baseline fisik', () async {
    final dasar = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    final history = List.generate(60, (i) {
      final volume = i * (40 / 20) * (2 / 60);
      return InfusionHistory(
        timestampMs: dasar + i * 2000,
        irVolumeMl: volume,
        weightVolumeMl: 200.0 - volume,
      );
    });

    final layanan = EtaLokalService(
      bundle: _JsonBundle(
        jsonEncode({
          'tipe_model': 'linear',
          'nama_fitur': [
            'laju_tetes',
            'laju_rata',
            'kemiringan_laju',
            'vol_infus',
            'vol_sisa',
            'waktu_berjalan',
          ],
          'konstanta': {
            'interval_detik': 2.0,
            'massa_kosong_g': 100.0,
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
            'fraksi_min': 0.000001,
            'fallback_faktor': 3.0,
            'fallback_offset_menit': 5.0,
          },
          'linear': {
            'mean': [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            'scale': [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
            'coef': [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
            'intercept': -5000.0,
          },
        }),
      ),
    );

    final hasil = await layanan.prediksi(
      history: history,
      faktorTetes: 20,
      dropCount: 1200,
      massaG: 200,
    );

    expect(hasil.status, StatusEta.ok);
    expect(hasil.sumber, 'baseline');
    expect(hasil.etaMenit, closeTo(hasil.etaBaselineMenit!, 0.05));
    expect(hasil.etaMenit, greaterThan(0));
  });
}

class _JsonBundle extends CachingAssetBundle {
  _JsonBundle(this.isi);

  final String isi;

  @override
  Future<ByteData> load(String key) async {
    final bytes = Uint8List.fromList(utf8.encode(isi));
    return ByteData.view(bytes.buffer);
  }
}
