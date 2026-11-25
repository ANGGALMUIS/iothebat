class InfusionHistory {
  final int timestampMs;
  final double irVolumeMl;
  final double weightVolumeMl;

  const InfusionHistory({
    required this.timestampMs,
    required this.irVolumeMl,
    required this.weightVolumeMl,
  });

  factory InfusionHistory.fromMap(Map<String, dynamic> map) {
    return InfusionHistory(
      timestampMs: (map['timestamp_ms'] as num?)?.toInt() ?? 0,
      irVolumeMl: (map['ir_volume_ml'] as num?)?.toDouble() ?? 0,
      weightVolumeMl:
          (map['weight_volume_ml'] as num?)?.toDouble() ?? 0,
    );
  }

  DateTime get timestamp =>
      DateTime.fromMillisecondsSinceEpoch(timestampMs);
}
