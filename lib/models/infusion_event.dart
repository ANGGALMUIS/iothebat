class InfusionEvent {
  final String id;
  final String type;
  final String title;
  final String detail;
  final int timestampMs;
  final bool telegramSent;
  final bool handled;
  final int? handledAtMs;
  final String? handledBy;

  const InfusionEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.detail,
    required this.timestampMs,
    required this.telegramSent,
    this.handled = false,
    this.handledAtMs,
    this.handledBy,
  });

  factory InfusionEvent.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return InfusionEvent(
      id: id,
      type: map['type']?.toString() ?? 'info',
      title: map['title']?.toString() ?? 'Kejadian',
      detail: map['detail']?.toString() ?? '',
      timestampMs: (map['timestamp_ms'] as num?)?.toInt() ?? 0,
      telegramSent: map['telegram_sent'] == true,
      handled: map['handled'] == true,
      handledAtMs: (map['handled_at_ms'] as num?)?.toInt(),
      handledBy: map['handled_by']?.toString(),
    );
  }

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  bool get isAlarm => type.toLowerCase() == 'alarm';

  bool get isWarning =>
      type.toLowerCase() == 'warning' || type.toLowerCase() == 'warn';
}
