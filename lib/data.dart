/// Status tampilan untuk kartu dan chip.
///
/// Data dummy ETA sudah dihapus: nilai ETA sekarang dihitung di perangkat
/// oleh `EtaLokalService` dari model di `assets/model/model_eta.json`.
enum Level { alarm, warn, ok, info }

/// Memetakan status dari Firebase/perangkat ke level tampilan.
///
/// Status darurat tetap merah meskipun perangkat sedang offline; status
/// normal hanya hijau bila perangkat online dan data sensor lengkap.
Level levelMonitoring({
  required String status,
  required bool online,
  required bool lengkap,
}) {
  final s = status.trim().toLowerCase();

  if (s.contains('alarm') ||
      s.contains('bahaya') ||
      s.contains('danger') ||
      s.contains('kritis') ||
      s.contains('critical') ||
      s.contains('stopped') ||
      s.contains('stop')) {
    return Level.alarm;
  }

  if (s.contains('warning') ||
      s.contains('warn') ||
      s.contains('peringatan') ||
      s.contains('waspada') ||
      s.contains('siaga')) {
    return Level.warn;
  }

  if (!online) return Level.info;

  const normal = {'monitoring', 'normal', 'ok', 'aman', 'safe'};
  if (normal.contains(s) && lengkap) return Level.ok;

  return Level.info;
}
