/// Satu baris riwayat sensor (tabel `sensor_history`).
class SensorRecord {
  final int? id;
  final DateTime timestamp;
  final double temperature;
  final double humidity;

  const SensorRecord({
    this.id,
    required this.timestamp,
    required this.temperature,
    required this.humidity,
  });

  Map<String, Object?> toMap() => {
        'timestamp': timestamp.toIso8601String(),
        'temperature': temperature,
        'humidity': humidity,
      };

  factory SensorRecord.fromMap(Map<String, Object?> m) => SensorRecord(
        id: m['id'] as int?,
        timestamp: DateTime.parse(m['timestamp'] as String),
        temperature: (m['temperature'] as num).toDouble(),
        humidity: (m['humidity'] as num).toDouble(),
      );
}
