enum StatusEta { ok, belumCukupData, aliranBerhenti, tidakDiketahui }

/// Hasil prediksi sisa waktu infus dari model on-device.
class EtaPrediksi {
  final StatusEta status;
  final double? etaMenit;
  final double? etaBaselineMenit;
  final String? sumber;

  const EtaPrediksi({
    required this.status,
    this.etaMenit,
    this.etaBaselineMenit,
    this.sumber,
  });

  factory EtaPrediksi.fromMap(Map<String, dynamic> map) {
    final status = switch (map['status']?.toString()) {
      'ok' => StatusEta.ok,
      'belum_cukup_data' => StatusEta.belumCukupData,
      'aliran_berhenti' => StatusEta.aliranBerhenti,
      _ => StatusEta.tidakDiketahui,
    };

    return EtaPrediksi(
      status: status,
      etaMenit: (map['eta_menit'] as num?)?.toDouble(),
      etaBaselineMenit: (map['eta_baseline_menit'] as num?)?.toDouble(),
      sumber: map['sumber']?.toString(),
    );
  }

  bool get berhasil => status == StatusEta.ok && etaMenit != null;

  String get keteranganStatus => switch (status) {
        StatusEta.ok => 'Prediksi tidak tersedia',
        StatusEta.belumCukupData => 'Menunggu data sensor',
        StatusEta.aliranBerhenti => 'Aliran berhenti',
        StatusEta.tidakDiketahui => 'Status prediksi tidak dikenal',
      };

  String get labelSumber => switch (sumber) {
        'model' => 'Prediksi model ML',
        'baseline' => 'Estimasi fisik (fallback)',
        'awal' => 'Estimasi awal (fisik)',
        _ => 'Sumber tidak diketahui',
      };

  /// Teks ringkas untuk ditampilkan pada kartu detail.
  String get teksEta {
    if (!berhasil) return keteranganStatus;

    final nilai = etaMenit!;
    if (nilai <= 0) return 'Habis';
    if (nilai < 0.5) return '< 1 menit';
    final menit = nilai.round();
    if (menit < 60) return '$menit menit';

    final jam = menit ~/ 60;
    final sisa = menit % 60;
    return sisa == 0 ? '$jam jam' : '$jam j $sisa mnt';
  }
}
