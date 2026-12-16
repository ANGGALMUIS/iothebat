class InfusionHistory {
  final int timestampMs;

  /// Volume yang sudah terinfus menurut jumlah tetes sensor LDR (mL).
  final double irVolumeMl;

  /// Perkiraan volume tersisa dari load cell (mL).
  final double weightVolumeMl;

  /// Massa mentah load cell (gram), bila tersedia pada record.
  final double? massaG;

  /// Jumlah tetes kumulatif sensor LDR, bila tersedia pada record.
  final int? dropCount;

  const InfusionHistory({
    required this.timestampMs,
    required this.irVolumeMl,
    required this.weightVolumeMl,
    this.massaG,
    this.dropCount,
  });

  factory InfusionHistory.fromMap(Map<String, dynamic> map) {
    double? angkaNullable(dynamic nilai) {
      if (nilai is num) return nilai.toDouble();
      if (nilai is String) return double.tryParse(nilai.trim());
      return null;
    }

    double angka(dynamic nilai) => angkaNullable(nilai) ?? 0;

    int? bulatNullable(dynamic nilai) {
      if (nilai is num) return nilai.toInt();
      if (nilai is String) {
        final teks = nilai.trim();
        return int.tryParse(teks) ?? double.tryParse(teks)?.toInt();
      }
      return null;
    }

    int bulat(dynamic nilai) => bulatNullable(nilai) ?? 0;

    dynamic pilih(List<String> kunci) {
      for (final kunci in kunci) {
        final nilai = map[kunci];
        if (nilai != null) return nilai;
      }
      return null;
    }

    var timestampMs =
        bulat(pilih(const ['timestamp_ms', 'timestampMs', 'timestamp']));
    // Terima epoch detik dari perangkat lama, simpan sebagai milidetik.
    if (timestampMs > 1000000000 && timestampMs < 1000000000000) {
      timestampMs *= 1000;
    }

    // Skema lama memakai kolom volume langsung; skema perangkat memakai
    // data mentah LDR (drop_count) dan load cell (weight).
    final faktorMentah = angka(
      pilih(const ['drop_factor', 'dropFactor', 'faktor_tetes']),
    );
    final faktorTetes = faktorMentah > 0 ? faktorMentah : 20.0;
    final dropCount = bulatNullable(
      pilih(const ['drop_count', 'dropCount', 'jumlah_tetes']),
    );
    final massaG = angkaNullable(
      pilih(const ['weight', 'weight_g', 'berat', 'massa_g']),
    );

    final irLangsung = pilih(const ['ir_volume_ml', 'irVolumeMl']);
    final weightLangsung = pilih(const [
      'weight_volume_ml',
      'weightVolumeMl',
      'volume_sisa_ml',
      'volume_tersisa_ml',
    ]);

    final irVolumeMl = irLangsung != null
        ? angka(irLangsung)
        : (dropCount != null ? dropCount / faktorTetes : 0.0);
    final weightVolumeMl = weightLangsung != null ? angka(weightLangsung) : 0.0;

    return InfusionHistory(
      timestampMs: timestampMs,
      irVolumeMl: irVolumeMl,
      weightVolumeMl: weightVolumeMl,
      massaG: massaG,
      dropCount: dropCount,
    );
  }

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);
}
