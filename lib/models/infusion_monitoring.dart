double? _keDouble(dynamic nilai) {
  if (nilai is num) return nilai.toDouble();
  if (nilai is String) return double.tryParse(nilai.trim());
  return null;
}

int? _keInt(dynamic nilai) {
  if (nilai is num) return nilai.toInt();
  if (nilai is String) {
    final teks = nilai.trim();
    return int.tryParse(teks) ?? double.tryParse(teks)?.toInt();
  }
  return null;
}

bool? _keBool(dynamic nilai) {
  if (nilai is bool) return nilai;
  if (nilai is num) return nilai != 0;
  if (nilai is String) {
    final teks = nilai.trim().toLowerCase();
    if (teks == 'true' || teks == '1' || teks == 'on' || teks == 'aktif') {
      return true;
    }
    if (teks == 'false' || teks == '0' || teks == 'off' || teks == 'mati') {
      return false;
    }
  }
  return null;
}

dynamic _pilih(Map<String, dynamic> map, List<String> kunci) {
  for (final kunci in kunci) {
    final nilai = map[kunci];
    if (nilai != null) return nilai;
  }
  return null;
}

int? _keTimestampMs(dynamic nilai) {
  var angka = _keInt(nilai);
  if (angka == null) return null;
  // Terima epoch detik dari perangkat lama, simpan sebagai milidetik.
  if (angka > 1000000000 && angka < 1000000000000) {
    angka *= 1000;
  }
  return angka;
}

class InfusionMonitoring {
  final double? weight;
  final int? dropCount;
  final double? dropsPerMinute;
  final double? flowRate;
  final double? dropFactor;
  final String status;
  final String device;
  final bool? buzzerActive;
  final int? updatedAtMs;

  const InfusionMonitoring({
    this.weight,
    this.dropCount,
    this.dropsPerMinute,
    this.flowRate,
    this.dropFactor,
    required this.status,
    required this.device,
    this.buzzerActive,
    this.updatedAtMs,
  });

  factory InfusionMonitoring.fromMap(Map<String, dynamic> map) {
    return InfusionMonitoring(
      weight: _keDouble(
          _pilih(map, const ['weight', 'weight_g', 'berat', 'massa_g'])),
      dropCount: _keInt(
          _pilih(map, const ['drop_count', 'dropCount', 'jumlah_tetes'])),
      dropsPerMinute: _keDouble(_pilih(
          map, const ['drops_per_minute', 'dropsPerMinute', 'laju_tetes'])),
      flowRate: _keDouble(
          _pilih(map, const ['flow_rate', 'flowRate', 'laju_ml_menit'])),
      dropFactor: _keDouble(
          _pilih(map, const ['drop_factor', 'dropFactor', 'faktor_tetes'])),
      status: _pilih(map, const ['status'])?.toString() ?? 'unknown',
      device:
          _pilih(map, const ['device', 'perangkat'])?.toString() ?? 'unknown',
      buzzerActive: _keBool(
          _pilih(map, const ['buzzer_active', 'buzzerActive', 'buzzer'])),
      updatedAtMs: _keTimestampMs(_pilih(map, const [
        'updated_at_ms',
        'updatedAtMs',
        'timestamp_ms',
        'timestamp',
        'updated_at',
      ])),
    );
  }

  // Timestamp hanya dianggap valid jika berbentuk Unix epoch ms.
  DateTime? get updatedAt {
    if (updatedAtMs == null || updatedAtMs! < 1000000000000) {
      return null;
    }

    return DateTime.fromMillisecondsSinceEpoch(updatedAtMs!);
  }

  bool get hasValidTimestamp => updatedAt != null;

  bool get hasValidWeight => weight != null && weight! >= 0;
}
