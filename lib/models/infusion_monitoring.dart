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
      weight: (map['weight'] as num?)?.toDouble(),
      dropCount: (map['drop_count'] as num?)?.toInt(),
      dropsPerMinute: (map['drops_per_minute'] as num?)?.toDouble(),
      flowRate: (map['flow_rate'] as num?)?.toDouble(),
      dropFactor: (map['drop_factor'] as num?)?.toDouble(),
      status: map['status']?.toString() ?? 'unknown',
      device: map['device']?.toString() ?? 'unknown',
      buzzerActive: map['buzzer_active'] is bool
          ? map['buzzer_active'] as bool
          : null,
      updatedAtMs: (map['updated_at_ms'] as num?)?.toInt(),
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
