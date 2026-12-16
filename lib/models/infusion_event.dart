class InfusionEvent {
  final String id;
  final String type;
  final String title;
  final String detail;
  final int timestampMs;

  /// Status pengiriman notifikasi Firebase (FCM) untuk event ini.
  final bool notifikasiTerkirim;
  final bool handled;
  final int? handledAtMs;
  final String? handledBy;

  const InfusionEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.detail,
    required this.timestampMs,
    required this.notifikasiTerkirim,
    this.handled = false,
    this.handledAtMs,
    this.handledBy,
  });

  factory InfusionEvent.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    bool ya(dynamic nilai) =>
        nilai == true ||
        nilai == 1 ||
        nilai?.toString().toLowerCase() == 'true';

    int? angka(dynamic nilai) {
      if (nilai is num) return nilai.toInt();
      if (nilai is String) {
        final teks = nilai.trim();
        return int.tryParse(teks) ?? double.tryParse(teks)?.toInt();
      }
      return null;
    }

    return InfusionEvent(
      id: id,
      type: map['type']?.toString() ?? 'info',
      title: map['title']?.toString() ?? 'Kejadian',
      detail: map['detail']?.toString() ?? '',
      timestampMs: angka(map['timestamp_ms']) ?? 0,
      notifikasiTerkirim: ya(map['fcm_sent']) ||
          ya(map['fcmSent']) ||
          ya(map['notif_terkirim']) ||
          ya(map['notifikasi_terkirim']) ||
          ya(map['notification_sent']),
      handled: ya(map['handled']),
      handledAtMs: angka(map['handled_at_ms']),
      handledBy: map['handled_by']?.toString(),
    );
  }

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  bool get isAlarm => type.toLowerCase() == 'alarm';

  bool get isWarning =>
      type.toLowerCase() == 'warning' || type.toLowerCase() == 'warn';
}
