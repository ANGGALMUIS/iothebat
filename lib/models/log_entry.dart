/// Satu baris log payload (masuk atau keluar).
class LogEntry {
  final DateTime time;
  final String topic;
  final String payload;
  final bool outgoing;

  const LogEntry({
    required this.time,
    required this.topic,
    required this.payload,
    required this.outgoing,
  });
}
