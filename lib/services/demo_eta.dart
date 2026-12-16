import 'dart:math' as math;

import '../models/eta_prediksi.dart';
import '../models/infusion_history.dart';
import 'eta_lokal.dart';

/// Data simulasi untuk menguji model ETA tanpa alat IoT.
///
/// Sesi dibuat mengikuti gaya `eta_infus/simulasi.py`: volume awal berada di
/// rentang data latih, laju menurun saat kantong makin kosong, serta riwayat
/// hitungan tetes LDR dan volume sisa dari load cell disimpan dengan makna
/// masing-masing.
/// Karena sesi dijalankan sampai kantong benar-benar kosong, `acuanMenit`
/// adalah sisa waktu sebenarnya dari simulasi, bukan tebakan.
class DemoEta {
  static const faktorTetes = 20.0;
  static const intervalDetik = 2.0;

  /// Volume dan laju awal masih di dalam rentang `simulasi.py`
  /// (volume 100–250 mL, laju 25–80 tetes/menit).
  static const volumeAwalMl = 240.0;
  static const lajuAwalTetes = 40.0;
  static const penurunanLaju = 0.25;

  /// Titik potong untuk skenario normal: 60 menit pertama.
  static const menitSesiNormal = 60.0;

  /// Titik potong untuk skenario hampir habis: sisa sekitar 15 mL.
  static const sisaHampirHabisMl = 15.0;

  static Future<DemoHasil> jalankan({required bool hampirHabis}) async {
    final mulaiMs = DateTime(2026, 1, 1).millisecondsSinceEpoch;
    final layanan = EtaLokalService();
    final massaKosongG = await layanan.massaKosongG;
    final semua = <InfusionHistory>[];
    var tetes = 0.0;
    var detik = 0.0;

    // Jalankan sesi sampai kosong, seperti simulasi.py.
    while (tetes / faktorTetes < volumeAwalMl) {
      final volInfus = tetes / faktorTetes;
      final lajuTetes = math.max(
        1.0,
        lajuAwalTetes * (1 - penurunanLaju * volInfus / volumeAwalMl),
      );
      tetes += lajuTetes / 60 * intervalDetik;
      detik += intervalDetik;

      final volumeSisa = math.max(volumeAwalMl - tetes / faktorTetes, 0.0);
      semua.add(
        InfusionHistory(
          timestampMs: mulaiMs + (detik * 1000).round(),
          irVolumeMl: math.min(tetes / faktorTetes, volumeAwalMl),
          weightVolumeMl: volumeSisa,
          massaG: massaKosongG + volumeSisa,
          dropCount: tetes.round(),
        ),
      );
    }

    int indeks;
    if (hampirHabis) {
      indeks = semua.indexWhere(
        (h) => h.weightVolumeMl <= sisaHampirHabisMl,
      );
      if (indeks < 0) indeks = semua.length - 1;
    } else {
      indeks = semua.indexWhere(
        (h) => h.timestampMs - mulaiMs >= (menitSesiNormal * 60 * 1000).round(),
      );
      if (indeks < 0) indeks = semua.length - 1;
    }

    // Butuh minimal 45 baris; ambil maksimal 200 baris terakhir seperti
    // aplikasi membaca history Firebase.
    indeks = math.max(indeks, 44);
    final awal = math.max(0, indeks - 199);
    final riwayat = semua.sublist(awal, indeks + 1);

    final potong = semua[indeks];
    final akhir = semua.last;
    final dropCount = (potong.irVolumeMl * faktorTetes).round();
    final massaG = massaKosongG + potong.weightVolumeMl;
    final tsMulai = mulaiMs / 1000.0;

    final prediksi = await layanan.prediksi(
      history: riwayat,
      faktorTetes: faktorTetes,
      tsMulai: tsMulai,
      dropCount: dropCount,
      massaG: massaG,
    );

    return DemoHasil(
      prediksi: prediksi,
      riwayat: riwayat,
      dropCount: dropCount,
      massaG: massaG,
      volumeTerinfus: potong.irVolumeMl,
      volumeSisa: potong.weightVolumeMl,
      acuanMenit: (akhir.timestampMs - potong.timestampMs) / 60000.0,
    );
  }
}

class DemoHasil {
  const DemoHasil({
    required this.prediksi,
    required this.riwayat,
    required this.dropCount,
    required this.massaG,
    required this.volumeTerinfus,
    required this.volumeSisa,
    required this.acuanMenit,
  });

  final EtaPrediksi prediksi;
  final List<InfusionHistory> riwayat;
  final int dropCount;
  final double massaG;
  final double volumeTerinfus;
  final double volumeSisa;

  /// Sisa waktu sebenarnya dari simulasi (waktu sampai kantong kosong).
  final double acuanMenit;
}
